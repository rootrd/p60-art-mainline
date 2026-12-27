# Round49 — P60 mainline display is LIT: 1220x2700@120Hz, brightness, auto-bringup (2026-12-18 evening)

Summary: user confirmed screen got bright after the 0x51 brightness patch. Display path is working end to end:
`/dev/dri/card0` → DPU → DSI C-PHY → DSC 2 slices → panel; current active mode 1220x2700@120.000Hz.

## Boot / Image
- `#24 SMP PREEMPT Fri Dec 18 19:44:55 CST 2026`, built from exact v35 config (from phone /proc/config.gz) + only `clk-rcg2.c frac_table_pixel { 8, 21 }`; Image md5 **00945f1fc833d86bc19d7097b2d5d44e**, 47,712,768 B.
- Previous attempts #22 (efi reclaim leftover) and #23 (DRM=m config, 64KB smaller image) panicked at clear_page; restoring the whole 109MB `v35_restore_work.img` (md5 6e873e3a...) and rebuilding with the exact v35 config fixed it.
- IMPORTANT deployment lesson: raw writes from Windows `\\.\PhysicalDrive4` at offsets (aligned 4k, FileStream + Flush) appeared verified but after reboot the cache content came back as the old image (twice). The reliable path is inside the running phone: copy Image to `/root/p60displaytry/Image_00945.bin`, then `/mnt/cache/EFI/BOOT/BOOTAA64.EFI` via a vfat loop (losetup --sector-size 512) + `sync; mv`. Use that from now on.
  - Mounting cache in running phone: `losetup -d /dev/loop0; losetup --sector-size 512 /dev/loop0 /dev/sda8; mount -t vfat /dev/loop0 /mnt/cache` (it worked after detach/setup dance).

## 120 Hz clock path
- Real 120Hz mode: HFP26/HSPW2/HBP36 → htotal1284; VFP16/VSPW4/VBP16 → vtotal2736; raw pclk 421,562,880 Hz; mode->clock 421563 kHz.
- With DSC (8bpp/10bpc), mainline dsi formula gives pclk request **128,044,800 Hz**; wide_bus=1, command mode (mode_flags 0xc02, no VIDEO bit), dsi_timing_setup computes compressed `hdisplay=204, htotal=268` (bytes_per_pclk=6).
- New frac table entry {8,21}: 336,117,627×8/21 = 128,044,810. Observed after successful modeset:
  - `disp_cc_mdss_pclk0_clk_src=128044810`
  - `dsi0_pll_bit_clk=dsi0_pclk_mux=dsi0_phy_pll_out_dsiclk=336117627`
  - dmesg: `dsi_link_clk_set_rate_6g: Set clk rates: pclk=128044836, byteclk=48016813`.
- The CPHY pclk_mux patch in dsi_phy_7nm.c (use mux of bit/by2 and DSICLK_SEL=0) is part of the msm.ko in use.
- After binding msm the CRTC was not auto enabled (`dpms Off`, enabled disabled). Writing sysfs dpms failed because that file is 0444. Restarting lightdm/Xorg made X do a modeset → `dpms On`, `enabled`, crtc active mode `1220x2700` 120 421563 ... (drm state).
- Benign warning during commits: `dpu_encoder_helper_wait_for_irq: encoder is disabled id=33, callback=dpu_encoder_phys_cmd_ctl_start_irq ... IRQ=[1,9]` (source: early return -EWOULDBLOCK when enable_state==DISABLED; not a timeout).

## Brightness — the actual cause of black screen
- vendor P60 init sequence ends with DCS 0x51 00 00 (brightness 0) before 0x11/0x29.
- panel driver has only prepare/unprepare/get_modes, no backlight device (/sys/class/backlight empty).
- p60_init_seq record format = 5 bytes `[b0 b1 b2 len16]`, 105 records, `.rodata`, section 10; slice offset 0x1d0 → file offset 0x5c0. The 0x51 record is at file offset **0x7b9**: `51 00 00 03 00` → changed to **`51 0f ff 03 00`** (12bit max) in `drivers/gpu/drm/panel/panel-p60-mna-c07.ko`.
- After patch + reboot the panel .ko md5 is **4e8bf2eb519b51a3a8312f7eb5b9a9cb** (was 4a300da7... at 421563 clock, ed2825.. at 207489 clock). User: "变亮了 之前的很暗" — screen lit confirmed.

