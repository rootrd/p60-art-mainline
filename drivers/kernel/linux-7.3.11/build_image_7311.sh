#!/bin/bash
set -o pipefail
cd /root/linux-7.3.11-p60
export PATH=/usr/lib/llvm-18/bin:$PATH
./scripts/config --disable TOUCHSCREEN_FOCALTECH_FT3658U
make ARCH=arm64 LLVM=1 olddefconfig > /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/olddefconfig_7311.log 2>&1
echo "kernelrelease=$(make -s ARCH=arm64 LLVM=1 kernelrelease)"
make ARCH=arm64 LLVM=1 -j8 Image > /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/build_image_7311.log 2>&1
rc=$?
echo "BUILD_RC=$rc" >> /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/build_image_7311.log
if [ $rc -eq 0 ]; then
  ls -l arch/arm64/boot/Image
  md5sum arch/arm64/boot/Image
  strings arch/arm64/boot/Image | grep -m1 'Linux version 7.3.11'
fi
exit $rc
