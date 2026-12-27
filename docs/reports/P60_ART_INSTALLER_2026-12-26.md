# P60 Art 完整安装包与一键刷入教程（2026-12-26）

> **免责声明（摘要）**：本安装包仅适用于 **华为 P60 Art（MNA-AL00A / MNA-AL00，SM8475）**，且要求你**自行完成 Bootloader 解锁并具备可用 Mu UEFI / MassStorage 环境**。本包不包含也不提供任何解锁工具或方法；刷机会完整覆盖 `cache`、`p60root`、`p60data` 分区，导致原系统与个人数据永久丢失，请务必自行完整备份。作者/维护者不对任何数据丢失、设备变砖、硬件损坏、无法开机、保修失效或法律/合规问题承担责任。完整条款见包内 `README_安装教程.md` / `免责声明.txt`。

## 1. 交付位置与内容

安装包目录（Windows 主机 O 盘）：

```
O:\P60Art-Install-20261226\
├─ 一键刷入P60Art.bat
├─ 验证安装包.bat
├─ README_安装教程.md
├─ 免责声明.txt
├─ SHA256SUMS.txt
├─ images\
│  ├─ manifest.json
│  ├─ cache_p60art.img.gz       (46,090,737 B / 解压 104 MiB)
│  ├─ rootfs_p60root.img.gz     (635,018,089 B / 解压 2 GiB)
│  └─ data_p60data.img.gz       (2,048,910,200 B / 解压 8 GiB 初始，首启在线扩展到 ~462 GiB)
└─ tools\
   └─ oneclick_flash_p60art.ps1
```

- 包大小约 **2.6 GiB**；镜像校验值见 `SHA256SUMS.txt` 与 `manifest.json`。
- GitHub 仓库保存教程/脚本/清单（`releases/installer-2026-12-26/`）；**2.6 GiB 镜像本体只放在 O 盘**，未推送到 Git 仓库。

## 2. 镜像内容

- 内核：`7.3.11 #11 SMP PREEMPT Fri Dec 25 23:06:23 CST 2026`，`EFI/BOOT/BOOTAA64.EFI` md5 `be3d31b2cc12955938c8d56e41fbb5f4`，52,390,400 B；`P60.DTB` md5 `93e825f40a20544e99ba6fa384e61a97`，112,367 B。
- `cache_p60art.img`（FAT）：包含当前内核 `BOOTAA64.EFI`、`P60.DTB`、精简后的 `MANIFEST.TXT`（46,090,737 B gz，解压正好 109,051,904 B）。
- `rootfs_p60root.img`（ext4，label `p60root`，2 GiB）：Ubuntu 24.04 + Phosh + 已安装软件 + 显示/音频/蓝牙/WiFi/SLPI/基带/IPA/Waydroid 全套配置与 systemd 服务；新增首启 `p60-data-grow.service`（在线 `resize2fs` 扩展 `/data`）；清理了日志、bash history、缓存及原 WiFi 连接配置。
- `data_p60data.img`（ext4，label `p60data`，初始 8 GiB）：预装 `/data/p60-opt`、`/data/p60-system`、`/data/firmware`（modem/MPSS、`modem_pr/mcfg`、`ipa_fws`）、`/data/waydroid`、`/data/waydroid-extra/images`（Android 13 system/vendor）、`/data/tools`（含 `modules-off` 回退模块）、`/data/home` 用户配置、`/data/flatpak`、`/data/plyra-mobile` 等；移除了原 `wpa_supplicant.conf`、Waydroid 原始 zip 包、apt 缓存、旧内核备份 `kexec`/`backups` 等可再生成/旧文件；`apt`/`apt-cache`/`apt-lists` 保留为空目录供首次启动重建。
- 未包含任何 WiFi PSK/NetworkManager 连接配置；默认账号：`root` / 密码 `p60`，桌面用户 `p60` / 密码 `p60`（安装教程提示首次登录后立即修改）。

## 3. 分区表与偏移（字节 / MiB）

