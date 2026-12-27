#!/bin/sh
# Keep USB SDP charging input limit at 500mA after hotplug / PMIC reset.
A=/sys/class/power_supply/qcom-battmgr-usb
[ -e "$A/input_current_limit" ] || exit 0
[ "$(cat "$A/online" 2>/dev/null)" = "1" ] || exit 0
cur=$(cat "$A/input_current_limit" 2>/dev/null || echo 0)
if [ "$cur" -lt 500000 ] 2>/dev/null; then
  echo 500000 > "$A/input_current_limit" 2>/dev/null || true
fi
exit 0
