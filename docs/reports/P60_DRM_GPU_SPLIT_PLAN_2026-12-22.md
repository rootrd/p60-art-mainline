# P60 Art DRM / GPU 拆分与逐项 bring-up 计划（2026-12-22 记录）

> 状态：先记录，暂不动当前 Ubuntu simplefb 稳定基线。
> 目标：像 USB-only、音频、触控一样，把 DRM/GPU 拆成可单独验证、可回退的小块，逐项攻破，避免“一加载 DRM 就冻结 simplefb，同时 USB/GPU/面板全混在一起”。

## 1. 结论：GPU 与 DRM 的关系

- **DRM 是内核图形/显示框架**（Direct Rendering Manager，不是数字版权管理），负责 KMS 显示管线、GEM/dma-buf 缓冲区、`/dev/dri/card0` 与 `/dev/dri/renderD128`。
- **GPU 是渲染/计算硬件**；主线 Adreno 驱动 `msm` 本身就是一个 DRM 驱动，因此 GPU 和显示共用 DRM 核心，不能完全独立。
- 但逻辑上可拆成：
  1. **DRM/KMS 显示层**：把画面送到屏幕（DPU/DSI/PHY/panel/时钟/供电/背光/SMMU）。
  2. **GPU 渲染层**：Adreno 730/GMU/GPUCC/GPU SMMU/固件/Mesa。
- 只修 GPU、不修 KMS：最多能跑离屏/headless 渲染；手机屏幕仍是 simplefb，看不到 GPU 输出。只修 KMS、不修 GPU：屏幕能亮，但只能 CPU 软件渲染，没有 3D/合成加速。

## 2. 影响 DRM 的全部依赖层

| 层 | P60 具体部件 / 驱动 / 文件 | 作用与风险 |
|---|---|---|
| DRM 核心 | `drm.ko`、`drm_kms_helper`、`drm_display_helper`、`drm_mipi_dsi`、`drm_dp_aux_bus`、`drm_gpuvm`、`gpu-sched`、`drm_exec`、`drm_client_lib`、`cec`、`backlight` | 提供 `/dev/dri`、KMS、GEM ioctl；缺失则无用户态图形接口 |
| KMS 显示链 | `msm-mdss`、DPU (`ae01000.display-controller`)、DSI host (`ae94000.dsi`)、DSI 7nm 6G C-PHY、`panel-p60-mna-c07`（`huawei,p60-mna-310-c07`，command mode + DSC 2 slice） | 决定屏幕是否亮、modeset、实际帧刷新；不能只看 CRTC active/IRQ |
| 显示时钟/供电/引脚 | `dispcc-sm8450`、DSI PLL/pclk/byteclk、`vdda`、`vdds`、`refgen`、面板供电/复位 GPIO/pinctrl、背光 | pclk/byteclk 错误会 `-22`；供电/复位错则黑屏；历史 Round49 面板无标准 backlight device |
| GPU | Adreno 730 (`gpu@3d00000`)、GMU (`gmu@3d6a000`)、`gpucc-sm8450`、GPU 电源域/OPP/thermal、GPU SMMU (`3da0000.iommu`) | GMU/ringbuffer/render node/实际 3D 加速 |
| GPU 固件/安全链 | `qcom_scm`、`qcom_mdt_loader`、PAS/PIL；P60 vendor-signed `a730_zap.mbn/.mdt/.b00/.b01/.b02/.elf`、`a730_sqe.fw`、`gmu_gen70000.bin` | 通用 linux-firmware 的 zap 被华为 SCM 拒绝 `-22`；必须 vendor-signed P60 zap |
| IOMMU/SMMU | `arm-smmu`、`qcom-iommu`、MDSS/GPU SMMU 域、reserved-memory | context fault；Round45 用 `qcom_smmu_client_of_match` identity 兼容绕过，正式应带上游补丁 |
| 内存/缓存/带宽 | `llcc-qcom`、`ocmem`、`ubwc_config`、ICC/interconnect、GEM/dma-buf | 显示/GPU 缓冲、带宽、稳定性 |
| USB/Type-C/DP 共享 PHY | `phy-qcom-qmp-combo`、`typec`、`aux_bridge`、`drm_dp_aux_bus`、DP alt-mode/HPD | 之前加载 QMP Combo 会拉起 `aux_bridge → drm_kms_helper → drm` 并冻结 simplefb；USB-only 已拆分 |
| 启动/DT/用户态 | 内核 config、DT overlays（mdss/dpu/dsi/phy/panel/gpu/gmu、graph remote-endpoint、phy-type、firmware-name）、`nomodeset/video_nomodeset`、Mesa/freedreno/libdrm、Xorg modesetting/glamor 或 Wayland、fbdev 配置 | DT 错位/probe 失败；Xorg 仍走 fbdev 则无 GPU 合成；配置不当可 OOM |

