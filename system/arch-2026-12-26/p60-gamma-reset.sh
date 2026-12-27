#!/bin/sh
# P60 Art: reset DSI-1 CRTC GAMMA_LUT to linear identity while Denial is stopped.
# Usage (as root on device): sh p60-gamma-reset.sh
set -u
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
BIN=/tmp/p60-gamma-reset
gcc -O2 -Wall -o "$BIN" "$DIR/p60-gamma-reset.c" $(pkg-config --cflags --libs libdrm) || exit 1
systemctl stop denial.service || true
sleep 1
RC=0
"$BIN" || RC=$?
systemctl start denial.service || true
sleep 6
exit "$RC"
