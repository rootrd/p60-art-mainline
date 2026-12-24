#!/bin/sh
# Launch Plyra Mobile preview as user p60 inside the Phosh Wayland session.
export XDG_RUNTIME_DIR=/run/user/1000
export WAYLAND_DISPLAY=wayland-0
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
export GODOT=/data/tools/godot/Godot_v4.8-stable_linux.arm64
export LANG=zh_CN.UTF-8
cd /data/plyra-mobile/build/preview || exit 1
exec ./start-mobile
