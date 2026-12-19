#!/bin/sh
date -u +DATE=%FT%TZ
echo UPTIME=$(cut -d" " -f1 /proc/uptime)
echo STATE=$(cat /sys/class/remoteproc/remoteproc0/state)
echo TAINT=$(cat /proc/sys/kernel/tainted)
echo RPMSG=$(ls /sys/bus/rpmsg/devices | wc -l)
echo DEFERRED=$(cat /sys/kernel/debug/devices_deferred | tr "\n" ",")
printf PCM2=; cat /proc/asound/card0/pcm2c/sub0/status; printf "\n"
printf PCM3=; cat /proc/asound/card0/pcm3c/sub0/status; printf "\n"
grep -Ew "p60q6gr|p60q6fl|p60q6sr|p60q6tp|p60q6mi|p60q6gc|p60q6rtd|p60q6poll|p60q6diag" /proc/modules || echo OWN_DIAG_NONE
echo CLOCKS
grep -E "LPASS_CLK_ID_(VA_CORE_MCLK|VA_CORE_2X_MCLK|TX_CORE_MCLK) | fsgen " /sys/kernel/debug/clk/clk_summary
echo DMESG_TAIL
dmesg | tail -35
echo WARN_TAIL
dmesg | grep -Ei "warning|oops|bug:|panic|call trace" | tail -10
