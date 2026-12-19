# P60 Art：OpenHarmony 7 / HarmonyOS 7 移植可行性（2026-12-19 08:35）

> 只调研，没有碰手机。工作目录本机：`O:\agent-tmp\wiki_nura\openharmony-docs`（docs 仓 HEAD 4d1733c，7.0 Release notes）、`openharmony-manifest-7.0`（GitCode OpenHarmony-7.0-Release 分支 ca70fa34）、`harmony7_session.jsonl`（上一会话解压后 29.7MB，仅读）。
> 上一会话文件：`H:\ohp60\work\reports\P60_HANDOFF_2026-12-13.md`（124 行，2026-12-13 08:40）。用户给的 session-id = `session-e1bca1e0-9dfc-44b1-ae9f-4daeac695caf`。

## 0. 一句话结论

- **OpenHarmony 7.0 Release 已经存在**（2026-08-22，官方发布），但截至 2026-12-19 **没有找到任何官方或社区 SM8450/SM8475 手机/开发板完整移植**。官方 7.0 清单只有 Unisoc P7885、RK3568 等；社区 `openharmony-dg` 的 Qualcomm 支持只到 SDM845/SDM835（OnePlus 6/6T）。
- 我们的 mainline 6.17 **不在 OH 7.0 官方支持的内核清单里**：7.0 manifest 仍是 `kernel_linux_5.10` + `kernel_linux_6.6`；6.6 的树里只带通用 `arch/arm64/boot/dts/qcom/sm8450.dtsi`，那不是板级 port。
- OH 标准系统是 **Linux + HDF/HDI**：**不能直接“装上就能用”** mainline 6.17 的 evdev 输入、ALSA/AudioReach、XFCE 的 DRM 显示；要补 HDF/HDI（display composer/buffer、input、audio、battery 等）。GPU 可用 OH 已带的 Mesa3D（含 freedreno/Turnip）与我们的 A730 相接，但 RenderService 的 GPU/合成适配是高风险工作。
- **商业 HarmonyOS 7 自己移植：不建议，接近不可行**。无源码/无签名/无公开固件；P60 不在原厂 HarmonyOS 7 适配名单里（2026-06 多家媒体/名单报道）。2026-10 有人把**商业 HarmonyOS 6** 硬刷进 OnePlus Ace 5（GPU 修好，但 HMS、Wi‑Fi 不行，型号改成 Mate 80 Pro）——是极客演示，不是可复制的“全驱动适配”路线。
- **值得做一个 2–4 周 Go/NoGo**：先验证 “OH7 最小用户态 + 我们 6.17 内核能过 init/进入关键服务”，再接 Display HDI 出第一帧。**现实估算：1–2 人全职，到 OH7 launcher 可用 ~3–6 个月；到日常手机可用（通话/相机/稳定）6–12+ 个月。** 这不是一晚能搞定的「转向」。

---

## 1. 版本 / 命名：到底有没有“OpenHarmony 7”

### 1.1 官方 OpenHarmony 版本（上游）

从 docs 仓 `zh-cn/release-notes/Readme.md`（HEAD 在 O: 的 openharmony-docs）：

- **OpenHarmony 7.x：v7.0 Release（2026-08-22）、v7.0 Beta1（2026-06-12）** —— 最新正式线就是 7.0；
- 6.x：v6.1 Release（2026-03-08）、6.0.0.2（2026-03-24）、6.0.0.1（2025-12-23）、6.0 Release（2025-09-06）、6.0 Beta1（2025-06-19）；
- 6.1 LTS 于 **2026-07-31** 由开放原子开源基金会发布，基于 6.1 Release 分支（IT之家 2026-07-31）。
- 7.0 Release 说明：**API 26 / 标准系统新增展锐 P7885 开发板**，并支持轻量系统小型化；7.0 是在 6.1 基础上的增强，很多“系统层面新增能力首次发布于 6.1 LTS”。
- 官方源码/构建：`repo init -u https://gitcode.com/openharmony/manifest -b refs/tags/OpenHarmony-v7.0-Beta1`（release 同理），文档用 GitCode / AtomGit。GitCode manifest 的 `OpenHarmony-7.0-Release` branch HEAD = ca70fa3495e8a49966906e9e179b4bd485b37a61；GitCode 上还看到 `OpenHarmony_MobileOS_7.0.1` / `OpenHarmony_MobileOS_7.0.2` 两个**分支**（并非 tag，未查到公开的硬件移植/README，不要把它当“手机版已就绪”）。
- 注：Gitee 的 openharmony/manifest 只镜像到 v6.1 的 tags（未同步 7.0）；**7.0 在 GitCode**。我本地从 GitCode clone 的 7.0 manifest 是准的。
- 未看到 7.1/8.0 Release notes（截至这份 docs 快照）。

