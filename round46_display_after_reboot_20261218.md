# Round46 (18:00–18:45, 2026-12-18 host) — after an unexpected reboot: display DRM now registers; fails at pixel-clock -EINVAL

## 0. Surprise at 18:00: the phone had rebooted
- Current boot: `2a641c52-e743-434a-9fad-ce8f69508355`, uptime ~670 s at 18:00 (2026-04-27T20:00Z phone clock), taint 4100. Previous boot `b9e76b46…` ended abruptly at 2026-04-28T05:17:49Z right after our SSH session (journal stops; `last` says crash); no pstore. Cause unknown; possibly related to the display probe state, could also be a hang/power event.
- After reboot: only 24 modules; 2 p60 modules (p60wcnreg, p60wcnovl for Wi‑Fi). No audio card, no p60 audio overlays (all runtime state lost). Modules auto-loaded from our yesterday `/lib/modules/.../extra/p60drm`: dispcc_sm8450, llcc_qcom, drm, drm_mipi_dsi, backlight. /dev/dri absent; /proc/fb=0 simple. wlp1s0+usb0+SSH alive.

## 1. Root cause of yesterday's 'adev bind failed: -19' found
- /proc/cmdline contains `nomodeset`. `msm_drm_init()` has `if (drm_firmware_drivers_only()) return -ENODEV;` (drivers/gpu/drm/msm/msm_drv.c:114) — `drm_firmware_drivers_only()` reads the global `video_nomodeset` bool (drivers/video/nomodeset.c:8). So the -19 was the nomodeset boot flag, not a DPU bug.
- Runtime fix: /proc/kallsyms had `ffff800082ec2050 b video_nomodeset`. Built tiny module p60nomodeset.ko (sha256 3c32b8c4abd7f8e2fc18a1d163efda6642c14a1f544718555ab89f05d821a624) that sets *(bool*)addr = false via module_param. insmod at uptime 913.828: `video_nomodeset before=1 ... after=0`.

## 2. Re-established display DT overlays after the reboot and fixed the graph link
- We had p60ovl_try.ko and p60ovl_try2.ko in /root/p60displaytry (persisted). Re-applied overlay1 (dtbo 1026B, changeset id=2 at 913.864): mdss/dpu/dsi/phy status okay, dsi vdda-supply=0xa2, phy vdds-supply=0xa1, phy-type=11, panel@0 huawei,p60-mna-310-c07, data-lanes 0..3. Click: initially it sets mdss compatible = qcom,sm8450-mdss, qcom,mdss → msm-mdss probe -EINVAL 'invalid resource (null)' (is_mdp5 misdetection). Re-applied overlay2 (dtbo 231B, id=3 at 923.908) which sets compatible = qcom,sm8450-mdss, qcom,sc7180-mdss → this makes qcom_smmu_client_of_match return IDENTITY (no SMMU fault!).
- After that dsi_bind still returned -ENODEV: `msm_dpu ae01000.display-controller: failed to bind ae94000.dsi (ops dsi_ops [msm]): -19` + panel `failed to attach to DSI host`. Cause: DT graph link was broken. Our hand-written remote-endpoint = <0x1234> but the kernel relocated the panel endpoint phandle to 0x1368 (od: remote-endpoint value 0x1234, panel endpoint phandle 0x1368).
- Built overlay3 p60ovl_try3.ko (sha256 b4922c58c6f2997d10f2629802c4ba4be2cdd8112fa0e0b4445e89519bf5fbd8, dtbo 236B): sets the DSI port@1 endpoint remote-endpoint = <0x1368>. Applied id=4 at 1002.632. Then `echo ae94000.dsi > .../msm_dsi/unbind; ... bind` (rc0 both) re-probed it and components bound.

## 3. Result: DRM is registered now (first time ever)
- 1004.644 `msm_dpu ... bound ae94000.dsi`; 1004.65 `[drm] fb0: msmdrmfb frame buffer device`; /dev/dri/card0 and /dev/dri/renderD128 exist; /sys/class/drm/card0-DSI-1 = connected, modes 1220x2700; /proc/fb = 0 msmdrmfb; panel probe printed `P60_MNA_310_C07 1220x2700 command DSC panel attached`.
- BUT panel power-on fails: 1004.669 `dsi_link_clk_set_rate_6g: Failed to set rate pixel clk, -22` → `msm_dsi_host_power_on: failed to enable link clocks. ret=-22` → `dsi_mgr_bridge_power_on: power on host 0 failed, -22` → `msm_dsi: Power on failed: -22` → `panel... init command 0 (0xfe) failed: -22`.
- Then warnings: regulator/core.c:3017 _regulator_disable WARN, clk_core_disable WARN, clk_core_unprepare WARN, msm_dsi_phy Runtime PM usage count underflow. taint became 4612. Connector dpms=Off; /sys/class/drm/card0-DSI-1/mode empty.
- Clock state after the failure: disp_cc_mdss_pclk0_clk_src = 2134075 Hz (2.134 MHz), disp_cc_mdss_byte0_clk 24008344 Hz, dsi0_pll_out_div_clk 168058411 Hz, dsi0_pll_bit_clk 168058411. The pixel rate 2.13 MHz is suspiciously tiny for 1220x2700 — likely the panel mode's clock (or the DSC-adjusted value) is getting to clk_set_rate wrong. Needs the exact mode->clock from DRM state/debug.
- refgen supply message before: `msm_dsi ae94000.dsi: supply refgen not found, using dummy regulator` (still).

## 4. Next options for the display debugging
- Get the actual `mode->clock` / `pixel_clk_rate` (cat /sys/kernel/debug/dri/0/state crtc part, or instrument by rebuilding msm.ko with a print; dynamic debug may be off).
- Check whether `clk_set_rate(pixel_clk, ...)` fails because the value exceeds the dispcc pixel clock source max (e.g. mode->clock was 2.134 GHz??), or because parent DSI PLL not ready; may need a DSI PLL/rate fix.
- Also the failed power-on leaves WARNs; don't repeat unbind/rebind blindly without fixing rate.
- Hard constraint reminder: no reboot by us; overlay changes only at runtime; after previous boot, all audio state was lost (could be rebuilt later).

## 5. Current state (end of round46)
- Same boot 2a641c52…, uptime ~1053, taint 4612, /dev/dri exists (card0, renderD128), card0-DSI-1 connected, dpms Off, /proc/fb=0 msmdrmfb. Loaded: panel_p60_mna_c07, msm, drm, drm_kms_helper, drm_display_helper, drm_mipi_dsi, dispcc_sm8450, p60ovl_try, p60ovl_try2, p60ovl_try3, p60nomodeset, etc. Audio card absent (fresh boot state). No local display lit yet.
