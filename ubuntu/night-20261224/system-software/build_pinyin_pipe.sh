#!/bin/bash
set -e
Z=/mnt/o/agent-tmp/zig/zig-linux-x86_64-0.13.0/zig
D=/mnt/o/agent-tmp/pinyin-dev
"$Z" cc -target aarch64-linux-gnu -O2 "$D/pinyin_pipe.c" "$D/libpinyin.so.15.0.0" -o "$D/pinyin_pipe" 2>&1 | tail -20
ls -lh "$D/pinyin_pipe"
readelf -d "$D/pinyin_pipe" | grep NEEDED
