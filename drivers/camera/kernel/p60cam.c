// SPDX-License-Identifier: GPL-2.0-only
/*
 * P60 Art additional camera sensor driver (IMX688 / IMX888 / IMX789 / OV64B).
 * Minimal V4L2 subdev driver based on the IMX858 driver and P60 vendor
 * sensor module register tables.
 */
#include <linux/unaligned.h>
#include <linux/clk.h>
#include <linux/delay.h>
#include <linux/gpio/consumer.h>
#include <linux/i2c.h>
#include <linux/module.h>
#include <linux/pm_runtime.h>
#include <linux/regulator/consumer.h>

#include <media/v4l2-ctrls.h>
#include <media/v4l2-fwnode.h>
#include <media/v4l2-subdev.h>

#define P60_REG_MODE_SELECT	0x0100
#define P60_MODE_STANDBY	0x00
#define P60_MODE_STREAMING	0x01
#define P60_REG_LPFR		0x0340
#define P60_REG_HOLD		0x0104
#define P60_REG_EXPOSURE	0x0202
#define P60_REG_AGAIN		0x0204
#define P60_INCLK_RATE		19200000

#define P60_EXPOSURE_MIN	8
#define P60_EXPOSURE_OFFSET	22
#define P60_EXPOSURE_DEFAULT	1600
#define P60_AGAIN_MIN		0
#define P60_AGAIN_MAX		978
#define P60_AGAIN_DEFAULT	32

struct p60_reg {
	u16 address;
	u8 val;
};

struct p60_chip_info {
	const char *name;
	u16 id_reg;
	u16 id_val;
	u16 alt_id_val;
	bool is_ov;
	u32 width;
	u32 height;
	u32 hblank;
	u32 vblank;
	u32 vblank_min;
	u32 vblank_max;
	u64 pclk;
	u64 link_freq;
	u32 num_lanes;
	u32 code;
	const struct p60_reg *regs;
	u32 nregs;
};

#include "p60_modes.h"

static const struct p60_chip_info p60_chips[] = {
	{
		.name = "imx688",
		.id_reg = 0x0016, .id_val = 0x0688,
		.is_ov = false,
		.width = 4160, .height = 3120,
		.hblank = 6640, .vblank = 3964,
		.vblank_min = 8, .vblank_max = 32760,
		.pclk = 2295000000ULL,
		.link_freq = 1299020000ULL, .num_lanes = 3,
		.code = MEDIA_BUS_FMT_SBGGR10_1X10,
		.regs = p60_imx688_regs,
		.nregs = ARRAY_SIZE(p60_imx688_regs),
	},
	{
		.name = "imx888",
		.id_reg = 0x0016, .id_val = 0x0888, .alt_id_val = 0x0789,
		.is_ov = false,
		.width = 4000, .height = 3000,
		.hblank = 2992, .vblank = 8592,
		.vblank_min = 8, .vblank_max = 32760,
		.pclk = 2431000000ULL,
		.link_freq = 2125660000ULL, .num_lanes = 3,
		.code = MEDIA_BUS_FMT_SBGGR10_1X10,
		.regs = p60_imx888_regs,
		.nregs = ARRAY_SIZE(p60_imx888_regs),
	},
	{
		.name = "imx789",
		.id_reg = 0x0016, .id_val = 0x0789,
		.is_ov = false,
		.width = 4000, .height = 3000,
		.hblank = 12272, .vblank = 4174,
		.vblank_min = 8, .vblank_max = 32760,
		.pclk = 3500000000ULL,
		.link_freq = 2124070000ULL, .num_lanes = 3,
		.code = MEDIA_BUS_FMT_SBGGR10_1X10,
		.regs = p60_imx789_regs,
		.nregs = ARRAY_SIZE(p60_imx789_regs),
	},
	{
		.name = "ov64b",
		.id_reg = 0x300a, .id_val = 0x5664,
		.is_ov = true,
		.width = 4000, .height = 3000,
		.hblank = 0, .vblank = 1570,
		.vblank_min = 8, .vblank_max = 32760,
		.pclk = 1150000000ULL,
		.link_freq = 1303405714ULL, .num_lanes = 3,
		.code = MEDIA_BUS_FMT_SBGGR10_1X10,
		.regs = p60_ov64b_regs,
		.nregs = ARRAY_SIZE(p60_ov64b_regs),
	},
};

