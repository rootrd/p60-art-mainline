#!/bin/bash
set -e
cd /root/linux-7.3.11-p60
export PATH=/usr/lib/llvm-18/bin:$PATH
make ARCH=arm64 LLVM=1 -j8 qcom/sm8475-huawei-p60.dtb > /tmp/p60_7311_dtb.log 2>&1
cp arch/arm64/boot/dts/qcom/sm8475-huawei-p60.dtb drivers/firmware/efi/libstub/p60.dtb
ls -l arch/arm64/boot/dts/qcom/sm8475-huawei-p60.dtb drivers/firmware/efi/libstub/p60.dtb
