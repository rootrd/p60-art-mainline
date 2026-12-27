# P60 Art 2026-12-27：Denial Settings 锁屏预览花屏 / 缓慢滑动闪烁修复（GPUI Turnip 背景模糊）

> 设备：P60 Art（MNA-AL00A / SM8475），Arch Linux ARM aarch64，内核 `7.3.11 #31`，Denial Mobile 0.7.12，DroidLoom Android 17
> 关联：`P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md`（Arch + Denial + DroidLoom 基线）、`P60_ART_AUDIO_ANDROID_DENIAL_2026-12-26.md`（此前 Settings 滑动黑屏调查与 `DENIAL_NO_VULKAN=1`）
> 产物目录：设备 `/usr/local/lib/p60-vk-layer/`、`/usr/share/vulkan/explicit_layer.d/`、`/usr/local/bin/denial-settings-p60`；仓库 `arch-2026-12-26/`

## 1. 现象与定位

- 用户反馈：Settings → 壁纸页面里的“锁屏”预览是花屏（绿/洋红块状噪点与横向错位块）；Settings 缓慢上下滑动时一闪一闪。
- 实测抓图（`grim`）：
  - 唤醒后 `denialctl outputs` 显示 DSI-1 active；实际锁屏界面（时间 09:06、充电 100%）**显示正常、无花屏**。
  - Settings → 壁纸的“主屏幕”预览正常；只有“锁屏”预览出现块状错位/绿色洋红色块。
  - 滑动时顶部玻璃栏与页面背景出现不稳定的块状重绘（截图可见擦除/错位）。
- 结论：不是 DSI 面板、DSC、DPU 或 Denial 合成器输出损坏，问题在 **Denial Settings 自身的 GPUI/wgpu 渲染**。

## 2. 根因：GPUI `backdrop_blur` 的 compute 路径在 Turnip/Adreno 730 上错误

- Settings 是 GPUI（wgpu 31）独立 Wayland 客户端；启动日志：
  `Selected GPU adapter: "Turnip Adreno (TM) 730" (Vulkan)`，`GPUI instance data: storage-buffer-backed`。
- 代码定位（`denial-apps-src` 与 `denialwm/gpui`）：
  - 锁屏预览 `lock_preview.rs::lock_veil()` 调用 `.backdrop_blur(px(blur * fit))`，叠在壁纸图片上；顶部导航栏 `denial-look-gpui::glass_group()` 也使用 `.backdrop_blur(...)`，所以滚动时同样经过背景模糊路径。
  - `gpui_renderer_wgpu/src/wgpu_renderer/backdrop_blur.rs` 在适配器支持 `Rgba16Float` 存储图像且 `max_compute_workgroup_storage_size >= 9216` 时启用 **compute 路径**：`backdrop_blur_down.wgsl`（`cs_down16`，16×16 workgroup，9216 B shared memory）+ `backdrop_blur_gauss.wgsl`（`cs_gaussian_hv`，16×8 workgroup，9216 B shared memory，`pack2x16float`/`unpack2x16float` 与 storage buffer）。
  - Turnip Adreno 730 报告满足条件，但该 compute 模糊结果在设备上出现 workgroup 块状错误；`TU_DEBUG=noubwc` 只去掉绿/洋红噪点（UBWC 影响），块状模糊仍在；`TU_DEBUG=sysmem` 无效。强制回退到 GPUI 的 **fragment render-pass 模糊路径** 后图像完全正常。
  - 另实测 `VK_ICD_FILENAMES=/nonexistent` 强制 wgpu 走 GLES（FD730）后端时，GPUI 布局/图片严重缺失，不可用；因此不能全局切 GLES，必须保留 Vulkan + render-pass blur。

## 3. 修复：显式 Vulkan layer 隐藏 RGBA16F storage 能力（仅 Settings 进程）

