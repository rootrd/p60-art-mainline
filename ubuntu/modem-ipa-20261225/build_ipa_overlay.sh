#!/bin/bash
set -e
K=/root/linux-7.3.11-p60
O=/mnt/o/agent-tmp/p60_workspace/kernel-upgrade
W=/root/p60mods7311/ipa
DTC=$K/scripts/dtc/dtc
export PATH=/usr/lib/llvm-18/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
rm -rf "$W"; mkdir -p "$W"
cat > "$W/p60ipaovl.dts" <<'DTS'
/dts-v1/;
/plugin/;
#include <dt-bindings/interrupt-controller/arm-gic.h>
#include <dt-bindings/clock/qcom,rpmh.h>
#include <dt-bindings/interconnect/qcom,sm8450.h>
#include <dt-bindings/interconnect/qcom,icc.h>

/ {
	fragment@0 {
		target-path = "/soc@0";
		__overlay__ {
			ipa_modem_tables: modem-tables@146a8000 {
				reg = <0 0x146a8000 0 0x2000>;
			};

			ipa: ipa@3f40000 {
				compatible = "qcom,sm8450-ipa";
				reg = <0 0x3f40000 0 0x10000>,
				      <0 0x3f50000 0 0x5000>,
				      <0 0x3e04000 0 0xfc000>;
				reg-names = "ipa-reg", "ipa-shared", "gsi";
				iommus = <0x42 0x5c0 0x0>,
					 <0x42 0x5c2 0x0>;
				interrupts-extended = <0x1 GIC_SPI 654 IRQ_TYPE_EDGE_RISING>,
						      <0x1 GIC_SPI 432 IRQ_TYPE_LEVEL_HIGH>,
						      <0x60000003 0 IRQ_TYPE_EDGE_RISING>,
						      <0x60000003 1 IRQ_TYPE_EDGE_RISING>;
				interrupt-names = "ipa", "gsi",
						  "ipa-clock-query", "ipa-setup-ready";
				clocks = <0x3c RPMH_IPA_CLK>;
				clock-names = "core";
				interconnects = <0x2e MASTER_IPA QCOM_ICC_TAG_ALWAYS
						 0x2f SLAVE_EBI1 QCOM_ICC_TAG_ALWAYS>,
						<0x47 MASTER_APPSS_PROC QCOM_ICC_TAG_ALWAYS
						 0x59 SLAVE_IPA_CFG QCOM_ICC_TAG_ALWAYS>;
				interconnect-names = "memory", "config";
				qcom,qmp = <0xa0>;
				qcom,smem-states = <0x60000002 0>, <0x60000002 1>;
				qcom,smem-state-names = "ipa-clock-enabled-valid",
							"ipa-clock-enabled";
				memory-region = <0x60000001>;
				firmware-name = "qcom/sm8450/ipa_fws.mdt";
				sram = <&ipa_modem_tables>;
				status = "okay";
			};
		};
	};
};
DTS
cpp -nostdinc -I"$K/include" -I"$K/scripts/dtc/include-prefixes" -I"$K/arch/arm64/boot/dts/qcom" \
    -undef -D__DTS__ -x assembler-with-cpp -o "$W/p60ipaovl.pp.dts" "$W/p60ipaovl.dts"
$DTC -I dts -O dtb -o "$W/p60ipaovl.dtbo" "$W/p60ipaovl.pp.dts" 2>"$W/dtc.err" || { cat "$W/dtc.err"; exit 1; }
$DTC -I dtb -O dts -o "$W/p60ipaovl.check.dts" "$W/p60ipaovl.dtbo" 2>/dev/null || true
python3 - "$W/p60ipaovl.dtbo" "$W/p60ipaovl.c" <<'PY'
import sys
from pathlib import Path
dtbo, out = sys.argv[1:3]
b = Path(dtbo).read_bytes()
lines = []
lines.append('// SPDX-License-Identifier: GPL-2.0-only\n')
lines.append('#include <linux/module.h>\n#include <linux/init.h>\n#include <linux/of.h>\n\n')
lines.append('static const unsigned char p60_ipa_dtbo[] __aligned(8) = {\n')
for i in range(0, len(b), 12):
    lines.append('\t' + ', '.join('0x%02x' % x for x in b[i:i+12]) + ',\n')
lines.append('};\n\n')
lines.append('''struct p60_phandle_fix {
\tconst char *path;
\tu32 phandle;
};

static const struct p60_phandle_fix p60_ipa_phandles[] = {
\t{ "/reserved-memory/memory@8b900000", 0x60000001 },
\t{ "/smp2p-modem/ipa-ap-to-modem", 0x60000002 },
\t{ "/smp2p-modem/ipa-modem-to-ap", 0x60000003 },
};

static int __init p60ipaovl_init(void)
{
\tstruct device_node *np;
\tint id = 0, ret, i;

\tfor (i = 0; i < ARRAY_SIZE(p60_ipa_phandles); i++) {
\t\tnp = of_find_node_by_path(p60_ipa_phandles[i].path);
\t\tif (!np) {
\t\t\tpr_err("p60ipaovl: node %s not found\\n", p60_ipa_phandles[i].path);
\t\t\treturn -ENOENT;
\t\t}
\t\tif (!np->phandle)
\t\t\tnp->phandle = p60_ipa_phandles[i].phandle;
\t\tpr_info("p60ipaovl: %s phandle=%x (wanted %x)\\n", p60_ipa_phandles[i].path,
\t\t\tnp->phandle, p60_ipa_phandles[i].phandle);
\t\tof_node_put(np);
\t}

\tret = of_overlay_fdt_apply(p60_ipa_dtbo, sizeof(p60_ipa_dtbo), &id, NULL);
\tpr_info("p60ipaovl: apply ret=%d id=%d size=%zu\\n", ret, id, sizeof(p60_ipa_dtbo));
\treturn ret < 0 ? ret : 0;
}
static void __exit p60ipaovl_exit(void) { }
module_init(p60ipaovl_init);
module_exit(p60ipaovl_exit);
MODULE_LICENSE("GPL");
''')
Path(out).write_text(''.join(lines))
print('generated', out, len(b))
PY
printf 'obj-m := p60ipaovl.o\n' > "$W/Makefile"
make -C "$K" ARCH=arm64 LLVM=1 -j6 KBUILD_MODPOST_WARN=1 M="$W" modules > "$O/build_ipaovl.log" 2>&1 || { tail -60 "$O/build_ipaovl.log"; exit 1; }
tail -8 "$O/build_ipaovl.log"
ls -lh "$W/p60ipaovl.ko"
md5sum "$W/p60ipaovl.ko"
cp -f "$W/p60ipaovl.ko" "$O/p60ipaovl.ko"
echo IPA_OVL_BUILD_OK
