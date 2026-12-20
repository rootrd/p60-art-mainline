# Ubuntu 24.04 (noble) side scripts (2026-12-20)

These are the helper scripts that live in `/usr/local/sbin` on the phone:

- `p60-touch-cal.sh` — after X is up, wait for `p60thp` in `xinput` and set the CTM (1:1 center rect only).
- `p60-dpi96.sh` — wait for X, `xrdb -merge Xft.dpi:96`, + `xset s off; xset -dpms`.
- `p60-usb-late.sh` — `modprobe phy-qcom-qmp-combo` (pulls typec/aux_bridge/drm) then restart `p60-usb-gadget`;
  gave UDC/COM21/RNDIS 192.168.42.1 on d428 — but loading drm freezes simplefb display (see STATUS doc);
  currently disabled, `/lib/modules` was moved to `/lib/modules.off`.
- `p60-nodrm.conf` — `/etc/modprobe.d/` blacklist used to stop udev autoloading qmp-combo→drm after `depmod`.

systemd units (on the phone, /etc/systemd/system): `p60-touch-cal.service`, `p60-dpi96.service`, `p60-usb-late.service`.
See ../STATUS_20261220_ubuntu_touch_help_wanted.md for the full context.