static const char * const p60_supply_names[] = {
	"vana", "vana2", "vif", "vdig", "vaf",
};

struct p60_sensor {
	struct device *dev;
	struct i2c_client *client;
	struct v4l2_subdev sd;
	struct media_pad pad;
	struct gpio_desc *reset_gpio;
	struct gpio_desc *power_gpio;
	struct clk *inclk;
	struct device *cci_dev;
	struct regulator *supplies[ARRAY_SIZE(p60_supply_names)];
	const struct p60_chip_info *chip;
	struct v4l2_ctrl_handler ctrl_handler;
	struct v4l2_ctrl *link_freq_ctrl;
	struct v4l2_ctrl *pclk_ctrl;
	struct v4l2_ctrl *hblank_ctrl;
	struct v4l2_ctrl *vblank_ctrl;
	struct v4l2_ctrl *exp_ctrl;
	struct v4l2_ctrl *again_ctrl;
	s64 link_freq_menu[1];
	u32 vblank;
	struct mutex mutex;
};

static inline struct p60_sensor *to_p60(struct v4l2_subdev *sd)
{
	return container_of(sd, struct p60_sensor, sd);
}

static int p60_read_reg(struct p60_sensor *s, u16 reg, u32 len, u32 *val)
{
	struct i2c_client *client = s->client;
	struct i2c_msg msgs[2] = {0};
	u8 addr_buf[2] = {0};
	u8 data_buf[4] = {0};
	int ret;

	if (WARN_ON(len > 4))
		return -EINVAL;
	put_unaligned_be16(reg, addr_buf);
	msgs[0].addr = client->addr;
	msgs[0].flags = 0;
	msgs[0].len = 2;
	msgs[0].buf = addr_buf;
	msgs[1].addr = client->addr;
	msgs[1].flags = I2C_M_RD;
	msgs[1].len = len;
	msgs[1].buf = &data_buf[4 - len];
	ret = i2c_transfer(client->adapter, msgs, 2);
	if (ret != 2)
		return -EIO;
	*val = get_unaligned_be32(data_buf);
	return 0;
}

static int p60_write_reg(struct p60_sensor *s, u16 reg, u32 len, u32 val)
{
	struct i2c_client *client = s->client;
	u8 buf[6] = {0};

	if (WARN_ON(len > 4))
		return -EINVAL;
	put_unaligned_be16(reg, buf);
	put_unaligned_be32(val << (8 * (4 - len)), buf + 2);
	if (i2c_master_send(client, buf, len + 2) != len + 2)
		return -EIO;
	return 0;
}

static int p60_write_regs(struct p60_sensor *s, const struct p60_reg *regs, u32 len)
{
	u32 i;
	int ret;

	for (i = 0; i < len; i++) {
		ret = p60_write_reg(s, regs[i].address, 1, regs[i].val);
		if (ret)
			return ret;
	}
	return 0;
}

static int p60_update_exp_gain(struct p60_sensor *s, u32 exposure, u32 gain)
{
	u32 lpfr = s->vblank + s->chip->height;
	int ret;

	if (s->chip->is_ov) {
		/* OV64B: long exposure 0x3501/0x3502, gain 0x3508/0x3509. */
		ret = p60_write_reg(s, 0x3501, 1, (exposure >> 8) & 0xff);
		if (ret)
			return ret;
		ret = p60_write_reg(s, 0x3502, 1, exposure & 0xff);
		if (ret)
			return ret;
		return p60_write_reg(s, 0x3508, 2, gain & 0xffff);
	}

	ret = p60_write_reg(s, P60_REG_HOLD, 1, 1);
	if (ret)
		return ret;
	ret = p60_write_reg(s, P60_REG_LPFR, 2, lpfr);
	if (ret)
		goto release;
	ret = p60_write_reg(s, P60_REG_EXPOSURE, 2, exposure);
	if (ret)
		goto release;
	ret = p60_write_reg(s, P60_REG_AGAIN, 2, gain);
release:
	p60_write_reg(s, P60_REG_HOLD, 1, 0);
	return ret;
}

