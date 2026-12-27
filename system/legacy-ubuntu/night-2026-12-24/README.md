# P60 night 2026-12-24 build artifacts

- `p60i2covl/`: DT overlay module enabling i2c1 (AW86907), i2c9 + NXP SN110 NFC node, and geniqup@ac0000.
- `p60pcaovl/`: DT overlay module adding PCA6416 GPIO expander at i2c0 0x20.
- `awhaptic/`: ported Huawei open-source AW86907/AW8692x vibrator driver for Linux 6.17 (`aw86907/aw869xx.c` + `aw_vibrator/*` + helpers).
  Source origin: `O:\agent-tmp\mna_src\Code_Opensource\kernel\common\drivers\vibrator` (Huawei open-source kernel).
- `nfc/`: `p60-nfc` userspace helper (AF_NFC generic netlink) + `build_nfc_modules.sh` for mainline `nfc`/`nci`/`nxp-nci` modules.
- `typec/`: `build_typec_modules.sh` for `typec_ucsi`/`ucsi_glink`/`typec_displayport`/`pmic_glink_altmode`.
- `plyra-quantum/`: Zig cross-link script, patched preview builder, and `preview_quantum.py`.
- `gpio_read.py`: reads PCA6416 (`/dev/gpiochip8`) lines via GPIO chardev v2 (hall lines 4/5).

Build root used in WSL: `/mnt/o/agent-tmp/p60-usb-split-work` (O=/mnt/o/agent-tmp/p60-msm-build, ARCH=arm64 LLVM=1 LOCALVERSION=).
