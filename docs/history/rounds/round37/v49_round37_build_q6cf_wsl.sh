#!/bin/bash
set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round37
rm -rf /tmp/p60q6cf /tmp/p60q6cf_out; mkdir -p /tmp/p60q6cf /tmp/p60q6cf_out
cp "$S/p60q6cf.c" /tmp/p60q6cf/
cp "$S/Makefile.q6cf" /tmp/p60q6cf/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /tmp/p60q6cf/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /tmp/p60q6cf/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/tmp/p60q6cf modules > /tmp/p60q6cf_out/build.log 2>&1 || { tail -200 /tmp/p60q6cf_out/build.log; exit 1; }
cp /tmp/p60q6cf_out/build.log "$S/p60q6cf_build.log"
tail -30 "$S/p60q6cf_build.log"
cp -f /tmp/p60q6cf/p60q6cf.ko "$S/p60q6cf.ko"
sha256sum "$S/p60q6cf.ko"
nm -u "$S/p60q6cf.ko" | head -80