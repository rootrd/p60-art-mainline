#!/bin/bash
# Round 40 phone health baseline. Read-only only.
# No ALSA open, PCM capture, sysfs/module/clock writes, or service changes.
export LC_ALL=C
echo PHONE_UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)
echo UPTIME_S=$(cut -d' ' -f1 /proc/uptime)
echo BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)
echo UNAME=$(uname -r)
echo TAINTED=$(cat /proc/sys/kernel/tainted)
echo CARD0_ID=$(cat /proc/asound/card0/id 2>&1)
echo REMOTEPROC0_STATE=$(cat /sys/class/remoteproc/remoteproc0/state 2>&1)
echo RPMSG_DEVICES=$(ls /sys/bus/rpmsg/devices 2>/dev/null | wc -l)
echo CODEC_RUNTIME_STATUS=$(cat /sys/bus/platform/devices/33f0000.codec/power/runtime_status 2>&1)
for N in pcm2c pcm3c; do
  printf 'PCM_%s_STATUS=' "$N"
  if [ -r "/proc/asound/card0/$N/sub0/status" ]; then tr '\n' '|' < "/proc/asound/card0/$N/sub0/status"; else printf 'UNREADABLE'; fi
  printf '\n'
done
echo P60_MODULES=$(grep '^p60' /proc/modules | cut -d' ' -f1 | sort | tr '\n' ',' | sed 's/,$//')
echo P60Q6_MODULE_COUNT=$(grep -Ec '^p60q6[a-z0-9]+ ' /proc/modules)
echo Q6APM_MODULES=$(grep -E '^(snd_q6apm|q6apm_dai|q6apm) ' /proc/modules | cut -d' ' -f1 | sort | tr '\n' ',')
echo DMESG_WARNING_PATTERN_MATCHES=$(dmesg | grep -Eic 'WARNING:|Oops|BUG:|kernel panic|watchdog: BUG|KASAN|UBSAN|general protection fault')
echo DMESG_WARNING_LAST_BEGIN
dmesg | grep -Ei 'WARNING:|Oops|BUG:|kernel panic|watchdog: BUG|KASAN|UBSAN|general protection fault' | tail -n 10 | cut -c1-360
echo DMESG_WARNING_LAST_END
echo DMESG_TAIL_BEGIN
dmesg | tail -n 10 | cut -c1-360
echo DMESG_TAIL_END
echo READONLY_BASELINE_DONE
