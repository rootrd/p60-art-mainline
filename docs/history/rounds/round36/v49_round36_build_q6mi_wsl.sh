#!/bin/bash
set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round36
rm -rf /tmp/p60q6mi /tmp/p60q6mi_out; mkdir -p /tmp/p60q6mi /tmp/p60q6mi_out
cp "$S/p60q6mi.c" /tmp/p60q6mi/
cp "$S/Makefile.q6mi" /tmp/p60q6mi/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /tmp/p60q6mi/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /tmp/p60q6mi/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/tmp/p60q6mi modules > /tmp/p60q6mi_out/build.log 2>&1 || { tail -200 /tmp/p60q6mi_out/build.log; exit 1; }
cp /tmp/p60q6mi_out/build.log "$S/p60q6mi_build.log"
tail -20 "$S/p60q6mi_build.log"
cp -f /tmp/p60q6mi/p60q6mi.ko "$S/p60q6mi.ko"
sha256sum "$S/p60q6mi.ko"
nm -u "$S/p60q6mi.ko" | head -40
