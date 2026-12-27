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
  - `arch-2026-12-26/denial-settings-p60.sh`、`src/p60-storage-shim/denial-settings-p60.sh` — 更新后的 Settings 包装脚本（VK layer + `TU_DEBUG=sysmem`）
  - `src/p60-storage-shim/p60-settings-wrapper-fix.sh` — 安装 `/usr/lib/denial-apps/settings` 的 pacman hook 脚本（同样写入 VK layer + `TU_DEBUG=sysmem`）
- 设备临时文件（`/tmp/p60vk`、诊断日志、触摸注入脚本）已清理；未修改任何 Mesa/Turnip 包，未向 C 盘写入构建产物。
- 同日的相机 COSMIC/Flatpak 兼容修复（`/etc/udev/rules.d/99-p60-dma-heap.rules`、`p60-camera` 退出时复位 media graph）已记录在 `P60_ART_CAMERA_AUDIO_2026-12-27.md` 第 1.5 节并推送 commit `84577d2`。


## 6. 追加修复（2026-12-27 下午）：缓慢上下滑动残留黑帧/闪烁 —— Turnip GMEM 路径，`TU_DEBUG=sysmem`

用户反馈第一次修复后锁屏预览正常、滑动明显改善，但 Settings 里缓慢上下滑动**仍能看到闪烁**。用 `wf-recorder` 60fps 录屏并逐帧分析发现：半透明（glass/blur）Settings 窗口在平滑滚动时，每隔约 0.1~0.2 秒会出现 1~4 帧的**大块黑色/缺失区域**（平均亮度从 ~42 掉到 ~31，单帧缺失可达 30% 画面）；这正是肉眼看到的“一闪一闪”。（此前 `grim` 单帧抓图看不出来。）

### 6.1 排除项与根因
- 将 Settings 材质设为“实色”（`appearance.transparencyMode=off`）后，黑帧 drops 从 15/段降到 2 左右，说明问题只在**半透明窗口（window glass/material）路径**触发。
- 以下均已实测无效（仍有 10~18 次 drops/段）：
  - Vulkan layer 在 `vkQueuePresentKHR` 前强制 `vkQueueWaitIdle`（排除客户端 GPU 未完成/缺 fence）；
  - 二进制临时屏蔽 GPUI `frame_snapshot` 优化（排除 GPUI 快照复制；已恢复原 `settings.real`）；
  - Denial `DENIAL_PLANES=off`、`DENIAL_COMPOSER_CATCH_UP=redraw`、`appsRealGlass=false`、`transparencyMode=blur`、`glass.blurSigma=0/refraction=0`；
  - Denial 合成器使用 GLES（`DENIAL_NO_VULKAN=1`）或 Vulkan Stagecraft 均会复现。
- 根因：**Turnip 在 Adreno 730 上的 tiled GMEM 渲染路径**在 Settings 半透明窗口滚动、连续重绘时会产生上述缺失/黑块帧；在 Settings 环境加入 `TU_DEBUG=sysmem`（强制 Turnip 渲染 pass 使用系统内存路径）后，60fps 慢速滚动录屏 drops 变为 **0**：
  - Wallpaper 页：0/138 帧；
  - Settings 首页长列表：0/242 帧。
- 注意：此前第 2 节中 `TU_DEBUG=sysmem` 对 **compute backdrop blur 花屏**无效（那由 RGBA16F storage 能力触发，需第 3 节 Vulkan layer）；`sysmem` 解决的是之后发现并定位的 **GMEM 渲染缺失黑帧/闪烁**，两者互补。

### 6.2 修复内容与持久化
- Settings 的两个包装脚本都追加：
  `export TU_DEBUG="sysmem${TU_DEBUG:+,$TU_DEBUG}"`
- 同时修复一个持久化遗漏：桌面入口 `org.denialwm.Settings.desktop` 的 `Exec=/usr/lib/denial-apps/settings` 之前仍是旧包装脚本（只有 `/usr/local/bin/denial-settings-p60` 带 layer）；现在 `/usr/lib/denial-apps/settings`（由 `/usr/local/sbin/p60-settings-wrapper-fix.sh` 生成，pacman hook 维护）与 `/usr/local/bin/denial-settings-p60` 都包含 VK layer 与 `TU_DEBUG=sysmem`。
- 还原测试期间的临时改动：
  - `/etc/denial/session.conf` 恢复为原配置（`DENIAL_NO_VULKAN=1`、`FD_MESA_DEBUG=noubwc`，移除测试用的 `DENIAL_PLANES`/`DENIAL_COMPOSER_CATCH_UP`）；
  - `settings.real` 恢复原厂二进制（未保留 `frame_snapshot` patch）；
  - Vulkan layer `.so` 恢复原版（不含 `vkQueueWaitIdle` 测试 hook；md5 `41af6231a8fae26db4294587d4972bc1`）；
  - Settings 设置恢复用户原值（`appsRealGlass=true`、`transparencyMode=glass`、`blurSigma=15.9`、`refraction=0.4`、`dispersion=0.0`）。
- 验证：恢复原 Denial 配置后，通过 `/usr/lib/denial-apps/settings` 启动 Settings（日志确认加载 `VK_LAYER_P60_no_rgba16_storage`），Wallpaper 页 / 首页慢速滚动录屏均 0 黑帧；锁屏预览仍正常。
- 回退：从两个包装脚本删除 `TU_DEBUG=sysmem` 导出即可（会恢复 Turnip GMEM 默认路径，闪烁会回来）。


## 7. 附记（2026-12-27 10:06）：物理屏幕发橙/发红排查

- 现象：物理屏幕整体呈橙红色单色，但 `grim` 截图颜色正常（说明问题在 Denial 提交给显示硬件的色彩处理，而非 framebuffer/合成内容）。
- 原因：当时生效的 `color.desktopGrade` 被改成了极端参数（`exposure=-1.891`、`saturation=0`、`contrast=0.1`、RGB `gain/gamma/lift` 异常），并叠加 `display.nightLight.enabled=true`（`warmth=0.4`、`schedule=always`）；Denial 将这些参数写入 DSI-1 的硬件白平衡/CTM/gamma LUT，所以截图看不到而屏幕严重偏橙红。
- 处理：
  - 通过控制 socket `color.grade.set`（`{"grade": {...}, "save": true}`）恢复用户此前保存的桌面调色值；
  - 通过 `settings.document.apply` 将 `display.nightLight.enabled` 设为 `false`（`automaticBrightness` 保持 `false`）。
- 备注：`settings.document.apply` 对 `color.desktopGrade` 的修改不会生效，桌面调色必须走 `color.grade.set`（`save:true` 才会持久化）；另外 Denial 控制 socket 的请求行对完整 settings 文档有长度限制，直接发送带缩进/空格的 JSON 可能被静默忽略，压缩 JSON（`separators=(',',':')`）后可正常 apply。
- 排查过程中曾通过 `color.grade.set` 恢复此前保存的调色值（`contrast=0.21, exposure=-0.22, gain=[0.078,0.0363,-0.0468], gamma=[-0.06,0.0521,-0.0371], lift=[-0.0186,-0.0445,-0.0233], saturation=0.19, temperature=-0.34, tint=0, vibrance=0.16`）；最终状态（10:07，revision 91，Settings 重置为默认）：`color.desktopGrade=null`（`color.grade.get` 全 0 中性），`desktop LUT: none`，`display.nightLight.enabled=false`，`automaticBrightness=false`，物理屏幕颜色恢复正常。
