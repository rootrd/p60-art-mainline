# P60 下一阶段硬件目标清单（2026-12-22）

## 推荐顺序

### 1. 音频播放输出（耳机/扬声器）—— 首选
- 现状：ADSP + q6/APR + SM8450HDK 声卡 + 两个 playback PCM（`pcmC0D0p`/`pcmC0D1p`）已存在，VA DMIC capture 已出非零 PCM。
- 目标：确认 playback PCM 能打开、设置参数、播放非静音波形，并验证耳机/扬声器实际响；不要在未验证路由前假定硬件已通。
- 验收：`/proc/asound/cards`、PCM open/set_params/write 返回成功；真实扬声器/耳机输出可听或回采非零；不加载 DRM。
- 风险：低-中；可能需要补充 WSA/耳机 codec 路由或 mixer，但不会触碰显示栈。

### 2. 蓝牙用户态配对/连接 —— 快速补全
- 现状：WCN6855 controller、QCA 固件、`hci0`、LE scan HCI 命令均已通过。
- 目标：部署最小 BlueZ/mgmt 用户态或现有蓝工具，完成扫描真实设备、配对、连接与数据/音频 profile 验证。
- 验收：`hci0` up，扫描到真实设备，完成一次配对/连接；蓝牙与 WiFi 并存稳定。
- 风险：低；主要是用户态包和 rootfs 空间（当前仅约 65MB 空闲）。

### 3. SLPI 其他传感器样本验证 —— 低成本增量
- 现状：`gyro`、`ambient_light`、`proximity`、`mag`、`motion_detect` 均已枚举且 `available=True`。
- 目标：分别读取 `gyro`（转动变化）、ALS/proximity（遮挡变化）、mag 的连续样本并记录原始值/状态。
- 验收：每个传感器至少 3-5 个真实变化样本；不破坏 `accel` 通路。
- 风险：低；只需要复用现有 `p60-ssc-probe.py`/`p60-ssc-read.py`。

### 4. 触控边缘/全屏坐标 —— 已有深入调查，按需继续
- 现状：中央有效区 1:1；边缘不可达，疑似 40×19 网格被截断/边缘阈值过低/CTM 映射问题。
- 目标：按 `STATUS_20261220_ubuntu_touch_help_wanted.md` 中的 N=760/clamp/边缘阈值方案做单变量实验，补齐四角/边缘点。
- 验收：全屏 1220×2700 四角、边缘、中心均可点击；重启后重复。
- 风险：中；已有较多历史现场，避免改变显示栈。

### 5. GPU / DRM 显示栈 —— 高价值但高风险
- 现状：simplefb + Xorg fbdev 正常；加载 DRM 会冻结物理画面；历史上 Debian + DRM=y 曾让 Adreno 730/GMU 初始化。
- 目标：先在可回滚的单独启动配置里定位 DRM 与 simplefb 冲突，再验证 DRM modeset、GPU firmware/GMU 和真实 render workload。
- 验收：不会冻结当前 simplefb；`/dev/dri/card0`、GPU initialized、真实 3D/render workload；保留 USB/串口/WiFi 回退。
- 风险：高；需要单独 boot/DT/DRM 实验，不建议在无回退时直接在当前 Ubuntu 加载。

### 6. 其他
- 蓝牙/相机/Modem/CAMSS：相机和 Modem 仍是主线支持缺口，暂列 blocked。
- LED / 振动 / 闪光灯 / 背光：可作为小目标，先做 DT/sysfs 盘点。
- USB3 SuperSpeed / Type-C role / PD / DP alt-mode：待 USB2 固化后单独推进。

## 建议下一轮直接开工

**先做音频播放输出（耳机/扬声器）**；它是现有工作栈的自然延伸，不涉及 DRM，风险最低且能补全已恢复的音频子系统。随后做 `gyro/ALS/proximity/mag` 样本验证和蓝牙真实配对。
