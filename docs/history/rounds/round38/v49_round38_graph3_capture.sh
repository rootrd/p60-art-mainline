set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id) TAINT=$(cat /proc/sys/kernel/tainted)
echo PRE_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l)
echo PCM2_PRE=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3_PRE=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi|p60q6gr" /proc/modules || echo OWN_DIAG_NONE
echo BEFORE_ROUTE; python3 -u /opt/p60snd/tools/v49_alsa_probe.py 2>&1 | grep -A14 -E "CTRL .*'(VA DMIC MUX0|VA_AIF1_CAP Mixer DEC0|MultiMedia4 Mixer VA_CODEC_DMA_TX_0)'"
echo SET_MM4_VA; python3 -u /opt/p60snd/tools/v49_alsa_set.py "MultiMedia4 Mixer VA_CODEC_DMA_TX_0" 1 1 2>&1; echo SET_RC=$?
echo AFTER_ROUTE; python3 -u /opt/p60snd/tools/v49_alsa_probe.py 2>&1 | grep -A2 -E "CTRL .*'(MultiMedia4 Mixer VA_CODEC_DMA_TX_0|MultiMedia3 Mixer VA_CODEC_DMA_TX_0)'"
timeout 35 python3 -u /opt/p60snd/tools/v49_round38_graph3_capture.py 2>&1; echo GRAPH3_CAPTURE_RC=$?
echo POST_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l) TAINT=$(cat /proc/sys/kernel/tainted)
echo PCM2_POST=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3_POST=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi|p60q6gr" /proc/modules || echo OWN_DIAG_UNLOADED
echo CLOCK; grep -E "LPASS_CLK_ID_(VA_CORE_MCLK|VA_CORE_2X_MCLK|TX_CORE_MCLK) | fsgen " /sys/kernel/debug/clk/clk_summary
echo RECENT_ERR; dmesg | grep -E "WARNING:|Oops:|Internal error" | tail -4
echo DONE