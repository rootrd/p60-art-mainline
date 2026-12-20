#!/bin/sh
# wait for p60thp to appear in X, then apply calibrated CTM (1:1 in the center rect)
export DISPLAY=:0
export XAUTHORITY=/var/run/lightdm/root/:0
i=0
while [ $i -lt 240 ]; do
  if xinput list 2>/dev/null | grep -q p60thp; then break; fi
  i=$((i+1)); sleep 1
done
sleep 1
xinput set-prop p60thp 'Coordinate Transformation Matrix' 0 0.75410 0.06909 1.01961 0 -0.10131 0 0 1
echo "p60-touch-cal: set CTM (waited $i s)"
