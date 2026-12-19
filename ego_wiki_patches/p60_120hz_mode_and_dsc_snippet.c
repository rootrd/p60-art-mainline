/* P60 MNA 310 C07 120Hz mode/DSC values from /home/user/p60-panel-node.dts timing@0.
 * Only the numeric fields; adapt names to your v40 panel driver. Not compiled/tested here. */

static const struct drm_display_mode p60_120hz_mode = {
	.clock = (1220 + 26 + 36 + 2) * (2700 + 16 + 16 + 4) * 120 / 1000, /* 421563 kHz */
	.hdisplay = 1220,
	.hsync_start = 1220 + 26,
	.hsync_end = 1220 + 26 + 2,
	.htotal = 1220 + 26 + 2 + 36, /* 1284 */
	.vdisplay = 2700,
	.vsync_start = 2700 + 16,
	.vsync_end = 2700 + 16 + 4,
	.vtotal = 2700 + 16 + 4 + 16, /* 2736 */
	.type = DRM_MODE_TYPE_DRIVER,
};

/* in probe: same DSC values as the vendor timing@0 (and timing@1) */
	ctx->dsi->lanes = 4;
	/* ... C-PHY mode is set by the DSI PHY DT (qcom,panel-cphy-mode), not here. */
	ctx->dsc.slice_height = 12;
	ctx->dsc.slice_width = 610;
	ctx->dsc.slice_count = 2;           /* 1220 / 610 */
	ctx->dsc.bits_per_component = 10;   /* vendor qcom,mdss-dsc-bit-per-component = 0x0a */
	ctx->dsc.bits_per_pixel = 8 << 4;   /* vendor qcom,mdss-dsc-bit-per-pixel = 0x08, 4 frac bits */
	ctx->dsc.block_pred_enable = true;  /* vendor qcom,mdss-dsc-block-prediction-enable */
	/* After applying 0002: mainline needs slice_per_pkt=2, vendor says <2>. */
	ctx->dsi->dsc_slice_per_pkt = 2;

/* Vendor did not state a DSC version in the captured node; check what your v40 driver used
 * before overriding dsc_version_major/minor. 120Hz timing@0 and timing@1 have the same DSC fields. */