set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id) TAINT=$(cat /proc/sys/kernel/tainted)
echo UNAME=$(uname -a)
echo PRE_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l)
echo PCM2_PRE=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3_PRE=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi|p60q6gr|p60q6buf|p60q6rret" /proc/modules || echo OWN_DIAG_NONE
echo WARNCOUNT_PRE=$(dmesg | grep -Ec "WARNING:|Oops:|Internal error|BUG:")
sha256sum /opt/p60snd/p60q6buf.ko /opt/p60snd/p60q6rret.ko /opt/p60snd/tools/v49_round40_return_probe.py
echo ROUTE_PRE
python3 -u /opt/p60snd/tools/v49_alsa_probe.py 2>&1 | grep -A2 -E "CTRL .*'(MultiMedia4 Mixer VA_CODEC_DMA_TX_0|MultiMedia3 Mixer VA_CODEC_DMA_TX_0|VA DMIC MUX0|VA DEC0 MUX|VA_AIF1_CAP Mixer DEC0)'"
echo CAPTURE_START
timeout 60 python3 -u /opt/p60snd/tools/v49_round40_return_probe.py 2>&1; echo RET_PROBE_RC=$?
echo POST_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l) TAINT=$(cat /proc/sys/kernel/tainted)
echo PCM2_POST=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3_POST=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi|p60q6gr|p60q6buf|p60q6rret" /proc/modules || echo OWN_DIAG_UNLOADED
echo WARNCOUNT_POST=$(dmesg | grep -Ec "WARNING:|Oops:|Internal error|BUG:")
echo RECENT_ERR; dmesg | grep -E "WARNING:|Oops:|Internal error|BUG:" | tail -6
echo TAILDMESG; dmesg | tail -36
echo DONE
