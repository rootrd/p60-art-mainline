set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round51
rm -rf /root/p60q6sa /root/p60q6sa_out; mkdir -p /root/p60q6sa /root/p60q6sa_out
cp "$S/p60q6sa.c" /root/p60q6sa/
cp "$S/Makefile.q6sa" /root/p60q6sa/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /root/p60q6sa/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /root/p60q6sa/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/root/p60q6sa modules > /root/p60q6sa_out/build.log 2>&1 || { tail -200 /root/p60q6sa_out/build.log; exit 1; }
cp /root/p60q6sa_out/build.log "$S/p60q6sa_build.log"
tail -40 "$S/p60q6sa_build.log"
cp -f /root/p60q6sa/p60q6sa.ko "$S/p60q6sa.ko"
sha256sum "$S/p60q6sa.ko"
file "$S/p60q6sa.ko"
nm -u "$S/p60q6sa.ko" | head -100
modinfo -F build-id "$S/p60q6sa.ko" || true
