#!/bin/sh
# P60 Art Waydroid host kernel modules. Run after /data is mounted.
# systemd-modules-load.service runs before /data in this setup, so modules on
# /data/p60-system/modules must be loaded by a local-fs-ordered service instead.
set -u
LOG=/var/log/p60-waydroid-modules.log
exec >>"$LOG" 2>&1
echo "=== $(date -Is) p60 waydroid modules ==="
for m in veth overlay nf_conntrack nf_defrag_ipv4 nf_defrag_ipv6 nf_nat nfnetlink nfnetlink_log x_tables ip_tables iptable_filter iptable_nat iptable_mangle iptable_raw ip6_tables ip6table_filter ip6table_mangle ip6table_raw xt_tcpudp xt_nat xt_MASQUERADE xt_CHECKSUM xt_bpf xt_policy xt_mark; do
  modprobe "$m" || echo "modprobe $m failed"
done
echo "done: veth=$(grep -c '^veth ' /proc/modules) ip_tables=$(grep -c '^ip_tables ' /proc/modules) nfnetlink=$(grep -c '^nfnetlink ' /proc/modules)"
