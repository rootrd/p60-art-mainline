#!/bin/bash
set -e
Z=/mnt/o/agent-tmp/zig/zig-linux-x86_64-0.13.0/zig
SRC=/mnt/o/agent-tmp/plyra-mobile/tools/mobile/terminal
LIB=$SRC/vendor/libvterm
OUT=/mnt/o/agent-tmp/p60-touch-work/plyra-quantum/native/terminal
mkdir -p "$OUT"
"$Z" cc -target aarch64-linux-gnu -std=c99 -O2 -I "$LIB/include" -I "$LIB/src" \
  "$SRC/plyra_terminal.c" "$LIB"/src/*.c -lutil \
  -o "$OUT/plyra-terminal-linux-arm64"
ls -lh "$OUT/plyra-terminal-linux-arm64"
file "$OUT/plyra-terminal-linux-arm64"
readelf -d "$OUT/plyra-terminal-linux-arm64" | grep NEEDED
