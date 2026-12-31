# 版本信息

## 1. 当前设备开发系统（2026-12-27）

| 组件 | 版本 / 标识 | 备注 |
|---|---|---|
| 设备 | 华为 P60 Art（MNA-AL00A / MNA-AL00） | SM8475 |
| 发行版 | Arch Linux ARM aarch64（rolling） | 2026-12-26 重建 |
| 内核 | Linux **7.3.11 #31** SMP PREEMPT Sun Dec 27 08:26:00 CST 2026 | 自编 mainline + P60 补丁 |
| 启动镜像 | `EFI/BOOT/BOOTAA64.EFI`（内核 Image + 内嵌 DTB） | cache FAT `/dev/sda8` 标签 `P60EFI` |
| 桌面 | Denial Mobile **0.7.12** | Flutter shell + GPUI Settings |
| Android | DroidLoom **0.1.0-74**（Android **17**） | 数据目录 `/data/droidloom` |
| 显示 | DSI-1 1220×2700 @ 120Hz | scale 2.0 |
| GPU | Adreno 730 / Mesa Turnip | Vulkan 1.4 系列 + GLES |
| 音频 | WirePlumber 0.5 + PipeWire/Pulse | 双 TFA9874，S32_LE |
| 蓝牙 | BlueZ 5.72 | WCN6855，`hci0` |
| GNSS | libqmi 1.39.1（AFW 补丁）+ GeoClue 2.8.2 | `/opt/p60-libqmi` |
| 输入法 | Fcitx5 + fcitx5-chinese-addons（pinyin） | Denial 虚拟键盘接管 |
| 触控驱动 | `p60thp_input` **v50** | 40×18，多指 10 slots，坐标低通滤波，拒绝低压力幽灵触点，新触点 3 帧防抖 |
| 分区 | `/dev/sda43` `p60root` 32GiB；`/dev/sda44` `p60data` 423GiB；swap 2GiB | 512GB UFS |

> 当前内核/模块/配置细节见 `drivers/kernel/linux-7.3.11/`、`system/arch-2026-12-26/`、`docs/reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md`。

## 2. 历史发布包：installer-2026-12-26

位于 **`releases/installer-2026-12-26/`**，是 2026-12-26 制作的 Ubuntu 24.04 一键安装包脚本与教程快照：

| 项 | 值 |
|---|---|
| 系统 | Ubuntu 24.04 (noble) ARM64 + Phosh 0.38 |
| Android | Waydroid（Android 13） |
| 内核 | Linux 7.3.11 **#11** SMP PREEMPT Fri Dec 25 23:06:23 CST 2026 |
| 内核 Image md5 | `be3d31b2cc12955938c8d56e41fbb5f4` |
| 分区布局 | cache(sda8, P60EFI, 104MiB) + p60root(sda42, 2GiB) + p60data(sda43, ~462GiB) |
| 默认账号 | root/p60，桌面用户 p60/p60（安装后请立即修改） |

该安装包**不是**当前 Arch Linux ARM + Denial + DroidLoom 系统；后者由 2026-12-26 重建流程得到（见 `docs/reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md`）。镜像本体（`.img.gz`）不入库，见 `releases/installer-2026-12-26/README_安装教程.md` 与 `manifest.json`。

## 3. 内核与驱动版本归档

| 路径 | 内容 |
|---|---|
| `drivers/kernel/linux-7.3.11/` | 7.3.11 P60 移植补丁、`config_7.3.11_p60.txt`、构建脚本、打包脚本 |
| `drivers/kernel/upstream-patches/` | ego_wiki_patches（上游 DSI/DPU/battmgr 等参考补丁与早期素材） |
| `drivers/display/drm-gpu/modules/` | display/GPU overlay、panel、nomodeset、failsafe 模块（含日期阶段版本） |
| `drivers/audio/linux-7.3.11/` | 7.3.11 音频模块（snd-soc-sc8280xp 等）与构建脚本 |
| `drivers/audio/modules/` | 音频运行模块（p60audioout 等） |
| `drivers/touch/thp/v44dbg..v49/` | 触控驱动各版本源码/模块（**v49 为当前版本**，相对 v48 增加质心低通滤波与低压力幽灵触点拒绝；v44/v45 的构建中间文件已清理） |
| `drivers/camera/` | CAMSS/传感器内核驱动与用户态 `p60-camera`、`p60-rawgrab` |
| `drivers/modem/` | Modem/IPA 脚本、libqmi GNSS 补丁、tqftpserv 源码 |
| `system/arch-2026-12-26/` | 当前 Arch 系统配置/服务/包装脚本/校验日志快照 |
| `logs/build/linux-7.3.11/` | 7.3.11 内核/模块编译日志与构建证据 |
| `logs/` | 各阶段硬件验证证据（按子系统/日期归档） |

## 4. 版本约定

- 目录名/文件名中的 `YYYYMMDD` 或 `YYYY-MM-DD` 为对应里程碑日期；较新的报告在 `docs/reports/`，旧轮次在 `docs/history/`。
- 驱动模块保留 `.ko` 二进制用于复现，构建中间产物（`.o`/`.cmd`/`.mod*` 等）已清理。
- 历史 Ubuntu 时期脚本保留在 `system/legacy-ubuntu/` 与 `system/waydroid/`；当前 Arch 配置在 `system/arch-2026-12-26/`。
