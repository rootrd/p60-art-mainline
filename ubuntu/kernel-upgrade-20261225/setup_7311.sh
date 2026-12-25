#!/bin/bash
set -e
S=/root/linux-7.3.11-p60
F=/root/linux-sm8450-liuqin
cd "$S"
# copy P60 board/soc DTS bits from current 6.17 P60 tree
cp "$F/arch/arm64/boot/dts/qcom/sm8475.dtsi" arch/arm64/boot/dts/qcom/
cp "$F/arch/arm64/boot/dts/qcom/sm8475-huawei-p60.dts" arch/arm64/boot/dts/qcom/
cp "$F/arch/arm64/boot/dts/qcom/p60-memory.dtsi" arch/arm64/boot/dts/qcom/
cp "$F/arch/arm64/boot/dts/qcom/p60-reg.dtsi" arch/arm64/boot/dts/qcom/
cp "$F/drivers/firmware/efi/libstub/p60-dtb.S" drivers/firmware/efi/libstub/ 2>/dev/null || true
# add dtb entry if missing
if ! grep -q "sm8475-huawei-p60.dtb" arch/arm64/boot/dts/qcom/Makefile; then
  echo 'dtb-$(CONFIG_ARCH_QCOM)	+= sm8475-huawei-p60.dtb' >> arch/arm64/boot/dts/qcom/Makefile
fi
# use current #33 config as starting point
cp /mnt/o/agent-tmp/p60_workspace/memfix/config_memfix2.txt .config
export PATH=/usr/lib/llvm-18/bin:$PATH
make ARCH=arm64 LLVM=1 olddefconfig > /tmp/p60_7311_olddef.log 2>&1
echo "=== kernelrelease ==="
make -s ARCH=arm64 LLVM=1 kernelrelease
echo "=== trying dtb ==="
make ARCH=arm64 LLVM=1 -j8 qcom/sm8475-huawei-p60.dtb > /tmp/p60_7311_dtb.log 2>&1 || { echo DTB_FAIL; tail -60 /tmp/p60_7311_dtb.log; exit 1; }
ls -l arch/arm64/boot/dts/qcom/sm8475-huawei-p60.dtb
