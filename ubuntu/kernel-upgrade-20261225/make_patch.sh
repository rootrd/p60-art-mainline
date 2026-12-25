#!/bin/bash
set -e
cd /root/linux-7.3.11-p60
if [ ! -d /root/orig7311 ]; then
  mkdir -p /root/orig7311
  tar -xJf /root/linux-7.3.11.tar.xz -C /root/orig7311 --strip-components=1
fi
FILES="arch/arm64/boot/dts/qcom/Makefile arch/arm64/boot/dts/qcom/sm8475.dtsi arch/arm64/boot/dts/qcom/sm8475-huawei-p60.dts arch/arm64/boot/dts/qcom/p60-memory.dtsi arch/arm64/boot/dts/qcom/p60-reg.dtsi drivers/bluetooth/hci_qca.c drivers/clk/qcom/clk-rcg2.c drivers/clk/qcom/dispcc-sm8450.c drivers/firmware/efi/efi-init.c drivers/firmware/efi/libstub/Makefile drivers/firmware/efi/libstub/efi-stub-helper.c drivers/firmware/efi/libstub/efistub.h drivers/firmware/efi/libstub/fdt.c drivers/firmware/efi/libstub/p60-dtb.S drivers/gpu/drm/Makefile drivers/gpu/drm/msm/disp/dpu1/dpu_encoder.c drivers/gpu/drm/msm/disp/dpu1/dpu_hw_dsc.c drivers/gpu/drm/msm/dsi/dsi_host.c drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c drivers/of/fdt.c drivers/pinctrl/qcom/pinctrl-msm.c drivers/power/supply/qcom_battmgr.c drivers/tty/serial/qcom_geni_serial.c include/linux/of_fdt.h"
OUT=/mnt/o/agent-tmp/p60-art-mainline/ubuntu/kernel-upgrade-20261225/p60-7.3.11-port.patch
: > "$OUT"
for f in $FILES; do
  old="/root/orig7311/$f"
  new="/root/linux-7.3.11-p60/$f"
  if [ ! -e "$old" ]; then old=/dev/null; fi
  diff -u --label "a/$f" --label "b/$f" "$old" "$new" >> "$OUT" || true
done
wc -l "$OUT"
sha256sum "$OUT"
cp /root/linux-7.3.11-p60/.config /mnt/o/agent-tmp/p60-art-mainline/ubuntu/kernel-upgrade-20261225/config_7.3.11_p60.txt
cp /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/*.py /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/*.sh /mnt/o/agent-tmp/p60-art-mainline/ubuntu/kernel-upgrade-20261225/ 2>/dev/null || true
ls -l /mnt/o/agent-tmp/p60-art-mainline/ubuntu/kernel-upgrade-20261225/
