# 2026-12-22 Ubuntu 24.04 状态（USB / 音频 / 蓝牙 / SLPI-SSC / 触控 / 2026-12-24 GPU+DRM 更新）

> 内核：`6.17.0-rc1-gc25f056e0c20-dirty #27`
> 2026-12-24 起显示基线：**DRM/KMS + Adreno 730 GPU**（`/dev/dri/card0` + `renderD128`，Xorg modesetting + glamor FD730，DSI-1 1220x2700@120Hz）；此前 simplefb + Xorg fbdev 为历史基线
> 未刷写启动分区；`/lib/modules.off` 与 `/etc/modprobe.d/p60-nodrm.conf` 保留，`/lib/modules` 仍无符号链接。

> **2026-12-24 更新（GPU + DRM/KMS 打通并冷启动固化）**：`p60-display-up.service` 开机自动按 `p60gpuovl → p60nomodeset + p60dispfix`（含 GPU SMMU `iommu@3da0000` 启用）→ `msm.spp2.ko` → `panel-p60-mna-c07` 拉起；`DSI-1 connected/enabled/enabled`、`dpms=On`、`xrandr 1220x2700 120.00*+`、`/sys/kernel/debug/dri/0/gpu` `gpu-initialized: 1`、Xorg `glamor X acceleration enabled on FD730`、EGL `GL_VENDOR: freedreno` / `GL_RENDERER: FD730` / OpenGL ES 3.2 Mesa 25.2.8。sysrq 冷重启验收后 USB/WiFi/触控/音频/SLPI/蓝牙服务全部 active，USB + WiFi SSH 均可用。详见 **`P60_GPU_DRM_BRINGUP_2026-12-24.md`**。注意：有序 `systemctl reboot` 在 DRM 加载下仍可能卡住，用 `sync; echo b > /proc/sysrq-trigger` 或强启；`p60-ssh.sh` 自动全扫 `192.168.3.0/24` 应对 WiFi 动态 IP。

> **2026-12-23 更新**：SLPI proximity 遮挡触发已验证（msg769 `raw_adc` 基线 ~541→遮挡 654–810→松开 453–509，`near_far` 仍 0），报告 `P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md`；蓝牙 HCI/扫描正常但外部不可见，排查显示扩展广播命令成功却无空中包，GPIO82 实为 SW_CTRL input（不可强制输出高），已排除 NVM/固件/电源轨/地址/WiFi 关联，详见 `P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md`。设备曾因 WiFi 卸载实验离线，恢复后需检查 WiFi/BT 服务并恢复原厂 firmware/NVM。

## 已恢复并开机自启

| 子系统 | 状态 | 关键产物/证据 |
|---|---|---|
| 显示 | ✅ **DRM/KMS + Adreno 730 GPU**（2026-12-24） | `/dev/dri/card0` + `renderD128`；DSI-1 1220x2700@120 enabled/dpms On；`gpu-initialized: 1`；Xorg modesetting + glamor FD730；`p60-display-up.service` 自启（`drivers/display/drm-gpu/`，报告 `P60_GPU_DRM_BRINGUP_2026-12-24.md`）；旧 simplefb+fbdev 为历史基线 |
| WiFi | ✅ ath11k + DHCP + SSH | `p60-wifi.service` |
| USB data | ✅ USB2 RNDIS+ACM + SSH | `p60-usb-phy.service` + USB-only QMP（`typec → qmp-usbc → qmp-combo`），无 DRM 依赖；UDC `a600000.usb`，`usb0=192.168.42.1/24` |
| 音频采集 | ✅ VA DMIC capture | `p60-audio-up.service`；声卡 `0 [SM8450HDK]`；`pcmC0D2c` 非零 PCM |
| 音频播放 | ✅ 扬声器 TFA9874 + Senary MI2S | 1 kHz 播放，VA DMIC 回采 1000 Hz 主峰 139.4（底噪 1.6）；48 kHz / S32_LE / 2ch；BCLK 3.072 MHz；`p60audioout.ko` + `snd-soc-tfa9872.ko` + 更新拓扑 |
| 电池/供电 | ✅ | `p60-power-adc.service`；`Charging`，capacity/voltage/current/online 动态值；ADSP running |
| ADC/thermal | ✅ | 19 路 IIO 输入，37 个 thermal 节点 |
| 蓝牙 controller | ✅ WCN6855 + QCA 固件 | `p60-bt-up.service`；UART `serial@894000` @3.2Mbps；`hci0`，BD_ADDR `01:00:00:00:60:02`；HCI/LE scan 成功 |
| 蓝牙用户态 | ✅ BlueZ 5.72 | `bluetooth.service` enabled/active；adapter `02:60:00:00:00:01` powered；真实扫描到 4 台设备；未对陌生设备执行配对 |
| SLPI/SSC | ✅ remoteproc + FastRPC + 传感器样本 | `p60-slpi-up.service`；`accel`/`gyro`/`ambient_light`/`mag` 均读到真实样本；`proximity` 流可用但 on-change 静止无事件 |
| 触控 | ✅ 全屏 40×18 网格 | `p60thp_input` v46（offset=4/720 格/raw row→X、raw col→Y），`p60-touch.service` 自启；四角+四边+中心 9/9 点通过；`p60-touch-cal.sh` identity CTM；冷启动验证通过 |

