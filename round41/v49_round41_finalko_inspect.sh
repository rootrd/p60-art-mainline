#!/bin/bash
cd /root/linux-sm8450-liuqin || exit 2
echo HASHES
sha256sum sound/soc/qcom/qdsp6/q6apm-dai.ko sound/soc/qcom/qdsp6/snd-q6apm.ko sound/soc/qcom/qdsp6/q6apm-dai.o sound/soc/qcom/qdsp6/q6apm.o 2>&1
echo MODINFO
strings sound/soc/qcom/qdsp6/q6apm-dai.ko | grep -E "^vermagic=|^name=|q6apm" | head -20
echo TRIGGER_CALLS_IN_FINAL_KO
llvm-objdump -dr --disassemble-symbols=q6apm_dai_trigger sound/soc/qcom/qdsp6/q6apm-dai.ko | grep -E "R_AARCH64_CALL26|q6apm_dai_trigger" | head -40
echo READ_IN_FINAL_KO
llvm-objdump -dr --disassemble-symbols=q6apm_read sound/soc/qcom/qdsp6/snd-q6apm.ko | grep -E "R_AARCH64_CALL26|<q6apm_read>| dsp_buf|hw_ptr" | head -60
echo GRAPH_START_IN_FINAL_KO
llvm-objdump -dr --disassemble-symbols=q6apm_graph_start sound/soc/qcom/qdsp6/snd-q6apm.ko | grep -E "R_AARCH64_CALL26|<q6apm_graph_start>" | head -40
