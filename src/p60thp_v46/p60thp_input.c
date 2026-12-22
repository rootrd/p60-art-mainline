// SPDX-License-Identifier: GPL-2.0-only
/*
 * p60thp_input - minimal bound input driver for the P60 (SM8450) Synaptics S3911.
 *
 * This is a mainline spi_driver on the existing p60,thp-probe node.  It does
 * NOT implement Huawei's vendor THP core.  It keeps the confirmed regulator
 * state, resets the TCA6416 P0.2 line, fetches TouchComm's touch report config
 * (command 0x25 with the 3-byte command form seen in the vendor driver), then
 * polls the 1594-byte frame while registering a real evdev/multitouch input
 * device.  The first version only logs non-empty reports while the report
 * layout is being determined; it does not publish coordinates yet.
 */
#include <linux/module.h>
#include <linux/debugfs.h>
#include <linux/spi/spi.h>
#include <linux/regulator/consumer.h>
#include <linux/i2c.h>
#include <linux/delay.h>
#include <linux/input.h>
#include <linux/input/mt.h>
#include <linux/mutex.h>
#include <linux/workqueue.h>
#include <linux/slab.h>
#include <linux/string.h>
#include <linux/kernel.h>
#include <linux/interrupt.h>
#include <linux/of_irq.h>
#include <linux/gpio.h>

#define P60THP_FRAME_MAX 1594
#define P60THP_SLOTS 10
#define P60THP_CFG_MAX 1024
#define P60THP_DUMP_MAX 32
#define P60THP_BAD_LOG_MAX 20

static int speed_hz = 10000000;
module_param(speed_hz, int, 0644);
MODULE_PARM_DESC(speed_hz, "SPI speed in Hz (default 10000000)");

static int spi_mode = -1;
module_param(spi_mode, int, 0644);
MODULE_PARM_DESC(spi_mode, "SPI mode 0-3; -1 leaves the DT default");

static int reset_hi_ms = 60;
module_param(reset_hi_ms, int, 0644);
MODULE_PARM_DESC(reset_hi_ms, "Wait after THP reset high; clamped to 20..1000 ms");

static int poll_ms = 20;
module_param(poll_ms, int, 0644);
MODULE_PARM_DESC(poll_ms, "Frame polling period; clamped to 5..1000 ms");

static int get_config = 1;
module_param(get_config, int, 0644);
MODULE_PARM_DESC(get_config, "Send TouchComm 0x25 to read the touch report config");

static int enable_report = 1;
module_param(enable_report, int, 0644);
MODULE_PARM_DESC(enable_report, "After init send 0x05 01 00 c0 (vendor enable-frame)");
static int exit_sleep = 1;
module_param(exit_sleep, int, 0644);
MODULE_PARM_DESC(exit_sleep, "After init send 0x2d 00 00 (vendor exit-sleep)");
static int report_mode = 1;
module_param(report_mode, int, 0644);
MODULE_PARM_DESC(report_mode, "0 none, 1 C7 2E 00 (to AP), 2 C7 4C 00 (use_ap_gesture)");
static int set_ap_state = 0;
module_param(set_ap_state, int, 0644);
MODULE_PARM_DESC(set_ap_state, "Also send C7 4C 01 and C7 2A (vendor set_ap_state)");
static int use_irq = 1;
module_param(use_irq, int, 0644);
MODULE_PARM_DESC(use_irq, "Try GPIO56 IRQ in addition to polling");

#define P60_GRID_W 40
#define P60_GRID_ROWS 18
#define P60_GRID_N 720
#define P60_GRID_OFFSET 4 /* int16 payload offset: 4 metadata words precede grid */
#define P60_GRID_RAW_MIN 5000
#define P60_GRID_RAW_MAX 30000
#define P60_SCREEN_W 1220
#define P60_SCREEN_H 2700

