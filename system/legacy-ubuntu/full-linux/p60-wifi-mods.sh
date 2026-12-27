#!/bin/bash
# P60 Art WCN6855 WiFi boot bring-up. Run by p60-wifi.service.
set -u

MODDIR=/opt/p60wifi/modules
TOOLS=/opt/p60wifi/wifitools
B=/opt/p60wifi/bin/busybox
CONF=/opt/p60wifi/wpa_supplicant.conf
RUNDIR=/run/p60wifi
CTRL=$RUNDIR/wpa_ctrl
IFACE=wlp1s0
export LD_LIBRARY_PATH="$TOOLS/lib/aarch64-linux-gnu:$TOOLS/usr/lib/aarch64-linux-gnu"
export PATH="$TOOLS/sbin:$TOOLS/usr/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

log() { echo "p60wifi: $*"; }
loaded() { grep -q "^$(echo "$1" | tr '-' '_') " /proc/modules; }
load_mod() {
    local name="$1" file="$2"
    if loaded "$name"; then log "already loaded $name"; return 0; fi
    log "insmod $file"
    if ! insmod "$MODDIR/$file"; then
        # Another unit/udev may auto-load the module between our check and insmod.
        if loaded "$name" || [ -e "/sys/module/$(echo "$name" | tr '-' '_')" ]; then
            log "loaded concurrently $name"; return 0
        fi
        log "insmod FAILED $file"; return 1
    fi
    if ! loaded "$name"; then log "not present after insmod $name"; return 1; fi
}

mkdir -p "$CTRL" || exit 1
chmod 700 "$RUNDIR" "$CTRL" || exit 1
log "starting (uptime $(cut -d" " -f1 /proc/uptime))"

# Proven order: support -> PCIe PHY -> DT overlay -> regulator fix -> wireless core -> ath11k
for spec in \
  "pwrseq_core pwrseq-core.ko" \
  "pwrseq_qcom_wcn pwrseq-qcom-wcn.ko" \
  "pci_pwrctrl_core pci-pwrctrl-core.ko" \
  "pci_pwrctrl_pwrseq pci-pwrctrl-pwrseq.ko" \
  "phy_qcom_qmp_pcie phy-qcom-qmp-pcie.ko" \
  "p60wcnovl p60wcnovl.ko" \
  "p60wcnreg p60wcnreg.ko" \
  "rfkill rfkill.ko" \
  "libarc4 libarc4.ko" \
  "cfg80211 cfg80211.ko" \
  "mac80211 mac80211.ko" \
  "qmi_helpers qmi_helpers.ko" \
  "mhi mhi.ko" \
  "qrtr qrtr.ko" \
  "qrtr_mhi qrtr-mhi.ko" \
  "michael_mic michael_mic.ko" \
  "ath11k ath11k.ko" \
  "ath11k_pci ath11k_pci.ko"; do
  set -- $spec
  load_mod "$1" "$2" || exit 1
done

# The firmware/ath11k_pci probe is asynchronous: wait up to 45 seconds for wlp1s0.
for i in $(seq 1 45); do
  [ -e "/sys/class/net/$IFACE" ] && break
  sleep 1
done
if [ ! -e "/sys/class/net/$IFACE" ]; then
  log "wlp1s0 did not appear after 45s"
  dmesg | tail -n 60
  exit 1
fi
log "wlp1s0 exists; bringing it up"
ip link set dev "$IFACE" up || exit 1

# Make sure any rfkill switch is unblocked (soft only; never force hard block).
for f in /sys/class/rfkill/rfkill*/soft; do
  [ -e "$f" ] && echo 0 > "$f" 2>/dev/null || true
done

log "modules loaded; exiting for NetworkManager"
exit 0

if timeout 5 "$TOOLS/sbin/wpa_cli" -p "$CTRL" -i "$IFACE" ping >/dev/null 2>&1; then
  log "wpa_supplicant control interface already alive"
else
  rm -f "$RUNDIR/wpa.pid" "$RUNDIR/wpa.log"
  "$TOOLS/sbin/wpa_supplicant" -B -i "$IFACE" -c "$CONF" -D nl80211 -C "$CTRL" -P "$RUNDIR/wpa.pid" -f "$RUNDIR/wpa.log"
  rc=$?
  log "wpa_supplicant -B rc=$rc"
  [ "$rc" -eq 0 ] || exit 1
fi

state=""
for i in $(seq 1 45); do
  state=$(timeout 5 "$TOOLS/sbin/wpa_cli" -p "$CTRL" -i "$IFACE" status 2>/dev/null | sed -n "s/^wpa_state=//p" | head -n 1)
  [ "$state" = "COMPLETED" ] && break
  sleep 1
done
if [ "$state" != "COMPLETED" ]; then
  log "association not completed (last state: ${state:-unknown})"
  tail -n 50 "$RUNDIR/wpa.log" 2>/dev/null
  exit 1
fi
# P60 debug: 25s after association, persist ip/route state and fallback static if no address
( sleep 25; { echo "=== IPSTATE $(date)"; ip -4 addr show dev wlp1s0; ip -4 route show; } >> /root/wifi_dhcp_events.log 2>&1;   if ! ip -4 addr show dev wlp1s0 | grep -q "inet "; then ip -4 addr add 192.168.3.150/24 dev wlp1s0; ip -4 route replace default via 192.168.3.1 dev wlp1s0; echo "FALLBACK set 192.168.3.150" >> /root/wifi_dhcp_events.log; fi ) &
log "associated; starting foreground udhcpc (renews lease)"
exec "$B" udhcpc -f -i "$IFACE" -s /opt/p60wifi/dhcp.script -t 20 -T 3
