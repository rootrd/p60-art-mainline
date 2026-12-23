# P60 Art WCN6855 蓝牙“可扫描但对外不可见”排查记录（2026-12-23）

> 设备：Huawei P60 Art (`MNA-AL00` / SM8475 / cape)，Ubuntu 24.04
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 前置：`P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md`（HCI/QCA 初始化已通过）

## 结论（当前）

- P60 的蓝牙 **HCI、QCA patch/NVM 下载、LE 扫描 RX、BLE Extended Advertising 命令** 全部成功。
- PC（Intel AX200）在同一位置能稳定抓到周边多个 BLE 广播（含 P60 也能扫到的 `D8:E2:3F:24:01:BB U-RFR01BA`，PC/P60 侧 RSSI 均约 -70 dBm），且 PC 扫描到 P60 所连路由器 `d4:8f:a2:9e:13:1c` 信号 99%，说明两者距离不远。
- 但 PC 的 BLE 主动扫描和经典蓝牙 Win32 inquiry **始终收不到 P60**（`class=0x000204`、PSCAN/ISCAN、discoverable、advertising、pairable 均已打开）。P60 控制器 HCI 返回 LE 广播选定 TX power 8 dBm，但空中无包。
- 已排除：GPIO82 方向/电平、XO_CLK 时序、2.8V `pmr735a_l7` 天线开关电源、P60 vendor NVM（g / 非 g）、上游 `wcnhpbtfw21.tlv` + `wcnhpnv21g.bin` 组合、BD address 值、BlueZ 重复 advertising instance、WiFi 关联/共存（短时断连验证）。
- 当前剩余最可能方向：**P60 私有的射频前端/BT 天线通路或 BT PA 初始化未在 mainline 中完成（硬件或 P60 专属配置）**；软件层 HCI/广播配置已经正常发出并被控制器接受。

## 关键实验与结果

### 1. 厂商 `btpower.ko` 反汇编确认 GPIO 语义

从 vendor ramdisk `/lib/modules/btpower.ko`（`p60art_vramdisk`）反汇编 `bt_configure_gpios` 与 `btpower_set_xo_clk_gpio_state`：

- `bt-reset-gpio` = TLMM GPIO81（BT_EN，active high）。
- `bt-sw-ctrl-gpio` = TLMM GPIO82，是 WCN 输出的 SW_CTRL 唤醒/状态线，**host 必须配置为 input**；vendor 在 BT_EN 拉高并延时 50 ms 后设置 `direction_input` 并读取。
  - 实测设为 input 时读数为 high（内部下拉存在，说明被 WCN 强驱动为高）。
  - 前期把 GPIO82 强制 output low 会导致 HCI 命令超时/控制器 crash；强制 output high 也会与芯片输出争用，**正确做法是保持 input、不驱动**。
- `wl-reset-gpio` = TLMM GPIO80（WLAN_EN）。
- `qcom,xo-clk-gpio` = TLMM GPIO204：vendor 在 BT_EN 拉高期间由 `btpower_set_xo_clk_gpio_state` 做一次 high→low 脉冲；mainline `pwrseq-qcom-wcn` 的 `xo-clk-assert`/`xo-clk-deassert` 行为等价。
- vendor 代码在 SW_CTRL 读低时还会驱动可选 `qcom,bt-debug-gpio`，P60 DT 未配置该 GPIO；与 TX 无关。

启动脚本曾临时改为：移除 `p60btgpio`（不再驱动 GPIO82，由 TLMM 默认 input），保留 `GPIO82 = in high`。后已确认这不是阻塞点。

### 2. 电源轨映射与天线开关电源

对比 vendor `vb_00.dts` 与 mainline overlay：

| vendor 属性 | PMIC 轨 | mainline 对应 |
|---|---|---|
| `qcom,bt-vdd-io` / `vdd-wlan-io` | `pm8350_s10` 1.8V | `vreg_s10b_1p8` |
| `qcom,bt-vdd-aon/dig/rfacmn/rfa-0p8` | `pm8350_s11` | `vreg_s11b_0p95` |
| `qcom,bt-vdd-rfa1` / `vdd-wlan-rfa1` | `pm8350c_s1` | `vreg_s1c_1p86`（1904 mV） |
| `qcom,bt-vdd-rfa2` / `vdd-wlan-rfa2` | `pm8350_s12` | `vreg_s12b_1p25`（1352 mV） |
| `qcom,bt-vdd-asd` / `wlan-ant-switch-supply` | `pmr735a_l7` 2.8V | `vreg_l7e_2p8`（mainline 原本无人 enable） |

已用自写 `p60regctl.ko`（`regulator_get(NULL, name)` + `regulator_enable`）在启动 `p60-bt-up.sh` 中 enable `vreg_l7e_2p8`（运行时 summary 显示 `use=1`，电压 2800 mV），并在冷启动和运行时分别测试；**PC 仍收不到 P60 广播**。

