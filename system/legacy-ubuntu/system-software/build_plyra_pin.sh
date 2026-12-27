#!/bin/bash
set -e
Z=/mnt/o/agent-tmp/zig/zig-linux-x86_64-0.13.0/zig
W=/mnt/o/agent-tmp/p60-touch-work/plyra-quantum/native
mkdir -p "$W"
"$Z" cc -target aarch64-linux-gnu /mnt/o/agent-tmp/p60-touch-work/plyra-quantum/src/local_pin.o /mnt/o/agent-tmp/pinyin-dev/libcrypto.so.3 -o "$W/plyra-pin" 2>&1 | tail -20
ls -lh "$W/plyra-pin"
file "$W/plyra-pin"
readelf -d "$W/plyra-pin" | grep NEEDED
