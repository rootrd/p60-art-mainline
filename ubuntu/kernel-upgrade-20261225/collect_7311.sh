#!/bin/bash
set -e
cd /root/linux-7.3.11-p60
echo "=== Image ==="; ls -l arch/arm64/boot/Image; sha256sum arch/arm64/boot/Image
echo "=== key modules ==="
for m in drivers/gpu/drm/msm/msm.ko drivers/gpu/drm/drm.ko drivers/gpu/drm/panel/panel-p60-mna-c07.ko drivers/power/supply/qcom_battmgr.ko drivers/clk/qcom/dispcc-sm8450.ko sound/soc/qcom/qdsp6/snd-q6apm.ko sound/soc/qcom/qdsp6/q6apm-dai.ko net/qrtr/qrtr.ko; do
  if [ -f "$m" ]; then echo "$(ls -l $m | awk '{print $5, $9}') vermagic=$(modinfo -F vermagic $m 2>/dev/null)"; else echo "MISSING $m"; fi
done
echo "=== module count ==="; find . -name '*.ko' | wc -l
echo "=== patch regen ==="
bash /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/make_patch.sh
