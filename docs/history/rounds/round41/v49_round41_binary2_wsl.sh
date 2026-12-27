#!/bin/bash
cd /root/linux-sm8450-liuqin || exit 2
echo MAP_MATCHES
grep -E "q6apm_dai_(trigger|prepare)| q6apm_read$| q6apm_graph_start$" System.map | head -20
for sym in q6apm_dai_prepare q6apm_dai_trigger; do
 addr=$(awk -v s="$sym" '$3==s{print $1}' System.map | head -1)
 if [ -z "$addr" ]; then echo NO_SYMBOL_$sym; continue; fi
 stop=$(printf "%x" $(expr $((16#$addr)) + 640))
 echo VMLINUX_DISASM_$sym $addr $stop
 llvm-objdump -d --start-address=0x$addr --stop-address=0x$stop vmlinux | grep -E "^[0-9a-f]+:|<" | head -100
done