static int p60_set_ctrl(struct v4l2_ctrl *ctrl)
{
	struct p60_sensor *s = container_of(ctrl->handler, struct p60_sensor,
					    ctrl_handler);
	u32 exposure, gain;
	int ret = 0;

	switch (ctrl->id) {
	case V4L2_CID_VBLANK:
		s->vblank = s->vblank_ctrl->val;
		ret = __v4l2_ctrl_modify_range(s->exp_ctrl, P60_EXPOSURE_MIN,
					       s->vblank + s->chip->height -
					       P60_EXPOSURE_OFFSET, 1,
					       P60_EXPOSURE_DEFAULT);
		break;
	case V4L2_CID_EXPOSURE:
		if (!pm_runtime_get_if_in_use(s->dev))
			return 0;
		exposure = ctrl->val;
		gain = s->again_ctrl->val;
		ret = p60_update_exp_gain(s, exposure, gain);
		pm_runtime_put(s->dev);
		break;
	default:
		break;
	}
	return ret;
}

static const struct v4l2_ctrl_ops p60_ctrl_ops = {
	.s_ctrl = p60_set_ctrl,
};

static void p60_fill_pad_format(const struct p60_chip_info *chip,
				struct v4l2_subdev_format *fmt)
{
	fmt->format.width = chip->width;
	fmt->format.height = chip->height;
	fmt->format.code = chip->code;
	fmt->format.field = V4L2_FIELD_NONE;
	fmt->format.colorspace = V4L2_COLORSPACE_RAW;
	fmt->format.ycbcr_enc = V4L2_YCBCR_ENC_DEFAULT;
	fmt->format.quantization = V4L2_QUANTIZATION_DEFAULT;
	fmt->format.xfer_func = V4L2_XFER_FUNC_NONE;
}

static int p60_enum_mbus_code(struct v4l2_subdev *sd,
			      struct v4l2_subdev_state *state,
			      struct v4l2_subdev_mbus_code_enum *code)
{
	struct p60_sensor *s = to_p60(sd);

	if (code->index > 0)
		return -EINVAL;
	code->code = s->chip->code;
	return 0;
}

static int p60_enum_frame_size(struct v4l2_subdev *sd,
			       struct v4l2_subdev_state *state,
			       struct v4l2_subdev_frame_size_enum *fsize)
{
	struct p60_sensor *s = to_p60(sd);

	if (fsize->index > 0)
		return -EINVAL;
	if (fsize->code != s->chip->code)
		return -EINVAL;
	fsize->min_width = fsize->max_width = s->chip->width;
	fsize->min_height = fsize->max_height = s->chip->height;
	return 0;
}

static int p60_get_pad_format(struct v4l2_subdev *sd,
			      struct v4l2_subdev_state *state,
			      struct v4l2_subdev_format *fmt)
{
	struct p60_sensor *s = to_p60(sd);

	mutex_lock(&s->mutex);
	if (fmt->which == V4L2_SUBDEV_FORMAT_TRY) {
		struct v4l2_mbus_framefmt *framefmt =
			v4l2_subdev_state_get_format(state, fmt->pad);
		fmt->format = *framefmt;
	} else {
		p60_fill_pad_format(s->chip, fmt);
	}
	mutex_unlock(&s->mutex);
	return 0;
}

static int p60_set_pad_format(struct v4l2_subdev *sd,
			      struct v4l2_subdev_state *state,
			      struct v4l2_subdev_format *fmt)
{
	struct p60_sensor *s = to_p60(sd);