- 新增最小显式 Vulkan layer `VK_LAYER_P60_no_rgba16_storage`（`p60vklimit.c` → `libp60vklimit.so`，aarch64）：
  - 拦截 `vkGetPhysicalDeviceFormatProperties` / `vkGetPhysicalDeviceFormatProperties2`；对 `VK_FORMAT_R16G16B16A16_SFLOAT` 清除 `linearTilingFeatures` / `optimalTilingFeatures` 的 `VK_FORMAT_FEATURE_STORAGE_IMAGE_BIT`。
  - wgpu 查询格式特性时认为 `Rgba16Float` 不支持 `STORAGE_BINDING`，`supports_compute_blur = false`，GPUI 自动走 render-pass 背景模糊（`backdrop_blur.wgsl` + render target 路径）。
  - layer 完整实现 instance/device 链（`vkNegotiateLoaderLayerInterfaceVersion`、`vkCreateInstance`、`vkCreateDevice`、`vkGetInstanceProcAddr`、`vkGetDeviceProcAddr` physical-device proc addr），不修改 Mesa/Turnip 本身。
- 安装位置：
  - `/usr/local/lib/p60-vk-layer/libp60vklimit.so`（70,560 B）
  - `/usr/share/vulkan/explicit_layer.d/p60_no_rgba16_storage.json`（`library_path` 指向上面的 `.so`，api_version 1.4.0）
  - `/usr/local/bin/denial-settings-p60` 包装脚本新增：
    `export VK_INSTANCE_LAYERS="VK_LAYER_P60_no_rgba16_storage${VK_INSTANCE_LAYERS:+:$VK_INSTANCE_LAYERS}"`
    （原文件备份 `/root/denial-settings-p60.bak_before_vklayer`；`LD_PRELOAD=/usr/lib/p60-storage-shim.so` 保留）
  - 仅 Settings 进程启用该 layer，不影响 Denial 合成器、DroidLoom 或其他 Vulkan 应用。

## 4. 验证

- 通过 `/usr/local/bin/denial-settings-p60` 启动（附加 `DENIAL_SETTINGS_LOG=/tmp/settings-diag.log`、`P60_VK_LAYER_DEBUG=1`）：
  - `settings-diag.log`：`Selected GPU adapter: "Turnip Adreno (TM) 730" (Vulkan)`；
  - stderr：`p60vklimit: masked RGBA16F storage (fp)` → 生效；设备创建与渲染无 loader 错误。
  - Settings → 壁纸页面：主屏幕/锁屏预览均正常，锁屏预览显示正确的模糊壁纸与时钟叠加，无绿/洋红块或错位块。
  - 触摸注入慢速上下滑动时抓图：顶部玻璃栏模糊正常、页面刷新无块状花屏。
- 实际锁屏界面另用 `grim` 抓图确认本身正常（非锁屏渲染问题）。
- 回退方法：恢复 `/root/denial-settings-p60.bak_before_vklayer` 到 `/usr/local/bin/denial-settings-p60` 并重启 Settings；或删除 `VK_INSTANCE_LAYERS` 导出行。

## 5. 文件与清理

- 仓库新增/更新：
  - `arch-2026-12-26/p60vklimit.c` — layer 源码
  - `arch-2026-12-26/libp60vklimit.so` — 设备构建的 aarch64 二进制
  - `arch-2026-12-26/p60_no_rgba16_storage.json` — 显式 layer manifest
  - `arch-2026-12-26/denial-settings-p60.sh` — 更新后的 Settings 包装脚本
- 设备临时文件（`/tmp/p60vk`、诊断日志、触摸注入脚本）已清理；未修改任何 Mesa/Turnip 包，未向 C 盘写入构建产物。
- 同日的相机 COSMIC/Flatpak 兼容修复（`/etc/udev/rules.d/99-p60-dma-heap.rules`、`p60-camera` 退出时复位 media graph）已记录在 `P60_ART_CAMERA_AUDIO_2026-12-27.md` 第 1.5 节并推送 commit `84577d2`。
