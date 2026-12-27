#!/bin/bash
set -e
export PATH=/mnt/o/agent-tmp/p60-usb-split-build/scripts/dtc:/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd /mnt/o/agent-tmp/p60-touch-work/p60i2covl
dtc -I dts -O dtb -o p60i2covl.dtbo p60i2covl.dts
python3 - <<'PY'
b=open('/mnt/o/agent-tmp/p60-touch-work/p60i2covl/p60i2covl.dtbo','rb').read()
with open('/mnt/o/agent-tmp/p60-touch-work/p60i2covl/p60i2covl.dtbo.inc','w') as f:
    for i in range(0,len(b),12):
        f.write('\t'+', '.join('0x%02x'%x for x in b[i:i+12])+',\n')
print('dtbo size',len(b))
PY
cat > p60i2covl.c <<'EOC'
#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>

static const unsigned char p60_i2c_dtbo[] = {
#include "p60i2covl.dtbo.inc"
};

static int __init p60i2covl_init(void)
{
	int id = 0, ret;

	ret = of_overlay_fdt_apply(p60_i2c_dtbo, sizeof(p60_i2c_dtbo), &id, NULL);
	pr_info("p60i2covl: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_i2c_dtbo));
	return ret < 0 ? ret : 0;
}

static void __exit p60i2covl_exit(void) { }

module_init(p60i2covl_init);
module_exit(p60i2covl_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 enable qupv3 i2c1 (haptics) and i2c9 (NFC)");
EOC
printf 'obj-m := p60i2covl.o\n' > Makefile
make -C /mnt/o/agent-tmp/p60-usb-split-work O=/mnt/o/agent-tmp/p60-msm-build \
  ARCH=arm64 LLVM=1 LOCALVERSION= KBUILD_MODPOST_WARN=1 M=/mnt/o/agent-tmp/p60-touch-work/p60i2covl modules 2>&1 | tail -10
ls -l p60i2covl.ko
md5sum p60i2covl.ko