	mutex_lock(&s->mutex);
	p60_fill_pad_format(s->chip, fmt);
	if (fmt->which == V4L2_SUBDEV_FORMAT_TRY) {
		struct v4l2_mbus_framefmt *framefmt =
			v4l2_subdev_state_get_format(state, fmt->pad);
		*framefmt = fmt->format;
	} else {
		__v4l2_ctrl_s_ctrl(s->link_freq_ctrl, 0);
		__v4l2_ctrl_s_ctrl(s->hblank_ctrl, s->chip->hblank);
		__v4l2_ctrl_modify_range(s->vblank_ctrl, s->chip->vblank_min,
					 s->chip->vblank_max, 1,
					 s->chip->vblank);
		s->vblank = s->chip->vblank;
	}
	mutex_unlock(&s->mutex);
	return 0;
}

static int p60_init_state(struct v4l2_subdev *sd,
			  struct v4l2_subdev_state *state)
{
	struct p60_sensor *s = to_p60(sd);
	struct v4l2_subdev_format fmt = { 0 };

	fmt.which = state ? V4L2_SUBDEV_FORMAT_TRY : V4L2_SUBDEV_FORMAT_ACTIVE;
	p60_fill_pad_format(s->chip, &fmt);
	return p60_set_pad_format(sd, state, &fmt);
}

static int p60_start_streaming(struct p60_sensor *s)
{
	int ret;

	ret = p60_write_regs(s, s->chip->regs, s->chip->nregs);
	if (ret) {
		dev_err(s->dev, "failed to write mode registers: %d\n", ret);
		return ret;
	}
	ret = __v4l2_ctrl_handler_setup(s->sd.ctrl_handler);
	if (ret) {
		dev_err(s->dev, "failed to setup controls: %d\n", ret);
		return ret;
	}
	usleep_range(7400, 8000);
	if (!s->chip->is_ov) {
		ret = p60_write_reg(s, 0x0138, 1, 1);
		if (ret)
			return ret;
	}
	return p60_write_reg(s, P60_REG_MODE_SELECT, 1, P60_MODE_STREAMING);
}

static int p60_stop_streaming(struct p60_sensor *s)
{
	return p60_write_reg(s, P60_REG_MODE_SELECT, 1, P60_MODE_STANDBY);
}

static int p60_set_stream(struct v4l2_subdev *sd, int enable)
{
	struct p60_sensor *s = to_p60(sd);
	int ret;

	mutex_lock(&s->mutex);
	if (enable) {
		ret = pm_runtime_resume_and_get(s->dev);
		if (ret)
			goto unlock;
		ret = p60_start_streaming(s);
		if (ret) {
			pm_runtime_put(s->dev);
			goto unlock;
		}
	} else {
		p60_stop_streaming(s);
		pm_runtime_put(s->dev);
	}
	ret = 0;
unlock:
	mutex_unlock(&s->mutex);
	return ret;
}

static int p60_detect(struct p60_sensor *s)
{
	u32 val;
	int ret;

	ret = p60_read_reg(s, s->chip->id_reg, 2, &val);
	if (ret) {
		dev_err(s->dev, "I2C read of chip id at 0x%04x failed: %d\n",
			s->chip->id_reg, ret);
		return ret;
	}
	if (val != s->chip->id_val && val != s->chip->alt_id_val) {
		dev_err(s->dev, "chip id mismatch: got 0x%04x expected 0x%04x/0x%04x\n",
			val, s->chip->id_val, s->chip->alt_id_val);
		return -ENXIO;
	}
	if (val == s->chip->alt_id_val && s->chip->alt_id_val) {
		/* IMX888 node may host IMX789 on some modules. */
		s->chip = &p60_chips[2];
		s->link_freq_menu[0] = s->chip->link_freq;
		dev_info(s->dev, "detected IMX789 (0x0789)\n");
	} else {
		dev_info(s->dev, "detected %s chip id 0x%04x\n",
			 s->chip->name, val);
	}
	return 0;
}

