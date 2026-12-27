#!/bin/sh
# P60 persistent USB composite gadget (RNDIS first, ACM second).
# Installed while the p60wait-labelled rootfs was booted to v35 initramfs.
# On cold boot this creates the same gadget that setup_v34.sh previously
# created only in initramfs service. RNDIS must precede ACM on this host.
set -u
export PATH=/sbin:/usr/sbin:/bin:/usr/bin:/usr/local/sbin:/usr/local/bin
G=/sys/kernel/config/usb_gadget/p60
log() { echo "p60-usb-gadget: $*"; }

log "starting (uptime $(cut -d. -f1 /proc/uptime)s)"
if ! grep -qs ' /sys/kernel/config ' /proc/mounts; then
  mkdir -p /sys/kernel/config
  mount -t configfs none /sys/kernel/config || { log 'configfs mount failed'; exit 1; }
fi

UDC=''
i=0
while [ $i -lt 60 ]; do
  UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1)
  [ -n "$UDC" ] && break
  i=$((i+1)); sleep 1
done
if [ -z "$UDC" ]; then log 'no UDC after 60s'; exit 1; fi
log "UDC=$UDC"

if [ ! -d "$G" ]; then
  log 'creating configfs gadget p60'
  mkdir -p "$G"
  echo 0x1d6b > "$G/idVendor"
  echo 0x0106 > "$G/idProduct"
  echo 0xef > "$G/bDeviceClass"
  echo 0x02 > "$G/bDeviceSubClass"
  echo 0x01 > "$G/bDeviceProtocol"
  mkdir -p "$G/strings/0x409"
  echo 6000000001 > "$G/strings/0x409/serialnumber"
  echo P60 > "$G/strings/0x409/manufacturer"
  echo P60-Mainline > "$G/strings/0x409/product"
  mkdir -p "$G/configs/c.1/strings/0x409"
  echo 500 > "$G/configs/c.1/MaxPower"
  echo 'ACM+RNDIS' > "$G/configs/c.1/strings/0x409/configuration"
  mkdir -p "$G/functions/acm.usb0" "$G/functions/rndis.usb0"
  mkdir -p "$G/functions/rndis.usb0/os_desc/interface.rndis"
  echo RNDIS > "$G/functions/rndis.usb0/os_desc/interface.rndis/compatible_id"
  echo 5162001 > "$G/functions/rndis.usb0/os_desc/interface.rndis/sub_compatible_id"
  echo 02:11:22:33:44:55 > "$G/functions/rndis.usb0/dev_addr"
  echo 02:11:22:33:44:56 > "$G/functions/rndis.usb0/host_addr"
  ln -s "$G/functions/rndis.usb0" "$G/configs/c.1/rndis.usb0"
  ln -s "$G/functions/acm.usb0" "$G/configs/c.1/acm.usb0"
  echo 1 > "$G/os_desc/use"
  echo 0xcd > "$G/os_desc/b_vendor_code"
  echo MSFT100 > "$G/os_desc/qw_sign"
  ln -s "$G/configs/c.1" "$G/os_desc/c.1"
else
  log 'configfs gadget p60 already exists; reusing it'
fi

current=$(cat "$G/UDC" 2>/dev/null || true)
if [ -z "$current" ]; then
  echo "$UDC" > "$G/UDC" || { log 'UDC bind failed'; exit 1; }
  log "bound UDC=$UDC"
else
  log "already bound to $current"
fi

i=0
while [ ! -d /sys/class/net/usb0 ] && [ $i -lt 20 ]; do sleep 1; i=$((i+1)); done
if [ ! -d /sys/class/net/usb0 ]; then log 'usb0 missing after 20s'; exit 1; fi
ip link set usb0 up
if ! ip -4 addr show usb0 | grep -q '192.168.42.1/24'; then
  ip addr add 192.168.42.1/24 dev usb0
fi
log "ready: $(ip -4 addr show usb0 | grep 'inet ' | head -1) state=$(cat /sys/class/udc/$UDC/state 2>/dev/null)"
exit 0
