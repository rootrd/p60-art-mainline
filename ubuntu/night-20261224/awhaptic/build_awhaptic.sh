#!/bin/bash
set -o pipefail
cd /mnt/o/agent-tmp/p60-touch-work/awhaptic
make -C /mnt/o/agent-tmp/p60-usb-split-work O=/mnt/o/agent-tmp/p60-msm-build \
  ARCH=arm64 LLVM=1 KBUILD_MODPOST_WARN=1 M=$PWD modules 2>&1 | tee build.log | tail -40
