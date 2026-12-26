#!/bin/sh
# Configure the IMX858 -> CSIPHY2 -> CSID0 -> VFE0 RDI0 media pipeline.
media-ctl -d /dev/media0 -r >/dev/null 2>&1
M='media-ctl -d /dev/media0'
S=$($M -p 2>/dev/null | grep -o '"imx858 [^"]*"' | head -1)
[ -n "$S" ] || { echo "imx858 sensor subdev not found" >&2; exit 1; }
$M -l '"msm_csiphy2":1->"msm_csid0":0[1]' >/dev/null 2>&1
$M -l '"msm_csid0":1->"msm_vfe0_rdi0":0[1]' >/dev/null 2>&1
for pad in "$S:0" '"msm_csiphy2":0' '"msm_csiphy2":1' '"msm_csid0":0' '"msm_csid0":1' '"msm_vfe0_rdi0":0' '"msm_vfe0_rdi0":1'; do
  $M -V "$pad[fmt:SBGGR10_1X10/3648x2736]" >/dev/null 2>&1 || true
done
