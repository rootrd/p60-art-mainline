#!/bin/bash
# Build on WSL p60build; no aarch64 libc sysroot needed (freestanding shim).
set -e
clang-18 --target=aarch64-linux-gnu -fuse-ld=lld -O2 -fPIC -fno-stack-protector \
  -nostdlib -shared -Wl,-soname,p60-storage-shim.so \
  -o p60-storage-shim.so p60_storage_shim.c