### 1.2 “鸿蒙 7”（商业版）与 OpenHarmony 7 不是一回事

- 华为 **HarmonyOS 7** 于 **2026-09-07**（Mate XT 2 等发布会）商用发布（华为消费者支持页“HarmonyOS 7 公共问题说明”）。
- OpenHarmony 是开源底座（无 HMS/HMS Core、应用市场、华为账号/超级终端等）；HarmonyOS 7 是华为的闭源商业发行版。**不能拿 OpenHarmony 7 的源码去“编” HarmonyOS 7**；反之商业版系统文件/签名也不是公开可构建的。

### 1.3 有没有 SM8450/SM8475 的官方或社区 port？

**官方：没有找到。**
- 7.0 manifest 的 `chipsets/all.xml` 只 include：hispark（HiSpark）、dayu200（RK3568）、qemu、wukong100（展锐P7885开发板等），**没有 Qualcomm / SM8450 / SM8475**。
- GitHub/Atomgit 的 `kernel_linux_6.6` 树里看到 `arch/arm64/boot/dts/qcom/sm8450.dtsi`（来自上游 Linux 的 SoC 级 DTSI）——只能说明内核源码是通用 mainline 血统，**不是** 有板级 DTS、DDR/显示/电源配置的“移植”。
- 7.0 新增的支持只是展锐 P7885 板（5G/统一渲染/GNSS/星闪等），无 Snapdragon 8 系列手机。

**社区：找到 Qualcomm 移植，但只到 SDM845/SDM835。**
- `https://gitee.com/openharmony-dg/vendor_qualcomm`：README “目前支持 1加6/6T”；目录有 oneplus_fajita、audio/hdf_config/power_config 等；相关 `device_board_qualcomm`、`device_soc_qualcomm`。
- `device_soc_qualcomm` README：支持芯片系列 **SDM845（Adreno 630）/ SDM835（Adreno 540）**；实现 display HDI、GPU 库、ISP、媒体等。**不是 SM8450/SM8475**。
- 还有 `https://raw.gitcode.com/ohos_port/doc/raw/master/README.md`：OpenHarmony 移植组织文档，正在支持 **一加 6T (fajita)**，not ours.
- **Oniro**（Eclipse 基金会）在 FOSDEM 2026 做了 “Bringing OpenHarmony to Phones: Lessons from the Oniro Porting Effort” 报告：手机 port 用 QEMU 开发循环、kernel adaptation、**libhybris** 把 OH 的 musl libc 接到 Android 闭源二进制（拿 GPU/外设）。没有说已经支持 SM8450 的具体手机。
- OrangePi 2026-01 预热 **OrangePi Phone 概念机（高通 QCM6490，6.78&quot; 2K 120Hz，可换电池）**，宣传“原生 Android 16，可一键刷入 OpenHarmony”。这是 QCM6490 不是 SM8450/8475，且目前是预热/概念机——但说明 Qualcomm 手机的 OH 适配在增多。
- 结论：**截至 2026-12-19，没找到 SM8450/SM8475 的官方或社区完整 OH 移植、也没有可复用的 rootfs/system.img。**

---

## 2. 上一会话（e1bca1e0…）已经做到哪 / 哪些坑别再走

我从 `~/.dsh/sessions/.../session-e1bca1e0-.../session.v4.jsonl.zstd`（8.8MB 压缩）解压到 `O:\agent-tmp\wiki_nura\harmony7_session.jsonl`（29.7MB，10736 行，55 turns）。它的最终交接文档是：

