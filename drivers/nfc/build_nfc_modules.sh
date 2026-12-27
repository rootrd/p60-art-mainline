#!/bin/bash
# Build mainline NFC core/NCI/NXP-NCI modules for P60 #33 in WSL p60build.
set -e
S=/mnt/o/agent-tmp/p60-usb-split-work
B=/mnt/o/agent-tmp/p60-msm-build
REL='6.17.0-rc1-gc25f056e0c20-dirty'
cd "$S"
./scripts/config --file "$B/.config" -m NFC -m NFC_NCI -m NFC_NXP_NCI -m NFC_NXP_NCI_I2C
make O="$B" ARCH=arm64 LLVM=1 LOCALVERSION= olddefconfig
printf '%s\n' "$REL" > "$B/include/config/kernel.release"
sed -i "s/#define UTS_RELEASE .*/#define UTS_RELEASE \"$REL\"/" "$B/include/generated/utsrelease.h"
rm -f "$B"/net/nfc/*.mod.c "$B"/net/nfc/*.mod.o "$B"/net/nfc/*.ko \
      "$B"/net/nfc/nci/*.mod.c "$B"/net/nfc/nci/*.mod.o "$B"/net/nfc/nci/*.ko \
      "$B"/drivers/nfc/nxp-nci/*.mod.c "$B"/drivers/nfc/nxp-nci/*.mod.o "$B"/drivers/nfc/nxp-nci/*.ko
make O="$B" ARCH=arm64 LLVM=1 LOCALVERSION= -j6 KBUILD_MODPOST_WARN=1 \
  net/nfc/nfc.ko net/nfc/nci/nci.ko \
  drivers/nfc/nxp-nci/nxp-nci.ko drivers/nfc/nxp-nci/nxp-nci_i2c.ko
for f in "$B/net/nfc/nfc.ko" "$B/net/nfc/nci/nci.ko" "$B/drivers/nfc/nxp-nci/nxp-nci.ko" "$B/drivers/nfc/nxp-nci/nxp-nci_i2c.ko"; do
  echo -n "$f: "; modinfo -F vermagic "$f"
done
