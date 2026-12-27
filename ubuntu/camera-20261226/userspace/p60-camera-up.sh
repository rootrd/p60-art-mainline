#!/bin/sh
# Configure a P60 Art camera pipeline: p60-camera-up.sh [wide|main|tele|front]
KEY=${1:-wide}
case "$KEY" in
  wide)  PREFIX="imx858";          PHY="msm_csiphy2"; W=3648; H=2736;;
  main)  PREFIX="p60cam-imx789";   PHY="msm_csiphy3"; W=4000; H=3000;;
  tele)  PREFIX="p60cam-ov64b";    PHY="msm_csiphy0"; W=4000; H=3000;;
  front) PREFIX="p60cam-imx688";   PHY="msm_csiphy4"; W=4160; H=3120;;
  *) echo "usage: $0 wide|main|tele|front" >&2; exit 1;;
esac
M="media-ctl -d /dev/media0"
LINE=$($M -p 2>/dev/null | grep "entity .*: $PREFIX " | head -1)
E_RAW=$(echo "$LINE" | sed 's/.*: //; s/ (.*//')
if [ -z "$E_RAW" ]; then
  echo "camera sensor '$PREFIX' not found (is p60cam loaded?)" >&2
  exit 1
fi
ENT="\"$E_RAW\""
PHYQ="\"$PHY\""
$M -r
$M -l "$ENT:0->$PHYQ:0[1]" >/dev/null 2>&1 || { echo "link sensor->phy failed" >&2; exit 1; }
$M -l "$PHYQ:1->\"msm_csid0\":0[1]" >/dev/null 2>&1 || { echo "link phy->csid failed" >&2; exit 1; }
$M -l "\"msm_csid0\":1->\"msm_vfe0_rdi0\":0[1]" >/dev/null 2>&1 || { echo "link csid->vfe failed" >&2; exit 1; }
$M -l "\"msm_vfe0_rdi0\":1->\"msm_vfe0_video0\":0[1]" >/dev/null 2>&1 || true
FMT="SBGGR10_1X10/${W}x${H}"
for pad in "$ENT:0" "$PHYQ:0" "$PHYQ:1" '"msm_csid0":0' '"msm_csid0":1' '"msm_vfe0_rdi0":0' '"msm_vfe0_rdi0":1'; do
  $M -V "$pad[fmt:$FMT]" >/dev/null 2>&1 || true
done
exit 0
