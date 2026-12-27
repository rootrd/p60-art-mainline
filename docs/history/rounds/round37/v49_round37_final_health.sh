echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d' ' -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id) TAINT=$(cat /proc/sys/kernel/tainted)
echo STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMEM_CHANNELS=$(ls /sys/bus/rpmsg/devices | wc -l) DEFERRED=$(wc -l < /sys/kernel/debug/devices_deferred)
echo PCM2=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew 'p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6poll|p60q6diag|p60q6gr|p60q6mi|p60q6gc|p60vamux|p60vaclk|p60pmcycle' /proc/modules || echo OWN_DIAG_NONE
grep -E 'LPASS_CLK_ID_(VA_CORE_MCLK|VA_CORE_2X_MCLK|TX_CORE_MCLK) | fsgen ' /sys/kernel/debug/clk/clk_summary
dmesg | grep -E 'WARNING:|Oops:|Call Trace:' | tail -4
ls -l /opt/p60snd/p60q6cf.ko /opt/p60snd/tools/v49_round37_q6cf_capture.py /opt/p60snd/tools/v49_round37_q6cf_capture.sh