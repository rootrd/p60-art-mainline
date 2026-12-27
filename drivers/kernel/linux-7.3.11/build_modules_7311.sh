#!/bin/bash
cd /root/linux-7.3.11-p60
export PATH=/usr/lib/llvm-18/bin:$PATH
make ARCH=arm64 LLVM=1 -j8 modules > /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/build_modules_7311.log 2>&1
rc=$?
echo "BUILD_MODULES_RC=$rc" >> /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/build_modules_7311.log
exit $rc
