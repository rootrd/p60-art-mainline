# P60 下一阶段硬件目标清单（2026-12-23 更新）

> 已完成：音频播放输出（TFA9874 + Senary MI2S）、BlueZ 用户态与扫描、SLPI gyro/ALS/mag 真实样本验证、**触控全屏 40×18 修复与冷启动固化**、**SLPI proximity 遮挡触发原始数据验证**（msg769 raw_adc，near_far 仍 0），蓝牙对外不可见已完成初步归因（TX 射频侧）。

## 推荐顺序

### 1. 蓝牙对外不可见 / 射频发射排查
- 现状：WCN6855 controller/QCA 固件/`hci0` + BlueZ 5.72 用户态全部就绪，LE scan RX 与扩展广播 HCI 命令全部成功；但 PC/手机/Pad 收不到 p60 的任何 BLE/经典广播。已排除 GPIO82 方向、XO 时序、2.8V `pmr735a_l7` 天线开关、vendor/上游 NVM 与固件、BD address、BlueZ advertising instance、WiFi 关联共存。
- 关键更正：GPIO82 是 WCN 输出的 `SW_CTRL`，host 必须 input，不可用模块强制输出高。
- 下一步：恢复设备后先恢复原厂 firmware/NVM；验证 mainline ath11k 通用 ELF BDF 与 P60 `mona_wcn6856_al00_va_bdwlan.bin`（旧 CLD 格式）对 GRFC/天线开关的差异；若仍无解按 BT PA/天线硬件通路排查。详见 `P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md`。
- 风险：中；不要再在未确保自动恢复的情况下停 WiFi 服务/卸载 ath11k 驱动。

### 2. SLPI proximity near/far 阈值与长稳
- 现状：遮挡触发 raw_adc 已明确（静止 ~541 → 遮挡 654–810 → 松开 453–509），`near_far` 仍恒 0；工作实例与重复实例/ALS 已区分。
- 目标：确认 TCS3718 threshold/calibration 或 P60 实际 proximity 判定路径，使 `near_far` 翻转；确认长时间流稳定。
- 验收：遮挡/移开出现 near/far 状态变化，且不破坏 ALS/accel/gyro/mag。
- 风险：低；目标配置文件已备份并验证恢复方法（见 `P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md`）。

### 3. GPU / DRM 显示栈 —— 高价值高风险（已记录拆分计划）
- 拆分计划见 `P60_DRM_GPU_SPLIT_PLAN_2026-12-22.md`：阶段 0 基线隔离 → 1 共享依赖解耦 → 2 固件/SCM 链 → 3 时钟/供电/SMMU/DT → 4 CPU dumb buffer 的可见 KMS → 5 GPU-only render node → 6 GPU+KMS → 7 背光/DP。
- 现状：simplefb + Xorg fbdev 正常；加载 DRM 会冻结物理画面；历史 Debian + DRM=y 曾初始化 Adreno 730/GMU。
- 目标：先在可回滚的单独启动配置/实验核中定位 DRM 与 simplefb 冲突，再验证 DRM modeset、GPU firmware/GMU 与真实 render workload。
- 验收：不冻结当前 simplefb；`/dev/dri/card0`、GPU initialized、真实 3D/render workload；保留 USB/串口/WiFi 回退。
- 风险：高；不要在无回退时直接在当前 Ubuntu 加载 DRM。

### 4. 其他
- USB3 SuperSpeed / Type-C role / PD / DP alt-mode：单独推进，保留 USB2 O 盘固化基线。
- LED / 振动 / 闪光灯 / 背光：先做 DT/sysfs 盘点。
- 相机 CAMSS、Modem：仍是主线支持缺口，暂列 blocked。
- 音频后续：耳机/USB-C 数字音频、第二扬声器/双 PA 校准、音量/低功耗路由按需继续。

## 已完成

- ✅ 触控全屏 40×18 修复：`p60thp_input` v46 + identity CTM；四角/四边/中心 9/9 点通过；冷启动自动加载。记录见 `P60_TOUCH_FULL_GRID_FIX_2026-12-22.md`。
- ✅ SLPI proximity 遮挡触发原始数据：msg769 `raw_adc` 基线 ~541 → 遮挡 654–810 → 松开 453–509（两轮可复现），`near_far` 仍 0；记录见 `P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md`。
- 🟡 蓝牙对外可见性：已归因到 TX 射频侧（HCI 命令成功但空中无包），记录见 `P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md`，尚未完成真实配对。

## 建议下一轮直接开工

触控已收尾后，优先做**蓝牙可信设备真实配对/连接**（需指定设备）或 **SLPI proximity 物理遮挡触发**；两者风险低且不触及 DRM。GPU/DRM 继续单独评估。
