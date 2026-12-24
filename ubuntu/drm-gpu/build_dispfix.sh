#!/bin/bash
set -e
export PATH=/root/Android/Sdk/ndk/27.3.13750724/toolchains/llvm/prebuilt/linux-x86_64/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd /mnt/o/agent-tmp/p60-touch-work/p60dispfix
dtc -I dts -O dtb -o p60dispfix.dtbo p60dispfix.dts
python3 - <<'PY'
b=open('/mnt/o/agent-tmp/p60-touch-work/p60dispfix/p60dispfix.dtbo','rb').read()
with open('/mnt/o/agent-tmp/p60-touch-work/p60dispfix/p60dispfix.dtbo.inc','w') as f:
    for i in range(0,len(b),12):
        f.write('\t'+', '.join('0x%02x'%x for x in b[i:i+12])+',\n')
print('dtbo size',len(b))
PY
cat > p60dispfix.c <<'EOF'
#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>
static const unsigned char p60_disp_dtbo[] = {
#include "p60dispfix.dtbo.inc"
};
static int __init p60dispfix_init(void)
{
    int id = 0, ret;
    ret = of_overlay_fdt_apply(p60_disp_dtbo, sizeof(p60_disp_dtbo), &id, NULL);
    pr_info("p60dispfix: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_disp_dtbo));
    return ret < 0 ? ret : 0;
}
static void __exit p60dispfix_exit(void) { }
module_init(p60dispfix_init);
module_exit(p60dispfix_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 display DT overlay with dynamic phandle fixups");
EOF
printf 'obj-m := p60dispfix.o\n' > Makefile
make -C /mnt/o/agent-tmp/p60-usb-split-work O=/mnt/o/agent-tmp/p60-usb-split-build \
  ARCH=arm64 LLVM=1 KBUILD_MODPOST_WARN=1 M=/mnt/o/agent-tmp/p60-touch-work/p60dispfix modules 2>&1 | tail -12
ls -l /mnt/o/agent-tmp/p60-touch-work/p60dispfix/p60dispfix.ko
