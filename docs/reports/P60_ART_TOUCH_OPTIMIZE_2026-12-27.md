# P60 Art 触控优化记录（v49，2026-12-27）

## 现象
- 系统界面、Denial 键盘、GPUI 应用（Settings 等）触控流畅；
- 但在 GNOME Software（“软件”）等桌面 GTK4 应用中：上下滑动异常，返回按钮经常点击无效、需要点很多次。

## 真实触控抓包发现
通过读取 `/dev/input/event0` 获取真实手指上报（不是合成注入）：

1. **坐标抖动**：轻点/按住期间，v48 驱动上报的原始质心坐标抖动可达约 ±10~25 物理像素（2× 缩放后约 ±5~12 逻辑像素）。GTK4 按钮点击容差小，抖动大时点击被取消；Denial shell / 键盘 / GPUI 容差大，所以系统界面无感。
2. **低压力幽灵第二触点**：主手指操作时，左边缘出现压力仅约 103 的额外触点（正常手指压力 255），位置 `(x=0, y≈1523)`。
   - v48 逻辑：只要当前已有触点，`min_weight` 就降到 `P60_TOUCH_HOLD_WEIGHT=70`，导致新幽灵点也会被创建成新 slot。
   - GTK4 收到多指事件后会干扰点击/滚动。

## 原厂资料检查（Synaptics S3911 / Huawei THP）
查看了提取的厂方驱动与 TouchComm 协议资料：

- `synaptics_thp.c` / THP 架构：使用 `0xC0` frame 作为正常触控数据路径（P60 固件不返回标准 `0x11` touch report，发送后为空闲）。
- 厂方优化主要在触控 IC 固件/TouchComm 动态配置层：
  - `CMD_SET_DYNAMIC_CONFIG = 0x24`
  - `DC_DISABLE_NOISE_MITIGATION = 0x02`
  - `DC_ENABLE_GRIP_SUPPRESSION = 0x0b`
  - `DC_ENABLE_FACE_DETECTION = 0x0e` 等
- vendor 标准触摸报告解析里有 `PALM` / `EDGE_TOUCHED` 分类，但上报的是固件已处理的对象，且宿主机端并未做额外坐标滤波；在 P60 的 `0xC0` 原始 40×18 网格路径下这些对象不可直接使用。
- 因此可移植到主线的部分，是在主机侧实现等价策略：**拒绝低压力/边缘幽灵触点** + **对电容网格质心做低通滤波**。

## v49 驱动修改（`drivers/touch/thp/v49/`）
基于 v48（`p60thp_input.c`）：
1. `struct p60thp_touch` 增加 `raw_x/raw_y` 保留未滤波原始坐标；
2. 匹配使用 raw 坐标，上报坐标做低通：`x += (raw_x - x) / 3`（大跳变 >400px 立即跟随，避免丢跟踪）；
3. 新触点创建强制要求 `pressure >= P60_TOUCH_START_WEIGHT` (160)，即已有手指在屏时也不接受低压力新 blob（拒绝幽灵/边缘误触）；
4. 保留 v48 的 40×18 网格、4 连通分量、峰值拆分、最近邻跟踪、protocol B 10 slots、基线 `>>5`、poll_ms=6。

## 验证与部署
- 编译：WSL 内核树 `/root/linux-7.3.11-p60`，`ARCH=arm64 LLVM=1` 外部模块；vermagic `7.3.11 SMP preempt mod_unload aarch64`。
- 部署：`/opt/p60touch/7.3.11/p60thp_input.ko`（408448 B，md5 `02a5c7754bf9975ff113cb2791204944`），备份 v48 为 `p60thp_input.ko.bak_v48_20261227`。
- 已热卸载 v48、加载 v49 并重启 `denial.service` 验证：模块加载成功、`/dev/input/event0` 正常、触控事件进入 Denial。
- 用户实际确认：**“现在这版比之前好太多了，在软件里不会点击没反应了”**。
- 回退：恢复 `/opt/p60touch/7.3.11/p60thp_input.ko.bak_v48_20261227` 后重启或重新加载模块即可。
