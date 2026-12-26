# P60 Art GNSS support for libqmi 1.39.1

P60 Art (SM8450 / Waipio modem) GNSS firmware requires the Android framework
client identification TLVs on QMI LOC **Register Events** (message `0x0021`):

| TLV | Field | Value |
|---|---|---|
| `0x10` | Client String ID | `"MHAL"` (<= 4 chars) |
| `0x11` | Client Type | `QMI_LOC_CLIENT_TYPE_AFW` = 1 |
| `0x12` | Enable Positioning Request Notification | `TRUE` |

Without these TLVs the modem returns `QMI protocol error (48): InvalidArgument`.
This is the same issue fixed upstream by libqmi commit `532de37e`
("loc: add client identification TLVs to Register Events", since 1.40).

## Patch contents

`p60-libqmi-gnss.patch` is against upstream libqmi `main` commit
`1cad485` (2026-11-14, version 1.39.1):

1. `build-aux/qmi-codegen/Field.py`: when generating the LOC Register Events
   request setter (`Event Registration Mask`), default the three AFW client
   TLVs if the caller did not set them. Existing callers such as
   ModemManager 1.24.2 therefore work unchanged, while the request has the
   exact TLVs needed by the P60 firmware.
2. `src/qmicli/qmicli-loc.c`: allow `--loc-start` together with a follow
   action (`--loc-follow-position-report`, `--loc-follow-gnss-sv-info`,
   `--loc-follow-nmea`) in one invocation so the engine is started and the
   events are registered on the same LOC client.

No ABI change: the shared library remains `libqmi-glib.so.5.12.0` (soname
`libqmi-glib.so.5`), compatible with the installed ModemManager 1.24.2 and
libmm-glib 1.24.2.

## Build on P60 Art (aarch64)

Additional packages installed on device: `meson ninja pkgconf` (and Python
3.14 already present). glib2/libmbim/libqrtr-glib/libgudev headers were
already installed with the Arch packages.

```sh
# with source tree containing this patch
meson setup /root/libqmi-build /root/libqmi-src \
  -Dintrospection=false -Dman=false -Dgtk_doc=false -Dbash_completion=false
ninja -C /root/libqmi-build
```

The build uses meson's default prefix `/usr/local`; therefore libqmi looks
for its proxy at `/usr/local/libexec/qmi-proxy`. Install the built artifacts
to stable paths visible to ModemManager (`ProtectHome=true` hides `/root`):

```sh
install -d -m 755 /opt/p60-libqmi/lib /opt/p60-libqmi/bin /usr/local/libexec
cp -L /root/libqmi-build/src/libqmi-glib/libqmi-glib.so.5.12.0 /opt/p60-libqmi/lib/
ln -sf libqmi-glib.so.5.12.0 /opt/p60-libqmi/lib/libqmi-glib.so.5
ln -sf libqmi-glib.so.5 /opt/p60-libqmi/lib/libqmi-glib.so
cp /root/libqmi-build/src/qmicli/qmicli /opt/p60-libqmi/bin/qmicli
cp /root/libqmi-build/src/qmi-proxy/qmi-proxy /usr/local/libexec/qmi-proxy
chmod 755 /opt/p60-libqmi/lib/libqmi-glib.so.5.12.0 /opt/p60-libqmi/bin/qmicli /usr/local/libexec/qmi-proxy
```

`/etc/systemd/system/ModemManager.service.d/20-p60-libqmi.conf` sets
`LD_LIBRARY_PATH=/opt/p60-libqmi/lib`. The spawned `qmi-proxy` inherits it.
`/usr/local/bin/qmicli-p60` is a convenience wrapper running the patched
qmicli without touching the system `/usr/bin/qmicli`.

The stock `libqmi 1.38.0-2` package remains installed; only the GNSS-capable
copy in `/opt/p60-libqmi` is used by ModemManager and `qmicli-p60`.

## Notes / limitations

- ModemManager 1.24.2 has a signal-ordering race in
  `setup_required_nmea_traces()` (connects the `get-nmea-types` /
  `set-nmea-types` indication handlers after sending the requests). On this
  fast firmware it logs `couldn't setup required NMEA traces: Operation timed
  out` (non-fatal) and still starts the GPS engine. The boot-time
  `p60-gps-nmea.service` pre-sets NMEA types to `all` so NMEA output works
  despite that 10 s warning.
- Test with qmicli:

```sh
LD_LIBRARY_PATH=/opt/p60-libqmi/lib /opt/p60-libqmi/bin/qmicli \
  -d qrtr://0 --loc-set-engine-lock=none
LD_LIBRARY_PATH=/opt/p60-libqmi/lib /opt/p60-libqmi/bin/qmicli \
  -d qrtr://0 --loc-start --loc-follow-position-report --loc-follow-gnss-sv-info --loc-follow-nmea
```

Indoors the engine reports `in-progress` with 0 satellites and empty NMEA;
for a real fix test outdoors / near a window. `ModemManager` exposes the
NMEA traces through `mmcli -m 0 --location-get` once GPS NMEA is enabled.
