# Round56 — Bluetooth WCN6855 bring-up progress: hci0 created, QCA version command times out

## What was done
- Built p60btovl.ko (dtbo 1609 B): enables geniqup@8c0000 (status okay), adds serial@88c000 qcom,geni-uart (clock gcc phandle 0x42 + clock id 126, pinctrl qup18), adds bluetooth child `qcom,wcn6855-bt` with supply phandles; creates /aliases serial2; pinctrl state qup_uart18_default (gpio68 cts, 69 rts, 70 tx, 71 rx, function qup18).
- Needed fixes: numeric phandle endianness (gcc 0x42, gic 0x01, ldo0..9: 0x129..0x12c/0x133/0x12d..0x131); remove labels (__symbols__ rejected) → label-free with __local_fixups__ works; live tree had no /aliases at all, created one via overlay; but of_alias_get_id uses boot-time of_aliases list → added p60aliasscan.ko which calls of_alias_scan (address from /proc/kallsyms via param) then unbind/bind qcom_geni_serial; then ttyHS2 registered.
- BT modules uploaded to /opt/p60bt: ecc.ko, ecdh_generic.ko, bluetooth.ko, btqca.ko, btbcm.ko, hci_uart.ko. All loaded via audio-up boot script plus p60btovl and alias scan + unbind/bind.
- Result: /sys/class/bluetooth/hci0 exists; dmesg: `Bluetooth: hci0: setting up wcn6855` → `command 0xfc00 tx timeout` → `Reading QCA version information failed (-110)` ×3 retries → no init.

## What we learned about power
- With enable-gpios NOT set in bluetooth DT, hci_qca uses the pwrseq path matching via vddaon-supply == ldo1 phandle. We watched gpio81: during hci probe it went high (~34s-40.5s) and then low after retries ended. So BT_EN/pwrseq power-on DOES work.
- With enable-gpios set, hci_qca uses legacy regulator path; qca_init_regulators fails with `Failed to get supply 'vddbtcxmx'` because wcn6855-pmu child ldos are not registered in /sys/class/regulator (they are pwrseq internals) → probe deferred forever. Reverted to pwrseq path.
- pwrseq path has no supply warnings (vddaon-supply etc now resolve).

## Current blocking point
- UART tx command 0xfc00 (QCA_GET_TARGET_VERSION) gets no reply. Possible directions: UART flow control/baud (serdev set_termios), swctrl GPIO82, pinmux direction, pwrseq powerseq timing. Next: dynamic debug hci_qca tx/rx, check termios/CRTSCTS; try swctrl-gpios; consider retry after longer delay.
- Files: WSL /root/p60bttry/p60bt.dts/.dtbo/p60btovl.ko; /root/p60aliascan/p60aliasscan.ko; phone /opt/p60bt/*; boot script appended all of these.