# P60 下一阶段硬件目标清单（2026-12-22 更新）

> 本轮已完成：音频播放输出（TFA9874 + Senary MI2S）、BlueZ 用户态与扫描、SLPI gyro/ALS/mag 真实样本验证。

## 推荐顺序

### 1. 触控边缘/全屏坐标 —— 当前首选
- 现状：中央有效区 1:1；边缘不可达，疑似 40×19 网格被截断/边缘阈值过低/CTM 映射问题。
- 目标：按 `STATUS_20261220_ubuntu_touch_help_wanted.md` 中的 N=760/clamp/边缘阈值方案做单变量实验，补齐四角/边缘点。
- 验收：全屏 1220×2700 四角、边缘、中心均可点击；重启后重复。
- 风险：中；不与显示/音频耦合，避免加载 DRM。

### 2. 蓝牙真实设备配对/连接 —— 需要一台可信设备
- 现状：WCN6855 controller/QCA 固件/`hci0` + BlueZ 5.72 用户态全部就绪；扫描可发现真实设备（本轮发现 4 台）。
- 目标：指定一台用户可信设备，完成扫描→配对→连接→profile 验证；确认与 WiFi/音频并存稳定。
- 验收：`bluetoothctl pair/connect` 成功，设备显示 Connected；重连稳定。
- 风险：低；rootfs 空间需注意（当前约 64MB 空闲）。

### 3. SLPI proximity 触发样本与稳定性
- 现状：`accel`/`gyro`/`ALS`/`mag` 已读到真实样本；`proximity` `available=True`、流请求正常但静止状态无事件（on-change）。
- 目标：现场遮挡/接近触发 proximity 采样；确认所有传感器可稳定连续流；记录原始值和状态。
- 验收：proximity 至少出现 near/far 变化事件；不破坏既有传感器。
- 风险：低；只需复用 `/opt/p60slpi/tools/` 脚本。注意冷启动后等待约 1 分钟再查询。

### 4. GPU / DRM 显示栈 —— 高价值高风险
- 现状：simplefb + Xorg fbdev 正常；加载 DRM 会冻结物理画面；历史 Debian + DRM=y 曾初始化 Adreno 730/GMU。
- 目标：先在可回滚的单独启动配置/实验核中定位 DRM 与 simplefb 冲突，再验证 DRM modeset、GPU firmware/GMU 与真实 render workload。
- 验收：不冻结当前 simplefb；`/dev/dri/card0`、GPU initialized、真实 3D/render workload；保留 USB/串口/WiFi 回退。
- 风险：高；不要在无回退时直接在当前 Ubuntu 加载 DRM。

### 5. 其他
- USB3 SuperSpeed / Type-C role / PD / DP alt-mode：单独推进，保留 USB2 O 盘固化基线。
- LED / 振动 / 闪光灯 / 背光：先做 DT/sysfs 盘点。
- 相机 CAMSS、Modem：仍是主线支持缺口，暂列 blocked。
- 音频后续：耳机/USB-C 数字音频、第二扬声器/双 PA 校准、音量/低功耗路由按需继续。

## 建议下一轮直接开工

**先做触控边缘/全屏坐标**；这是当前用户可见度最高且不涉及 DRM 的剩余问题。蓝牙配对需用户指定可信设备；SLPI proximity 需现场遮挡触发。
