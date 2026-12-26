#!/bin/sh
# Build the GTK3 camera viewer/snapshot tool on P60 Art (needs gtk+-3.0 dev).
set -e
cd "$(dirname "$0")"
gcc -O2 -Wall -o p60-camera p60-camera.c $(pkg-config --cflags --libs gtk+-3.0) -lm
chmod 755 p60-camera
ls -l p60-camera