### 3. 固件/NVM 来源核对

- 原厂 `/dev/sde7`（vfat，bluetooth 分区，挂载后 `/tmp/btpart/image`）共 88 个文件：
  - `hpbtfw21.tlv` SHA-256 `8b57b230ecf9c20bfec37a8b5aee1d2f46587f3f6f63c2ea8a29dbd21fdc778b`，与设备原装 linux-firmware 文件完全一致。
  - `hpnv21g.bin` SHA-256 `47185db8...`，即通用文件。
- P60 厂商 `/vendor/etc/bluetooth/mona_wcn6856_al00_va_hpnv21g.bin`（`074b09b4...`）与 `...hpnv21.bin`（`d3f3295f...`）均测试过：单换 g、单换非 g、冷启动加载均 QCA setup completed，HCI 正常，但对外仍不可见。
- 上游 `qca/wcnhpbtfw21.tlv`（version `2.1.0-00660`）+ `wcnhpnv21g.bin` 组合也测试过，同样无 TX。
- vendor `bt_firmware` 分区中并无额外 P60 专用 patch 文件。

### 4. BLE 广播与经典发现

- `btmgmt info` 当前 settings：`powered connectable discoverable bondable ssp br/edr le advertising secure-conn`。
- `btmgmt add-adv -d 0201060409703630 1` + `btmgmt advertising on` 成功。
- `btmon` 抓 HCI（写成文件再用 `btmon -r` 解析）显示：
  - `LE Set Extended Advertising Parameters` 返回 Success，selected TX power 8 dBm，interval 1280 ms，Primary PHY LE 1M，legacy ADV_IND PDU；
  - `LE Set Extended Advertising Data`、`LE Set Extended Scan Response Data`、`LE Set Extended Advertising Enable` 全部 Success；
  - 普通 4-wire HCI `LE Set Advertising Parameters`（legacy OCF 0x0006）返回 `0x0c Command Disallowed`，控制器只接受 extended advertising HCI 命令（该 firmware 特性）。
