echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id)
echo STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMEM=$(ls /sys/bus/rpmsg/devices | wc -l)
cat /proc/asound/card0/pcm2c/sub0/status 2>&1
echo ---AUDIO_CLOCKS---
grep -Ei "lpass|va_|tx_core|rx_core|fsgen|mclk|lpaif|audi" /sys/kernel/debug/clk/clk_summary | head -120
echo ---PRM_DEBUG---
find /sys/kernel/debug -maxdepth 3 -iname "*q6prm*" -o -iname "*clk_rsc*" -o -iname "*lpass*" 2>/dev/null | head -50
echo ---MODULES---
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi" /proc/modules || echo OWN_DIAG_NONE