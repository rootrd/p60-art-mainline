#!/bin/bash
# Rebuild the 7.3.11 snd-soc-sc8280xp.ko with P60 Art SENARY S32_LE fixup.
# Run inside the WSL p60build distro where /root/linux-7.3.11-p60 is prepared.
set -e
export PATH=/usr/lib/llvm-18/bin:$PATH
K=/root/linux-7.3.11-p60
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$K/sound/soc/qcom/sc8280xp.c
PATCH=$HERE/sc8280xp-senary-s32-7311.patch

if ! grep -q 'P60 Art TFA9874 on Senary MI2S uses 32-bit I2S slots' "$SRC"; then
    patch -d "$K" -p0 < "$PATCH"
fi

cd "$K"
make ARCH=arm64 LLVM=1 -j8 KBUILD_MODPOST_WARN=1 sound/soc/qcom/sc8280xp.ko
ls -l sound/soc/qcom/sc8280xp.ko
sha256sum sound/soc/qcom/sc8280xp.ko
# Expected: 45d8f15427e29efa1aa13e9b9e97f3299294f2caf2b4817d6d0fd1ee6ca7ff12
cp sound/soc/qcom/sc8280xp.ko "$HERE/snd-soc-sc8280xp.ko"
echo "Deploy: scp snd-soc-sc8280xp.ko root@<phone>:/opt/p60snd/modules/7.3.11/"
