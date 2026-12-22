# 2026-12-22 Ubuntu 24.04 当前状态（USB / 音频 / 蓝牙 / SLPI-SSC 已固化）

> 内核：`6.17.0-rc1-gc25f056e0c20-dirty #27`
> 基线：simplefb + Xorg fbdev，1220x2700；`/dev/dri` 不存在
> 所有改动均未修改 `/lib/modules.off`、`/etc/modprobe.d/p60-nodrm.conf`，未刷写启动分区。

## 已恢复并开机自启

| 子系统 | 状态 | 关键产物/证据 |
|---|---|---|
| 显示 | ✅ simplefb | `/dev/fb0`，无 `/dev/dri`；未加载 DRM/AUX |
| WiFi | ✅ ath11k + DHCP + SSH | `p60-wifi.service` |
| USB data | ✅ USB2 RNDIS+ACM + SSH | `/usr/local/sbin/p60-usb-phy.sh`、`p60-usb-phy.service`；USB-only QMP（`typec → qmp-usbc → qmp-combo`），无 DRM 依赖；UDC `a600000.usb`，`usb0=192.168.42.1/24` |
| 音频 | ✅ VA DMIC capture | `p60-audio-up.service`；声卡 `0 [SM8450HDK]`；`pcmC0D2c` 非零 PCM（4800 帧，peak 3144/21165，nonzero 4598/4769） |
| 电池/供电 | ✅ | `p60-power-adc.service`；`Charging`，capacity/voltage/current/online 动态值；ADSP running |
| ADC/thermal | ✅ | 19 路 IIO 输入，37 个 thermal 节点 |
| 蓝牙 | ✅ controller 初始化 + HCI/LE scan | `p60-bt-up.service`；UART `serial@894000` @3.2Mbps；QCA `hpbtfw21.tlv`/`hpnv21g.bin` 下载完成；`hci0`，BD_ADDR `01:00:00:00:60:02`；HCI Reset/Read Version/Read BD_ADDR/LE scan 命令成功 |
| SLPI/SSC | ✅ remoteproc + 物理传感器 | `p60-slpi-up.service`；`remoteproc1` running (`qcom/sm8450/slpi.mdt`)；FastRPC + hexagonrpcd + `/opt/p60sensors`；SSC 枚举到 `accel`、`gyro`、`ambient_light`、`proximity`、`mag`、`motion_detect(lsm6dso)` 等；真实加速度约 `0.09,0.38,9.86 m/s²` |

## 关键实现位置（设备）

- `/opt/p60usb/modules/`：`typec.ko.gz`、`phy-qcom-qmp-usbc.ko.gz`、`phy-qcom-qmp-combo.ko.gz`
- `/opt/p60slpi/bin/hexagonrpcd`、`/opt/p60slpi/modules/{fastrpc.ko,p60slpiovl.ko}`
- `/opt/p60sensors/`：P60 vendor + ODM 传感器配置（排除 `cape_dynamic_sensors.json`）
- `/usr/local/sbin/p60-{usb-phy,audio-up,bt-up,slpi-up}.sh`
- `/etc/systemd/system/p60-{usb-phy,audio-up,bt-up,slpi-up}.service` 及 gadget drop-in
- 详细报告：根目录 `P60_USB_ONLY_QMP_PERSIST_2026-12-22.md`、`P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md`、`P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md`、`P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md`

## 尚未完成

- 音频播放/耳机/扬声器路由
- GPU/DRM 显示栈（当前加载 DRM 有 simplefb 冻结风险）
- 触控边缘与全屏坐标（当前中央有效区）
- USB3 SuperSpeed / Type-C role / PD / DP alt-mode
- 蓝牙真实设备配对、BlueZ 用户态与 profile
- SLPI 的 `gyro`、ALS、proximity、mag 样本流验证（已枚举 available，本轮仅验证 accel）
- 相机 CAMSS、Modem、SSC 复杂传感器、LED/振动/闪光灯/背光等

## 已知注意

- `/opt/p60sensors` 依赖 P60 ODM 的 `cape_*` 配置和 `soc_id=540`；动态库 `sns_lsm6dso_normal.so` 等不在 P60 vendor/ODM 中，需排除 `cape_dynamic_sensors.json` 使用固件静态 LSM6DSO 驱动。
- 根分区非常紧张（2GB，已清理 systemd journal 约 184MB）；后续部署注意空间。
- USB/音频/蓝牙/SLPI 四套服务均独立可回退，真机测试后未修改任何启动分区。
