#!/system/bin/sh
# Kernel lacks CONFIG_IP_MULTIPLE_TABLES; netd cannot add default route.
for i in $(seq 1 120); do
  ip -4 addr show eth0 2>/dev/null | grep -q 'inet ' && break
  sleep 1
done
ip route show 2>/dev/null | grep -q '^default ' || ip route add default via 192.168.240.1 dev eth0 2>/dev/null
exit 0
