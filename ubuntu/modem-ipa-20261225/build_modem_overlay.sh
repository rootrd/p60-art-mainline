#!/bin/bash
set -e
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
W=/root/p60mods7311/modem
DTC=$K/scripts/dtc/dtc
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
rm -rf "$W"; mkdir -p "$W"
cat > "$W/p60modemovl.dts" <<'DTS'
/dts-v1/;
/plugin/;
/ {
	fragment@0 {
		target-path = "/soc@0/remoteproc@4080000";
		__overlay__ {
			status = "okay";
			firmware-name = "qcom/sm8450/modem.mdt";
		};
	};
};
DTS
$DTC -I dts -O dtb -o "$W/p60modemovl.dtbo" "$W/p60modemovl.dts"
python3 - "$W/p60modemovl.dtbo" "$W/p60modemovl.c" <<'PY'
import sys
from pathlib import Path
dtbo, out = sys.argv[1:3]
b = Path(dtbo).read_bytes()
lines = []
lines.append('// SPDX-License-Identifier: GPL-2.0-only\n')
lines.append('#include <linux/module.h>\n#include <linux/init.h>\n#include <linux/of.h>\n\n')
lines.append('static const unsigned char p60_modem_dtbo[] __aligned(8) = {\n')
for i in range(0, len(b), 12):
    lines.append('\t' + ', '.join('0x%02x' % x for x in b[i:i+12]) + ',\n')
lines.append('};\n\n')
lines.append('''static int __init p60modemovl_init(void)
{
\tint id = 0, ret;
\tret = of_overlay_fdt_apply(p60_modem_dtbo, sizeof(p60_modem_dtbo), &id, NULL);
\tpr_info("p60modemovl: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_modem_dtbo));
\treturn ret < 0 ? ret : 0;
}
static void __exit p60modemovl_exit(void) { }
module_init(p60modemovl_init);
module_exit(p60modemovl_exit);
MODULE_LICENSE("GPL");
''')
Path(out).write_text(''.join(lines))
print('generated', out, len(b))
PY
printf 'obj-m := p60modemovl.o\n' > "$W/Makefile"
make -C "$K" ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 M="$W" modules > "$O/build_modemovl.log" 2>&1
tail -10 "$O/build_modemovl.log"
ls -lh "$W/p60modemovl.ko"
md5sum "$W/p60modemovl.ko"
cp -f "$W/p60modemovl.ko" "$O/p60modemovl.ko"
