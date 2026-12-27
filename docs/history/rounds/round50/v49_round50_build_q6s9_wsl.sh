set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round50
rm -rf /root/p60q6s9 /root/p60q6s9_out; mkdir -p /root/p60q6s9 /root/p60q6s9_out
cp "$S/p60q6s9.c" /root/p60q6s9/
cp "$S/Makefile.q6s9" /root/p60q6s9/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /root/p60q6s9/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /root/p60q6s9/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/root/p60q6s9 modules > /root/p60q6s9_out/build.log 2>&1 || { tail -200 /root/p60q6s9_out/build.log; exit 1; }
cp /root/p60q6s9_out/build.log "$S/p60q6s9_build.log"
tail -40 "$S/p60q6s9_build.log"
cp -f /root/p60q6s9/p60q6s9.ko "$S/p60q6s9.ko"
sha256sum "$S/p60q6s9.ko"
file "$S/p60q6s9.ko"
nm -u "$S/p60q6s9.ko" | head -100
modinfo -F build-id "$S/p60q6s9.ko" || true
