#!/bin/sh
# Phosh runs on tty7 but the kernel VT stays on tty1 at boot, so logind
# keeps the p60/phosh session in state 'online' instead of 'active'.
# An inactive session breaks gsd-power brightness (Session.SetBrightness)
# and polkit allow_active checks.
#
# Wait for the Phosh shell and Wayland socket before activating: calling
# loginctl activate from phosh.service's ExecStartPost raced session setup
# and made phoc exit with SIGHUP during cold boot.
#
# Cold-boot race: phoc can run its first atomic commit while the session is
# still inactive; the commit fails ("connector DSI-1: Atomic commit failed")
# and phoc does not retry, leaving the panel on the fbcon framebuffer even
# though Phosh reports ready.  After activating the session, verify that phoc
# owns an active DRM plane; if not, restart phosh.service once now that VT7 is
# active (the second start commits correctly) and activate the new session.

HEALTH=/sys/kernel/debug/dri/0/state

log() { echo "p60-phosh-activate: $*"; }

wait_phosh() {
    i=0
    while [ $i -lt 60 ]; do
        if pgrep -u 1000 -x phosh >/dev/null 2>&1 && [ -S /run/user/1000/wayland-0 ]; then
            return 0
        fi
        i=$((i+1))
        sleep 0.5
    done
    return 1
}

activate_session() {
    for s in $(loginctl list-sessions --no-legend 2>/dev/null | awk '$3=="p60" && $5=="tty7" {print $1}'); do
        if [ "$(loginctl show-session "$s" -p Active --value 2>/dev/null)" = "yes" ]; then
            return 0
        fi
        loginctl activate "$s" 2>/dev/null && return 0
    done
    return 1
}

phoc_healthy() {
    # Make sure debugfs is readable when called very early at boot.
    if ! grep -q ' /sys/kernel/debug ' /proc/mounts 2>/dev/null; then
        mount -t debugfs debugfs /sys/kernel/debug 2>/dev/null || true
    fi
    i=0
    while [ $i -lt 6 ]; do
        if grep -q 'allocated by = phoc' "$HEALTH" 2>/dev/null; then
            return 0
        fi
        i=$((i+1))
        sleep 0.5
    done
    return 1
}

attempt=0
while [ $attempt -lt 2 ]; do
    if wait_phosh; then
        # Preserve the original 2s settle time before loginctl activate to
        # avoid racing session setup / SIGHUP of phoc.
        sleep 2
        if ! activate_session; then
            attempt=$((attempt+1))
            sleep 0.5
            continue
        fi
        # Give phoc time to commit its first frame after activation.
        sleep 2
        if phoc_healthy; then
            exit 0
        fi
        log "phoc did not commit a plane (attempt $attempt); restarting phosh.service"
    fi
    if [ $attempt -eq 0 ]; then
        systemctl restart phosh.service 2>/dev/null || true
        sleep 1
    fi
    attempt=$((attempt+1))
done
log "phoc health check failed after retry; leaving session as-is"
exit 0
