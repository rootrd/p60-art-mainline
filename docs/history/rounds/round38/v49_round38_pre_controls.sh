echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id) TAINT=$(cat /proc/sys/kernel/tainted)
echo STATE=$(cat /sys/class/remoteproc/remoteproc0/state)
for n in 2 3; do echo -n PCM${n}=; cat /proc/asound/card0/pcm${n}c/sub0/status 2>&1; done
ls -l /opt/p60snd/tools/v49_alsa_probe.py /opt/p60snd/tools/v49_alsa_set.py
python3 /opt/p60snd/tools/v49_alsa_probe.py 2>&1 | grep -A4 -E "CTRL .*(MultiMedia[34] Mixer VA_CODEC|VA DMIC MUX0|VA_AIF1_CAP Mixer DEC0|VA DEC0 MUX)"
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi|p60q6gr" /proc/modules || echo OWN_DIAG_NONE