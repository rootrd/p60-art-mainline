#!/bin/sh
export DISPLAY=:0
export XAUTHORITY=/var/run/lightdm/root/:0
i=0
while [ $i -lt 60 ]; do
  if xrdb -query >/dev/null 2>&1; then break; fi
  i=$((i+1)); sleep 1
done
echo 'Xft.dpi: 96' | xrdb -merge
xset s off 2>/dev/null
xset -dpms 2>/dev/null
xset dpms force on 2>/dev/null