历史证据：Round49 曾让 DRM/KMS 输出 1220×2700@120Hz（DPU+DSI CPHY+DSC 2 slice）；Round55 用 vendor-signed `a730_zap` 让 Adreno 730/GMU 初始化到 `gpu-initialized: 1`。但当前 Ubuntu 仍是 no-DRM simplefb 基线，历史状态不能直接当作当前。

## 3. 逐项拆分顺序

### 阶段 0：离线准备与基线隔离
- 固化当前 simplefb + USB-only + touch/audio/BT/SLPI 基线。
- 在 O 盘建立独立 DRM 实验工作树/构建目录与独立启动配置，保留原 simplefb 启动项和 USB SSH 回退。
- 盘点 `drm/msm/panel/GPU 固件/DT overlay/脚本` 清单，不在当前 Ubuntu 直接加载 DRM。

### 阶段 1：解耦共享依赖
- 保留 USB-only QMP，确保 USB/Type-C 不自动拉 DRM/aux_bridge。
- 将 `aux_bridge/HPD`、DP alt-mode 的 DRM 依赖显式隔离，需要 DP 输出时再单独开启。
- 明确 `nomodeset/video_nomodeset`、fbcon/simplefb 与 DRM 切换条件，避免加载 DRM 抢走 simplefb。

### 阶段 2：固件与启动认证链
- 校验 P60 vendor GPU 固件路径/哈希：`a730_zap.*`、`a730_sqe.fw`、`gmu_gen70000.bin`。
- 单独确认 `qcom_scm`/`mdt_loader` PAS 认证链不再报 `-22`。

### 阶段 3：时钟、供电、引脚、SMMU、DT（不点亮屏幕）
- 逐项验证 `dispcc-sm8450`、`gpucc-sm8450`、`rpmhpd`、ICC/LLCC、面板供电、DSI PHY 供电、reset/GPIO。
- 处理 MDSS/GPU SMMU：优先上游 `qcom_smmu_client_of_match` 补丁，避免长期依赖 compatible hack。
- 准备 `display-only` 与 `gpu-only` 两套 DT overlay。

### 阶段 4：先做可见的 DRM/KMS（禁用 GPU）
- 只加载 DRM 核心 + msm 显示部分（MDSS/DPU/DSI/PHY/panel），GPU 节点禁用。
- 用 CPU dumb buffer 做纯色/渐变/跳动帧测试，不依赖 Adreno。
- 验收：物理屏幕实际帧变化且无旧帧；`/dev/dri/card0` 存在；modeset 可用。不能只凭 CRTC active 或 DSI IRQ 判定。

### 阶段 5：GPU-only 验证（不改屏幕）
- 启用 GPU/GMU/GPUCC/GPU SMMU，显示侧可保持禁用或独立实验启动。
- 验收：GMU firmware 加载、`gpu-initialized: 1`、ringbuffer/GPU IRQ、`/dev/dri/renderD128`、Mesa headless/offscreen render。

### 阶段 6：GPU + KMS 合并
- 切到 Xorg modesetting/glamor 或 Wayland 合成器，验证真实 GLES/Vulkan workload、帧率、DPMS、OOM/稳定性。
- 确认不破坏 USB/音频/触控/WiFi；保留回退 simplefb。

### 阶段 7：背光、DP/Type-C、显示扩展
- 背光/亮度控制单独做。
- DP alt-mode/USB-C 显示在 DRM 稳定后再单独接，不重新耦合 USB 基线。

## 4. 每阶段通用验收原则

- 每次只改一个变量（config / overlay / module / 用户态配置）。
- 离线构建产物全部放 O 盘，不落 C 盘。
- 每阶段都有明确 `preflight / apply / verify / rollback` 步骤与日志。
- 不在设备上直接加载会抢占当前 simplefb 的 DRM 模块；实验前先确认回退启动项。
- 关键判据尽量用物理屏幕帧变化、真实 render workload、dmesg/寄存器，而不是单一 ready/active 标志。

## 5. 历史参考

- `round45_display_try_20261218.md`、`round46_display_after_reboot_20261218.md`
- `round47_display_pixel_clock_diagnosis_20261218.md`、`round48_display_cphy_mux_patch_20261218.md`
- `round49_display_120hz_lit_20261218.md`、`round51_gpu_a730_partial_20261218.md`
- `round55_night_gpu_adc_slpi_ui_20261218.md`
- `P60_DISPLAY_VENDOR_FORENSICS_HANDOFF_2026-12-21.md`（H 盘）
- `STATUS_20261220_ubuntu_touch_help_wanted.md`
