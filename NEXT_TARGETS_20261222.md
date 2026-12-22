# P60 下一阶段硬件目标清单（2026-12-22 更新）

> 本轮已完成：音频播放输出（TFA9874 + Senary MI2S）、BlueZ 用户态与扫描、SLPI gyro/ALS/mag 真实样本验证、**触控全屏 40×18 修复与冷启动固化**。

## 推荐顺序

### 1. 蓝牙真实设备配对/连接 —— 需要一台可信设备
- 现状：WCN6855 controller/QCA 固件/`hci0` + BlueZ 5.72 用户态全部就绪；扫描可发现真实设备（本轮发现 4 台）。
- 目标：指定一台用户可信设备，完成扫描→配对→连接→profile 验证；确认与 WiFi/音频并存稳定。
- 验收：`bluetoothctl pair/connect` 成功，设备显示 Connected；重连稳定。
- 风险：低；rootfs 空间需注意（当前约 64MB 空闲）。

### 2. SLPI proximity 触发样本与稳定性
- 现状：`accel`/`gyro`/`ALS`/`mag` 已读到真实样本；`proximity` `available=True`、流请求正常但静止状态无事件（on-change）。
- 目标：现场遮挡/接近触发 proximity 采样；确认所有传感器可稳定连续流；记录原始值和状态。
- 验收：proximity 至少出现 near/far 变化事件；不破坏既有传感器。
- 风险：低；只需复用 `/opt/p60slpi/tools/` 脚本。注意冷启动后等待约 1 分钟再查询。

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

## 建议下一轮直接开工

触控已收尾后，优先做**蓝牙可信设备真实配对/连接**（需指定设备）或 **SLPI proximity 物理遮挡触发**；两者风险低且不触及 DRM。GPU/DRM 继续单独评估。
