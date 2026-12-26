#!/bin/sh
LOG=/var/log/p60-gps-nmea.log
exec >>"$LOG" 2>&1
echo "=== $(date -Is) p60 gps nmea types up ==="
export LD_LIBRARY_PATH=/opt/p60-libqmi/lib
Q=/opt/p60-libqmi/bin/qmicli
out=""
i=0
while [ "$i" -lt 40 ]; do
  out=$(timeout 3 "$Q" -d qrtr://0 --loc-set-nmea-types=all 2>&1)
  if echo "$out" | grep -q 'Successfully set NMEA types'; then
    echo "set NMEA types=all on try $i"
    exit 0
  fi
  i=$((i+1))
  sleep 0.5
done
echo "failed to set NMEA types: $out"
exit 1
