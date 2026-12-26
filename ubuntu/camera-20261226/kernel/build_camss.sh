#!/bin/sh
# Rebuild P60 Art CAMSS + IMX858 modules in the 7.3.11 WSL kernel tree.
set -e
KDIR=${KDIR:-/root/linux-7.3.11-p60}
cd "$KDIR"
make ARCH=arm64 LLVM=1 -j8 KBUILD_MODPOST_WARN=1 \
	drivers/media/platform/qcom/camss/qcom-camss.ko \
	drivers/media/i2c/imx858.ko
md5sum drivers/media/platform/qcom/camss/qcom-camss.ko drivers/media/i2c/imx858.ko
