# 安装与刷机指南

> **警告**：刷机需要解锁 Bootloader 并会清空设备数据；操作不当可能导致设备无法启动或丢失数据。请自行完成完整备份（含 `/data/kexec/cache_backup_617/` 等厂商回退数据），并确认能够承担风险。作者不对任何数据丢失、设备损坏或保修失效负责。

## 1. 现有一键安装包（历史稳定快照）

仓库的发布目录为 **[releases/installer-2026-12-26/](../releases/installer-2026-12-26/)**：

- 完整教程：**[README_安装教程.md](../releases/installer-2026-12-26/README_安装教程.md)**
- 免责声明：[免责声明.txt](../releases/installer-2026-12-26/免责声明.txt)
- 一键刷入脚本：`一键刷入P60Art.bat`（Windows）
- 镜像校验：`SHA256SUMS.txt` / `manifest.json`
- 镜像生成脚本：`build_install_images.sh`、`build_cache_img.sh`、`rebuild_data_img.sh`
- 版本内容：**Ubuntu 24.04 (noble) ARM64 + Phosh 0.38 + Waydroid Android 13 + Linux 7.3.11 #11**
- 分区：`sda8` P60EFI cache（104MiB）+ `sda42` `p60root`（2GiB）+ `sda43` `p60data`（~462GiB）
- 默认账号：`root/p60`，桌面用户 `p60/p60`；安装后请立即修改密码。
- 安装包不包含 Wi-Fi 密码/连接配置；首次开机需自行配置 Wi-Fi。

> 镜像本体（`images/*.img.gz`）体积巨大，**不提交到本仓库**；按发布目录内脚本生成或从外部镜像源获取。构建说明和校验值见该目录文档。

## 2. 当前开发系统（Arch Linux ARM + Denial + DroidLoom）

当前设备运行的是 2026-12-26 重建的 Arch Linux ARM aarch64 系统，不是上面的 Ubuntu Phosh 安装包：

- 重建流程、分区布局、内核 #14→#31 变更、Denial/seatd/VT7、WirePlumber、DroidLoom 安装与验证：
  **[docs/reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md](reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md)**
- 后续修复：相机/音频、Settings 显示与硬件 GAMMA_LUT：
  - [P60_ART_CAMERA_AUDIO_2026-12-27.md](reports/P60_ART_CAMERA_AUDIO_2026-12-27.md)
  - [P60_ART_SETTINGS_BLUR_2026-12-27.md](reports/P60_ART_SETTINGS_BLUR_2026-12-27.md)
- 系统配置快照：[system/arch-2026-12-26/](../system/arch-2026-12-26/)
- 启动方式：UEFI cache FAT `/dev/sda8`（标签 `P60EFI`）中的 `EFI/BOOT/BOOTAA64.EFI` 为内嵌 DTB 的 kernel Image；DTB 不替换。详细部署命令见重建报告。

## 3. 手动部署注意事项

1. 先备份当前分区表、`boot`/`cache` 分区和 `/data` 中需要保留的数据。
2. 确认电量充足（建议 >50%），使用支持 UFS 读写的环境（设备磁盘模式/9008 或已完成解锁的设备）。
3. 不要随意修改 DTB phandle 编号；新增节点使用高位显式 phandle，需与 vendor overlay 兼容。
4. 内核**禁止开启 `CONFIG_XFRM_USER`**（会破坏原厂外置模块结构体布局）。
5. 安装完成后首次启动等待系统初始化；如遇有序重启卡住，可执行：
   ```sh
   sync; echo 1 > /proc/sys/kernel/sysrq; echo b > /proc/sysrq-trigger
   ```
6. 设备默认 SSH：USB `root@192.168.42.1`，Wi-Fi 地址 `192.168.3.5`（需先配置 Wi-Fi；仓库不含凭据）。

## 4. 相关文件

| 文件/目录 | 用途 |
|---|---|
| `releases/installer-2026-12-26/` | 一键安装教程、刷入脚本、镜像构建脚本、校验值 |
| `docs/reports/P60_ART_INSTALLER_2026-12-26.md` | 安装包制作与验证记录 |
| `docs/reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md` | 当前 Arch 系统重建过程与分区调整 |
| `system/arch-2026-12-26/` | 当前系统配置/服务 drop-in/包装脚本快照 |
| `system/legacy-ubuntu/` | 早期 Ubuntu Phosh 时期配置与截图证据 |
