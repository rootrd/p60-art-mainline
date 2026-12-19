set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime) BOOT=$(cat /proc/sys/kernel/random/boot_id) TAINT=$(cat /proc/sys/kernel/tainted)
echo PRE_STATE=$(cat /sys/class/remoteproc/remoteproc0/state) RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l)
echo WARNCOUNT=$(dmesg | grep -Ec "WARNING:|Oops:|Internal error|BUG:")
echo DMESG_SHA=$(dmesg | sha256sum)
echo DMESG_BEGIN
dmesg
echo DMESG_END
echo DONE
