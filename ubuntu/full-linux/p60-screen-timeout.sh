#!/bin/sh
# P60: blank/DPMS off screen after 60 seconds of input idle (XFCE fallback).
export DISPLAY=${DISPLAY:-:0}
xset s 60 60
xset +dpms
xset dpms 60 60 60
