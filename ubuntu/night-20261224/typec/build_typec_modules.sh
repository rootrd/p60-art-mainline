#!/bin/bash
# Build UCSI PMIC-GLINK / DP altmode modules for P60 #33 in WSL p60build.
set -e
S=/mnt/o/agent-tmp/p60-usb-split-work
B=/mnt/o/agent-tmp/p60-msm-build
REL='6.17.0-rc1-gc25f056e0c20-dirty'
cd "$S"
./scripts/config --file "$B/.config" -m TYPEC -m TYPEC_UCSI -m UCSI_PMIC_GLINK -m TYPEC_DP_ALTMODE
make O="$B" ARCH=arm64 LLVM=1 LOCALVERSION= olddefconfig
printf '%s\n' "$REL" > "$B/include/config/kernel.release"
sed -i "s/#define UTS_RELEASE .*/#define UTS_RELEASE \"$REL\"/" "$B/include/generated/utsrelease.h"
rm -f "$B"/drivers/usb/typec/ucsi/typec_ucsi.ko "$B"/drivers/usb/typec/ucsi/ucsi_glink.ko \
      "$B"/drivers/usb/typec/altmodes/typec_displayport.ko "$B"/drivers/soc/qcom/pmic_glink_altmode.ko
make O="$B" ARCH=arm64 LLVM=1 LOCALVERSION= -j6 KBUILD_MODPOST_WARN=1 \
  drivers/usb/typec/ucsi/typec_ucsi.ko \
  drivers/usb/typec/ucsi/ucsi_glink.ko \
  drivers/usb/typec/altmodes/typec_displayport.ko \
  drivers/soc/qcom/pmic_glink_altmode.ko
for f in "$B/drivers/usb/typec/ucsi/typec_ucsi.ko" "$B/drivers/usb/typec/ucsi/ucsi_glink.ko" \
         "$B/drivers/usb/typec/altmodes/typec_displayport.ko" "$B/drivers/soc/qcom/pmic_glink_altmode.ko"; do
  echo -n "$f: "; modinfo -F vermagic "$f"
done
