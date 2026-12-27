# releases/ — 安装包与版本发布

## installer-2026-12-26

2026-12-26 制作的 **Ubuntu 24.04 (noble) ARM64 + Phosh 0.38 + Waydroid Android 13 + Linux 7.3.11 #11** 一键安装包脚本与文档：

- [`installer-2026-12-26/README_安装教程.md`](installer-2026-12-26/README_安装教程.md) — 解锁/备份/免责声明/分区与刷入步骤
- [`installer-2026-12-26/一键刷入P60Art.bat`](installer-2026-12-26/一键刷入P60Art.bat) — Windows 一键刷入
- [`installer-2026-12-26/免责声明.txt`](installer-2026-12-26/免责声明.txt)
- [`installer-2026-12-26/manifest.json`](installer-2026-12-26/manifest.json) / `SHA256SUMS.txt` — 镜像元数据与校验值
- 构建脚本：`build_install_images.sh`、`build_cache_img.sh`、`rebuild_data_img.sh`、`tools/`

> `.img.gz` 镜像文件不提交到仓库；请按教程自行构建或从外部镜像源获取。
> 当前设备已重建为 Arch Linux ARM + Denial + DroidLoom（见 `docs/reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md`），本发布目录保留为可复现的一键安装快照。
