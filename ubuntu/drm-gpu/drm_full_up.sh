#!/bin/sh
# P60 GPU+KMS bring-up: enable GPU/GMU overlay BEFORE msm binds DRM master.
set -u
R=$(uname -r)
M=/lib/modules.off/$R/extra/p60drm
D=/root/p60displaytry
LOG=/root/drm_full_up.log
exec >"$LOG" 2>&1
log() { echo "$(date -Is 2>/dev/null || date) $*"; }
log "begin"

# Already up?
if [ -e /dev/dri/card0 ] && grep -q '^msm ' /proc/modules; then
    log "msm already loaded"
    exit 0
fi

mkdir -p "$D/xorgbak"
if [ -f /etc/X11/xorg.conf.d/20-p60-fbdev.conf ]; then
    mv /etc/X11/xorg.conf.d/20-p60-fbdev.conf "$D/xorgbak/20-p60-fbdev.conf"
fi

# Stop Xorg while fbdev is active; avoid fbdev->modeset hotplug race.
systemctl stop lightdm || true
sleep 2

# Failsafe: auto reboot if bring-up hangs (disarmed at end).
insmod "$D/p60failsafe.ko" seconds=90 && log "failsafe armed 90s"

# 1) Load DRM dependency modules first (clock/power providers ready for SMMU/GPU).
for m in backlight drm_mipi_dsi drm drm_exec drm_gpuvm gpu-sched drm_kms_helper \
         drm_client_lib mdt_loader ocmem ubwc_config llcc-qcom cec \
         drm_display_helper drm_dp_aux_bus dispcc-sm8450 gpucc-sm8450; do
    if grep -q "^$m " /proc/modules; then
        continue
    fi
    insmod "$M/$m.ko" || log "insmod $m failed"
done

# 2) GPU/GMU overlay FIRST so GPU is available in component match.
if [ ! -e /sys/bus/platform/devices/3d00000.gpu ]; then
    insmod "$D/p60gpuovl.ko" || log "p60gpuovl failed"
fi
sleep 1

# 3) Clear nomodeset + display/SMMU overlay with dynamic phandle fixups.
ADDR=$(awk '$3=="video_nomodeset"{print $1; exit}' /proc/kallsyms)
[ -n "$ADDR" ] && insmod "$D/p60nomodeset.ko" addr=0x$ADDR
insmod "$D/p60dispfix.ko" || log "p60dispfix failed"
sleep 1

# 4) Historical verified msm.ko (md5 e5ea0fc6..., supports P60 DSC/CPHY + Adreno/GMU).
if ! grep -q '^msm ' /proc/modules; then
    insmod "$D/msm.spp2.ko" || log "msm load failed"
fi
sleep 2

# 5) Panel driver triggers DSI component attach -> DRM master bind (display + GPU).
if ! grep -q '^panel_p60_mna_c07 ' /proc/modules; then
    insmod "$M/panel-p60-mna-c07.ko" || log "panel load failed"
fi
sleep 3

# 6) Start Xorg fresh with modesetting and verify.
systemctl start lightdm || log "lightdm start failed"
sleep 4

if [ -e /sys/class/drm/card0-DSI-1/enabled ]; then
    log "DSI enabled=$(cat /sys/class/drm/card0-DSI-1/enabled) dpms=$(cat /sys/class/drm/card0-DSI-1/dpms)"
fi
log "dri: $(ls /dev/dri 2>/dev/null | tr '\n' ' ')"
log "modules: $(grep -E '^(msm|panel_p60_mna_c07|adreno) ' /proc/modules | awk '{print $1}' | tr '\n' ' ')"
if [ -r /sys/kernel/debug/dri/0/gpu ]; then
    log "gpu: $(grep -E 'gpu-initialized|revision' /sys/kernel/debug/dri/0/gpu | tr '\n' ' ')"
fi

rmmod p60failsafe 2>/dev/null && log "failsafe disarmed"
log "done"
