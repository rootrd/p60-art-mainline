# system/ — 系统配置与快照

| 目录 | 说明 |
|---|---|
| `arch-2026-12-26/` | **当前系统**（Arch Linux ARM aarch64）的配置/服务/包装脚本快照：`denial.service.d`、`seatd.service.d`、`droidloomd.service.d`、`p60-vt7.service`、`p60-fuse.service`、`p60-sim-session.service`、WirePlumber/Fcitx5/GPS 配置、NetworkManager `CMCC-mobile-data.nmconnection`、Settings 包装脚本与 pacman hook、Vulkan layer `p60vklimit.c`/`libp60vklimit.so`、`p60-gamma-reset.c/.sh`、storage shim、`fuse-7.3.11.ko`、`kernel-config-delta.txt` 等 |
| `denial/` | Denial 桌面服务/会话配置与移动适配层（原 `ubuntu/denial-20261226`，部分当前仍被 Arch 系统沿用） |
| `waydroid/` | 早期 Ubuntu 24.04 上的 Waydroid Android 13 配置、网络/电池/存储脚本（历史阶段） |
| `legacy-ubuntu/` | Ubuntu 24.04 + Phosh 时期：`full-linux/` 配置与截图证据、`plyra-quantum/`、`system-software/`（pinyin pipe/终端/PIN）、night-2026-12-24 文档 |

## 当前系统要点

- 启动：UEFI cache FAT `/dev/sda8`（`P60EFI`），`EFI/BOOT/BOOTAA64.EFI` 为内核 Image（内嵌 DTB）。
- 服务：Denial Mobile 0.7.12 + seatd + VT7；DroidLoom Android 17（数据 `/data/droidloom`）；WirePlumber 0.5；Fcitx5。
- 显示修复：
  - Settings 两个入口（`/usr/local/bin/denial-settings-p60` 与 `/usr/lib/denial-apps/settings`）都 export `VK_LAYER_P60_no_rgba16_storage` + `TU_DEBUG=sysmem`；
  - 硬件 GAMMA_LUT 异常：运行 `arch-2026-12-26/p60-gamma-reset.sh`。
- 禁止开启 `CONFIG_XFRM_USER`；当前配置细节见 `arch-2026-12-26/kernel-config-delta.txt` 与重建报告。

> 更详细的配置说明见根目录重建报告与各目录内 README。
