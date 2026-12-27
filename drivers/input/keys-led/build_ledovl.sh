#!/bin/bash
set -e
export PATH=/mnt/o/agent-tmp/p60-usb-split-build/scripts/dtc:/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd /mnt/o/agent-tmp/p60-touch-work/p60ledovl
dtc -I dts -O dtb -o p60ledovl.dtbo p60ledovl.dts
python3 - <<'PY'
b=open('/mnt/o/agent-tmp/p60-touch-work/p60ledovl/p60ledovl.dtbo','rb').read()
with open('/mnt/o/agent-tmp/p60-touch-work/p60ledovl/p60ledovl.dtbo.inc','w') as f:
    for i in range(0,len(b),12):
        f.write('\t'+', '.join('0x%02x'%x for x in b[i:i+12])+',\n')
print('dtbo size',len(b))
PY
cat > p60ledovl.c <<'EOF'
#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>

static const unsigned char p60_led_dtbo[] = {
#include "p60ledovl.dtbo.inc"
};

static int __init p60ledovl_init(void)
{
	int id = 0, ret;

	ret = of_overlay_fdt_apply(p60_led_dtbo, sizeof(p60_led_dtbo), &id, NULL);
	pr_info("p60ledovl: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_led_dtbo));
	return ret < 0 ? ret : 0;
}

static void __exit p60ledovl_exit(void) { }

module_init(p60ledovl_init);
module_exit(p60ledovl_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 PM8350C RGB LPG LED DT overlay");
EOF
printf 'obj-m := p60ledovl.o\n' > Makefile
make -C /mnt/o/agent-tmp/p60-usb-split-work O=/mnt/o/agent-tmp/p60-msm-build \
  ARCH=arm64 LLVM=1 KBUILD_MODPOST_WARN=1 M=/mnt/o/agent-tmp/p60-touch-work/p60ledovl modules 2>&1 | tail -12
ls -l p60ledovl.ko
md5sum p60ledovl.ko
