#!/bin/bash
set -u
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
M=/mnt/o/agent-tmp/p60_workspace/waydroid-mods-7311
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd "$K" || exit 1
: > "$O/build_netd_mods.log"
scripts/config --module XFRM_USER --module XFRM_INTERFACE --module NETFILTER_NETLINK --module NETFILTER_NETLINK_LOG --module IP_NF_RAW --module IP6_NF_RAW --module NETFILTER_XT_MATCH_BPF --module NETFILTER_XT_MATCH_POLICY
make ARCH=arm64 LLVM=1 olddefconfig >> "$O/build_netd_mods.log" 2>&1
echo "olddef_rc=$?" >> "$O/build_netd_mods.log"
make ARCH=arm64 LLVM=1 syncconfig >> "$O/build_netd_mods.log" 2>&1
echo "sync_rc=$?" >> "$O/build_netd_mods.log"
grep -E "^CONFIG_(XFRM_USER|XFRM_INTERFACE|NETFILTER_NETLINK|NETFILTER_NETLINK_LOG|IP_NF_RAW|IP6_NF_RAW|NETFILTER_XT_MATCH_BPF|NETFILTER_XT_MATCH_POLICY)=" include/config/auto.conf >> "$O/build_netd_mods.log"
for d in net/xfrm net/netfilter net/ipv4/netfilter net/ipv6/netfilter; do
  echo "=== BUILD $d ===" >> "$O/build_netd_mods.log"
  make ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 M="$d" modules >> "$O/build_netd_mods.log" 2>&1
  echo "RC $d = $?" >> "$O/build_netd_mods.log"
  /usr/bin/find "$d" -maxdepth 1 -name '*.ko' -exec cp -f {} "$M/" \;
done
ls -lh "$M" >> "$O/build_netd_mods.log"
echo DONE >> "$O/build_netd_mods.log"
