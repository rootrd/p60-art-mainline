set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round49
rm -rf /root/p60q6s8 /root/p60q6s8_out; mkdir -p /root/p60q6s8 /root/p60q6s8_out
cp "$S/p60q6s8.c" /root/p60q6s8/
cp "$S/Makefile.q6s8" /root/p60q6s8/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /root/p60q6s8/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /root/p60q6s8/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/root/p60q6s8 modules > /root/p60q6s8_out/build.log 2>&1 || { tail -200 /root/p60q6s8_out/build.log; exit 1; }
cp /root/p60q6s8_out/build.log "$S/p60q6s8_build.log"
tail -40 "$S/p60q6s8_build.log"
cp -f /root/p60q6s8/p60q6s8.ko "$S/p60q6s8.ko"
sha256sum "$S/p60q6s8.ko"
file "$S/p60q6s8.ko"
nm -u "$S/p60q6s8.ko" | head -100
modinfo -F build-id "$S/p60q6s8.ko" || true