struct p60thp_dev {
	struct spi_device *spi;
	struct input_dev *input;
	struct delayed_work work;
	struct mutex lock; /* serializes every SPI transfer and cfg access */
	u8 *tx;
	u8 *rx;
	u8 cfg[P60THP_CFG_MAX];
	unsigned int cfg_len;
	unsigned long polls;
	unsigned long idle;
	unsigned long nonempty;
	unsigned long bad;
	unsigned long irqs;
	unsigned int dumps;
	u32 last_hash;
	bool stopped;
	s32 grid_base[P60_GRID_N];
	int grid_n;
	int touching;
	int touch_seq;
	int last_cx, last_cy;
	u8 dbg_buf[P60THP_FRAME_MAX];
	struct debugfs_blob_wrapper dbg_blob;
	struct dentry *dbg_file;
};

static int tca_set_reset(struct device *dev, bool high)
{
	struct i2c_adapter *adap;
	struct i2c_client *cli;
	int out0, cfg0, ret = 0;

	adap = i2c_get_adapter(0);
	if (!adap)
		return -ENODEV;
	cli = i2c_new_dummy_device(adap, 0x20);
	if (IS_ERR(cli)) {
		ret = PTR_ERR(cli);
		goto put_adap;
	}
	out0 = i2c_smbus_read_byte_data(cli, 0x02);
	cfg0 = i2c_smbus_read_byte_data(cli, 0x06);
	if (out0 < 0 || cfg0 < 0) {
		ret = -EIO;
		goto put_cli;
	}
	out0 = (out0 & ~BIT(2)) | (high ? BIT(2) : 0);
	ret = i2c_smbus_write_byte_data(cli, 0x02, out0);
	if (ret) {
		dev_err(dev, "p60thp: TCA out0 write err %d\n", ret);
		goto put_cli;
	}
	if (cfg0 & BIT(2)) {
		ret = i2c_smbus_write_byte_data(cli, 0x06, cfg0 & ~BIT(2));
		if (ret)
			dev_err(dev, "p60thp: TCA cfg0 write err %d\n", ret);
	}
	ret = 0;
put_cli:
	i2c_unregister_device(cli);
put_adap:
	i2c_put_adapter(adap);
	return ret;
}

static int p60thp_xfer(struct spi_device *spi, const void *txb, void *rxb,
		       unsigned int len)
{
	struct spi_transfer x = { .tx_buf = txb, .rx_buf = rxb, .len = len };
	struct spi_message m;

	spi_message_init(&m);
	spi_message_add_tail(&x, &m);
	return spi_sync(spi, &m);
}

static u32 p60thp_hash(const u8 *buf, unsigned int len)
{
	u32 h = 2166136261U;
	unsigned int i;

	for (i = 0; i < len; i++) {
		h ^= buf[i];
		h *= 16777619U;
	}
	return h;
}

static void p60thp_dump(struct device *dev, const char *tag, const u8 *buf,
			unsigned int len)
{
	unsigned int off;

	for (off = 0; off < len; off += 64) {
		unsigned int n = len - off;

		if (n > 64)
			n = 64;
		dev_info(dev, "p60thp: %s+%u %*phN\n", tag, off, n, buf + off);
	}
}

