#!/bin/bash
set -e
# O: rejected writes with EINVAL during round36; keep tiny artifacts in C staging and WSL /tmp only.
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round36
rm -rf /tmp/p60q6tp /tmp/p60q6tp_out; mkdir -p /tmp/p60q6tp /tmp/p60q6tp_out
cp "$S/p60q6tp.c" /tmp/p60q6tp/
cp "$S/Makefile.q6tp" /tmp/p60q6tp/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /tmp/p60q6tp/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /tmp/p60q6tp/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/tmp/p60q6tp modules > /tmp/p60q6tp_out/p60q6tp_build.log 2>&1 || { tail -200 /tmp/p60q6tp_out/p60q6tp_build.log; exit 1; }
cp /tmp/p60q6tp_out/p60q6tp_build.log "$S/p60q6tp_build.log"
tail -20 "$S/p60q6tp_build.log"
cp -f /tmp/p60q6tp/p60q6tp.ko "$S/p60q6tp.ko"
sha256sum "$S/p60q6tp.ko"
