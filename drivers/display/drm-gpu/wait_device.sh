#!/bin/bash
# Wait until P60 SSH (USB 192.168.42.1 or any 192.168.3.x) becomes reachable.
# Long running: up to ~14h.
for i in $(seq 1 5040); do
  if timeout 2 bash -c 'echo > /dev/tcp/192.168.42.1/22' 2>/dev/null; then
    echo "USB_SSH_READY after $((i*10))s"
    exit 0
  fi
  if [ $((i % 3)) -eq 0 ]; then
    ip=$(python3 - <<'PY'
import socket, concurrent.futures, ipaddress
def chk(ip):
    s=socket.socket(); s.settimeout(0.2)
    try:
        if s.connect_ex((ip,22))==0: return ip
    except Exception: pass
    finally: s.close()
    return None
ips=[str(ip) for ip in ipaddress.ip_network('192.168.3.0/24').hosts()]
with concurrent.futures.ThreadPoolExecutor(max_workers=128) as ex:
    for r in ex.map(chk,ips):
        if r:
            print(r); break
PY
)
    if [ -n "$ip" ]; then
      echo "$ip" > /mnt/o/agent-tmp/p60-touch-work/wifi-ip.txt
      echo "WIFI_SSH_READY $ip after $((i*10))s"
      exit 0
    fi
  fi
  sleep 10
done
echo TIMEOUT
exit 1