- PC 侧工具（都在 `O:\agent-tmp\p60-touch-work\`）：
  - `BleScan.exe`（C# WinRT `BluetoothLEAdvertisementWatcher`，Active 模式）：每次 8–25 s 都能看到 4–8 个周边 BLE 广播（包含 `D8:E2:3F:24:01:BB`、`59:91:12:84:E4:3D` 等），从未出现 P60 的 `00:03:7F:12:99:95` / `02:60:00:00:00:01` 或 `p60` 名称。
  - `bt-pc-win32-scan.ps1`（Win32 `BluetoothFindFirstDevice` + `fIssueInquiry=true`）：稳定列出 Sound Joy 与一个 Windows 缓存残留条目 `02:60:00:00:00:01`（来自之前 `BluetoothAuthenticateDeviceEx` 合成测试，P60 断电后仍存在，**不是在线设备**，不可作为证据），从未列出 P60 当前地址。
  - PC 扫描到 P60 所连路由器 BSSID `d4:8f:a2:9e:13:1c` 信号 99%，确认 PC 与 P60 距离不远。

### 5. 反向验证与排除项

- `hcitool cc F8:E4:E3:D7:E9:2E`（P60 主动 classic page 到 PC）：HCI Create Connection 被接受，但最终 `Connect Complete Status: Page Timeout (0x04)`；但 Windows 侧是否真正 page-scan 无法从 Win32 标志确认，故不作为独立证据。
- 把 P60 地址在运行时改为 `00:03:7F:12:99:95`（需 `btmgmt power off` → `public-addr` → `power on`）并重配 class/discoverable/adv，仍无包（`btmgmt power on` 曾报 Invalid Index，但 hci0 仍 UP RUNNING）。
- 开启 `advertising` 单默认实例（不额外 add-adv）与 1.2 s 较长间隔；PC 25 s BLE 扫描仍不可见。
- WPAN 同轴/共存测试：通过定时脚本断开 P60 的 WiFi 关联（`wpa_cli disconnect` 25 s 后 `reconnect`，日志 `/root/coex_test.log` 显示 `wpa_state=COMPLETED` 已自动恢复），断开期间 PC BLE/classic 扫描仍无 P60 → 不是 WiFi 关联/2.4GHz 流量占满。
- **未完成/有风险实验**：随后尝试后台脚本 `systemctl stop p60-wifi` + `rmmod ath11k_pci/ath11k` 完全卸载 WLAN，脚本原计划 25 s 后 `reboot` 自动恢复；但执行后 P60 失去网络并超过 3 分钟未回到 SSH（推测 `rmmod ath11k_pci` 或服务停止阻塞，脚本未能走到 `reboot`）。**本轮结束时设备处于 WiFi 服务停止的离线状态，需要长按电源键重启 P60 恢复**（重启后 p60-wifi/p60-bt-up 服务会自动恢复；IP 可能变化，用 `O:\agent-tmp\p60-touch-work\p60-ssh.sh` / `wifi_wait2.sh` 重扫网段）。
- 该 WLAN 卸载实验未得到有效结论（可能未真正执行到 rmmod），不能作为排除证据。

## 设备当前持久化状态（离线前）

- `/usr/local/sbin/p60-bt-up.sh`（备份 `/opt/p60bt/p60-bt-up.sh.bak2`）：
  - 已删除 `p60btgpio` 加载；
  - 已加入 `insmod /opt/p60bt/p60regctl.ko name=vreg_l7e_2p8 action=1 persist=1 || log "warning: p60regctl load failed"`（在 p60btaddr/hci_uart 之前）。
- `/opt/p60bt/p60regctl.ko`（源码在 O 盘 `p60-touch-work/p60regctl/`；尚未同步到仓库）。
- `/lib/firmware/qca/hpbtfw21.tlv` 当前是上游 `wcnhpbtfw21.tlv`（`77d8979d...`）；原厂 8b57 备份可放回 `/opt/p60bt/hpbtfw21.tlv.hp.bak` 目前尚未创建（原文件在仓库 `src/p60bt_stage/hpbtfw21.tlv` 或可以从 `/tmp/btpart/image/hpbtfw21.tlv`（重启后需重新挂载）恢复）。
- `/lib/firmware/qca/hpnv21g.bin` 当前是上游通用 `wcnhpnv21g.bin`（`75229ef3...`）；P60 厂商原 NVM 在 `/opt/p60bt/hpnv21g.bin.mona_g.bak`（`074b09b4...`），原始 generic 在 `/opt/p60bt/hpnv21g.bin.generic.bak`（`47185db8...`）。
- 重启后应恢复尝试：`cp /opt/p60bt/hpnv21g.bin.mona_g.bak /lib/firmware/qca/hpnv21g.bin`，并把 `/lib/firmware/qca/hpbtfw21.tlv` 换回 8b57。
- 运行时已完成：`btmgmt class 2 4`、`bluetoothctl discoverable on`、`btmgmt advertising on`；重启后需重新设置（可通过 BlueZ settings 持久化到 `/var/lib/bluetooth/`，地址每次由 `p60btaddr` overlay 重置为 `02:60:00:00:00:01`）。

## 下一步建议

1. **先恢复设备网络**：长按电源重启 P60；等待 WiFi 服务自动连回（扫描 `192.168.3.0/24`）；确认 `p60-bt-up` 与 `p60-wifi` active，并恢复原厂 firmware/NVM 配置再继续。
2. 若继续软件排查：
   - 检查 **vendor bdwlan（WiFi BDF）与主line ath11k board-2 的差异对 BT GRFC/天线开关的影响**；当前 board-2 选中的 `subsystem 17cb:0108 chip-id 18 board-id 255` 是通用 ELF BDF，不是 P60 `mona_wcn6856_al00_va_bdwlan.bin`。P60 vendor bdwlan 是旧 CLD 格式（非 ELF），需确认能否转换或在 stock WLAN 固件分区找到 P60 ath11k BDF。
   - 在 Android stock 或其它 WCN6855 Linux 主机上确认 `HCI_VS_PERSIST_ACCESS_OTP_GET` / `NVM tags` 是否影响 BT RF 使能；对比 vendor HAL 下载流程与 mainline btqca only-download。
   - 若所有软件路径均无解，按硬件问题定位：BT PA/天线通路（同一主板 WiFi 2x2 射频正常，BT RX 正常但所有模式 TX 无包）。
3. 需要时可用 **USB 数据**或 JTAG/串口进入设备以恢复，不应再在无法远程恢复的前提下做卸载 WiFi/驱动的实验。

## 相关脚本/产物

- `O:\agent-tmp\p60-touch-work\`：`BleScan.cs/.exe`、`BleAdv.cs/.exe`、`bt-pc-win32-scan.ps1`、`bt-pc-radio.ps1`、`bt-pc-discoverable-hold.ps1`、`bt-pc-auth-direct.ps1`、`nested_zip.py`、`parse_board2.py`、`board-2.bin`、`board_current_p60entry.bin`、`persist_p60.img`、`coex_test.sh`、`bt_only_test.sh`、`p60btgpio_cfg/`、`p60regctl/`、`wcnfw/`。
- 设备/报告路径：`H:\ohp60\work\reports\P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md`；本报告同步到 `H:\ohp60\work\reports\`。
