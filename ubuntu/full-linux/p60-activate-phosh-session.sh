#!/bin/sh
# Phosh runs on tty7 but the kernel VT stays on tty1 at boot, so logind
# keeps the p60/phosh session in state 'online' instead of 'active'.
# An inactive session breaks gsd-power brightness (Session.SetBrightness)
# and polkit allow_active checks.
#
# Wait for the Phosh shell and Wayland socket before activating: calling
# loginctl activate from phosh.service's ExecStartPost raced session setup
# and made phoc exit with SIGHUP during cold boot.
i=0
while [ $i -lt 60 ]; do
    if pgrep -u 1000 -x phosh >/dev/null 2>&1 && [ -S /run/user/1000/wayland-0 ]; then
        for s in $(loginctl list-sessions --no-legend 2>/dev/null | awk '$3=="p60" && $5=="tty7" {print $1}'); do
            if [ "$(loginctl show-session "$s" -p Active --value 2>/dev/null)" = "yes" ]; then
                exit 0
            fi
            sleep 2
            if loginctl activate "$s" 2>/dev/null; then
                exit 0
            fi
        done
    fi
    i=$((i+1))
    sleep 0.5
done
exit 0
