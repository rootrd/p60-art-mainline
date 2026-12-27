# Round55 (night 2) — ADC thermal, DPMS/phone UI, SLPI remoteproc, GPU A730 SOLVED — 2026-12-18 ~23:30

## GPU Adreno 730: SOLVED (vendor-signed zap was the key)
- Found vendor GPU firmware in the Android super → vendor erofs:
  - liblp metadata (first 20MB head): vendor extent target_data=13111296 (512B sectors) → super offset 6712983552 = 6402 MiB; num_sectors=2289664 → 1118 MiB.
  - copied that 1118 MiB region to /mnt/o/agent-tmp/p60_vendor_erofs.img, `fsck.erofs --extract=/mnt/o/agent-tmp/p60_vendor_extract` (vendor is erofs).
  - Files in /firmware: a730_sqe.fw, a730_zap.b00/.b01/.b02/.elf/.mbn/.mdt, gmu_gen70000.bin.
- Vendor files (installed to phone): a730_sqe.fw 74484 B sha256 8df3e5ab...; a730_zap.mbn 15448 B sha256 b66baed9...; a730_zap.mdt 7404 B 7c7e60c2...; b00 148, b01 2236, b02 7256, elf 6332; gmu_gen70000.bin same as linux-fw (b2d3f0e2...).
  - /lib/firmware/qcom/a730_sqe.fw, /lib/firmware/qcom/gmu_gen70000.bin, /lib/firmware/qcom/sm8450/a730_sqe.fw and a730_zap.* all overwritten with vendor P60 files.
- After reboot dmesg: `msm_dpu ... bound 3d00000.gpu (ops a3xx_ops [msm])`, loaded qcom/a730_sqe.fw / qcom/gmu_gen70000.bin, `[drm] Loaded GMU firmware v4.0.7`, `fb0: msmdrmfb frame buffer device`; NO `error -22` anymore (generic linux-firmware + Pong zap both failed with SCM -22; the P60 vendor-signed a730_zap.mbn passes).
- Verification: `/sys/kernel/debug/dri/0/gpu` → `gpu-initialized: 1`, revision 7.3.0.1, ringbuffers present; /proc/interrupts has `gpu-irq`.
- Overlay: existing /root/p60displaytry/p60gpuovl.ko enables gpu/gmu, zap-shader firmware-name `qcom/sm8450/a730_zap.mbn`, loaded at top of display-up script; gpucc-sm8450.ko loaded via depmod; all part of auto boot.

## ADC / thermal (iio) restored
- v44 artifacts copied from O: to /opt/p60adc: p60adcovl.ko, p60adcovl2.ko, p60adcfix.ko, qcom-vadc-common.ko, qcom-spmi-adc5.ko.
- sequence appended to /usr/local/sbin/p60-audio-up.sh: insmod p60adcovl → qcom-vadc-common → qcom-spmi-adc5 → sleep2 → p60adcovl2 → unbind c400000.spmi:pmic@0:adc@3100 → insmod p60adcfix.ko → bind.
- after reboot: iio:device0 name c400000.spmi:pmic@0:adc@3100, 19 in_*_input (pm8350/pm8350b/pmk8350/pmr735a temps; vph_pwr etc), values sane (e.g. pm8350_die_temp 12794).

## Display DPMS control / phone UI adaptation
- DPMS control works: xset dpms force on/off; set `xset dpms 120 120 120; xset s 120 120` for auto sleep after 120s; appended at end of /usr/local/sbin/p60-display-up.sh (after lightdm restart, sleep2).
- Did NOT leave screen always-on. Screen went Off on idle as requested; use SSH xset dpms force on to wake (touch wake not working yet).
- Phone UI tweaks via xfconf (as p60, DBUS=unix:path=/run/user/1000/bus):
  - panel-1 size 26→36, icon-size 16→22; plugin-ids trimmed 11→7: 1 2 3 6 8 11 12 (removed pager 4, sep5, sep13, actions 14).
  - panel-2 size 48→64, icon-size 48 (created). Dock still has terminal, file manager, browser, appfinder.
  - after pkill xfce4-panel it did not respawn automatically; restarted as p60 with session env (DISPLAY=:0 XAUTHORITY=/home/p60/.Xauthority DBUS...); verified screenshot (ui_screen_rest? see ui_screen_adapted.png).
- Note: XFCE remains PC-style DE with 2x Gdk scaling (Xft/DPI=98304, Gdk/WindowScalingFactor=2); no Phosh/Plasma Mobile installed. Further phone-shell adaptation is still TODO (desktop icons cleanup, launcher etc).

## SLPI remoteproc (sensors subsystem) started
- Copied 26 slpi firmware files from sde6 image to /lib/firmware/qcom/sm8450/ (slpi.b00..b25, slpi.mdt, slpir.jsn, slpius.jsn).
- Built p60slpiovl.ko overlay enabling remoteproc@2400000 and firmware-name `qcom/sm8450/slpi.mdt` (first tried .mbn → -ENOENT); appended at end of audio-up service.
- After reboot: `remoteproc1: slpi running`; glink-edge rpmsg devices exist for 2400000 (IPCRTR, LOOPBACK_CTL_DSPS, fastrpcglink-apps-dsp, rpmsg_ctrl). Sensor userspace/services (SSC/libsns) still not implemented.

## Final all-up check (after latest reboot)
- display: DSI-1 1220x2700 120.00*; dpms On; audio card SM8450HDK present;
- battery Charging capacity 20; iio 19 inputs; /dev/input/event1; remoteproc adsp + slpi running; gpu-initialized: 1.

## Remaining
- touch (postponed to tomorrow): v44 report-enable experiment pending (get_config=0, 0x05 enable_report, IRQ56);
- camera CAMSS: no SM8450 mainline support yet;
- sensor userspace (SSC) not started; WiFi active; BT hci absent (no bluetooth modules loaded) — review;
- UI further phone adaptation.
