set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d' ' -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id) TAINT=$(cat /proc/sys/kernel/tainted)
echo PRE_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l) RT=$(cat /sys/bus/platform/devices/33f0000.codec/power/runtime_status)
echo PCM2_PRE=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3_PRE=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
OWN=$(grep -Ew 'p60q6s2|p60q6cf|p60q6tp|p60q6fl|p60q6rtd|p60q6poll|p60q6diag|p60vamux' /proc/modules)
if [ -n "$OWN" ]; then echo REFUSE_OWN_DIAG_ALREADY_LOADED; echo "$OWN"; exit 9; else echo NO_Q6_DIAG_MODULES_LOADED; fi
sha256sum /opt/p60snd/p60q6s2.ko
timeout 90 python3 -u /opt/p60snd/tools/v49_round43_q6s2_capture.py 2>&1; echo Q6SH_CAPTURE_RC=$?
rmmod p60q6s2 2>/dev/null; echo LATE_RMMOD_RC=$?
echo POST_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l) TAINT=$(cat /proc/sys/kernel/tainted)
echo PCM2_POST=$(cat /proc/asound/card0/pcm2c/sub0/status 2>&1) PCM3_POST=$(cat /proc/asound/card0/pcm3c/sub0/status 2>&1)
grep -Ew 'p60q6s2|p60q6cf|p60q6tp|p60q6fl|p60q6rtd|p60q6poll|p60q6diag|p60vamux' /proc/modules || echo Q6SH_UNLOADED
echo DONE