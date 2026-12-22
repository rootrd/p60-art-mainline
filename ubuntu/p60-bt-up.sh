#!/bin/sh
# P60 Art WCN6855 Bluetooth bring-up using the verified UART@894000 path.
# Independent of DRM/display; p60-wifi provides WCN power/pwrseq state.
set -u
export PATH=/sbin:/usr/sbin:/bin:/usr/bin:/usr/local/sbin:/usr/local/bin
LOG=/var/log/p60-bt-up.log
BT=/opt/p60bt

log() { printf '%s p60-bt: %s\n' "$(date -Is 2>/dev/null || date)" "$*"; }
exec >>"$LOG" 2>&1
log "begin"

loaded() { grep -q "^$1 " /proc/modules 2>/dev/null; }
load() {
    name=$1
    path=$2
    if loaded "$name"; then
        log "already loaded $name"
        return 0
    fi
    if [ ! -r "$path" ]; then
        log "missing $path"
        return 1
    fi
    insmod "$path" || {
        if loaded "$name"; then
            log "loaded $name (race)"
            return 0
        fi
        log "FAILED insmod $name ($path)"
        return 1
    }
    log "loaded $name"
}

# WCN pwrseq must be present before hci_uart probes.
i=0
while [ "$i" -lt 30 ]; do
    loaded pwrseq_core && loaded pwrseq_qcom_wcn && break
    i=$((i + 1))
    sleep 1
done
if ! loaded pwrseq_core || ! loaded pwrseq_qcom_wcn; then
    log "WCN pwrseq modules not ready"
    exit 1
fi

# Load protocol modules first, but not hci_uart: apply overlays before serdev binds.
load ecc "$BT/ecc.ko" || exit 1
load ecdh_generic "$BT/ecdh_generic.ko" || exit 1
load bluetooth "$BT/bluetooth.ko" || exit 1
load btqca "$BT/btqca.ko" || exit 1
load btbcm "$BT/btbcm.ko" || exit 1

# Verified overlay: enable existing serial@894000 (UART20), max-speed 3.2M.
load p60btovl "$BT/p60btovl.ko" || exit 1
sleep 1
if [ ! -e /sys/bus/platform/devices/894000.serial ]; then
    log "894000.serial device missing after overlay"
    exit 1
fi

# Alias overlay is optional for hci0 operation; apply the Bluetooth address
# overlay before hci_uart probes so hci0 picks up local-bd-address.
load p60btaddr "$BT/p60btaddr.ko" || log "warning: p60btaddr load failed"

# Now let hci_uart bind once, after alias/local-bd-address are present.
load hci_uart "$BT/hci_uart.ko" || exit 1

i=0
while [ "$i" -lt 20 ]; do
    [ -e /sys/class/bluetooth/hci0 ] && break
    i=$((i + 1))
    sleep 1
done
if [ ! -e /sys/class/bluetooth/hci0 ]; then
    log "hci0 did not appear"
    exit 1
fi
sleep 2

if [ -r /usr/local/sbin/p60-hci-up.py ]; then
    if python3 /usr/local/sbin/p60-hci-up.py >>"$LOG" 2>&1; then
        log "hci0 powered"
    else
        log "warning: p60-hci-up.py failed"
    fi
fi

if [ ! -e /sys/class/bluetooth/hci0 ]; then
    log "hci0 disappeared"
    exit 1
fi
log "success: hci0 present"
exit 0
