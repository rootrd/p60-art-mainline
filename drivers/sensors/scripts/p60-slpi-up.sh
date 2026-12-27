#!/bin/sh
# P60 Art SLPI/SSC sensor core bring-up.
# Loads the SLPI remoteproc overlay, FastRPC, and runs hexagonrpcd to serve
# the P60 vendor + ODM sensor configuration to the SLPI firmware.
set -u
export PATH=/sbin:/usr/sbin:/bin:/usr/bin:/usr/local/sbin:/usr/local/bin
LOG=/var/log/p60-slpi-up.log
MODDIR=/opt/p60slpi/modules
BIN=/opt/p60slpi/bin/hexagonrpcd
ROOT=/opt/p60sensors

log() { printf '%s p60-slpi: %s\n' "$(date -Is 2>/dev/null || date)" "$*"; }
exec >>"$LOG" 2>&1
log "begin"

loaded() { grep -q "^$1 " /proc/modules 2>/dev/null; }

# ADSP must already be running (p60-power-adc.service provides the shared
# q6v5/glink/PIL modules and ADSP remoteproc0).
i=0
while [ "$i" -lt 30 ]; do
    [ -r /sys/class/remoteproc/remoteproc0/state ] && \
        [ "$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null)" = running ] && break
    i=$((i + 1))
    sleep 1
done
if [ ! -r /sys/class/remoteproc/remoteproc0/state ] || \
   [ "$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null)" != running ]; then
    log "ADSP not running"
    exit 1
fi

if ! loaded p60slpiovl; then
    if [ ! -r "$MODDIR/p60slpiovl.ko" ]; then
        log "missing $MODDIR/p60slpiovl.ko"
        exit 1
    fi
    if ! insmod "$MODDIR/p60slpiovl.ko"; then
        loaded p60slpiovl || { log "failed to load p60slpiovl"; exit 1; }
    fi
    log "loaded p60slpiovl"
else
    log "already loaded p60slpiovl"
fi

i=0
while [ "$i" -lt 20 ]; do
    [ -r /sys/class/remoteproc/remoteproc1/state ] && \
        [ "$(cat /sys/class/remoteproc/remoteproc1/state 2>/dev/null)" = running ] && break
    i=$((i + 1))
    sleep 1
done
if [ ! -r /sys/class/remoteproc/remoteproc1/state ] || \
   [ "$(cat /sys/class/remoteproc/remoteproc1/state 2>/dev/null)" != running ]; then
    log "SLPI remoteproc1 not running"
    exit 1
fi

if ! loaded fastrpc; then
    if [ ! -r "$MODDIR/fastrpc.ko" ]; then
        log "missing $MODDIR/fastrpc.ko"
        exit 1
    fi
    if ! insmod "$MODDIR/fastrpc.ko"; then
        loaded fastrpc || { log "failed to load fastrpc"; exit 1; }
    fi
    log "loaded fastrpc"
else
    log "already loaded fastrpc"
fi

i=0
while [ ! -e /dev/fastrpc-sdsp ] && [ "$i" -lt 20 ]; do
    i=$((i + 1))
    sleep 1
done
if [ ! -e /dev/fastrpc-sdsp ]; then
    log "no /dev/fastrpc-sdsp"
    exit 1
fi

if [ ! -d "$ROOT/sensors/config" ] || [ ! -d "$ROOT/sensors/odm_config" ]; then
    log "sensor config root missing"
    exit 1
fi

log "starting hexagonrpcd"
exec "$BIN" -f /dev/fastrpc-sdsp -d sdsp -s -R "$ROOT"