static int p60_power_on(struct device *dev)
{
	struct v4l2_subdev *sd = dev_get_drvdata(dev);
	struct p60_sensor *s = to_p60(sd);
	int ret, i;

	if (s->cci_dev) {
		ret = pm_runtime_get_sync(s->cci_dev);
		if (ret < 0) {
			dev_err(dev, "failed to resume CCI: %d\n", ret);
			return ret;
		}
	}
	for (i = 0; i < ARRAY_SIZE(p60_supply_names); i++) {
		if (!s->supplies[i])
			continue;
		ret = regulator_enable(s->supplies[i]);
		if (ret) {
			dev_err(dev, "failed to enable supply %s: %d\n",
				p60_supply_names[i], ret);
			while (--i >= 0)
				if (s->supplies[i])
					regulator_disable(s->supplies[i]);
			goto err_cci;
		}
	}
	if (s->power_gpio)
		gpiod_set_value_cansleep(s->power_gpio, 1);
	if (s->reset_gpio)
		gpiod_set_value_cansleep(s->reset_gpio, 1);
	ret = clk_prepare_enable(s->inclk);
	if (ret) {
		dev_err(dev, "failed to enable inclk: %d\n", ret);
		goto err_power;
	}
	usleep_range(5000, 6000);
	if (s->reset_gpio)
		gpiod_set_value_cansleep(s->reset_gpio, 0);
	usleep_range(20000, 21000);
	dev_info(dev, "power_on: inclk=%lu reset_raw=%d power=%d\n",
		 clk_get_rate(s->inclk),
		 s->reset_gpio ? gpiod_get_raw_value_cansleep(s->reset_gpio) : -1,
		 s->power_gpio ? gpiod_get_value_cansleep(s->power_gpio) : -1);
	return 0;

err_power:
	if (s->reset_gpio)
		gpiod_set_value_cansleep(s->reset_gpio, 1);
	if (s->power_gpio)
		gpiod_set_value_cansleep(s->power_gpio, 0);
	for (i = ARRAY_SIZE(p60_supply_names) - 1; i >= 0; i--)
		if (s->supplies[i])
			regulator_disable(s->supplies[i]);
err_cci:
	if (s->cci_dev)
		pm_runtime_put(s->cci_dev);
	return ret;
}

static int p60_power_off(struct device *dev)
{
	struct v4l2_subdev *sd = dev_get_drvdata(dev);
	struct p60_sensor *s = to_p60(sd);
	int i;

	clk_disable_unprepare(s->inclk);
	if (s->reset_gpio)
		gpiod_set_value_cansleep(s->reset_gpio, 1);
	if (s->power_gpio)
		gpiod_set_value_cansleep(s->power_gpio, 0);
	for (i = ARRAY_SIZE(p60_supply_names) - 1; i >= 0; i--)
		if (s->supplies[i])
			regulator_disable(s->supplies[i]);
	if (s->cci_dev)
		pm_runtime_put(s->cci_dev);
	return 0;
}

