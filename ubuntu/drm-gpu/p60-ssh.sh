#!/bin/bash
# P60 dual-channel SSH: try USB first, then cached WiFi address, then full 192.168.3.0/24 scan.
# For stdin scripts use: P60_STDIN=/path/file p60-ssh.sh "bash -s"
export SSH_ASKPASS=/mnt/o/agent-tmp/p60_workspace/v39/p60_askpass.sh
export SSH_ASKPASS_REQUIRE=force
export DISPLAY=:0
OPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=3 -o LogLevel=ERROR"
BASE=/mnt/o/agent-tmp/p60-touch-work
ORIG_ARGS=("$@")
STDIN=/dev/null
[ -n "${P60_STDIN:-}" ] && STDIN="$P60_STDIN"
[ -n "${P60_USE_STDIN:-}" ] && STDIN=""

run_host() {
  local h="$1"
  local is_wifi="$2"
  if [ -n "$STDIN" ]; then
    timeout 120 ssh $OPTS root@"$h" "${ORIG_ARGS[@]}" < "$STDIN"
  else
    timeout 120 ssh $OPTS root@"$h" "${ORIG_ARGS[@]}"
  fi
  local rc=$?
  if [ $rc -eq 0 ] && [ "$is_wifi" = "1" ]; then
    echo "$h" > "$BASE/wifi-ip.txt"
  fi
  return $rc
}

try_host() {
  local h="$1"; local is_wifi="$2"
  run_host "$h" "$is_wifi"
  local rc=$?
  if [ $rc -eq 0 ]; then exit 0; fi
  # 255=connection/auth failure, 124=timeout; otherwise command failed -> stop
  if [ $rc -ne 255 ] && [ $rc -ne 124 ]; then exit $rc; fi
  return $rc
}

HOSTS=(192.168.42.1)
if [ -f "$BASE/wifi-ip.txt" ]; then
  W="$(cat "$BASE/wifi-ip.txt" 2>/dev/null | tr -d '[:space:]')"
  [ -n "$W" ] && HOSTS+=("$W")
fi
for h in "${HOSTS[@]}"; do
  if [ "$h" = "192.168.42.1" ]; then isw=0; else isw=1; fi
  try_host "$h" "$isw" || true
done

# Full-subnet scan fallback (DHCP address may change every reboot).
CANDS=$(python3 - <<'PY'
import socket, concurrent.futures, ipaddress
def chk(ip):
    s=socket.socket(); s.settimeout(0.25)
    try:
        if s.connect_ex((ip,22))==0: return ip
    except Exception: pass
    finally: s.close()
    return None
ips=[str(ip) for ip in ipaddress.ip_network('192.168.3.0/24').hosts()]
out=[]
with concurrent.futures.ThreadPoolExecutor(max_workers=128) as ex:
    for r in ex.map(chk,ips):
        if r: out.append(r)
print(' '.join(out))
PY
)
for h in $CANDS; do
  # skip cached one already tried
  [ -f "$BASE/wifi-ip.txt" ] && [ "$h" = "$(cat "$BASE/wifi-ip.txt" | tr -d '[:space:]')" ] && continue
  try_host "$h" 1 || true
done
exit 255
