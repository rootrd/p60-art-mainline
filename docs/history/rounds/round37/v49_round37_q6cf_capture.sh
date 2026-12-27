set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d' ' -f1 /proc/uptime) TAINT=$(cat /proc/sys/kernel/tainted)
echo PRE_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l) RT=$(cat /sys/bus/platform/devices/33f0000.codec/power/runtime_status)
echo PCM2_PRE=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3_PRE=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew 'p60q6cf|p60q6tp|p60q6fl|p60q6rtd|p60q6poll|p60q6diag|p60vamux' /proc/modules || echo NO_Q6_DIAG_MODULES_LOADED
sha256sum /opt/p60snd/p60q6cf.ko /opt/p60snd/p60q6tp.ko
timeout 80 python3 -u /opt/p60snd/tools/v49_round37_q6cf_capture.py 2>&1; echo Q6CF_CAPTURE_RC=$?
echo POST_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l) TAINT=$(cat /proc/sys/kernel/tainted)
echo PCM2_POST=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3_POST=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew 'p60q6cf|p60q6tp|p60q6fl|p60q6rtd|p60q6poll|p60q6diag|p60vamux' /proc/modules || echo Q6CF_UNLOADED
echo CLOCK; grep -E 'LPASS_CLK_ID_(VA_CORE_MCLK|VA_CORE_2X_MCLK|TX_CORE_MCLK) | fsgen ' /sys/kernel/debug/clk/clk_summary
echo DONE