set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d' ' -f1 /proc/uptime)
python3 /opt/p60snd/tools/v49_alsa_set.py 'MultiMedia3 Mixer VA_CODEC_DMA_TX_0' 1 1 2>&1
echo SET_RC=$?
python3 /opt/p60snd/tools/v49_alsa_probe.py 2>&1 | grep -A2 -E 'MultiMedia3 Mixer|VA_AIF1_CAP Mixer DEC0|VA DMIC MUX0|VA DEC0 MUX'
echo VERIFY_DONE
