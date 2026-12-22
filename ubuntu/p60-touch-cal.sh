#!/bin/sh
# wait for p60thp to appear in X, then set identity CTM
# v46 driver reports final screen coordinates directly (raw grid 40x18).
export DISPLAY=:0
export XAUTHORITY=/var/run/lightdm/root/:0
i=0
while [ $i -lt 240 ]; do
  if xinput list 2>/dev/null | grep -q p60thp; then break; fi
  i=$((i+1)); sleep 1
done
sleep 1
xinput set-prop p60thp 'Coordinate Transformation Matrix' 1 0 0 0 1 0 0 0 1
echo "p60-touch-cal: set identity CTM (waited $i s)"
