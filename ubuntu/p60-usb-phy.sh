#!/bin/sh
# P60 Art: load the verified USB-only QMP combo PHY path without DRM/AUX.
# The modules are stored compressed in /opt/p60usb/modules to keep the
# near-full root filesystem small, and expanded into /run (tmpfs) at boot.
set -u
export PATH=/sbin:/usr/sbin:/bin:/usr/bin:/usr/local/sbin:/usr/local/bin
LOG=/var/log/p60-usb-phy.log
MODDIR=/opt/p60usb/modules
RUNDIR=/run/p60usb

log() { printf '%s p60-usb-phy: %s\n' "$(date -Is 2>/dev/null || date)" "$*"; }
exec >>"$LOG" 2>&1
log "begin"

mkdir -p "$RUNDIR" || { log "cannot create $RUNDIR"; exit 1; }

loaded() { grep -q "^$1 " /proc/modules 2>/dev/null; }
drm_loaded() {
    grep -Eq '^(drm|drm_kms_helper|aux_bridge|drm_mipi_dsi)[[:space:]]' /proc/modules 2>/dev/null
}

if drm_loaded; then
    log "DRM/AUX module already loaded; refusing USB-only path"
    exit 1
fi

load_one() {
    name=$1
    kind=$2
    if loaded "$name"; then
        log "already loaded $name"
        return 0
    fi
    src=$MODDIR/$kind.ko.gz
    dst=$RUNDIR/$kind.ko
    if [ ! -r "$src" ]; then
        log "missing $src"
        return 1
    fi
    if ! gzip -dc "$src" > "$dst"; then
        log "decompress failed $src"
        return 1
    fi
    chmod 600 "$dst"
    if ! insmod "$dst"; then
        log "insmod failed $name"
        return 1
    fi
    log "loaded $name"
}

load_one typec typec || exit 1
load_one phy_qcom_qmp_usbc phy-qcom-qmp-usbc || exit 1
load_one phy_qcom_qmp_combo phy-qcom-qmp-combo || exit 1

if drm_loaded; then
    log "DRM/AUX unexpectedly loaded; refusing to continue"
    exit 1
fi

i=0
UDC=
while [ "$i" -lt 30 ]; do
    UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1)
    [ -n "$UDC" ] && break
    i=$((i + 1))
    sleep 1
done

if [ -z "$UDC" ]; then
    log "no UDC after 30s"
    exit 1
fi
log "UDC=$UDC ready"
exit 0
