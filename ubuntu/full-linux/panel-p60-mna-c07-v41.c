// SPDX-License-Identifier: GPL-2.0-only
/*
 * Huawei P60 Art (MNA-AL00) panel P60_MNA_310_C07 / 310_c07_6p67_qcom.
 * 1220x2700 LTPO OLED, 10-bit DSC, command mode, C-PHY.
 *
 * Bring-up driver for the vendor DTB's selected lcd_kit_mna_310_c07_6p67_qcom
 * panel node.  The init sequence is the exact qcom,mdss-dsi-on-command
 * payload (105 DCS writes, wait bytes preserved as delays).  The panel
 * geometry/compression comes from the same node: slice 610x12, 10 bpc,
 * 8 bpp, block prediction. The previous rough draft (DSI0 video mode with
 * no DSC) is intentionally not used because the panel is a command-mode DSC
 * panel and mainline's l3-42-02-0a DSC driver is command mode.
 */
#include <linux/backlight.h>
#include <video/mipi_display.h>
#include <linux/delay.h>
#include <linux/gpio/consumer.h>
#include <linux/mod_devicetable.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/regulator/consumer.h>

#include <drm/display/drm_dsc.h>
#include <drm/display/drm_dsc_helper.h>
#include <drm/drm_mipi_dsi.h>
#include <drm/drm_modes.h>
#include <drm/drm_panel.h>
#include <drm/drm_probe_helper.h>

#define P60_WIDTH 1220
#define P60_HEIGHT 2700

struct p60_cmd {
	u8 data[3];
	u8 len;
	u8 wait;
};

/* Exact 945-byte qcom,mdss-dsi-on-command of lcd_kit_mna_310_c07_6p67_qcom. */
static const struct p60_cmd p60_init_seq[] = {
	{ .data = { 0xfe, 0x14, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xa2, 0x02, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x40, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x83, 0x82, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x84, 0x22, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x71, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x71, 0x6a, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x72, 0x62, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x73, 0xab, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x76, 0x92, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x16, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x8a, 0x0c, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x71, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x60, 0x00, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x00, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x40, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x0b, 0x16, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x0c, 0x0b, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x3d, 0x00, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x6f, 0xf0, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x60, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x0f, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x10, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x63, 0x40, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x65, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x66, 0x59, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x28, 0x40, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x2a, 0x43, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x2b, 0x01, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x92, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x93, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x80, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x81, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x47, 0x40, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x49, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x4a, 0x21, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x62, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x49, 0x01, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x8b, 0x79, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x8c, 0x59, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x0f, 0x43, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x10, 0x43, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x7f, 0x10, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xa0, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x0a, 0xe9, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xb6, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x00, 0x66, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x05, 0x0e, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x06, 0x0e, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x07, 0x0e, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x08, 0x02, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x09, 0x02, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x0a, 0x02, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x44, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x4c, 0x82, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x5a, 0x0b, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x40, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x05, 0x09, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x06, 0x1b, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x08, 0x09, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x09, 0x1b, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xc4, 0x1b, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xc5, 0x99, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xc7, 0x09, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xc8, 0x09, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xa0, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x06, 0x36, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x7c, 0x15, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xd0, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x11, 0x75, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x92, 0x03, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xd4, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x40, 0x02, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xfd, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x80, 0x06, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x83, 0x00, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xa1, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x74, 0x70, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xc3, 0x83, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xc4, 0xff, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xc5, 0x7f, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xd6, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x00, 0x02, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x02, 0x64, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x03, 0x04, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x04, 0x40, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x05, 0x40, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x06, 0x64, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x07, 0x04, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x08, 0x08, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x42, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x7b, 0x15, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0xd1, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xef, 0x01, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfe, 0x00, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x44, 0x09, 0x60 }, .len = 3, .wait = 0 },
	{ .data = { 0xfe, 0x00, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x8a, 0x12, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xfa, 0x01, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0xc2, 0x08, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x35, 0x00, 0x00 }, .len = 2, .wait = 0 },
	{ .data = { 0x51, 0x00, 0x00 }, .len = 3, .wait = 0 },
	{ .data = { 0x11, 0x00, 0x00 }, .len = 1, .wait = 100 },
	{ .data = { 0x29, 0x00, 0x00 }, .len = 1, .wait = 50 },
	{ .data = { 0xfe, 0x00, 0x00 }, .len = 2, .wait = 0 },
};

