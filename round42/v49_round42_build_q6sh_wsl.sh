set -e
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round42
rm -rf /root/p60q6sh /root/p60q6sh_out; mkdir -p /root/p60q6sh /root/p60q6sh_out
cp "$S/p60q6sh.c" /root/p60q6sh/
cp "$S/Makefile.q6sh" /root/p60q6sh/Makefile
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.h /root/p60q6sh/
cp /root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/audioreach.h /root/p60q6sh/
cd /root/linux-sm8450-liuqin
make LLVM=1 ARCH=arm64 -j8 M=/root/p60q6sh modules > /root/p60q6sh_out/build.log 2>&1 || { tail -200 /root/p60q6sh_out/build.log; exit 1; }
cp /root/p60q6sh_out/build.log "$S/p60q6sh_build.log"
tail -40 "$S/p60q6sh_build.log"
cp -f /root/p60q6sh/p60q6sh.ko "$S/p60q6sh.ko"
sha256sum "$S/p60q6sh.ko"
file "$S/p60q6sh.ko"
nm -u "$S/p60q6sh.ko" | head -100
modinfo -F build-id "$S/p60q6sh.ko" || true
