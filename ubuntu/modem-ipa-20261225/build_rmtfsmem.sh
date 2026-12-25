#!/bin/bash
set -e
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
W=/root/p60mods7311/rmtfsmem
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
rm -rf "$W"; mkdir -p "$W"
cp "$K/drivers/soc/qcom/rmtfs_mem.c" "$W/"
printf 'obj-m := rmtfs_mem.o\n' > "$W/Makefile"
make -C "$K" ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 M="$W" modules > "$O/build_rmtfsmem.log" 2>&1
tail -6 "$O/build_rmtfsmem.log"
ls -lh "$W/rmtfs_mem.ko"; md5sum "$W/rmtfs_mem.ko"
cp -f "$W/rmtfs_mem.ko" "$O/rmtfs_mem.ko"