## dsc slice_per_pkt
- Added pr_info P60DSC2 in dsi_timing_setup: shows `slice_count=2 slice_width=610 slice_height=12 chunk=610 bpp=128 bpc=10 spp=0 wide=1 vflags=0xc02 mode_hdisp=1220 mode_htotal=1284 calc_hdisp=204 calc_htotal=268`.
- Patched dsi_host.c dsi_host_attach: `msm_host->dsc_slice_per_pkt = dsi->dsc_slice_per_pkt ?: 2;` (panel sets it 0). After rebuild dmesg shows spp=2. msm.ko md5 **e5ea0fc60e144194fcc7ba3a23998fe6** (includes P60DSC2 print).
- Note `.config` currently = DRM build config (`.config.drmbuild_backup` copy) because modules need it. `.config.v35_after_image24` is the v35 config used to build Image #24. Restore that before rebuilding any Image!

## Xorg / screenshot note
- Disabled the old fbdev Xorg config: moved `/etc/X11/xorg.conf.d/10-fbdev.conf` to `/root/p60displaytry/10-fbdev.conf.bak`. Xorg now auto uses modesetting: xrandr shows `DSI-1 connected primary 1220x2700+0+0`, `1220x2700 120.00*+`; Xorg log has `Modeline "1220x2700"x120.0 421.56 1220 1246 1248 1284 2700 2716 2720 2736`.
- Disabled XFCE compositing for p60 via DBUS (`xfconf-query -c xfwm4 -p /general/use_compositing -s false`, DBUS from /proc/<xfwm4>/environ = unix:path=/run/user/1000/bus).
- **xwd artifact warning**: `xwd -root` XWD output only had nonblack columns 0..914 (915/1220) and we chased it. `ctypes libX11 XGetImage/XGetPixel` on the same X server gives full-width content (f5f5f5 at x=915,1000,1200; border 0x999999 at 1219). So X content is full 1220; do NOT trust xwd for width. We did not find a hardware clipping problem.

## Auto bring-up (survives reboot)
- `/usr/local/sbin/p60-display-up.sh`: dynamic `video_nomodeset` address from /proc/kallsyms → insmod p60nomodeset.ko addr=0x...; insmod p60ovl_try.ko; sleep 2; modprobe msm; insmod p60ovl_try2.ko + p60ovl_try3.ko; sleep 1; echo ae00000.display-subsystem > /sys/bus/platform/drivers/msm-mdss/bind; sleep 2; systemctl restart lightdm.
- `/etc/systemd/system/p60-display-up.service` (oneshot, RemainAfterExit, After multi-user.target, enabled). Reboot test at uptime ~30s: service active (exit 0), dpms On, enabled, P60DSC2 spp=2 printed, Xorg running, 120Hz active.
- So from now after any reboot the screen should come back automatically.

## Current state
- Kernel #24, boot after auto-service test (uptime ~30s), dpms On, enabled, Xorg modesetting, XFCE session, 120Hz active.
- Files: phone /root/p60displaytry contains all overlays and module copies; panel .ko (brightness) and msm.ko (spp2 + print) are in /lib/modules/6.17.0-rc1-gc25f056e0c20-dirty/extra/p60drm/.
- Next: confirm display content visually / screenshot via XGetImage; then return to audio (last known: no audio card after reboots; audio overlays not applied yet on this boot), touch/battery, etc.
- ego reports: wiki_nura_sm8450_research_20261218.md, sm8475_more_linux_projects_round3_20261218.md, ego_wiki_patches (later corrections: do NOT apply /24 pclk or 1:1:1 topology; slice_per_pkt=2 is applied now via default).
