#!/bin/bash
cd /root/linux-sm8450-liuqin || exit 2
echo MODULE_FILES
find . -maxdepth 9 -type f \( -name "q6apm*.ko" -o -name "q6apm*.ko.*" \) -printf "%TY-%Tm-%Td %TH:%TM %s %p\n" | head -30
echo OBJECT_FILES
ls -l sound/soc/qcom/qdsp6/q6apm*.o 2>/dev/null | head -20
echo VMLINUX_SYMBOLS
readelf -sW vmlinux 2>/dev/null | grep -m 5 "q6apm" || true
