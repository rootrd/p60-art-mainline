#!/bin/bash
set -e
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
make -C /mnt/o/agent-tmp/p60-usb-split-work O=/mnt/o/agent-tmp/p60-msm-build \
  ARCH=arm64 LLVM=1 KBUILD_MODPOST_WARN=1 M=/mnt/o/agent-tmp/p60-touch-work/p60flash/mod modules 2>&1 | tail -30
ls -l /mnt/o/agent-tmp/p60-touch-work/p60flash/mod/*.ko
