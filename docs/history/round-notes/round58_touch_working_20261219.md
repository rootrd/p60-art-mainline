# Round58 — Touch S3911 WORKING: 0xc0 frame → 40x19 capacitance grid → ABS_MT evdev (2026-12-19 morning)

## Breakthrough path
1. enable_report payload 0xC0 → `0x05 01 00 c0` accepted; continuous code=0xC0 len=1590 reports start.
2. 0x11 payload tries: accepted a5 01 00 00 but no touch reports (idle). So 0xC0 frame is the vendor normal data path.
3. Debugfs blob `p60thp_frame` (v44dbg) + background sampler p60frames2 (1594B + epoch per record, ~160/s).
4. Sampler2 at ~23.97s: user held screen center 5s; frame sum dropped from ~14067k to ~14002k for 4.6s then recovered → touch signal confirmed in frame.
5. Diff per int16 showed local blob at indices ~303-385: with stride 40 → rows 7-9, cols 22-25. So frame payload after 4-byte header is a 40-column capacitance grid (19 rows used), 600 cells used for now.
6. v45 driver (`/root/p60thp_v45/p60thp_input.c`, from v44dbg): baseline = average of first 100 reports; weight w=base-v if w>80; sumw/sumx/sumy; if sumw>1000 (start) or >400 (stay) → CENTROID cx,cy; x=cx*1220/40, y=cy*2700/19; input_report_abs ABS_MT_SLOT/TRACKING_ID/POSITION_X/Y/PRESSURE + BTN_TOUCH; input_sync; release on below-threshold.
7. Confirmed coordinates: center: cx=23 cy=9 → x=701 y=1278 (screen center 610,1350; close); top-left: cx 5-6 cy 0-1 → x 152-183 y 0-142; screen center user said '屏幕中间'.
8. evdev: /dev/input/event1 (p60thp); after top-left touch, /tmp/p60ev.out showed `3 53 183`, `3 54 0/142` (ABS_MT_POSITION_X/Y), plus ABS_MT_TRACKING_ID, BTN_TOUCH, EV_SYN — end-to-end verified.
9. X sees device: `xinput list` → `↳ p60thp id=7 [slave pointer (2)]`.

## Persistence / tuning
- Boot script line now: `insmod /opt/p60touch/p60thp_input.ko poll_ms=20 get_config=0`; /opt/p60touch/p60thp_input.ko = v45.
- After cold boot baseline (avg first 100 reports) caused ~13s of false TOUCH at cx~7-8 cy1-3 (sumw 600-1530). Added hysteresis (start >1000, stay >400) and baseline adaptation while not touching (base += (v-base)>>5). After that no TOUCH until user touch; touch at 141.6 produced TOUCH sumw=1052 cx21 cy12 x640 y1705 etc — works.
- Known TODO: coordinate mapping approximate; multi-touch not implemented; need maybe calibration and debounce.

Files: /root/p60thp_v45/p60thp_input.c, /root/p60thp_v44dbg (debugfs frame), /tmp/p60frames2.bin, /tmp/p60ev.out; phone /opt/p60touch/p60thp_input.ko (v45), /opt/p60touch/p60thp_input_v45.ko; /usr/local/sbin/p60-audio-up.sh.
