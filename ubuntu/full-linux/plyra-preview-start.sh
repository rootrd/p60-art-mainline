#!/bin/sh
# Launch Plyra Mobile preview as user p60 inside the Phosh Wayland session.
# Prefer the full offline build: --quantum + terminal PTY helper + local PIN.
export XDG_RUNTIME_DIR=/run/user/1000
export WAYLAND_DISPLAY=wayland-0
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
export GODOT=/data/tools/godot/Godot_v4.8-stable_linux.arm64
export LANG=zh_CN.UTF-8
for d in preview-quantum-full preview-quantum-term preview-quantum preview; do
    if [ -x "/data/plyra-mobile/build/$d/start-mobile" ]; then
        cd "/data/plyra-mobile/build/$d" || exit 1
        exec ./start-mobile "$@"
    fi
done
cd /data/plyra-mobile/build/preview || exit 1
exec ./start-mobile "$@"
