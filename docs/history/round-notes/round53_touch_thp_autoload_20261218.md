# Round53 — Huawei THP / Synaptics S3911 touch driver auto-loads again (2026-12-18 night)

## Recovered artifacts from O: (thanks to subagent)
- v42/v43 modules copied from O: to staging `drivers/kernel/upstream-patches/night/touch/` and phone `/opt/p60touch/`:
  - p60l2crsovl.ko (220256 B), spi-geni-qcom.ko (345288 B), p60thpovl.ko (220152 B), p60thp_input.ko (357072 B, sha256 e40a79f5...), plus source p60thp_input.c in night/ (12381 B sha256 1b22dd7b...).
- Load sequence (same as v43): insmod p60l2crsovl.ko → spi-geni-qcom.ko → p60thp_input.ko poll_ms=20 → p60thpovl.ko.

## Result after load (and after reboot via auto service)
- dmesg: p60l2crsovl applied changeset id=13; vreg_l2c_1p8 1.8-1.98V; SPI driver p60-thp-input binds spi0.0; probe mode=0x0 max_hz=10000000 bits=8; iovdd set_voltage 1800000 ret=0.
- Identify: RX32=a5101800... `code=0x10 len=24 version=0x01 mode=0x01 part=S3911-15.2.1`.
- GET_TOUCH_REPORT_CONFIG cmd25: `hdr=a5 01 80 00 plen=128`, `TOUCH_CONFIG ok len=128 stored=128 hash=d06b8e5c`; cfg25 first bytes 11081e08...
- `input: p60thp as /devices/platform/soc@0/9c0000.geniqup/998000.spi/spi_master/spi0/spi0.0/input/input1` → `/dev/input/event1`, name p60thp, EV=b ABS=..., KEY=400.
- p60thpovl applied changeset id=14 (SPI6 probe overlay).
- Poll summary: polls=500 idle=500 nonempty=0; polls=1000 idle=1000 nonempty=0 → **no touch event yet (user sleeping; no finger on screen)**. Same as v43.

## Auto-start
- Appended to /usr/local/sbin/p60-audio-up.sh (after battery lines): insmod /opt/p60touch/p60l2crsovl.ko; spi-geni-qcom.ko; p60thp_input.ko poll_ms=20; p60thpovl.ko.
- After reboot, `/dev/input/event1` exists and `p60thp` is bound automatically. Display (On) / audio card / battery (capacity 37) all still active.

## Next step for touch
- With the screen ON, touch the screen: use a simple evdev reader on /dev/input/event1 (or `hexdump /dev/input/event1` / python ctypes read) and look for EV_ABS / ABS_MT_* events from p60thp. If idle persists while touching, the report parser/format needs work (v43 same state).
