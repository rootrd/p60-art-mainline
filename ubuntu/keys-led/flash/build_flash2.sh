#!/bin/bash
set -e
export PATH=/mnt/o/agent-tmp/p60-usb-split-build/scripts/dtc:/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd /mnt/o/agent-tmp/p60-touch-work/p60flash
dtc -I dts -O dtb -o p60flash.dtbo p60flash.dts
python3 - <<'PY'
b=open('/mnt/o/agent-tmp/p60-touch-work/p60flash/p60flash.dtbo','rb').read()
with open('/mnt/o/agent-tmp/p60-touch-work/p60flash/p60flash.dtbo.inc','w') as f:
    for i in range(0,len(b),12):
        f.write('\t'+', '.join('0x%02x'%x for x in b[i:i+12])+',\n')
print('dtbo size',len(b))
PY
printf 'obj-m := p60flash.o\n' > Makefile
make -C /mnt/o/agent-tmp/p60-usb-split-work O=/mnt/o/agent-tmp/p60-msm-build ARCH=arm64 LLVM=1 KBUILD_MODPOST_WARN=1 M=/mnt/o/agent-tmp/p60-touch-work/p60flash modules 2>&1 | tail -15
ls -l p60flash.ko
md5sum p60flash.ko
