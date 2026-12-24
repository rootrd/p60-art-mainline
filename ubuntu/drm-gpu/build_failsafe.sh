#!/bin/bash
set -e
export PATH=/root/Android/Sdk/ndk/27.3.13750724/toolchains/llvm/prebuilt/linux-x86_64/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd /mnt/o/agent-tmp
make -C /mnt/o/agent-tmp/p60-usb-split-work O=/mnt/o/agent-tmp/p60-usb-split-build \
  ARCH=arm64 LLVM=1 KBUILD_MODPOST_WARN=1 \
  M=/mnt/o/agent-tmp/p60-touch-work/p60failsafe modules 2>&1 | tail -10
ls -l /mnt/o/agent-tmp/p60-touch-work/p60failsafe/p60failsafe.ko
