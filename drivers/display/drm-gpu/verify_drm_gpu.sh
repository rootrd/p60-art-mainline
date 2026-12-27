#!/bin/sh
# P60 GPU+DRM cold-boot acceptance snapshot (run as root on device).
echo "=== date/uptime ==="
date; cat /proc/uptime; uname -r
echo "=== services ==="
for s in p60-display-up lightdm p60-wifi p60-bt-up p60-usb-phy p60-usb-gadget p60-slpi-up p60-touch p60-audio-up bluetooth; do
    printf '%-22s %s\n' "$s" "$(systemctl is-active "$s" 2>/dev/null)"
done
echo "=== p60-display-up unit ==="
systemctl show p60-display-up -p ActiveState -p SubState -p ExecMainStartTimestamp -p ActiveEnterTimestamp
echo "=== /dev/dri ==="
ls -l /dev/dri
echo "=== DSI-1 ==="
for f in status enabled dpms; do printf 'card0-DSI-1/%s=%s\n' "$f" "$(cat /sys/class/drm/card0-DSI-1/$f 2>&1)"; done
echo "=== xrandr ==="
XAUTHORITY=/home/p60/.Xauthority DISPLAY=:0 xrandr 2>&1 | head -10
echo "=== Xorg glamor ==="
grep -E "using drv|glamor X acceleration|glamor initialized|Modeline.*1220x2700|Output DSI-1 connected" /var/log/Xorg.0.log | head -10
echo "=== GPU debugfs ==="
grep -E "gpu-initialized|revision|Status" /sys/kernel/debug/dri/0/gpu | head -8
cat /sys/kernel/debug/dri/0/clients 2>&1
echo "=== GPU IRQs ==="
grep -E "gpu-irq|gmu|msm_mdss" /proc/interrupts
echo "=== modules ==="
grep -E "^(msm|panel_p60_mna_c07|adreno|p60failsafe|p60dispfix|p60gpuovl|p60nomodeset) " /proc/modules || true
echo "=== dmesg GPU/DRM ==="
dmesg | grep -E "adreno|gmu|msm_dpu|msm_dsi|Initialized msm|msmdrmfb|DSI|dpu hardware" | tail -25
echo "=== network ==="
ip -4 -br addr show usb0
ip -4 -br addr show wlp1s0
echo "=== display logs ==="
cat /root/drm_full_up.log
echo "=== rootfs ==="
df -h / | tail -1
echo "=== xorg/desktop procs ==="
ps -eo comm | grep -E "^(Xorg|xfce4-session|xfwm4|xfdesktop)$" | sort | uniq -c
echo "=== EGL/freedreno ==="
python3 /root/p60displaytry/egl_probe.py 2>&1 | grep -E "EGL version|EGL vendor|GL_|EGL_PROBE_OK|failed|not present"
echo "=== VERIFY_DONE ==="
