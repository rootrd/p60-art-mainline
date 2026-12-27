#!/bin/bash
set -u
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
M=/mnt/o/agent-tmp/p60_workspace/waydroid-mods-7311
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd "$K" || exit 1
rm -rf "$M"; mkdir -p "$M"
scripts/config --enable NETFILTER_XTABLES_LEGACY --module IP_NF_IPTABLES_LEGACY --module IP_NF_FILTER --module IP_NF_NAT --module IP_NF_MANGLE --module NF_NAT --module NETFILTER_XT_TARGET_MASQUERADE --module NETFILTER_XT_TARGET_CHECKSUM
make ARCH=arm64 LLVM=1 olddefconfig > "$O/wd_olddef.log" 2>&1
echo olddef_rc=$? >> "$O/wd_olddef.log"
grep -E '^CONFIG_(NETFILTER_XTABLES_LEGACY|IP_NF_IPTABLES_LEGACY|IP_NF_FILTER|IP_NF_NAT|IP_NF_MANGLE|NF_NAT|NETFILTER_XT_TARGET_MASQUERADE|NETFILTER_XT_TARGET_CHECKSUM|NF_NAT_MASQUERADE)=' .config >> "$O/wd_olddef.log"
cp -f .config "$O/config_7.3.11_binder_psi_wd.txt"

: > "$O/build_waydroid_mods.log"
for d in net/802 net/llc net/bridge fs/overlayfs net/netfilter net/ipv4/netfilter; do
  echo "=== BUILD $d ===" >> "$O/build_waydroid_mods.log"
  make ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 M="$d" modules >> "$O/build_waydroid_mods.log" 2>&1
  rc=$?
  echo "RC $d = $rc" >> "$O/build_waydroid_mods.log"
  if [ $rc -eq 0 ]; then
    find "$d" -maxdepth 1 -name '*.ko' -exec cp -f {} "$M/" \;
  fi
done

# veth as external module copy to avoid building all drivers/net
rm -rf /root/p60mods7311/veth
mkdir -p /root/p60mods7311/veth
cp drivers/net/veth.c /root/p60mods7311/veth/
printf 'obj-m := veth.o\n' > /root/p60mods7311/veth/Makefile
echo "=== BUILD veth ===" >> "$O/build_waydroid_mods.log"
make ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 -C "$K" M=/root/p60mods7311/veth modules >> "$O/build_waydroid_mods.log" 2>&1
rc=$?; echo "RC veth = $rc" >> "$O/build_waydroid_mods.log"
[ $rc -eq 0 ] && cp -f /root/p60mods7311/veth/veth.ko "$M/"

# Ensure overlay.ko also collected (module output may be in fs/overlayfs)
[ -f fs/overlayfs/overlay.ko ] && cp -f fs/overlayfs/overlay.ko "$M/"
[ -f net/bridge/bridge.ko ] && cp -f net/bridge/bridge.ko "$M/"
[ -f net/802/stp.ko ] && cp -f net/802/stp.ko "$M/"
[ -f net/llc/llc.ko ] && cp -f net/llc/llc.ko "$M/"

echo "=== FILES ===" >> "$O/build_waydroid_mods.log"
ls -lh "$M" >> "$O/build_waydroid_mods.log"
md5sum "$M"/*.ko >> "$O/build_waydroid_mods.log" 2>&1
echo "=== done $(date) ===" >> "$O/build_waydroid_mods.log"