static void p60thp_get_cfg(struct p60thp_dev *p)
{
	const u8 cmd[3] = { 0x25, 0x00, 0x00 };
	u8 junk[3] = { 0 };
	unsigned int attempt, plen;
	int ret;

	memset(p->rx, 0, P60THP_FRAME_MAX);
	memset(p->tx, 0xff, P60THP_FRAME_MAX);
	ret = p60thp_xfer(p->spi, cmd, junk, sizeof(cmd));
	dev_info(&p->spi->dev, "p60thp: GET_TOUCH_REPORT_CONFIG cmd25 write ret=%d\n", ret);
	if (ret)
		return;

	for (attempt = 0; attempt < 5; attempt++) {
		msleep(50);
		memset(p->rx, 0, P60THP_FRAME_MAX);
		memset(p->tx, 0xff, P60THP_FRAME_MAX);
		ret = p60thp_xfer(p->spi, p->tx, p->rx, P60THP_FRAME_MAX);
		plen = p->rx[2] | ((unsigned int)p->rx[3] << 8);
		dev_info(&p->spi->dev, "p60thp: cfg25 try=%u ret=%d hdr=%02x %02x %02x %02x plen=%u\n",
			 attempt, ret, p->rx[0], p->rx[1], p->rx[2], p->rx[3], plen);
		if (ret)
			continue;
		if (p->rx[0] != 0xa5) {
			dev_info(&p->spi->dev, "p60thp: cfg25 non-marker head=%16phN\n", p->rx);
			continue;
		}
		if (p->rx[1] == 0x01 && plen > 0 && plen <= P60THP_FRAME_MAX - 4) {
			p->cfg_len = plen < P60THP_CFG_MAX ? plen : P60THP_CFG_MAX;
			memcpy(p->cfg, p->rx + 4, p->cfg_len);
			dev_info(&p->spi->dev, "p60thp: TOUCH_CONFIG ok len=%u stored=%u hash=%08x\n",
				 plen, p->cfg_len, p60thp_hash(p->cfg, p->cfg_len));
			p60thp_dump(&p->spi->dev, "cfg25", p->cfg, p->cfg_len);
			return;
		}
		if (p->rx[1] == 0x00 && plen == 0)
			continue;
		if (p->rx[1] != 0x00) {
			dev_info(&p->spi->dev, "p60thp: cfg25 non-ok reply head=%32phN\n", p->rx);
			continue;
		}
	}
	dev_info(&p->spi->dev, "p60thp: TOUCH_CONFIG not obtained; cfg_len=0\n");
}


static int p60thp_send_simple_cmd(struct p60thp_dev *p, const u8 *cmd,
				  unsigned int clen)
{
	u8 rsp[16];
	unsigned int i;
	int ret;

	if (clen == 0 || clen > 16)
		return -EINVAL;
	memset(p->tx, 0xff, P60THP_FRAME_MAX);
	memset(p->rx, 0, P60THP_FRAME_MAX);
	memcpy(p->tx, cmd, clen);
	ret = p60thp_xfer(p->spi, p->tx, p->rx, clen);
	dev_info(&p->spi->dev, "p60thp: cmd %02x %02x %02x ret=%d\n",
		 cmd[0], clen > 1 ? cmd[1] : 0, clen > 2 ? cmd[2] : 0, ret);
	if (ret)
		return ret;
	for (i = 0; i < 5; i++) {
		msleep(50);
		memset(p->tx, 0xff, sizeof(rsp));
		memset(rsp, 0, sizeof(rsp));
		ret = p60thp_xfer(p->spi, p->tx, rsp, sizeof(rsp));
		if (ret)
			continue;
		dev_info(&p->spi->dev, "p60thp: cmd %02x reply %*phN\n",
			 cmd[0], (int)sizeof(rsp), rsp);
		if (rsp[0] == 0xa5 && rsp[1] == 0x01)
			return 0;
	}
	dev_warn(&p->spi->dev, "p60thp: cmd %02x no STATUS_OK\n", cmd[0]);
	return -EIO;
}

static void p60thp_enable_path(struct p60thp_dev *p)
{
	static const u8 enable_cmd[] = { 0x05, 0x01, 0x00, 0xc0 };
	static const u8 exit_sleep_cmd[] = { 0x2d, 0x00, 0x00 };
	static const u8 to_ap_cmd[] = { 0xc7, 0x02, 0x00, 0x2e, 0x00 };
	static const u8 to_ap_gesture_cmd[] = { 0xc7, 0x02, 0x00, 0x4c, 0x00 };
	static const u8 ap_state_cmd[] = { 0xc7, 0x02, 0x00, 0x4c, 0x01 };
	static const u8 gesture_cmd[] = { 0xc7, 0x05, 0x00, 0x2a, 0, 0, 0, 0 };

	if (exit_sleep)
		p60thp_send_simple_cmd(p, exit_sleep_cmd, sizeof(exit_sleep_cmd));
	if (report_mode == 1)
		p60thp_send_simple_cmd(p, to_ap_cmd, sizeof(to_ap_cmd));
	else if (report_mode == 2)
		p60thp_send_simple_cmd(p, to_ap_gesture_cmd, sizeof(to_ap_gesture_cmd));
	if (set_ap_state) {
		p60thp_send_simple_cmd(p, ap_state_cmd, sizeof(ap_state_cmd));
		p60thp_send_simple_cmd(p, gesture_cmd, sizeof(gesture_cmd));
	}
	if (enable_report)
		p60thp_send_simple_cmd(p, enable_cmd, sizeof(enable_cmd));
}


