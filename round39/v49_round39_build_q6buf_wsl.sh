#!/bin/bash
set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round39
rm -rf /tmp/p60q6buf /tmp/p60q6buf_out; mkdir -p /tmp/p60q6buf /tmp/p60q6buf_out
cp "$S/p60q6buf.c" /tmp/p60q6buf/
cp "$S/Makefile.q6buf" /tmp/p60q6buf/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /tmp/p60q6buf/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /tmp/p60q6buf/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/tmp/p60q6buf modules > /tmp/p60q6buf_out/build.log 2>&1 || { tail -200 /tmp/p60q6buf_out/build.log; exit 1; }
cp /tmp/p60q6buf_out/build.log "$S/p60q6buf_build.log"
tail -30 "$S/p60q6buf_build.log"
cp -f /tmp/p60q6buf/p60q6buf.ko "$S/p60q6buf.ko"
sha256sum "$S/p60q6buf.ko"
nm -u "$S/p60q6buf.ko" | head -80
