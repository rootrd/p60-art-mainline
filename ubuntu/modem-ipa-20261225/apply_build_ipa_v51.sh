#!/bin/bash
set -e
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
P=/mnt/o/agent-tmp/p60_workspace/ipa-patches
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd "$K"
echo "=== header defs"
grep -RIn --include='*.h' 'define MASTER_IPA\|define SLAVE_IPA_CFG\|define SLAVE_EBI1\|define MASTER_APPSS_PROC\|define RPMH_IPA_CLK\|define QCOM_ICC_TAG_ALWAYS' include/dt-bindings | head -30
echo "=== phandle lookup impl"
grep -RIn 'of_find_node_by_phandle' drivers/of/*.c | head -20
echo "=== config"
grep -E '^CONFIG_(QCOM_IPA|RMNET|QCOM_Q6V5_PAS|QCOM_Q6V5_MSS|QCOM_SCM)=' .config
echo "=== modules present"
ls -l drivers/net/ipa/ipa.ko drivers/net/ethernet/qualcomm/rmnet/rmnet.ko 2>&1 || true
echo "=== backup + patch"
B=/root/p60mods7311/ipa_backup
if [ ! -d "$B" ]; then
  mkdir -p "$B"
  for f in drivers/net/ipa/Makefile drivers/net/ipa/gsi_reg.c drivers/net/ipa/ipa_data.h drivers/net/ipa/ipa_main.c drivers/net/ipa/ipa_reg.c drivers/net/ipa/ipa_mem.c drivers/net/ipa/ipa_mem.h Documentation/devicetree/bindings/net/qcom,ipa.yaml; do
    mkdir -p "$B/$(dirname "$f")"
    cp -a "$f" "$B/$f"
  done
fi
for p in 03142 03144 03145; do
  if patch -p1 --dry-run --forward < "$P/patch_$p.txt" >/tmp/dry_$p.log 2>&1; then
    patch -p1 --forward < "$P/patch_$p.txt" >/tmp/apply_$p.log 2>&1
    echo "patch $p applied"
  else
    if patch -p1 --dry-run --reverse < "$P/patch_$p.txt" >/tmp/rev_$p.log 2>&1; then
      echo "patch $p already applied"
    else
      echo "patch $p FAILED dry-run"; cat /tmp/dry_$p.log; exit 1
    fi
  fi
done
echo "=== build ipa module"
make ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 M=drivers/net/ipa modules > "$O/build_ipa_mod.log" 2>&1 || { echo BUILD_FAIL; tail -60 "$O/build_ipa_mod.log"; exit 1; }
tail -8 "$O/build_ipa_mod.log"
ls -l drivers/net/ipa/ipa.ko
md5sum drivers/net/ipa/ipa.ko
cp -f drivers/net/ipa/ipa.ko "$O/ipa_sm8450_v51.ko"
echo IPA_MODULE_BUILD_OK
