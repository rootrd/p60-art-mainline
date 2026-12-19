set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round45
rm -rf /root/p60q6s4 /root/p60q6s4_out; mkdir -p /root/p60q6s4 /root/p60q6s4_out
cp "$S/p60q6s4.c" /root/p60q6s4/
cp "$S/Makefile.q6s4" /root/p60q6s4/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /root/p60q6s4/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /root/p60q6s4/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/root/p60q6s4 modules > /root/p60q6s4_out/build.log 2>&1 || { tail -200 /root/p60q6s4_out/build.log; exit 1; }
cp /root/p60q6s4_out/build.log "$S/p60q6s4_build.log"
tail -40 "$S/p60q6s4_build.log"
cp -f /root/p60q6s4/p60q6s4.ko "$S/p60q6s4.ko"
sha256sum "$S/p60q6s4.ko"
file "$S/p60q6s4.ko"
nm -u "$S/p60q6s4.ko" | head -100
modinfo -F build-id "$S/p60q6s4.ko" || true
