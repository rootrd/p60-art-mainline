# P60 Art GPS / dark-mode / storage bootstrap notes (2026-12-26)

## DroidLoom storage on /data

`/etc/fstab` now bind-mounts `/data/droidloom` onto `/var/lib/droidloom`
(with `x-systemd.requires-mounts-for=/data`). The old copy at
`/var/lib/droidloom.old` was removed after verification (freed ~2.5 GiB on
the 32 GiB rootfs). Android now sees:

- `/storage/emulated/0`: `/dev/fuse` 422G total, ~415G available
- `dumpsys mount`: `Internal storage (null) total size: 512000000000`
  (488281 MiB)
- `/data` inside Android maps to `/dev/sda44` (p60data, 423G ext4)

`droidloomd.service.d/20-p60-data.conf` adds `RequiresMountsFor=/var/lib/droidloom`.

## Dark mode persistence (xdg-desktop-portal -> Denial backend)

The portal frontend must choose the Denial backend for Settings/`color-scheme`.
Two things are needed:

1. Portal routing config symlinks (in `/usr/share/xdg-desktop-portal/`):

```sh
ln -sf denial-portals.conf Denial-portals.conf
ln -sf ../denial-portals.conf portals/Denial-portals.conf
```

2. On cold boot `xdg-desktop-portal` could start its D-Bus service before
   `denial-portal` owned `org.freedesktop.impl.portal.desktop.denial`, so it
   fell back to `gtk.portal` and returned `color-scheme = 0` (Android
   `ui_night_mode=1`). The user systemd drop-in
   `10-p60-after-denial.conf` orders the portal after `denial-portal.service`:

```ini
[Unit]
After=denial-portal.service
Wants=denial-portal.service
```

Install to `/etc/systemd/user/xdg-desktop-portal.service.d/10-p60-after-denial.conf`
and run `systemctl --user daemon-reload` as p60. Cold-boot result:
`ReadOne org.freedesktop.appearance color-scheme` = `v u 1`,
Android `settings get secure ui_night_mode` = `2`, `cmd uimode night` =
`Night mode: yes`.

## GPS / GNSS

Components:

- Patched libqmi 1.39.1 with AFW client identification TLVs and combined
  start+follow qmicli (see `drivers/modem/libqmi-gnss/`), installed under
  `/opt/p60-libqmi`; `qmi-proxy` at `/usr/local/libexec/qmi-proxy`.
- `/etc/systemd/system/ModemManager.service.d/20-p60-libqmi.conf`:
  `Environment=LD_LIBRARY_PATH=/opt/p60-libqmi/lib`.
- `p60-gps-nmea.service` + `/usr/local/sbin/p60-gps-nmea-up.sh`: runs after
  `p60-sim-session.service` and before `ModemManager.service`, waits for the
  modem QRTR LOC service and runs
  `qmicli-p60 -d qrtr://0 --loc-set-nmea-types=all`. This works around the
  ModemManager 1.24.2 signal-ordering race that otherwise logs a non-fatal
  "couldn't setup required NMEA traces: Operation timed out" and leaves
  NMEA at the firmware default `debug`.
- `qmicli-p60` wrapper at `/usr/local/bin/qmicli-p60` uses
  `LD_LIBRARY_PATH=/opt/p60-libqmi/lib`.
- GeoClue `2.8.2-2` installed; Denial's package already installs
  `/etc/geoclue/conf.d/90-denial.conf` whitelisting the `denial-portal` agent.
  GeoClue is D-Bus activated and registers Denial's agent when it appears.
- `/home/p60/.config/autostart/geoclue-demo-agent.desktop` has `Hidden=true`
  so the package's demo agent (which needs optional `libnotify.so.4` and
  would compete with Denial's agent) does not autostart.

Verification after cold boot:

- `mmcli -m 0 --location-status`: capabilities include `gps-raw, gps-nmea`;
  `signals: yes` once GeoClue runs.
- `qmicli-p60 -d qrtr://0 --loc-get-nmea-types` returns
  `gga, rmc, gsv, gsa, vtg, ...` (all).
- Combined start+follow produces empty NMEA traces and `in-progress`
  positions with 0 satellites indoors; outdoors/GNSS sky view still needs
  verification.
- GeoClue test client (as p60, DesktopId `xdg-desktop-portal`, requested
  accuracy exact) starts and returns a location (currently GeoIP fallback,
  e.g. `23.1317, 113.2660`, accuracy 25000 m, description `GeoIP (ichnaea)`).
  Denial portal logs `registered as GeoClue's agent`.

## NetworkManager WWAN state

At one point NetworkManager's state file had `WWANEnabled=false`, so
`nmcli radio wwan on` had to be run once; the state now persists
`WWANEnabled=true` and cold boot auto-connects `qrtr0` (`CMCC 移动数据`) to
LTE with `qmapmux0.0` IPv4/IPv6 and working ping.

## Camera findings (not implemented yet)

- No `/dev/video*` / `/dev/media*` on mainline 7.3.11.
- Kernel 7.3.11 has `camcc-sm8450.c`, `camss-csid-680.c`,
  `camss-vfe-680.c`, but `CONFIG_SM_CAMCC_8450` is off, camss has no SM8450
  resource table/match, and the external SM8450/X1E CSI2 PHY driver is not in
  this tree. The "media: qcom: camss: Add Waipio CAMSS support" patch series
  (Oct 2026) is not merged into this 7.3.11 tree.
- P60 Art sensors per public specs: main Sony IMX888 (48MP), ultra-wide Sony
  IMX858 (40MP), periscope tele OmniVision OV64B (48MP), front Sony IMX688
  (13MP). Kernel 7.3.11 has no mainline drivers for these (only unrelated
  hi847/ov64a40/imx412 etc).
- Vendor `dtbo` overlay `01.dtb` for MNA-AL00 contains camera power/reset/
  MCLK pinmux and generic `qcom,cam-sensor` nodes; vendor `camera.ko`
  (extracted from `vendor_dlkm`) and ODM contain Qualcomm camera drivers and
  Huawei sensor-module codenames (`c023mxw`, `c640qcp`, `c808utf`, `c893ekr`,
  `c918dyb`, `c924hpw`). Mainline camera needs a Waipio CAMSS + CSI2 PHY
  backport, P60 DT nodes/supplies, sensor drivers, and libcamera/Denial
  Camera userspace.