static void p60thp_touch_decode(struct p60thp_dev *p, unsigned int plen)
{
	s16 *v = (s16 *)(p->rx + 4);
	int j, sumw = 0, sumx = 0, sumy = 0;
	int touch;

	if (p->rx[1] != 0xc0 ||
	    plen < (P60_GRID_OFFSET + P60_GRID_N) * 2)
		return;
	if (p->grid_n < 100) {
		for (j = 0; j < P60_GRID_N; j++) {
			int raw = v[P60_GRID_OFFSET + j];
			if (raw < P60_GRID_RAW_MIN || raw > P60_GRID_RAW_MAX)
				continue;
			p->grid_base[j] += raw;
		}
		p->grid_n++;
		if (p->grid_n == 100) {
			for (j = 0; j < P60_GRID_N; j++)
				p->grid_base[j] /= 100;
			dev_info(&p->spi->dev, "p60thp: touch grid baseline ready (40x18, offset=%d)\n",
				 P60_GRID_OFFSET);
		}
		return;
	}
	for (j = 0; j < P60_GRID_N; j++) {
		int raw = v[P60_GRID_OFFSET + j];
		int w;

		if (raw < P60_GRID_RAW_MIN || raw > P60_GRID_RAW_MAX)
			continue;
		w = p->grid_base[j] - raw;
		if (w > 60 && w < 4000) {
			sumw += w;
			sumx += w * (j % P60_GRID_W);
			sumy += w * (j / P60_GRID_W);
		}
	}
	if (!p->touching) {
		for (j = 0; j < P60_GRID_N; j++) {
			int raw = v[P60_GRID_OFFSET + j];
			if (raw < P60_GRID_RAW_MIN || raw > P60_GRID_RAW_MAX)
				continue;
			p->grid_base[j] += (raw - p->grid_base[j]) >> 5;
		}
	}
	touch = p->touching ? (sumw > 100) : (sumw > 240);
	if (touch) {
		int cx = sumx / sumw, cy = sumy / sumw;
		/* raw column -> screen Y, raw row -> screen X (15/16 confirmed). */
		int x = (sumy * P60_SCREEN_W + sumw * 17 / 2) / (sumw * 17);
		int y = (sumx * P60_SCREEN_H + sumw * 39 / 2) / (sumw * 39);
		if (x < 0)
			x = 0;
		if (x >= P60_SCREEN_W)
			x = P60_SCREEN_W - 1;
		if (y < 0)
			y = 0;
		if (y >= P60_SCREEN_H)
			y = P60_SCREEN_H - 1;
		if (!p->touching) p->touch_seq++;
		if (!p->touching || cx != p->last_cx || cy != p->last_cy) {
			dev_info(&p->spi->dev, "p60thp: TOUCH sumw=%d cx=%d cy=%d x=%d y=%d\n", sumw, cx, cy, x, y);
			p->last_cx = cx; p->last_cy = cy;
		}
		p->touching = 1;
		input_report_abs(p->input, ABS_MT_SLOT, 0);
		input_report_abs(p->input, ABS_MT_TRACKING_ID, p->touch_seq & 0xffff);
		input_report_abs(p->input, ABS_MT_POSITION_X, x);
		input_report_abs(p->input, ABS_MT_POSITION_Y, y);
		input_report_abs(p->input, ABS_MT_PRESSURE, sumw > 255 ? 255 : sumw);
		input_report_key(p->input, BTN_TOUCH, 1);
		input_sync(p->input);
	} else if (p->touching) {
		p->touching = 0;
		dev_info(&p->spi->dev, "p60thp: TOUCH release\n");
		input_report_abs(p->input, ABS_MT_SLOT, 0);
		input_report_abs(p->input, ABS_MT_TRACKING_ID, -1);
		input_report_key(p->input, BTN_TOUCH, 0);
		input_sync(p->input);
	}
}