struct p60_panel {
	struct drm_panel panel;
	struct mipi_dsi_device *dsi;
	struct drm_dsc_config dsc;
	struct gpio_desc *reset_gpio;
	struct backlight_device *backlight;
	bool prepared;
};

static inline struct p60_panel *to_p60_panel(struct drm_panel *panel)
{
	return container_of(panel, struct p60_panel, panel);
}

static const struct drm_display_mode p60_default_mode = {
	.clock = 421563,
	.hdisplay = P60_WIDTH,
	.hsync_start = P60_WIDTH + 26,
	.hsync_end = P60_WIDTH + 26 + 2,
	.htotal = P60_WIDTH + 26 + 2 + 36,
	.vdisplay = P60_HEIGHT,
	.vsync_start = P60_HEIGHT + 16,
	.vsync_end = P60_HEIGHT + 16 + 4,
	.vtotal = P60_HEIGHT + 16 + 4 + 16,
	.width_mm = 70,
	.height_mm = 156,
	.type = DRM_MODE_TYPE_DRIVER | DRM_MODE_TYPE_PREFERRED,
};

static int p60_send_init_seq(struct p60_panel *ctx)
{
	unsigned int i;
	int ret;

	for (i = 0; i < ARRAY_SIZE(p60_init_seq); i++) {
		const struct p60_cmd *c = &p60_init_seq[i];

		ret = mipi_dsi_dcs_write_buffer(ctx->dsi, c->data, c->len);
		if (ret < 0) {
			dev_err(&ctx->dsi->dev, "init command %u (0x%02x) failed: %d\n",
				i, c->data[0], ret);
			return ret;
		}
		if (c->wait)
			msleep(c->wait);
	}
	return 0;
}

static int p60_panel_prepare(struct drm_panel *panel)
{
	struct p60_panel *ctx = to_p60_panel(panel);
	struct drm_dsc_picture_parameter_set pps;
	int ret;

	if (ctx->prepared)
		return 0;

	if (ctx->reset_gpio) {
		gpiod_set_value_cansleep(ctx->reset_gpio, 1);
		usleep_range(2000, 3000);
		gpiod_set_value_cansleep(ctx->reset_gpio, 0);
		msleep(32);
	}

	ret = p60_send_init_seq(ctx);
	if (ret)
		return ret;

	drm_dsc_pps_payload_pack(&pps, &ctx->dsc);
	ret = mipi_dsi_picture_parameter_set(ctx->dsi, &pps);
	if (ret < 0) {
		dev_err(panel->dev, "failed to transmit PPS: %d\n", ret);
		return ret;
	}
	ret = mipi_dsi_compression_mode(ctx->dsi, true);
	if (ret < 0) {
		dev_err(&ctx->dsi->dev, "failed to enable compression: %d\n", ret);
		return ret;
	}
	msleep(28);
	ctx->prepared = true;
	if (ctx->backlight)
		backlight_update_status(ctx->backlight);
	return 0;
}

static int p60_panel_bl_update_status(struct backlight_device *bl)
{
	struct p60_panel *ctx = bl_get_data(bl);
	int brightness = backlight_get_brightness(bl);
	int ret;
	u8 payload[3] = {
		MIPI_DCS_SET_DISPLAY_BRIGHTNESS,
		brightness >> 8,
		brightness & 0xff,
	};

	if (!ctx->prepared)
		return 0;

	/*
	 * Panel DDIC expects the 12-bit DBV payload MSB-first (matching the
	 * vendor AOD brightness commands 0x51 0x0f 0xfe / 0x01 0x55), while
	 * mipi_dsi_dcs_set_display_brightness() sends LSB-first. Send the
	 * vendor byte order explicitly.
	 */
	ret = mipi_dsi_dcs_write_buffer(ctx->dsi, payload, sizeof(payload));
	return ret < 0 ? ret : 0;
}

static const struct backlight_ops p60_panel_bl_ops = {
	.options = BL_CORE_SUSPENDRESUME,
	.update_status = p60_panel_bl_update_status,
};

