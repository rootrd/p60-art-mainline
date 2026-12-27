#!/bin/bash
set -u
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd "$K" || exit 1
cp -f .config "$O/config_7.3.11_wd_mods.txt"
cp -f "$O/config_7.3.11_pre_binder.txt" .config
python3 - <<'PY'
from pathlib import Path
import re
p=Path('/root/linux-7.3.11-p60/.config')
s=p.read_text()
old_psi='# CONFIG_PSI is not set'
assert old_psi in s
s=s.replace(old_psi,'CONFIG_PSI=y',1)
old_b='# CONFIG_ANDROID_BINDER_IPC is not set'
assert old_b in s
s=s.replace(old_b,'CONFIG_ANDROID_BINDER_IPC=y\nCONFIG_ANDROID_BINDERFS=y\nCONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"',1)
m=re.search(r'^CONFIG_CMDLINE="(.*)"$', s, re.M)
assert m
cmd=m.group(1)
if 'allow_mismatched_32bit_el0' not in cmd:
    cmd += ' allow_mismatched_32bit_el0'
s=s[:m.start()]+'CONFIG_CMDLINE="'+cmd+'"'+s[m.end():]
p.write_text(s)
print('CMDLINE:', cmd)
PY
make ARCH=arm64 LLVM=1 olddefconfig > "$O/compat2_olddef.log" 2>&1
echo olddef_rc=$? >> "$O/compat2_olddef.log"
make ARCH=arm64 LLVM=1 syncconfig >> "$O/compat2_olddef.log" 2>&1
echo sync_rc=$? >> "$O/compat2_olddef.log"
grep -E '^CONFIG_(CMDLINE|COMPAT|ANDROID_BINDER_IPC|PSI|ARCH_QCOM|XFRM|NETFILTER_NETLINK)=' .config >> "$O/compat2_olddef.log"
cp -f .config "$O/config_7.3.11_binder_psi_compat.txt"
echo "=== build compat2 Image $(date) ===" > "$O/build_image_compat2_7311.log"
make ARCH=arm64 LLVM=1 -j6 Image >> "$O/build_image_compat2_7311.log" 2>&1
echo "build_rc=$?" >> "$O/build_image_compat2_7311.log"
ls -lh arch/arm64/boot/Image >> "$O/build_image_compat2_7311.log" 2>&1
md5sum arch/arm64/boot/Image >> "$O/build_image_compat2_7311.log" 2>&1
cp -f arch/arm64/boot/Image "$O/Image_7311_binder_compat2" 2>/dev/null || true
echo "=== done $(date) ===" >> "$O/build_image_compat2_7311.log"
