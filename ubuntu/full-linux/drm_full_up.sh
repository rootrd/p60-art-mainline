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
if [ -f "${D}/skip_display_up" ]; then
    log "skip_display_up marker present; exiting"
    exit 0
fi
# Optional pre-msm (bootloader) register snapshot for comparison.
if [ -f "$D/early_dump.py" ]; then
    python3 "$D/early_dump.py" "$D/early_regs.txt" || true
fi

# Already up?
if [ -e /dev/dri/card0 ] && grep -q '^msm ' /proc/modules; then
    log "msm already loaded"
    exit 0
fi

mkdir -p "$D/xorgbak"
if [ -f /etc/X11/xorg.conf.d/20-p60-fbdev.conf ]; then
    mv /etc/X11/xorg.conf.d/20-p60-fbdev.conf "$D/xorgbak/20-p60-fbdev.conf"
fi

# Stop Xorg/Phosh while fbdev is active; avoid fbdev->modeset hotplug race.
systemctl stop lightdm || true
systemctl stop phosh.service 2>/dev/null || true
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

# 4) msm.ko: prefer experimental/fixed candidate if present, else historical verified msm.spp2.ko.
if ! grep -q '^msm ' /proc/modules; then
    MSM="$D/msm.spp2.ko"
    [ -f "$D/msm.fixed.ko" ] && MSM="$D/msm.fixed.ko"
    MSM_EXTRA=""
    [ -f "$D/msm.params" ] && MSM_EXTRA=$(cat "$D/msm.params")
    log "loading msm from $MSM params=[$MSM_EXTRA]"
    insmod "$MSM" $MSM_EXTRA || log "msm load failed"
fi
sleep 2

# 5) Panel driver triggers DSI component attach -> DRM master bind (display + GPU).
if ! grep -q '^panel_p60_mna_c07 ' /proc/modules; then
    PANEL="$M/panel-p60-mna-c07.ko"
    [ -f "$D/panel-p60-lanes2.ko" ] && PANEL="$D/panel-p60-lanes2.ko"
    [ -f "$D/panel-p60-v41.ko" ] && PANEL="$D/panel-p60-v41.ko"
    log "loading panel from $PANEL"
    insmod "$PANEL" || log "panel load failed"
fi
sleep 3

# 6) Start the configured UI (Phosh mobile shell if enabled, else XFCE/Xorg).
if systemctl is-enabled --quiet phosh.service 2>/dev/null; then
    log "starting phosh.service (mobile UI)"
    systemctl --no-block start phosh.service || log "phosh start failed"
else
    systemctl start lightdm || log "lightdm start failed"
fi
sleep 6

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
