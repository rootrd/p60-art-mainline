#!/bin/sh
# P60 Art baseband bring-up. Run by p60-modem.service after /data and p60-power-adc.
# Loads QRTR + rmtfs_mem + modem DT overlay, starts qrtr-ns/tqftpserv/rmtfs,
# then starts the modem remoteproc (found by name, index can vary with boot order).
set -u
LOG=/var/log/p60-modem.log
exec >>"$LOG" 2>&1
echo "=== $(date -Is) p60 modem up ==="
R=$(uname -r)
WIFIMOD=/opt/p60wifi/modules; [ -d "$WIFIMOD/$R" ] && WIFIMOD="$WIFIMOD/$R"
AUD=/opt/p60audio; [ -d "$AUD/$R" ] && AUD="$AUD/$R"
loaded() { grep -q "^$1 " /proc/modules 2>/dev/null; }
load() {
  name=$1; path=$2
  loaded "$name" && return 0
  if [ -r "$path" ]; then
    insmod "$path" || { loaded "$name" && return 0; echo "insmod $path failed"; return 1; }
    return 0
  fi
  echo "missing module $name ($path)"
  return 1
}
# QRTR transport must exist before qrtr-ns/tqftpserv/rmtfs start.
load qrtr "$WIFIMOD/qrtr.ko" || true
load qrtr_smd "$AUD/qrtr-smd.ko" || true
modprobe rmtfs_mem || true
modprobe p60modemovl || true
find_modem() {
  for r in /sys/class/remoteproc/remoteproc*; do
    [ -r "$r/name" ] || continue
    if [ "$(cat "$r/name" 2>/dev/null)" = "modem" ]; then
      echo "$r"
      return 0
    fi
  done
  return 1
}
i=0
while [ "$i" -lt 100 ]; do
  loaded qrtr && [ -e /dev/qcom_rmtfs_mem1 ] && [ -n "$(find_modem)" ] && break
  sleep 0.1
  i=$((i + 1))
done
if ! loaded qrtr; then echo "qrtr module missing"; exit 1; fi
if [ ! -e /dev/qcom_rmtfs_mem1 ]; then echo "missing /dev/qcom_rmtfs_mem1"; exit 1; fi
RP=$(find_modem)
if [ -z "$RP" ]; then echo "missing modem remoteproc"; exit 1; fi
echo "modem rproc path=$RP"
systemctl reset-failed qrtr-ns.service tqftpserv.service rmtfs.service 2>/dev/null || true
systemctl start qrtr-ns.service tqftpserv.service rmtfs.service || true
i=0
while [ "$i" -lt 100 ]; do
  systemctl is-active --quiet qrtr-ns.service && \
  systemctl is-active --quiet tqftpserv.service && \
  systemctl is-active --quiet rmtfs.service && break
  sleep 0.1
  i=$((i + 1))
done
qs=$(systemctl is-active qrtr-ns.service 2>/dev/null)
ts=$(systemctl is-active tqftpserv.service 2>/dev/null)
rs=$(systemctl is-active rmtfs.service 2>/dev/null)
echo "qrtr-ns=$qs tqftpserv=$ts rmtfs=$rs"
if [ "$qs" != "active" ] || [ "$ts" != "active" ] || [ "$rs" != "active" ]; then
  echo "support services not active; refusing to start modem"
  exit 1
fi
st=$(cat "$RP/state")
echo "initial state=$st"
if [ "$st" != "running" ] && [ "$st" != "attached" ]; then
  python3 - "$RP/state" <<'PY' || true
import os, sys
p = sys.argv[1]
fd = os.open(p, os.O_WRONLY)
try:
    os.write(fd, b'start')
finally:
    os.close(fd)
PY
fi
i=0
while [ "$i" -lt 100 ]; do
  st=$(cat "$RP/state" 2>/dev/null || echo unknown)
  if [ "$st" = "running" ]; then
    echo "modem running ($RP)"
    exit 0
  fi
  sleep 0.1
  i=$((i + 1))
done
echo "modem start timeout state=$st"
exit 0