static int p60_panel_unprepare(struct drm_panel *panel)
{
	struct p60_panel *ctx = to_p60_panel(panel);

	if (!ctx->prepared)
		return 0;
	mipi_dsi_dcs_set_display_off(ctx->dsi);
	msleep(20);
	mipi_dsi_dcs_enter_sleep_mode(ctx->dsi);
	msleep(120);
	ctx->prepared = false;
	return 0;
}

static int p60_panel_get_modes(struct drm_panel *panel,
			       struct drm_connector *connector)
{
	return drm_connector_helper_get_modes_fixed(connector, &p60_default_mode);
}

static const struct drm_panel_funcs p60_panel_funcs = {
	.prepare = p60_panel_prepare,
	.unprepare = p60_panel_unprepare,
	.get_modes = p60_panel_get_modes,
};

static int p60_panel_probe(struct mipi_dsi_device *dsi)
{
	struct device *dev = &dsi->dev;
	struct backlight_properties props = {
		.type = BACKLIGHT_RAW,
		.max_brightness = 4095,
		.brightness = 4095,
	};
	struct p60_panel *ctx;
	int ret;

	ctx = devm_drm_panel_alloc(dev, struct p60_panel, panel,
				   &p60_panel_funcs, DRM_MODE_CONNECTOR_DSI);
	if (IS_ERR(ctx))
		return PTR_ERR(ctx);

	ctx->dsi = dsi;
	mipi_dsi_set_drvdata(dsi, ctx);

	ctx->reset_gpio = devm_gpiod_get_optional(dev, "reset", GPIOD_OUT_LOW);
	if (IS_ERR(ctx->reset_gpio))
		return dev_err_probe(dev, PTR_ERR(ctx->reset_gpio),
				     "failed to get reset gpio\n");

	ctx->backlight = devm_backlight_device_register(dev, "p60-backlight",
						       dev, ctx,
						       &p60_panel_bl_ops,
						       &props);
	if (IS_ERR(ctx->backlight))
		return dev_err_probe(dev, PTR_ERR(ctx->backlight),
				     "failed to register backlight\n");

	dsi->lanes = 2;
	dsi->format = MIPI_DSI_FMT_RGB888;
	dsi->mode_flags = MIPI_DSI_MODE_VIDEO_BURST |
			  MIPI_DSI_CLOCK_NON_CONTINUOUS | MIPI_DSI_MODE_LPM;
	ctx->panel.prepare_prev_first = true;

	dsi->dsc = &ctx->dsc;
	ctx->dsc.dsc_version_major = 1;
	ctx->dsc.dsc_version_minor = 1;
	ctx->dsc.slice_height = 12;
	ctx->dsc.slice_width = 610;
	ctx->dsc.slice_count = 2;
	ctx->dsc.bits_per_component = 10;
	ctx->dsc.bits_per_pixel = 8 << 4;
	ctx->dsc.block_pred_enable = true;

	drm_panel_add(&ctx->panel);
	ret = mipi_dsi_attach(dsi);
	if (ret < 0) {
		drm_panel_remove(&ctx->panel);
		return dev_err_probe(dev, ret, "failed to attach to DSI host\n");
	}
	dev_info(dev, "P60_MNA_310_C07 1220x2700 command DSC panel attached\n");
	return 0;
}

static void p60_panel_remove(struct mipi_dsi_device *dsi)
{
	struct p60_panel *ctx = mipi_dsi_get_drvdata(dsi);

	if (!ctx)
		return;
	mipi_dsi_detach(dsi);
	drm_panel_remove(&ctx->panel);
}

static const struct of_device_id p60_panel_of_match[] = {
	{ .compatible = "huawei,p60-mna-310-c07" },
	{ }
};
MODULE_DEVICE_TABLE(of, p60_panel_of_match);

static struct mipi_dsi_driver p60_panel_driver = {
	.probe = p60_panel_probe,
	.remove = p60_panel_remove,
	.driver = {
		.name = "panel-p60-mna-c07",
		.of_match_table = p60_panel_of_match,
	},
};
module_mipi_dsi_driver(p60_panel_driver);

MODULE_DESCRIPTION("Huawei P60 Art (MNA-AL00) P60_MNA_310_C07 command-mode DSC panel");
MODULE_LICENSE("GPL");