static int p60_init_controls(struct p60_sensor *s)
{
	struct v4l2_fwnode_device_properties props;
	struct v4l2_ctrl_handler *hdlr = &s->ctrl_handler;
	const struct p60_chip_info *chip = s->chip;
	u32 lpfr;
	int ret;

	ret = v4l2_fwnode_device_parse(s->dev, &props);
	if (ret)
		return ret;
	ret = v4l2_ctrl_handler_init(hdlr, 8);
	if (ret)
		return ret;
	hdlr->lock = &s->mutex;

	s->link_freq_menu[0] = chip->link_freq;
	lpfr = chip->vblank + chip->height;
	s->exp_ctrl = v4l2_ctrl_new_std(hdlr, &p60_ctrl_ops,
					V4L2_CID_EXPOSURE, P60_EXPOSURE_MIN,
					lpfr - P60_EXPOSURE_OFFSET, 1,
					P60_EXPOSURE_DEFAULT);
	s->again_ctrl = v4l2_ctrl_new_std(hdlr, &p60_ctrl_ops,
					  V4L2_CID_ANALOGUE_GAIN,
					  P60_AGAIN_MIN, P60_AGAIN_MAX, 1,
					  P60_AGAIN_DEFAULT);
	v4l2_ctrl_cluster(2, &s->exp_ctrl);
	s->vblank_ctrl = v4l2_ctrl_new_std(hdlr, &p60_ctrl_ops,
					   V4L2_CID_VBLANK,
					   chip->vblank_min, chip->vblank_max,
					   1, chip->vblank);
	s->pclk_ctrl = v4l2_ctrl_new_std(hdlr, &p60_ctrl_ops,
					 V4L2_CID_PIXEL_RATE, chip->pclk,
					 chip->pclk, 1, chip->pclk);
	s->link_freq_ctrl = v4l2_ctrl_new_int_menu(hdlr, &p60_ctrl_ops,
						   V4L2_CID_LINK_FREQ, 0, 0,
						   s->link_freq_menu);
	if (s->link_freq_ctrl)
		s->link_freq_ctrl->flags |= V4L2_CTRL_FLAG_READ_ONLY;
	s->hblank_ctrl = v4l2_ctrl_new_std(hdlr, &p60_ctrl_ops,
					   V4L2_CID_HBLANK, 0, 0xffff, 1,
					   chip->hblank);
	if (s->hblank_ctrl)
		s->hblank_ctrl->flags |= V4L2_CTRL_FLAG_READ_ONLY;
	v4l2_ctrl_new_fwnode_properties(hdlr, &p60_ctrl_ops, &props);
	if (hdlr->error) {
		dev_err(s->dev, "control init failed: %d\n", hdlr->error);
		v4l2_ctrl_handler_free(hdlr);
		return hdlr->error;
	}
	s->sd.ctrl_handler = hdlr;
	return 0;
}

static int p60_parse_hw(struct p60_sensor *s)
{
	int i, ret;

	s->reset_gpio = devm_gpiod_get_optional(s->dev, "reset", GPIOD_OUT_HIGH);
	if (IS_ERR(s->reset_gpio))
		return dev_err_probe(s->dev, PTR_ERR(s->reset_gpio),
				     "failed to get reset gpio\n");
	s->power_gpio = devm_gpiod_get_optional(s->dev, "power", GPIOD_OUT_LOW);
	if (IS_ERR(s->power_gpio))
		return dev_err_probe(s->dev, PTR_ERR(s->power_gpio),
				     "failed to get power gpio\n");
	s->inclk = devm_clk_get(s->dev, NULL);
	if (IS_ERR(s->inclk))
		return dev_err_probe(s->dev, PTR_ERR(s->inclk),
				     "could not get inclk\n");
	if (clk_get_rate(s->inclk) != P60_INCLK_RATE)
		clk_set_rate(s->inclk, P60_INCLK_RATE);
	dev_info(s->dev, "inclk rate %lu\n", clk_get_rate(s->inclk));

	for (i = 0; i < ARRAY_SIZE(p60_supply_names); i++) {
		s->supplies[i] = devm_regulator_get_optional(s->dev,
							     p60_supply_names[i]);
		if (IS_ERR(s->supplies[i])) {
			ret = PTR_ERR(s->supplies[i]);
			if (ret == -ENODEV) {
				s->supplies[i] = NULL;
				continue;
			}
			return dev_err_probe(s->dev, ret,
					     "failed to get supply %s\n",
					     p60_supply_names[i]);
		}
	}
	return 0;
}

static const struct v4l2_subdev_video_ops p60_video_ops = {
	.s_stream = p60_set_stream,
};
static const struct v4l2_subdev_pad_ops p60_pad_ops = {
	.enum_mbus_code = p60_enum_mbus_code,
	.enum_frame_size = p60_enum_frame_size,
	.get_fmt = p60_get_pad_format,
	.set_fmt = p60_set_pad_format,
};
static const struct v4l2_subdev_ops p60_subdev_ops = {
	.video = &p60_video_ops,
	.pad = &p60_pad_ops,
};
static const struct v4l2_subdev_internal_ops p60_internal_ops = {
	.init_state = p60_init_state,
};

