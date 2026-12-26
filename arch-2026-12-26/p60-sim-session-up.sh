#!/bin/sh
LOG=/var/log/p60-sim-session.log
exec >>"$LOG" 2>&1
echo "=== $(date -Is) p60 sim session up ==="
AID=A0000000871002FF86FFFF89FFFFFFFF
out=""
i=0
while [ "$i" -lt 40 ]; do
  out=$(timeout 2 qmicli -d qrtr://0 --uim-get-card-status 2>&1)
  if echo "$out" | grep -q "Card state: 'present'"; then
    echo "card present on try $i"
    break
  fi
  i=$((i+1))
  sleep 0.25
done
if echo "$out" | grep -q "Primary GW:   slot '1', application '1'"; then
  echo "primary GW session already present"
else
  timeout 5 qmicli -d qrtr://0 --uim-change-provisioning-session="session-type=primary-gw-provisioning,activate=yes,slot=1,aid=$AID" 2>&1
  echo "bind rc=$?"
fi
timeout 5 qmicli -d qrtr://0 --uim-get-card-status 2>&1 | grep -E 'Primary GW|Application state|PIN1 state|Card state' || true
exit 0
