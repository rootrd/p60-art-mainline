#!/bin/bash
set -u
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
M=/mnt/o/agent-tmp/p60_workspace/waydroid-mods-7311
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd "$K" || exit 1
: > "$O/build_netfilter2.log"
for d in net/netfilter net/ipv4/netfilter; do
  echo "=== BUILD $d ===" >> "$O/build_netfilter2.log"
  make ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 M="$d" modules >> "$O/build_netfilter2.log" 2>&1
  echo "RC $d = $?" >> "$O/build_netfilter2.log"
  /usr/bin/find "$d" -maxdepth 1 -name '*.ko' -exec cp -f {} "$M/" \;
done
echo "=== FILES ===" >> "$O/build_netfilter2.log"
ls -lh "$M" >> "$O/build_netfilter2.log"
md5sum "$M"/*.ko >> "$O/build_netfilter2.log" 2>&1
echo DONE >> "$O/build_netfilter2.log"