| 分区 | GPT# | 偏移 (B) | 偏移 (MiB) | 大小 (B) | 大小 (MiB) |
|---|---:|---:|---:|---:|---:|
| cache | 8 | 150,994,944 | 144 | 109,051,904 | 104 |
| rootfs `p60root` | 42 | 12,238,979,072 | 11,672 | 2,147,483,648 | 2,048 |
| data `p60data` | 43 | 14,386,462,720 | 13,720 | 496,412,635,136 | 473,415.98（约 462.3 GiB） |

整盘大小（Mu UEFI MassStorage USB 磁盘）：**510,799,118,336 字节**。

## 4. 一键刷入脚本（Windows PowerShell 5.1）

`tools/oneclick_flash_p60art.ps1` + `一键刷入P60Art.bat`（自动提权 UAC）：

1. 打印完整免责声明，要求输入 `我已知晓` 和 `开始刷入` 双重确认；
2. 校验 `images/*.img.gz` 的 SHA256 与文件大小；
3. 等待容量精确为 510,799,118,336 B 的 USB 磁盘（Mu MassStorage），校验 GPT 三个分区偏移/大小（不匹配立即中止，不写入）；
4. 自动备份 GPT 头前 1 MiB + 当前 cache 分区（约 104 MiB）到 `backup_YYYYMMDD_HHMMSS/`；
5. 流式 gzip 解压写入 data (8 GiB) → rootfs (2 GiB) → cache (104 MiB)，写入时同步计算 raw SHA256 对比 manifest；写入前卸载 Windows 已挂载卷，写入后 `FlushFileBuffers` + `IOCTL_DISK_FLUSH_CACHE` 强制刷盘（规避早期 Windows 裸写缓存回读正常但重启回旧镜像的问题）；
6. 回读校验：cache 全量 SHA256；rootfs/data 首尾各 4 MiB（可选 `-FullVerify` 全量回读）；
7. 支持 `-ValidateOnly`（只校验包，不连接设备）、`-RestoreCache <backup.img>`（只恢复 cache 启动备份）、`-Yes`（跳过交互确认，谨慎使用）。

同时提供 `验证安装包.bat` 双击做只读校验。

## 5. 已做验证与未做项

已完成：
- 从当前运行系统制作 rootfs/data 镜像（`tar --one-file-system` 跳过 `/data` 绑定挂载，`mkfs.ext4 -d` 重建 ext4，`e2fsck -fn` 通过），并在设备上 loop 只读挂载检查关键路径、fstab bind mountpoint、模块/服务、Waydroid 镜像、firmware 均存在；
- 确认 WiFi 凭据（`/etc/NetworkManager/system-connections/p60wifi.nmconnection`、`/data/p60-opt/p60wifi/wpa_supplicant.conf`）未进入镜像；
- 确认在线 ext4 resize 在设备内核上可用（loop 测试 128M→256M 在线扩容成功）；
- 压缩镜像传到 O 盘后在 WSL 重新解压缩计算 raw SHA256，与设备构建值逐一匹配；cache gz 经 PowerShell `GZipStream` 流式读取 raw SHA256 也与 manifest 匹配；
- PowerShell 脚本通过语法解析（`PS_SYNTAX_OK`）、`-ValidateOnly` 校验三个 gz 文件全部通过。

未做：
- **未在当前 P60 Art 上进行破坏性整机刷写实测**（会清空当前已配置好的系统与数据）；因此 Windows 物理盘识别、分区偏移匹配、实际刷写时长与首次启动需要在有备份的测试设备/用户自行执行时最终验证。脚本已按此前 GO 脚本的磁盘检测与分区校验逻辑实现，并额外加入卷卸载和强制 Flush 刷盘；README 给出了失败恢复与 cache 备份恢复方式。

## 6. 仓库内可复现文件（`releases/installer-2026-12-26/`）

- `README_安装教程.md`、`免责声明.txt`、`SHA256SUMS.txt`、`manifest.json`
- `tools/oneclick_flash_p60art.ps1`、`一键刷入P60Art.bat`、`验证安装包.bat`
- `build_install_images.sh`（设备端制作 rootfs/data 镜像）、`build_cache_img.sh`（WSL 用 mtools 替换 cache 镜像内核/清理日志）、`rebuild_data_img.sh`（重建 data 镜像）
