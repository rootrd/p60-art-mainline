set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id) TAINT=$(cat /proc/sys/kernel/tainted)
echo PCM_PRE=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) / $(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi|p60q6gr" /proc/modules || echo OWN_DIAG_NONE
timeout 35 python3 -u /opt/p60snd/tools/v49_round38_graph3_routecheck.py 2>&1; echo ROUTECHECK_RC=$?
echo POST_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l) TAINT=$(cat /proc/sys/kernel/tainted)
grep -Ew "p60q6cf|p60q6tp|p60q6fl|p60q6sr|p60q6rtd|p60q6gc|p60q6mi|p60q6gr" /proc/modules || echo OWN_DIAG_UNLOADED
echo PCM_POST=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) / $(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
echo RECENT_ERR; dmesg | grep -E "WARNING:|Oops:|Internal error" | tail -4
echo DONE