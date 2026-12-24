#!/bin/bash
set -e
Z=/mnt/o/agent-tmp/zig/zig-linux-x86_64-0.13.0/zig
W=/mnt/o/agent-tmp/p60-touch-work/plyra-quantum
R=/mnt/o/agent-tmp/plyra-mobile
chmod +x "$Z"
mkdir -p "$W/native"
echo "=== libplyra_veil.so ==="
"$Z" cc -target aarch64-linux-gnu -shared -fPIC -std=c11 -O2 -I "$W/src" \
  "$R/prototypes/mobile-shell/native/field/godot_bridge.c" "$W/src/veil.o" -lm \
  -o "$W/native/libplyra_veil.so"
echo "=== libaether_veil.so ==="
"$Z" cc -target aarch64-linux-gnu -shared -fPIC -fvisibility=hidden -std=c11 -O2 \
  -Wl,-z,relro,-z,now,-z,noexecstack,--version-script="$R/third_party/aether-veil/plyra/exports.map" \
  -I "$W/src" -I "$R/third_party/aether-veil/plyra" \
  "$R/third_party/aether-veil/plyra/extension.c" "$R/third_party/aether-veil/plyra/av_field.c" \
  "$W/src/aether_veil.o" -lm -o "$W/native/libaether_veil.so"
ls -lh "$W/native"/*.so
file "$W/native"/*.so
sha256sum "$W/native"/*.so
readelf -h "$W/native/libplyra_veil.so" | grep -E "Class|Machine|Type"
readelf -d "$W/native/libaether_veil.so" | grep -E "NEEDED|SONAME" | head