static int p60_probe(struct i2c_client *client)
{
	struct p60_sensor *s;
	const struct p60_chip_info *base;
	int ret;

	s = devm_kzalloc(&client->dev, sizeof(*s), GFP_KERNEL);
	if (!s)
		return -ENOMEM;
	s->dev = &client->dev;
	s->client = client;
	s->cci_dev = client->adapter->dev.parent;

	base = device_get_match_data(s->dev);
	if (!base)
		return -ENODEV;
	s->chip = base;

	ret = 0;
	v4l2_i2c_subdev_init(&s->sd, client, &p60_subdev_ops);
	s->sd.internal_ops = &p60_internal_ops;

	ret = p60_parse_hw(s);
	if (ret)
		return ret;
	mutex_init(&s->mutex);
	ret = p60_power_on(s->dev);
	if (ret) {
		dev_err(s->dev, "power-on failed: %d\n", ret);
		goto err_mutex;
	}
	/* IMX888 node accepts IMX789 too; p60_detect switches chip table */
	ret = p60_detect(s);
	if (ret)
		goto err_power;
	snprintf(s->sd.name, sizeof(s->sd.name), "p60cam-%s %s",
		 s->chip->name, dev_name(s->dev));
	s->vblank = s->chip->vblank;
	ret = p60_init_controls(s);
	if (ret)
		goto err_power;
	s->sd.flags |= V4L2_SUBDEV_FL_HAS_DEVNODE;
	s->sd.entity.function = MEDIA_ENT_F_CAM_SENSOR;
	s->pad.flags = MEDIA_PAD_FL_SOURCE;
	ret = media_entity_pads_init(&s->sd.entity, 1, &s->pad);
	if (ret)
		goto err_hdlr;
	ret = v4l2_async_register_subdev_sensor(&s->sd);
	if (ret)
		goto err_entity;
	pm_runtime_set_active(s->dev);
	pm_runtime_enable(s->dev);
	pm_runtime_idle(s->dev);
	return 0;
err_entity:
	media_entity_cleanup(&s->sd.entity);
err_hdlr:
	v4l2_ctrl_handler_free(s->sd.ctrl_handler);
err_power:
	p60_power_off(s->dev);
err_mutex:
	mutex_destroy(&s->mutex);
	return ret;
}

static void p60_remove(struct i2c_client *client)
{
	struct v4l2_subdev *sd = i2c_get_clientdata(client);
	struct p60_sensor *s = to_p60(sd);

	v4l2_async_unregister_subdev(sd);
	media_entity_cleanup(&sd->entity);
	v4l2_ctrl_handler_free(sd->ctrl_handler);
	pm_runtime_disable(&client->dev);
	if (!pm_runtime_status_suspended(&client->dev))
		p60_power_off(&client->dev);
	pm_runtime_set_suspended(&client->dev);
	mutex_destroy(&s->mutex);
}

static const struct dev_pm_ops p60_pm_ops = {
	SET_RUNTIME_PM_OPS(p60_power_off, p60_power_on, NULL)
};

static const struct of_device_id p60_of_match[] = {
	{ .compatible = "sony,imx688", .data = &p60_chips[0] },
	{ .compatible = "sony,imx888", .data = &p60_chips[1] },
	{ .compatible = "ovti,ov64b", .data = &p60_chips[3] },
	{ /* sentinel */ }
};
MODULE_DEVICE_TABLE(of, p60_of_match);

static struct i2c_driver p60_driver = {
	.probe = p60_probe,
	.remove = p60_remove,
	.driver = {
		.name = "p60cam",
		.pm = &p60_pm_ops,
		.of_match_table = p60_of_match,
	},
};
module_i2c_driver(p60_driver);

MODULE_DESCRIPTION("P60 Art additional camera sensors (IMX688/IMX888/IMX789/OV64B)");
MODULE_LICENSE("GPL");
