#!/bin/sh
# Phosh runs on tty7 but the kernel VT stays on tty1 at boot, so logind
# keeps the p60/phosh session in state 'online' instead of 'active'.
# An inactive session breaks gsd-power brightness (Session.SetBrightness)
# and polkit allow_active checks. Activate the phosh session once it exists.
i=0
while [ $i -lt 10 ]; do
    for s in $(loginctl list-sessions --no-legend 2>/dev/null | awk '$3=="p60" && $5=="tty7" {print $1}'); do
        if loginctl activate "$s" 2>/dev/null; then
            exit 0
        fi
    done
    i=$((i+1))
    sleep 0.5
done
exit 0
