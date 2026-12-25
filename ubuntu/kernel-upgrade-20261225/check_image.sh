#!/bin/bash
cd /root/linux-7.3.11-p60
ls -l arch/arm64/boot/Image
md5sum arch/arm64/boot/Image
sha256sum arch/arm64/boot/Image
strings arch/arm64/boot/Image | grep -m2 'Linux version 7.3'
python3 - <<'PY'
from pathlib import Path
img=Path('/root/linux-7.3.11-p60/arch/arm64/boot/Image').read_bytes()
dtb=Path('/root/linux-7.3.11-p60/arch/arm64/boot/dts/qcom/sm8475-huawei-p60.dtb').read_bytes()
print('embedded_dtb_count', img.count(dtb), 'dtb_size', len(dtb))
for s in [b'Using built-in P60 DTB', b'P60RGB101010', b'p60: restoring high DRAM', b'Using built-in P60 DTB']:
    print(s.decode(), img.count(s))
PY
cp arch/arm64/boot/Image /mnt/o/agent-tmp/p60_imgs_out/Image_7.3.11_p60_test_20261225
cp arch/arm64/boot/dts/qcom/sm8475-huawei-p60.dtb /mnt/o/agent-tmp/p60_imgs_out/sm8475-huawei-p60_7.3.11_test_20261225.dtb
