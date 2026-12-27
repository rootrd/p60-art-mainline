#!/bin/sh
# Build the latest linux-msm/tqftpserv (with TFTP seek/rsize support) on the device.
# Device prerequisites: gcc make, libqrtr.so.1, lzma.h/zstd.h (already installed).
set -e
gcc -O2 -D_GNU_SOURCE -DHAVE_XZ -DHAVE_ZSTD -I. \
  -o tqftpserv-aarch64 tqftpserv.c translate.c xz-decompress.c zstd-decompress.c \
  /usr/lib/libqrtr.so.1 -llzma -lzstd
