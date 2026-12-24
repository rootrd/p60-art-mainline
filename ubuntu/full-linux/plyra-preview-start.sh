#!/bin/sh
# Launch Plyra Mobile preview as user p60 inside the Phosh Wayland session.
# Prefer the --quantum build (AetherLang native wallpapers) when present.
export XDG_RUNTIME_DIR=/run/user/1000
export WAYLAND_DISPLAY=wayland-0
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
export GODOT=/data/tools/godot/Godot_v4.8-stable_linux.arm64
export LANG=zh_CN.UTF-8
if [ -x /data/plyra-mobile/build/preview-quantum/start-mobile ]; then
    cd /data/plyra-mobile/build/preview-quantum || exit 1
else
    cd /data/plyra-mobile/build/preview || exit 1
fi
exec ./start-mobile "$@"