- `H:\ohp60\work\reports\P60_HANDOFF_2026-12-13.md` —— **T19（两次独立冷启动进原生桌面、解锁/输入/设置往返/10min稳定）全部未通过**。
- 当时设备：MNA-AL00 P60 Art，MNA-AL00A 4.0.0.118，原厂 5.10.136-g2f2d2ce50a81-dirty（2023-09-28）；`ro.boot.hardware=qcom`，SM8450/waipio；`flash.locked=0`、`verifiedbootstate=orange`；320 个华为签名 vendor .ko（msm_drm.ko、msm_kgsl.ko 等）；`CONFIG_MODULE_SIG_FORCE=y` + `CONFIG_MODVERSIONS=y` + CFI_CLANG + LTO thin。
- 已实证：用户态 permission/token shim 修复（nr5=0x41044105 等，400 次 ret=0，1674 进程），显示 composer host：**只起一个 composer_host（-i0）+allocator_host（-i1）**；打开 `/dev/dri/card0` 成功，`GetDisplaySupportedModes display_id=0 count=1 raw_ret=0`（1 个 mode）；**但始终没出第一帧**：render_service 启动 `cannot open /dev/kgsl-3d0: Out of memory` → 回退 kms_swrast → parser warning 后无输出；截图工具 supported displayIds 为空。
- 已否证：SELinux 拦截；nr16 轮询卡死；hks_compatibility_bin 缺失是根因；bootloader 签名拦截（翻 1 字节后仍启动）；公开源码可编出能启动内核（4 次尝试都不启动/链接失败：不是同一修订，配置缺符号）。
- 最后用户决定方向：**先 mainline Linux，再 OH7 主line**；上一会话末确认 **OH 7.0 kernel 6.6 的 `drivers/accesstokenid/access_tokenid.h` 是完整 8 命令版**（GET/SET token、ADD/REMOVE/GET/SET_PERMISSION；MAX_PERM_GROUP_NUM 64）——这是旧 5.10 源码没有、OH7 用户态要求的接口。我本人刚 fetch 过 raw.gitcode 该文件，确认 8 个 ioctl + 64 组位图。  
  链接：https://raw.gitcode.com/openharmony/kernel_linux_6.6/raw/OpenHarmony-7.0-Release/drivers/accesstokenid/access_tokenid.h
- 所以上一场是 **HarmonyOS 4 到旧 OH/HDF 的尝试/打洞**，不是 OH7 从源码构建；它留给我们的最大资产是：设备确实能启动自编内核？不，4 次都没成；但它证明 bootloader 不拦改 1 字节的 boot；真正的堵点是 driver/源码和用户态服务。**不要回头再四次编官方 5.10；不要把希望寄在装 HarmonyOS 4 那套 hack 上。**

---

## 3. OH 标准系统对 kernel 的要求 & 能不能直接用 6.17

### 3.1 官方要什么
- docs 《Linux内核编译与构建指导》（zh-cn/device-dev/kernel/kernel-standard-build.md）明说：`./build.sh --product-name rk3568`；`--gn-args linux_kernel_version="linux-6.6"`。默认是 **linux-6.6**；要 5.10 必须显式指定（其它未适配平台也必须加参数）。文本特别说 rk3568 已适配 6.6、5.10 需指定。
- 7.0 manifest（我 clone 的 `openharmony-manifest-7.0/ohos/ohos.xml`）包含：
  - `kernel_linux_5.10` → `kernel/linux/linux-5.10`，revision OpenHarmony-7.0-Release
  - `kernel_linux_6.6` → `kernel/linux/linux-6.6`，revision OpenHarmony-7.0-Release
  - `kernel_linux_config`、`kernel_linux_patches`、`kernel_linux_build`、`kernel_linux_common_modules`
  - **没有 linux-6.12 / 6.17**。
  ⇒ 所谓“OH7 最低 6.6”并不完全准确：7.0 manifest 里 5.10 也在；但**官方标准构建默认 6.6，6.17 没有被官方支持**。
- 6.6 内核不仅 base mainline：OH 有 `kernel/linux/patches` 和 common_modules（OH 特有的 access_tokenid、系统服务内核接口、Android binder/其他 GKI-style adapters 等）。这些不是 mainline 6.17 自带的。7.0 的 6.6 树内已确认有完整 8-ioctl access_tokenid。
- 上一会话`H:\ohp60\work\reports\P60_HANDOFF_2026-12-13.md` 第 4 节已经把「用官方 5.10 源码造自启动内核」判死：公开源码不是设备 5.10.136 的修订；默认配置编过但不启动，设备配置编不过；vendor .ko 又受 MODULE_SIG_FORCE/MODVERSIONS/CFI 卡死。**在 OH7 路线里，必须用能在 6.17 里重编的 mainline 驱动（我们的显示/GPU/音频等），而不是装回原厂 5.10；这也意味着原厂 vendor .ko（msm_drm/kgsl）永远回不了场。**

### 3.2 推荐的内核路线（两条，优先 A）

