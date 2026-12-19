set -e
echo BEFORE_PCM2=closed? $(grep -c "state: RUNNING" /proc/asound/card0/pcm2c/sub0/status) PCM3=$(grep -c "state: RUNNING" /proc/asound/card0/pcm3c/sub0/status)
python3 -u /opt/p60snd/tools/v49_alsa_set.py "MultiMedia4 Mixer VA_CODEC_DMA_TX_0" 0 0 2>&1
echo AFTER_PROBE
python3 -u /opt/p60snd/tools/v49_alsa_probe.py 2>&1 | grep -A1 -F "MultiMedia4 Mixer VA_CODEC_DMA_TX_0"
echo MM3_PROBE; python3 -u /opt/p60snd/tools/v49_alsa_probe.py 2>&1 | grep -A1 -F "MultiMedia3 Mixer VA_CODEC_DMA_TX_0"
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id) TAINT=$(cat /proc/sys/kernel/tainted) STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l)
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi|p60q6gr" /proc/modules || echo OWN_DIAG_NONE
echo PCM2=$(cat /proc/asound/card0/pcm2c/sub0/status | head -1) PCM3=$(cat /proc/asound/card0/pcm3c/sub0/status | head -1)
echo LINK4=$(grep -m1 State /sys/kernel/debug/asoc/SM8450-HDK/"MultiMedia4 Capture"/state) LINK3=$(grep -m1 State /sys/kernel/debug/asoc/SM8450-HDK/"MultiMedia3 Capture"/state)
dmesg | grep -E "WARNING:|Oops:|Internal error" | tail -4