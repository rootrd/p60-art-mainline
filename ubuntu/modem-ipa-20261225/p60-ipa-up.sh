#!/bin/sh
# P60 Art IPA v5.1 + rmnet data path bring-up. Run by p60-ipa.service after p60-modem.
set -u
LOG=/var/log/p60-ipa.log
exec >>"$LOG" 2>&1
echo "=== $(date -Is) p60 ipa up ==="
R=$(uname -r)
if ! grep -q '^qmi_helpers ' /proc/modules; then
  for f in /data/p60-opt/p60audio/modules/$R/qmi_helpers.ko \
           /data/p60-opt/p60audio/modules/qmi_helpers.ko \
           /data/p60-opt/p60wifi/modules/$R/qmi_helpers.ko \
           /data/p60-opt/p60wifi/modules/qmi_helpers.ko; do
    [ -f "$f" ] && insmod "$f" && break
  done
fi
modprobe rmnet || true
modprobe ipa || true
modprobe p60ipaovl || true
i=0
while [ "$i" -lt 150 ]; do
  if [ -e /sys/bus/platform/drivers/ipa/3f40000.ipa ] && [ -e /sys/class/net/rmnet_ipa0 ]; then
    echo "ipa+rmnet ready"
    exit 0
  fi
  sleep 0.1
  i=$((i + 1))
done
echo "ipa/rmnet timeout; bound=$(ls /sys/bus/platform/drivers/ipa 2>/dev/null)"
exit 0