static void p60thp_report(struct p60thp_dev *p)
{
	unsigned int plen = p->rx[2] | ((unsigned int)p->rx[3] << 8);
	unsigned int usable = plen;
	u32 h;


	if (usable > P60THP_FRAME_MAX - 4)
		usable = P60THP_FRAME_MAX - 4;
	p60thp_touch_decode(p, plen);
	p->nonempty++;
	h = p60thp_hash(p->rx + 4, usable);
	if (h != p->last_hash && p->dumps < P60THP_DUMP_MAX) {
		p->last_hash = h;
		p->dumps++;
		dev_info(&p->spi->dev, "p60thp: REPORT #%u code=0x%02x len=%u hash=%08x\n",
			 p->dumps, p->rx[1], plen, h);
		p60thp_dump(&p->spi->dev, "report", p->rx, usable + 4 > 516 ? 516 : usable + 4);
	} else if (h == p->last_hash && p->dumps < P60THP_DUMP_MAX) {
		dev_info(&p->spi->dev, "p60thp: REPORT same hash=%08x code=0x%02x len=%u\n", h, p->rx[1], plen);
		p->dumps++;
	}
}


static irqreturn_t p60thp_irq_thread(int irq, void *data)
{
	struct p60thp_dev *p = data;

	p->irqs++;
	if (!(p->irqs % 500))
		dev_info(&p->spi->dev, "p60thp: irq_count=%lu\n", p->irqs);
	if (!READ_ONCE(p->stopped))
		mod_delayed_work(system_wq, &p->work, 0);
	return IRQ_HANDLED;
}

static void p60thp_work(struct work_struct *work)
{
	struct p60thp_dev *p = container_of(to_delayed_work(work),
					    struct p60thp_dev, work);
	unsigned int interval = poll_ms < 5 ? 5 : poll_ms;
	int ret;

	if (interval > 1000)
		interval = 1000;
	mutex_lock(&p->lock);
	memset(p->tx, 0xff, P60THP_FRAME_MAX);
	memset(p->rx, 0, P60THP_FRAME_MAX);
	ret = p60thp_xfer(p->spi, p->tx, p->rx, P60THP_FRAME_MAX);
	p->polls++;
	if (ret) {
		p->bad++;
		if (p->bad <= P60THP_BAD_LOG_MAX)
			dev_err(&p->spi->dev, "p60thp: poll xfer ret=%d bad=%lu\n", ret, p->bad);
		goto out;
	}
	if (p->rx[0] != 0xa5) {
		p->bad++;
		if (p->bad <= P60THP_BAD_LOG_MAX)
			dev_info(&p->spi->dev, "p60thp: non-marker poll=%lu head=%16phN\n", p->polls, p->rx);
		goto out;
	}
	memcpy(p->dbg_buf, p->rx, P60THP_FRAME_MAX);
	if (p->rx[1] == 0x00 && p->rx[2] == 0 && p->rx[3] == 0) {
		p->idle++;
	} else {
		p60thp_report(p);
	}
out:
	if (!(p->polls % 500))
		dev_info(&p->spi->dev, "p60thp: summary polls=%lu idle=%lu nonempty=%lu bad=%lu cfg_len=%u dumps=%u\n",
			 p->polls, p->idle, p->nonempty, p->bad, p->cfg_len, p->dumps);
	mutex_unlock(&p->lock);
	if (!READ_ONCE(p->stopped))
		schedule_delayed_work(&p->work, msecs_to_jiffies(interval));
}

