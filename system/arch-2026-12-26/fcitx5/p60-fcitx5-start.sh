#!/bin/sh
export XDG_RUNTIME_DIR=/run/user/1000
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
export XDG_CURRENT_DESKTOP=Denial
export LANG=zh_CN.UTF-8
i=0
while [ "$i" -lt 600 ]; do
  if [ -S "$XDG_RUNTIME_DIR/bus" ]; then
    for s in "$XDG_RUNTIME_DIR"/wayland-*; do
      [ -S "$s" ] || continue
      export WAYLAND_DISPLAY=${s##*/}
      exec /usr/bin/fcitx5
    done
  fi
  i=$((i+1))
  sleep 0.1
done
echo "p60-fcitx5: no Wayland socket or session bus" >&2
exit 1