- **A（推荐）：继续 mainline 6.17，补 OH7 需要的内核接口。** 需要从 `kernel_linux_6.6`/`kernel_linux_patches` 把 OH 定制接口逐项搬过来：至少 access_tokenid 的 8 ioctl、可能的安全/binder/selinux 适配、HDF 内核部分与 OH 相关 config；建一个 oh7 defconfig 并打开 `CONFIG_ANDROID_BINDER_IPC` 等 OH 用户态用到的。6.17 的显示/GPU/PMIC/音频是已经大量调试过的资产，**不建议为了“用官方内核”退回 6.6**。
- **B（备用）：OH 7.0 Release 官方 6.6 内核 + 把 P60 的 mainline 支持从 6.17 回移。** 要回移 DSI/DPU/DSC（我们这一年调了 120/90Hz、DSC slice_per_pkt、CPHY 等大量 patch）、A730/gmu、ath11k、ADSP/AudioReach、pmic-glink/battery、SLPI、触控 SPI6… 这个“回退”可能比 A 大得多；不要因为它“官方”就低估。
- 最省事的 gate：先用 **6.17 + 尽量少补 OH 接口** 启动 OH7 的 init/samgr，把缺失接口按报错列出来；结果再决定 A/B。**先别动 OH 6.6 的整个树。**

---

## 4. HDF / HDI 要为我们具体写什么

（依据 docs：zh-cn/device-dev/driver/driver-overview-foundation.md 与 driver-hdf-manage.md）

### 4.1 HDF 是什么，标准系统怎么加载

- HDF（Hardware Driver Foundation）是驱动框架：**HDI**（统一硬件接口）+ HDF（设备管理/服务管理/加载）+ HCS 配置 + OSAL。Linux 上有 **KHDF** 内核态部分 + **用户态 host 进程**（hdf_devmgr → hdf_devhost）。
- 标准系统启动顺序（docs 原文）：init 起 hdf_devmgr → 解析 hdf.hcs → 对每个 host 拉 hdf_devhost 进程 → 按 moduleName dlopen `.so`（或内核态 HdfDriverEntry）→ Bind/Init/发布服务。
- 所以**光有 mainline 驱动不够**：需要为 P60 的板级 `vendor/<board>/hdf_config/{khdf,uhdf}` 写 HCS、写好 `device_info.hcs/hdf.hcs` 的 Host/DeviceNode、写/配 HDI 服务实现并编进系统。
- mainline 里现成的 evdev 输入、ALSA 声卡、power_supply，OH 的标准服务**默认不认识**（它们通过 HDI 客户端接口调用对应的 HDI 服务）。除非自己写一个 HDI 服务去桥接 sysfs/evdev/ALSA，否则 OH 的 Input/Audio/Battery 服务看不到设备。
- HDF 在 7.0 的仓库：`drivers_hdf_core`（drivers/hdf_core）、`drivers_interface`（drivers/interface, 各版本 IDL）、`drivers_peripheral`（drivers/peripheral，各外设 HDI 服务端）。7.0 manifest 确认这些版本都是 OpenHarmony-7.0-Release。

### 4.2 逐项：需要写什么

