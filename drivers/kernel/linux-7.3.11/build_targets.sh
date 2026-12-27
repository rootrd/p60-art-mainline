#!/bin/bash
cd /root/linux-7.3.11-p60
export PATH=/usr/lib/llvm-18/bin:$PATH
make ARCH=arm64 LLVM=1 -j6 drivers/gpu/drm/msm/msm.ko drivers/power/supply/qcom_battmgr.ko > /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/build_targets_7311.log 2>&1
rc=$?
echo "TARGETS_RC=$rc" >> /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/build_targets_7311.log
ls -lh drivers/gpu/drm/msm/msm.ko drivers/power/supply/qcom_battmgr.ko 2>&1 >> /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/build_targets_7311.log
exit $rc