static int p60thp_probe(struct spi_device *spi)
{
	struct regulator *vcc, *iovdd;
	struct p60thp_dev *p;
	u8 *boot;
	int ret, i;

	dev_info(&spi->dev, "p60thp-input: probe entry mode=0x%x max_hz=%u bits=%u\n",
		 spi->mode, spi->max_speed_hz, spi->bits_per_word);
	p = devm_kzalloc(&spi->dev, sizeof(*p), GFP_KERNEL);
	if (!p)
		return -ENOMEM;
	p->spi = spi;
	mutex_init(&p->lock);
	spi_set_drvdata(spi, p);

	vcc = devm_regulator_get(&spi->dev, "vreg_l3c_3p0");
	if (IS_ERR(vcc)) {
		dev_err(&spi->dev, "p60thp: vreg_l3c_3p0 get failed %ld\n", PTR_ERR(vcc));
		return PTR_ERR(vcc);
	}
	dev_info(&spi->dev, "p60thp: vcc is_enabled=%d voltage_uV=%d\n",
		 regulator_is_enabled(vcc), regulator_get_voltage(vcc));
	if (regulator_is_enabled(vcc) <= 0) {
		ret = regulator_enable(vcc);
		if (ret) {
			dev_err(&spi->dev, "p60thp: vcc enable failed %d\n", ret);
			return ret;
		}
	}
	iovdd = devm_regulator_get(&spi->dev, "vreg_l2c_1p8");
	if (IS_ERR(iovdd)) {
		dev_err(&spi->dev, "p60thp: vreg_l2c_1p8 get failed %ld\n", PTR_ERR(iovdd));
		return PTR_ERR(iovdd);
	}
	dev_info(&spi->dev, "p60thp: iovdd is_enabled=%d voltage_uV=%d\n",
		 regulator_is_enabled(iovdd), regulator_get_voltage(iovdd));
	ret = regulator_set_voltage(iovdd, 1800000, 1800000);
	dev_info(&spi->dev, "p60thp: iovdd set_voltage(1800000) ret=%d\n", ret);
	if (regulator_is_enabled(iovdd) <= 0) {
		ret = regulator_enable(iovdd);
		if (ret) {
			dev_err(&spi->dev, "p60thp: iovdd enable failed %d\n", ret);
			return ret;
		}
	}
	msleep(5);
	ret = tca_set_reset(&spi->dev, false);
	if (ret)
		dev_err(&spi->dev, "p60thp: TCA reset low failed %d\n", ret);
	msleep(10);
	ret = tca_set_reset(&spi->dev, true);
	if (ret)
		dev_err(&spi->dev, "p60thp: TCA reset high failed %d\n", ret);
	msleep(reset_hi_ms < 20 ? 20 : (reset_hi_ms > 1000 ? 1000 : reset_hi_ms));

	if (speed_hz > 0)
		spi->max_speed_hz = speed_hz;
	if (spi_mode >= 0)
		spi->mode = spi_mode;
	spi->bits_per_word = 8;
	ret = spi_setup(spi);
	dev_info(&spi->dev, "p60thp: after setup ret=%d mode=0x%x max_hz=%u bits=%u\n",
		 ret, spi->mode, spi->max_speed_hz, spi->bits_per_word);
	if (ret)
		return ret;

	p->tx = devm_kmalloc(&spi->dev, P60THP_FRAME_MAX, GFP_KERNEL);
	p->rx = devm_kmalloc(&spi->dev, P60THP_FRAME_MAX, GFP_KERNEL);
	boot = devm_kmalloc(&spi->dev, 32, GFP_KERNEL);
	if (!p->tx || !p->rx || !boot)
		return -ENOMEM;

	for (i = 0; i < 4; i++) {
		memset(p->tx, 0xff, 32);
		memset(boot, 0, 32);
		ret = p60thp_xfer(spi, p->tx, boot, 32);
		dev_info(&spi->dev, "p60thp: id try=%d ret=%d RX32=%*phN\n", i, ret, 32, boot);
		if (!ret && boot[0] == 0xa5)
			break;
		msleep(20);
	}
	if (ret || boot[0] != 0xa5) {
		dev_err(&spi->dev, "p60thp: no 0xa5 identification response (ret=%d first=0x%02x)\n",
			ret, boot[0]);
		return -EIO;
	}
	dev_info(&spi->dev, "p60thp: id code=0x%02x len=%u version=0x%02x mode=0x%02x part=%.16s\n",
		 boot[1], boot[2] | ((unsigned int)boot[3] << 8), boot[4], boot[5], &boot[6]);

	if (get_config)
		p60thp_get_cfg(p);
	p60thp_enable_path(p);

	p->input = input_allocate_device();
	if (!p->input)
		return -ENOMEM;
	p->input->name = "p60thp";
	p->input->phys = "spi0.0/input0";
	p->input->id.bustype = BUS_SPI;
	p->input->dev.parent = &spi->dev;
	input_set_capability(p->input, EV_KEY, BTN_TOUCH);
	input_set_abs_params(p->input, ABS_MT_SLOT, 0, P60THP_SLOTS - 1, 0, 0);
	input_set_abs_params(p->input, ABS_MT_TRACKING_ID, 0, 0xffff, 0, 0);
	input_set_abs_params(p->input, ABS_MT_POSITION_X, 0, 1220, 0, 0);
	input_set_abs_params(p->input, ABS_MT_POSITION_Y, 0, 2700, 0, 0);
	input_set_abs_params(p->input, ABS_MT_PRESSURE, 0, 255, 0, 0);
	ret = input_mt_init_slots(p->input, P60THP_SLOTS, INPUT_MT_DIRECT);
	if (ret) {
		dev_err(&spi->dev, "p60thp: input_mt_init_slots ret=%d\n", ret);
		input_free_device(p->input);
		return ret;
	}
	ret = input_register_device(p->input);
	if (ret) {
		dev_err(&spi->dev, "p60thp: input_register_device ret=%d\n", ret);
		input_free_device(p->input);
		return ret;
	}
	INIT_DELAYED_WORK(&p->work, p60thp_work);
	schedule_delayed_work(&p->work, msecs_to_jiffies(20));
	if (use_irq) {
		int irq = of_irq_get(spi->dev.of_node, 0);
		if (irq <= 0)
			irq = spi->irq;
		if (irq <= 0)
			irq = gpio_to_irq(56);
		if (irq > 0) {
			ret = devm_request_threaded_irq(&spi->dev, irq, NULL,
						 p60thp_irq_thread,
						 IRQF_ONESHOT | IRQF_TRIGGER_FALLING,
						 "p60thp", p);
			dev_info(&spi->dev, "p60thp: irq=%d request_ret=%d\n", irq, ret);
		} else {
			dev_info(&spi->dev, "p60thp: no irq (%d), polling only\n", irq);
		}
	}
	dev_info(&spi->dev, "p60thp: bound input name=%s cfg_len=%u poll_ms=%d\n",
		 p->input->name, p->cfg_len, poll_ms);
	p->dbg_blob.data = p->dbg_buf;
	p->dbg_blob.size = P60THP_FRAME_MAX;
	p->dbg_file = debugfs_create_blob("p60thp_frame", 0444, NULL, &p->dbg_blob);
	if (IS_ERR(p->dbg_file)) { dev_info(&spi->dev, "p60thp: debugfs blob err %ld\n", PTR_ERR(p->dbg_file)); p->dbg_file = NULL; }
	return 0;
}

static void p60thp_remove(struct spi_device *spi)
{
	struct p60thp_dev *p = spi_get_drvdata(spi);

	WRITE_ONCE(p->stopped, true);
	cancel_delayed_work_sync(&p->work);
	debugfs_remove(p->dbg_file);
	if (p->input) {
		input_unregister_device(p->input);
		p->input = NULL;
	}
	dev_info(&spi->dev, "p60thp: removed after polls=%lu idle=%lu nonempty=%lu bad=%lu cfg_len=%u\n",
		 p->polls, p->idle, p->nonempty, p->bad, p->cfg_len);
}

static const struct of_device_id p60thp_of_match[] = {
	{ .compatible = "p60,thp-probe" },
	{ }
};
MODULE_DEVICE_TABLE(of, p60thp_of_match);

static struct spi_driver p60thp_driver = {
	.driver = { .name = "p60-thp-input", .of_match_table = p60thp_of_match },
	.probe = p60thp_probe,
	.remove = p60thp_remove,
};
module_spi_driver(p60thp_driver);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 SM8450 Synaptics S3911 input driver (v46 full 40x18 grid)");