## 关键实现位置（设备）

- 音频：
  - `/opt/p60snd/{p60audioout.ko,snd-soc-tfa9872.ko}`
  - `/opt/p60snd/modules/snd-soc-sc8280xp.ko`
  - `/opt/p60audio/modules/{q6apm-lpass-dais.ko,snd-q6apm.ko,snd-q6dsp-common.ko}`
  - `/usr/lib/firmware/updates/qcom/sm8450/SM8450-HDK-tplg.bin`（含 Senary MI2S/MFC 图）
  - `/usr/local/sbin/p60-audio-up.sh`（加载 TFA 驱动、覆盖层、设置 DMIC + i2s2 pinmux）
  - 测试脚本：`/opt/p60audio/tools/p60-audio-{play,spectrum,capture}-test.py`
  - 回退备份：`/opt/p60audio/backup/`、`/opt/p60audio/modules/*.pre-tfa`、`/opt/p60snd/modules/*.pre-tfa`、`/opt/p60snd/backup/`
- 蓝牙：BlueZ 5.72 + libasound2t64/libasound2-data/libdw1t64；离线 deb 在 `O:\agent-tmp\p60-bt-persist\debs\`
- SLPI：`/opt/p60slpi/bin/hexagonrpcd`、`/opt/p60slpi/modules/`、`/opt/p60sensors/`；辅助脚本在 `/opt/p60slpi/tools/`
- 触控：
  - `/opt/p60touch/p60thp_input.ko`（v46，备份 `/opt/p60touch/p60thp_input.ko.v45.20261222`）
  - `/usr/local/sbin/p60-touch-cal.sh`（identity CTM，备份 `/opt/p60touch/p60-touch-cal.sh.bak_v45`）
  - 源码/补丁/模块：`drivers/touch/thp/v46/`、`ubuntu/p60thp-v45-to-v46.patch`、`drivers/touch/modules/p60thp_input.ko`
  - 证据：`logs/evidence/touch-2026-12-22/survey2.log`、`logs/evidence/touch-2026-12-22/verify1.log`
- 详细记录：
  - `P60_TOUCH_FULL_GRID_FIX_2026-12-22.md`
  - `P60_AUDIO_BT_SENSORS_ONE_SHOT_2026-12-22.md`
  - `P60_USB_ONLY_QMP_PERSIST_2026-12-22.md`
  - `P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md`
  - `P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md`
  - `P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md`

## 尚未完成 / 下一步

- 触控全屏修复已完成（2026-12-22）；待下次 USB 连接取回冷启动后 `/root/p60_touch_verify5.log` 补录
- 蓝牙指定可信设备后的真实配对/连接与 profile 验证
- SLPI proximity 物理遮挡触发样本；传感器长时间流稳定性
- GPU/DRM 显示栈（加载 DRM 有 simplefb 冻结风险，需要单独实验）
- USB3 SuperSpeed / Type-C role / PD / DP alt-mode
- 相机 CAMSS、Modem、复杂 SSC 传感器、LED/振动/闪光灯/背光

## 已知注意

- SLPI 冷启动后传感器服务需要几十秒初始化；过早查询会得到 `sns_result=5` 或空 SUID 列表，等待约 1 分钟后恢复正常。不要在 FastRPC 活跃时重启 `p60-slpi-up`（会造成设备异常重启）。
- 音频播放 `snd_pcm_drain()` 返回 `-EIO`（-5），但写入帧均正常消费、扬声器实际出声；`drop/close` 正常。
- TFA9874 在 I2C-0 `0x34`，有效数字音频线为 Senary MI2S **SD1（GPIO16）**；BCLK 时钟来自 `q6prmcc LPASS_CLK_ID_SEN_MI2S_IBIT`（DT child `dai@93`）。
- 根分区仍紧张（2GB，清理后约 62–64MB 空闲）；后续部署注意空间。
- 触控原始帧 0xC0 payload 为 795 个 int16：`vals[0:4]` 元数据，`vals[4:724]` 为 40×18 有效网格，`vals[724:795]` 为垃圾尾部；debugfs 已改为读取独立 `dbg_buf` 避免竞态。
- 所有新增音频模块/覆盖层均独立，保持 `/dev/dri` 不存在、未加载 DRM。
