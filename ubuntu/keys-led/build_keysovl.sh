#!/bin/bash
set -e
export PATH=/mnt/o/agent-tmp/p60-usb-split-build/scripts/dtc:/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd /mnt/o/agent-tmp/p60-touch-work/p60keysovl
dtc -I dts -O dtb -o p60keysovl.dtbo p60keysovl.dts
python3 - <<'PY'
b=open('/mnt/o/agent-tmp/p60-touch-work/p60keysovl/p60keysovl.dtbo','rb').read()
with open('/mnt/o/agent-tmp/p60-touch-work/p60keysovl/p60keysovl.dtbo.inc','w') as f:
    for i in range(0,len(b),12):
        f.write('\t'+', '.join('0x%02x'%x for x in b[i:i+12])+',\n')
print('dtbo size',len(b))
PY
cat > p60keysovl.c <<'EOF'
#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>

static const unsigned char p60_keys_dtbo[] = {
#include "p60keysovl.dtbo.inc"
};

static int __init p60keysovl_init(void)
{
	int id = 0, ret;

	ret = of_overlay_fdt_apply(p60_keys_dtbo, sizeof(p60_keys_dtbo), &id, NULL);
	pr_info("p60keysovl: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_keys_dtbo));
	return ret < 0 ? ret : 0;
}

static void __exit p60keysovl_exit(void) { }

module_init(p60keysovl_init);
module_exit(p60keysovl_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 power/volume key DT overlay");
EOF
printf 'obj-m := p60keysovl.o\n' > Makefile
make -C /mnt/o/agent-tmp/p60-usb-split-work O=/mnt/o/agent-tmp/p60-msm-build \
  ARCH=arm64 LLVM=1 KBUILD_MODPOST_WARN=1 M=/mnt/o/agent-tmp/p60-touch-work/p60keysovl modules 2>&1 | tail -15
ls -l p60keysovl.ko
md5sum p60keysovl.ko
