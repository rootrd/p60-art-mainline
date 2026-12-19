set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d' ' -f1 /proc/uptime)
ls -l /opt/p60snd/tools/v49_alsa_probe.py /opt/p60snd/tools/v49_alsa_set.py 2>&1
python3 /opt/p60snd/tools/v49_alsa_probe.py 2>&1 | head -300
echo PROBE_RC=${PIPESTATUS[0]}
