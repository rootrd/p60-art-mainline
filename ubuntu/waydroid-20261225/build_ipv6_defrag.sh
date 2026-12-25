#!/bin/bash
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
M=/mnt/o/agent-tmp/p60_workspace/waydroid-mods-7311
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd "$K" || exit 1
make ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 M=net/ipv6/netfilter modules > "$O/build_ipv6_defrag.log" 2>&1
echo RC=$? >> "$O/build_ipv6_defrag.log"
/usr/bin/find net/ipv6/netfilter -maxdepth 1 -name '*.ko' -exec cp -f {} "$M/" \;
ls -lh "$M"/nf_defrag_ipv6.ko >> "$O/build_ipv6_defrag.log" 2>&1
