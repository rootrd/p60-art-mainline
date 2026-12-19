#!/bin/bash
set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round40
rm -rf /tmp/p60q6rret /tmp/p60q6rret_out; mkdir -p /tmp/p60q6rret /tmp/p60q6rret_out
cp "$S/p60q6rret.c" /tmp/p60q6rret/
cp "$S/Makefile.q6rret" /tmp/p60q6rret/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /tmp/p60q6rret/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /tmp/p60q6rret/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/tmp/p60q6rret modules > /tmp/p60q6rret_out/build.log 2>&1 || { tail -200 /tmp/p60q6rret_out/build.log; exit 1; }
cp /tmp/p60q6rret_out/build.log "$S/p60q6rret_build.log"
tail -30 "$S/p60q6rret_build.log"
cp -f /tmp/p60q6rret/p60q6rret.ko "$S/p60q6rret.ko"
sha256sum "$S/p60q6rret.ko"
nm -u "$S/p60q6rret.ko" | head -80
