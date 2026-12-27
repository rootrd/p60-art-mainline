# P60 Art WCN6855 蓝牙恢复与固化记录（2026-12-22）

> 目标设备：Huawei P60 Art（MNA-AL00）
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 结果：WCN6855 蓝牙控制器初始化、QCA 固件下载、`hci0`、HCI 命令和 LE 扫描启动均通过，并已加入冷启动服务。

## 1. 根因与修复

Round56 使用 `serial@88c000`，`hci0` 能创建但 QCA `0xfc00` 命令超时。复查设备上后续遗留的 overlay 并解析 DTB 后发现：

- P60 实际可用的蓝牙串口是基础设备树中的 `serial@894000`（geniqup@8c0000 的 UART20），基础 DT 中该节点为 `disabled`，其 `pinctrl-0` 已指向基础 pinctrl 状态。
- `/opt/p60bt/p60btovl.ko`（SHA-256 `f64afdf1b074782af0876fa032e4d5956569cd49c503dcd19eb3e621a9685cf0`）启用 `serial@894000` 并添加 `qcom,wcn6855-bt` 子节点，`max-speed = 0x30d400`（3,200,000 bps）。
- `/opt/p60bt/p60btaddr.ko`（SHA-256 `37a51754cd2e6461914c2118285aa70291db0a2da4bdab66a84bfb77ea856d7c`）向 `/soc@0/geniqup@8c0000/serial@894000/bluetooth` 注入 `local-bd-address = [01 00 00 00 60 02]`。

正确的冷启动顺序是先加载协议模块（不含 `hci_uart`），应用 overlay 后再加载 `hci_uart`，这样 serdev 只探测一次并直接取得地址设置：

1. `ecc` → `ecdh_generic` → `bluetooth` → `btqca` → `btbcm`
2. `p60btovl`（启用 894000 UART20，3.2Mbps）
3. `p60btaddr`（写入 local-bd-address）
4. `hci_uart`（此时才绑定 serdev，触发 QCA 初始化）
5. 等待 `/sys/class/bluetooth/hci0`，用 `p60-hci-up.py` 拉起 hci0

`/opt/p60bt/p60btalias.ko` 不是 hci0 工作所必需；最终服务未使用它（避免早期 kallsyms 参数问题）。旧 `/opt/p60bt` 模块目录保持原样。

## 2. 固化文件

- 服务：`/etc/systemd/system/p60-bt-up.service`，SHA-256 `11db243cd4e8c71bd8e103d256f1d2d5c9e727fccaea0f2f47cd6447756e9a02`
  - `After=local-fs.target p60-wifi.service p60-audio-up.service`
  - `Wants=p60-wifi.service`
  - `Before=multi-user.target`
  - `Type=oneshot`, `RemainAfterExit=yes`
  - `ExecStart=/usr/local/sbin/p60-bt-up.sh`
- 启动脚本：`/usr/local/sbin/p60-bt-up.sh`，SHA-256 `64ec927b1fe48da0f3ce6d476b5e8e347774258fa9211e899711d91b7974bb14`
- HCI 上电脚本：`/usr/local/sbin/p60-hci-up.py`，SHA-256 `869bd95dc5507a6d4268f2d22e0a4dc2ec4907333d62e7705c29c35ab49c708f`
  - 直接使用 AF_BLUETOOTH raw HCI socket + `HCIDEVUP`，不依赖 `hciconfig`/BlueZ 用户态
- O 盘 staging：`O:\agent-tmp\p60-bt-persist\`
- 服务日志：`/var/log/p60-bt-up.log`

## 3. 最终冷启动验收

最终 boot ID：`acc667ec-c184-4b57-8ba9-33aff34dd8fe`

自动启动状态：

```text
p60-usb-phy.service     active
p60-usb-gadget.service  active
p60-power-adc.service   active
p60-audio-up.service    active
p60-bt-up.service       active
p60-wifi.service        active
```

dmesg 证据：

```text
p60btovl: applied Bluetooth UART20 overlay changeset id=14
Bluetooth: hci0: setting up wcn6855
Bluetooth: hci0: QCA Product ID   :0x00000013
Bluetooth: hci0: QCA SOC Version  :0x400c1211
Bluetooth: hci0: QCA ROM Version  :0x00000201
Bluetooth: hci0: QCA Patch Version:0x000038e6
Bluetooth: hci0: QCA controller version 0x12110201
Bluetooth: hci0: QCA Downloading qca/hpbtfw21.tlv
Bluetooth: hci0: QCA Downloading qca/hpnv21g.bin
Bluetooth: hci0: QCA setup on UART is completed
```

HCI 验证（raw HCI socket）：

- `/sys/class/bluetooth/hci0` 存在
- HCI Reset (`0x0c03`) 返回 status 0
- Read Local Version (`0x1001`) 返回 status 0（SOC `0x400c1211`）
- Read BD_ADDR (`0x1009`) 返回 `01:00:00:00:60:02`（与 p60btaddr overlay 一致）
- LE Set Scan Parameters (`0x200b`) 返回 status 0
- LE Set Scan Enable (`0x200c`) 返回 status 0
- 3 秒扫描窗口内没有收到附近设备广播事件（环境中没有可发现的远端设备），但控制器命令与扫描使能均成功。

同时确认：

- `/dev/fb0` 存在，`/dev/dri` 不存在，未加载 `drm`/`drm_kms_helper`/`aux_bridge`/`drm_mipi_dsi`
- USB UDC `a600000.usb` 为 `configured` / `high-speed`
- 声卡 `0 [SM8450HDK]` 仍存在
- WiFi `p60-wifi.service` active，`wlp1s0` up

## 4. 回退方式

```sh
systemctl disable --now p60-bt-up.service
rm -f /etc/systemd/system/p60-bt-up.service
rm -f /usr/local/sbin/p60-bt-up.sh /usr/local/sbin/p60-hci-up.py
systemctl daemon-reload
# 重启清除本次 live overlay 与蓝牙模块
```

## 5. 边界

- 已验证控制器初始化、固件下载、HCI 命令、HCI 地址和 LE 扫描使能；尚未用真实蓝牙鼠标/耳机/手机完成配对、连接、数据传输或音频 profile 测试。
- 当前无 BlueZ `bluetoothctl`/`hciconfig`，也没有启用 bluetoothd；后续用户态连接管理需另行部署。
- 不涉及 DRM/display、USB、音频固化文件，三套服务可独立回退。
