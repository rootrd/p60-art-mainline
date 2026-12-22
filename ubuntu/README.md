# Ubuntu 24.04 (noble) 侧脚本与持久化服务（2026-12-22 更新）

这些脚本/unit 当前部署在设备上（主要在 `/usr/local/sbin`、`/etc/systemd/system`、`/opt`）：

## 原有 / 触控与显示基线

- `p60-touch-cal.sh` — X 启动后等待 `p60thp` 并设置 CTM（当前仅中央 1:1 有效区）。
- `p60-dpi96.sh` — X 启动后 `xrdb -merge Xft.dpi:96`，关闭屏保/DPMS。
- `p60-nodrm.conf` — `/etc/modprobe.d/` 黑名单，阻止 udev 自动加载 `qmp-combo → aux_bridge → drm`。
- `p60-usb-late.sh` — 旧的 `modprobe phy-qcom-qmp-combo` 路径（会拉入 DRM），现在仍保持禁用，仅作历史参考。

## 2026-12-22 新增固化（均无 DRM 依赖）

- `p60-qmp-usb-only.patch` — 内核 QMP Combo Kconfig/Makefile USB-only 变体补丁。
- `p60-usb-phy.sh` + `10-usb-phy.conf` — 从 `/opt/p60usb/modules` 解压并 `insmod` `typec → qmp-usbc → qmp-combo`，启用 `p60-usb-phy.service` 并让 `p60-usb-gadget.service` 等待它。
- `p60-audio-up.sh` + `p60-audio-up.service` + `p60-audio-mix-ioctl.py` — ADSP/q6/APR/VA macro + `SM8450HDK` 声卡，直接 ALSA ioctl mixer。
- `p60-bt-up.sh` + `p60-bt-up.service` + `p60-hci-up.py` — WCN6855 `serial@894000`（3.2Mbps）+ QCA 固件 + `hci0` + raw HCI 上电。
- `p60-slpi-up.sh` + `p60-slpi-up.service` — SLPI overlay + `fastrpc.ko` + `hexagonrpcd`，root 为 `/opt/p60sensors`（P60 vendor + ODM 配置，排除 `cape_dynamic_sensors.json`）。
- `p60-ssc-probe.py`、`p60-ssc-discover.py`、`p60-ssc-read.py` — QRTR SSC 枚举/加速度计采样验证脚本（设备运行需 root）。

## 当前启用的 systemd 服务

```text
p60-usb-phy.service       enabled/active
p60-usb-gadget.service    enabled/active
p60-wifi.service          enabled/active
p60-audio-up.service      enabled/active
p60-bt-up.service         enabled/active
p60-power-adc.service     enabled/active
p60-slpi-up.service       enabled/active
```

说明：设备根分区为接近满的 2GB ext4；传感器配置/模块放在 `/opt`，SLPI 配置根实际位于 `/opt/p60sensors`。参考根目录报告 `../P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md`。
