#!/bin/bash
set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round36
rm -rf /tmp/p60q6gc /tmp/p60q6gc_out; mkdir -p /tmp/p60q6gc /tmp/p60q6gc_out
cp "$S/p60q6gc.c" /tmp/p60q6gc/
cp "$S/Makefile.q6gc" /tmp/p60q6gc/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /tmp/p60q6gc/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /tmp/p60q6gc/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/tmp/p60q6gc modules > /tmp/p60q6gc_out/build.log 2>&1 || { tail -200 /tmp/p60q6gc_out/build.log; exit 1; }
cp /tmp/p60q6gc_out/build.log "$S/p60q6gc_build.log"
tail -30 "$S/p60q6gc_build.log"
cp -f /tmp/p60q6gc/p60q6gc.ko "$S/p60q6gc.ko"
sha256sum "$S/p60q6gc.ko"
nm -u "$S/p60q6gc.ko" | head -50