| 子系统（我们的现状） | OH 7 需要什么 | 结论/工作量 |
|---|---|---|
| **Display**：mainline 6.17 DRM/KMS + DSI/DPU 120Hz 工作；XFCE 出图 | **Display Composer HDI + Buffer HDI**（VDI 是芯片厂商接口）。docs 《Display VDI 接入指南》列出数十个 IDisplayComposerVdi 接口：GetDisplayCapability/SupportedModes/SetDisplayMode/Get/SetDisplayPowerStatus/SetDisplayBacklight、SetDisplayClientBuffer、PrepareDisplayLayers、CreateLayer/DestroyLayer、SetLayerBuffer、SetLayerCompositionType/Zorder/Alpha/Crop、Commit、VSync/VBlank callback、GetDisplayReleaseFence、HDR/colormap 等；以及 Buffer allocator/mapper/cache/metadata 等。要提供 `libdisplay_composer_vdi_impl.z.so`（和 buffer impl），经 HDF host 加载。 | **最硬的一块**。可以把我们的 DRM atomic/DPU/DSI 封装成 VDI（在 DRM 的 dumb/GPU buffer 上），但工作量不是少量 glue。上一会话已有 `composer_host` 打开 /dev/dri/card0、GetDisplaySupportedModes=1、SetCRTC 成功、但无首帧的前例；说明这条 DRM 口能打通，离真正 RenderService 出画还差一大截。 |
| **Touch**：p60thp_input（Linux evdev，input_mt，坐标解析刚进行中；0xC0已让帧流动） | OH 的 **Input HDF 模型**：设备管理/Input平台驱动/器件驱动/Input数据通道/配置解析；Input Service 通过 HDI `OpenInputDevice / GetInputDeviceList / RegisterReportCallback / EventPackage / InputReportEventCb` 收 ABS_MT 事件（见 driver-peripherals-touch-des.md）。**OH 默认调用 HDI，不是 evdev**。 | 需要写 HDF Input（platform+器件/适配器）或 HDI 服务，把 p60thp 的 frame parser 输出成 OH EventPackage；也可用 Linux uinput→HDF bridge，但不是官方现成。中等；我们的触控逻辑复用度高，主要做 HDF 接口。 |
| **Audio**：mainline ALSA + ADSP/AudioReach + VA DMIC 已工作（XFCE） | OH **Audio HDI**：Audio Manager / Audio Adapter / Audio Control / Capture / Render；HDF Audio 驱动模型 ADM 要 DMA/Dai/Codec/DSP 的 HCS 配置和 op 函数集；服务节点 `hdf_audio_render/capture/control`。也可能用 AudioReach/ALSA 的适配层，但 docs 给的路线是 ADM 或 HDI 服务。 | 需要写 HDI adapter/ADM 适配；比触控大。可先只做“第一路 render/capture” demo；真正通到 OH Audio Framework 是中等偏大。 |
| **Power/电池**：pmic-glink + qcom_battmgr（qcom-battmgr-bat/usb），ADC thermal 已工作 | OH Battery Service / Power HDI（Battery HDI）：需要 battery 的 get status/capacity/voltage/current/temp/charging 等 HDI 接口和 HDF 配置；有现成“battery level/uevent customization”文档。 | 可以写薄 HDF/HDI 读 sysfs 的 qcom-battmgr 结果；相对小。充电控制/thermal/charging UI 要接更多服务。 |
| GPU/图形 | 不一定它要“GPU HDI”（我们使用 Mesa3D 用户态）：OH 7 manifest 有 `third_party_mesa3d`（Freedreno/Turnip）、`third_party_skia`、`graphic_graphic_2d`、`graphic_graphic_3d`。 | 详见 `5。 |

**DTS / HDF 配置**：HDF 的 HCS 不是 device tree；需要全新的 `hdf.hcs`（该是独立于 mainline DTS 的配置）。我们不能直接把 6.17 的 DTS 直接变 HDF 配置，但参数可照抄（panel 模式、GPIO、I2C/SPI bus 等）。

### 4.3 能不能直接用我们的 mainline 6.17 驱动

- **内核里的 driver（DRM/msm、msm_serial、ath11k、qcom_battmgr…）可以用**：OH 用户态本身不要求 vendor .ko，只要 kernel ABI/配置合。
- **用户态的 mainline 接口（/dev/input/event1、ALSA、/sys/class/power_supply、/dev/dri）不能直接成为 OH HDI**：OH 的 foundation 服务通过 HDF/HDI 的 proxy/stub 走，不是从 sysfs/evdev 拿。需要 HDF 服务或 HDI 服务（哪怕只是薄包装）来桥接。
- 因此：**“6.17 驱动” 全部能复用；但“6.17 的可用性”不会自动变成 OH 的可用性。** 这部分 HDF 适配就是剩余最大的工程。

---

## 5. 图形栈（2D/3D RenderService）与 Mesa/freedreno

- OH 7 的 manifest 明确含：`graphic_graphic_2d`（foundation/graphic/graphic_2d）、`graphic_graphic_3d`、`graphic_graphic_surface`、`third_party_skia`、`third_party_mesa3d`。图形栈不是 X11/Wayland；**RenderService（Rosen）** 是合成/渲染服务，ArkUI 的 UI 描述转绘制树，走 OpenGL/Vulkan/Raster 后端（`graphic_graphic_2d/AGENTS.md`：Platform Backends OpenGL/Vulkan/Raster；feature flag `graphic_2d_feature_enable_vulkan`；目录 `rosen/modules/render_service`）。另有 `2d_graphics`（Canvas/Paint/Path/text 等）及 `graphic_graphic_3d`（ArkGraphics 3D）。
- OH 7.0 release notes 提到“标准系统新增支持展锐 P7885 开发板…支持统一渲染”；该能力“首次发布于 6.1 LTS”。说明“统一渲染”是标准系统 7.0 的目标路径，不是自动可在任何 GPU 上。
- **Mesa/freedreno 关系**：OH 的 `third_party_mesa3d` 是 Mesa 源码（含 `docs/drivers/freedreno.rst`——freedreno（GLES）/ Turnip（Vulkan）我们 A730 的适配驱动）。社区文章《开源图形驱动在 OpenHarmony 上的使用和落地》说：开源 GPU 适配分三步——验证内核 panfrost/freedreno 与用户态驱动→适配旧 Flutter+weston→适配 RenderService 新框架；并说已有人把高通 freedreno 移植到小米手机跑起来，性能 2D 够用、3D差。  
  ⇒ 有路，但不是简单“装上 Mesa 就自动解锁 RenderService”；需要构建 OH musl 版的 Mesa/freedreno + 配置 RenderService 的 Vulkan/GL 后端、让其用 DRM render node；可能还有 HDF HWC/Display Composer 的 buffer import/fence 适配。
- **libhybris**（Oniro 的方式）可把 OH 的 musl 接到 Android 闭源 GPU blobs。但我们 6.17 已无 kgsl（vendor 5.10 的 msm_kgsl 也不能用），而且 mainline 的 DRM/msm + Mesa 才是我们的路径。**不建议用 libhybris 绕回原厂 GPU 闭源**（会重新锁回 5.10/签名一堆坑）。
- 可以先 **CPU 光栅/Raster 后端** 让 RS 出画？需确认 OH7 的 RenderService 有 Raster 可用及其表现；上一会话 kms_swrast 也崩了。先把 CPU raster 作为 fallback 验证 UI，但做 launcher 不保证能接受这种性能。

---

## 6. 商业 HarmonyOS 7 自己移植，现实吗？

**结论：不现实，不建议投入。**

1. **没有源码**：HarmonyOS 7 商用版闭源（HMS、账号、云服务等都不在 OpenHarmony）。拿 OH7 源码只能编译出 OH7 社区版，拿不到 HarmonyOS 7（华为有 HUKS/签名/设备身份等闭源组件）。
2. **没有可用的官方 P60 升级**：2026-06 的多家媒体/适配名单报道，HarmonyOS 6/7 原生只从 Mate60/Pura 系及以后，**P60/P60 Art 全系不在列**（高通平台被排除）；目前能给的可能只是裁掉部分功能的“保留安卓底层”的版本。**别等华为给 P60 官方 HarmonyOS 7 OTA。**
3. **bootloader 不是硬墙**：上一 session 实测 `flash.locked=0`、verifiedbootstate=orange，翻 1 字节 boot 镜像仍可启动——所以可以刷改过的 boot。**真正的墙是 320 个华为签名的 5.10 vendor .ko**：`CONFIG_MODULE_SIG_FORCE=y` + MODVERSIONS + CFI/LTO；自编 5.10 源码不是同修订，起不来。你在 mainline 6.17 里虽然全开源可用，但这与商业 HarmonyOS 7 的私有 HDF/HDI 接口/驱动不配套。
4. **有极客先例但不可当计划**：2026-10 B 站 @RryanLyu 把**商业 HarmonyOS 6** 刷进 OnePlus Ace 5（SM8650）；显示/桌面/动效用，GPU “完美修复”，**HMS 驱动没有，Wi-Fi 未修，机型显示改成 Mate 80 Pro**（IT之家 2026-10-26）。说明技术上限存在，但这是不可复制的逆向 hack，不是“全驱动适配”。
5. **法律/维护**：商业固件再分发、签名绕过、设备身份伪造、无 OTA/无安全更新、无法合法公开分发；和开源 OH7 路线冲突。

**所以若目标是“自己掌握的全驱动手机 OS”，应选 OpenHarmony 7 社区版，不是商业 HarmonyOS 7。**

---

## 7. 路线 / 里程碑 / 粗算工作量（从现在的 P60 mainline 进度到 OH7 launcher）

现状（lead 2026-12-18）：display 120Hz（DSC/CPHY）、GPU A730 + vendor zap 已初始化、ADSP/VA DMIC audio、pmic-glink battery、ADC thermal、SLPI、ath11k WiFi、触控 0xC0 frame 已流（坐标仍解）、hci0 待修、XFCE 手机 UI 初步。**这些是很好的“mainline 资产”，但不是 OH HDF 资产。**

| 阶段 / gate | 目标（验收） | 粗时间（1–2 人全职） |
|---|---|---|
| **M0** 冻结 | 6.17 全量 git diff/patch 归档；记录 boot/vendor firmware（zap）和 configs；本报告 + 交接存档 | 1 天 |
| **M1** OH7 最小用户态 + 6.17（Go/NoGo 1） | 从 OH 7.0 Release 编最小 rootfs（init, samgr 必须的组件）；把 OH7 内核接口缺失列出；至少 **init 进 shell 或 hilog 有输出** | **1–3 周**（关键：找不到的接口清单是否可控） |
| **M2** 基础系统服务 | samgr / 权限 token（access_tokenid 8 ioctl 已有；可能要补 userspace）、BMS/RDB、HUKS（上一场 BMS/HUKS 有坑，可借 sheng 软件 db key）、appspawn、ability mgr | **2–4 周** |
| **M3** Display HDI 出第一帧（Go/NoGo 2） | 复用一个 composer_host + allocator_host（上一场已验证 /dev/dri/card0、1 mode）；补显示 VDI 的 Composition/Buffer/VSync；让 **OH 的 RenderService/launcher 任意一张 frame 上屏**（哪怕纯色） | **3–6 周**（最不确定，可能 2–3×） |
| **M4** 触控输入 | 把 p60thp 的 frame parser 结果接 HDF Input/HDI Input Service；能点击/滑动 launcher | **1–2 周**（主要写 HDF 接口；解析坐标已有） |
| **M5** GPU/RenderService | OH 的 Mesa3D freedreno/Turnip 为 a730 构建 (OH 的 musl)；让 RS GPU/vulkan 后端工作；先 software raster fallback | **3–8 周**（无 SM8450 先例，需有 Mesa 开发经验） |
| **M6** launcher 组合 | system app（launcher）+ system UI + settings 等；跨过上一场的 BMS/RDB/HUKS 等错误；有 UI 可交互 | **2–4 周** |
| **M7** 真手机日常（可选） | Audio HDF/HDI、Battery HDI、WiFi、sensors、camera、suspend、thermal … | **+2–6 月**，audio/camera 单独立 |

**总计：到 OH7 进 launcher，乐观 1–2 个月，现实 3–6 个月（1–2 人全职），而且我们没找到任何 SM8450/8475 的先例可抄；到能日常用、通话/相机正常 6–12+ 个月。** 这个估计不确定性大（M3/M5 是未知数）；不要把它当承诺。

### 7.1 建议的「2 周 Go/NoGo」实验（不碰手机，先主机/离线）

1. 冻结现有 6.17 的全部设备树/drivers patch，写好回滚；保留 ~/p60-mainline/linux 6.18.58 与 6.17 WSL 树。
2. 从 OH 7.0 release 拉源码（很大；放 O: / 外接盘），只编最小系统 + SDK（不要编全部）。先用 QEMU 或 host 验证构建；准备一个 P60 rootfs。
3. 以 **“6.17 kernel + 最小 OH7 rootfs”** 走 M1：看 init 能起多少（缺哪些 kernel feature/ABI），若 /init 都跑不起来，就先把 access_tokenid 等小接口 port 进来；不要再走「官方 6.6 内核换掉 6.17」路线。
4. 同步做 **display HDI** 小原型（读上一场 `composer_host` 的 `-i 0` 单实例经验；上一场是 /dev/dri/card0 可用 → 把 VDI 与我们的 KMS 接起来，只追一次 `Commit` 上屏一帧）；M3 能出纯色帧才 “GO”。
5. Gate 2 不过就停：回到 mainline Linux 继续做 120Hz/触控/audio 等（这些也不浪费）。OH7 的 HDF 适配与 mainline 修复可以同时进行，不冲突。
6. 需要人：懂 OH 图形/RS（Mesa/Vulkan）+ 懂 msm DRM/DPU 的人各 1；一个人硬啃 6 个月以上易烂尾。

### 7.2 推荐优先做（排序）

1. **明确目标为 OpenHarmony 7.0 Release，不是商业 HarmonyOS 7。**
2. **不要现在退出 mainline**：先保持当前驱动继续点亮/稳定；OH 路线按上面的 Gate 并行做，时间盒 2–4 周。
3. 先做 **M1 内核接口清单**（在 6.17 上放 OH7 用户态），再决定是否回移 6.6。
4. **Display HDI first**（because previous attempt there and it's the hard gate to seeing anything）；输入/power/battery 可以等。
5. **Audio/Power HDI** 后置（launcher 不依赖 audio）；GPU 不要让 Mesa 构建挡住 M3，纯 CPU/software 先出图。
6. 复用上次会话：handoff、composer_host 单实例 fix、permissions shim、sheng 的 db_key/HUKS 思路；不重走已否证的路。

---

## 8. 关键依据 / 引用

- OpenHarmony docs（本地 clone `O:\agent-tmp\wiki_nura\openharmony-docs`，HEAD 4d1733c）：
  - `zh-cn/release-notes/Readme.md` → 7.0 Release 2026-08-22 / Beta1 2026-06-12 / 6.1 Release 2026-03-08 / 6.0.0.1 2025-12-23…
  - `zh-cn/release-notes/OpenHarmony-v7.0-release.md` → P7885 新板、7.0 基于 6.1；新增统一渲染/5G等（6.1 LTS 首批）
  - `zh-cn/device-dev/kernel/kernel-standard-build.md` → linux-6.6 默认，linux-5.10 可选
  - `zh-cn/device-dev/driver/driver-overview-foundation.md`、`driver-hdf-manage.md` → HDF/HCS/HDI、host/KHDF 加载链
  - `zh-cn/device-dev/driver/driver-peripherals-display-vdi-des.md` → Display VDI 接口/Composer+Buffer
  - `zh-cn/device-dev/driver/driver-peripherals-touch-des.md` → Input HDF 模型、Input HDI 接口（不是 evdev）
  - `zh-cn/device-dev/driver/driver-peripherals-audio-des.md` → Audio HDI/ADM/Dai/Codec/DMA/DSP HCS 结构
  - `zh-cn/device-dev/subsystems/subsys-power-*.md` → battery/power 服务定制文档（未逐篇读）
  - `zh-cn/device-dev/subsystems/subsys-graphics-overview.md` → 小型系统 graphics（不是标准系统），本报告没拿它当标准图形证据。
  - `zh-cn/device-dev/porting/Readme-CN.md` 等
- 7.0 manifest（本地 `openharmony-manifest-7.0`，GitCode OpenHarmony-7.0-Release ca70fa34）：内核 5.10/6.6；graphic_graphic_2d/3d、third_party_skia、third_party_mesa3d；drivers_hdf_core/interface/peripheral。
- 7.0 chipset manifest：只有 hispark/ dayu200(RK3568) / qemu / wukong100；无 Qualcomm。
- GitCode tag/branches: OpenHarmony-v7.0-Release, OpenHarmony-7.0-Release; extra branches OpenHarmony_MobileOS_7.0.1/7.0.2.
- community: https://gitee.com/openharmony-dg/vendor_qualcomm （“目前支持1加6/6T”、oneplus_fajita）；device_soc_qualcomm README（SDM845/SDM835）；https://gitee.com/openharmony-dg/device_soc_qualcomm
- Oniro FOSDEM 2026 会议页：https://archive.fosdem.org/2026/schedule/event/SYBWKY-bringing_openharmony_to_phones_lessons_from_the_oniro_porting_effort/ （libhybris/QEMU/kernel adaptation）
- 腾讯云 2025-05-07《开源图形驱动在OpenHarmony上的使用和落地》：https://cloud.tencent.com.cn/developer/article/2518417 （Display_Gralloc/Display_Gfx/Device HDI + Mesa freedreno，RenderService 三步）
- 7.0 graphics AGENTS: https://raw.gitcode.com/openharmony/graphic_graphic_2d/raw/OpenHarmony-7.0-Release/AGENTS.md （RenderService/Rosen、OpenGL/Vulkan/Raster backends）
- OH 7.0 kernel access_tokenid.h: https://raw.gitcode.com/openharmony/kernel_linux_6.6/raw/OpenHarmony-7.0-Release/drivers/accesstokenid/access_tokenid.h
- 7.0 kernel tree SM8450 dtsi: https://atomgit.com/openharmony/kernel_linux_6.6/blob/66c2081aa47a50f8ecd36f1390b47509308bbdfc/arch/arm64/boot/dts/qcom/sm8450.dtsi （仅上游 SoC dtsi）
- HarmonyOS 7 发布：https://consumer.huawei.com/cn/support/content/zh-cn16103427/ (2026-09-07); 2026-06 reports P60/Mate40 not in list (search snippets; e.g. sohu 1036334952, techritual) — 媒体报道级，非官方名单原件。
- OnePlus Ace 5 商业 HarmonyOS 6 演示：https://www.ithome.com/0/101/7753.htm （2026-10-26；GPU fix，HMS/Wi‑Fi 未通，机型显示 Mate80 Pro）。
- 上一会话交接：`H:\ohp60\work\reports\P60_HANDOFF_2026-12-13.md`；解压会话：`O:\agent-tmp\wiki_nura\harmony7_session.jsonl`；原始 `~/.dsh/sessions/.../session-e1bca1e0-.../session.v4.jsonl.zstd`。
- 上一会话关键文件：`work/runs/20261210_t07_tidmap/permshim`（composer_host_fix_notes.md, permshim_build_report.md, ...），`work/reports/P60_NIGHT_PROGRESS_2026-12-10.md`。
- 7.0 发布注记 URL：https://github.com/openharmony-rs/openharmony-docs/blob/e42bd18a89ff75e48e3effdf3d58748376c2caec/zh-cn/release-notes/Readme.md （GitHub 镜像副本；官方在 GitCode）

