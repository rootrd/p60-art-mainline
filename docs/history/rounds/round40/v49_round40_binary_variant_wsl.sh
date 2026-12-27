#!/bin/bash
cd /root/linux-sm8450-liuqin || exit 2
echo FILES
ls -l --time-style=long-iso vmlinux System.map sound/soc/qcom/qdsp6/q6apm-dai.o sound/soc/qcom/qdsp6/q6apm.o sound/soc/qcom/qdsp6/q6apm-dai.c 2>&1
echo GIT_SHOW_SHA
git show HEAD:sound/soc/qcom/qdsp6/q6apm-dai.c | sha256sum
git show HEAD:sound/soc/qcom/qdsp6/q6apm.c | sha256sum
echo VERSION_STRING
strings vmlinux | grep -m1 "Linux version 6.17.0-rc1-gc25" || true
echo SYMBOLS
nm -n vmlinux 2>/dev/null | grep -E " (q6apm_dai_prepare|q6apm_dai_trigger|q6apm_read)$" || true
echo OBJ_TOOL=$(command -v llvm-objdump)
which llvm-objdump 2>&1 || true
echo OBJECT_CALLS
if command -v llvm-objdump >/dev/null; then llvm-objdump -dr --disassemble-symbols=q6apm_dai_trigger sound/soc/qcom/qdsp6/q6apm-dai.o | grep -E "q6apm_(graph_start|read)|call" | head -20; fi
echo VMLINUX_CALLS
if nm -n vmlinux | grep -q " q6apm_dai_trigger$"; then llvm-objdump -d --start-address=0x$(nm -n vmlinux | awk "$3=="q6apm_dai_trigger"{print $1}") --stop-address=0x$(nm -n vmlinux | awk "$3=="q6apm_dai_trigger"{print $1}") vmlinux 2>/dev/null | head -1; fi
echo VERMAGIC
modinfo /root/linux-sm8450-liuqin/../does-not-exist 2>/dev/null || true
