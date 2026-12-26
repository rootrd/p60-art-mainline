# P60 Art（MNA-AL00A / SM8475）Arch Linux ARM 干净重建 + Denial Mobile + DroidLoom（2026-12-26）

## 结论

已按用户确认的方案 A 完成整机重建：**丢弃旧 Ubuntu 24.04 根分区，改用 Arch Linux ARM aarch64 + Denial Mobile 0.7.12 + DroidLoom 0.1.0-74（Android 17）**，保留全部已验证的 P60 7.3.11 驱动/固件/覆盖层。分区已扩大，冷启动验证通过：

- 根分区 32GiB ext4 `LABEL=p60root`（`/dev/sda43`，余约 21GiB）
- 数据分区 423GiB ext4 `LABEL=p60data`（`/dev/sda44`，挂 `/data`，余约 418GiB）
- 旧 2GiB 根分区改为 2GiB swap `LABEL=p60swap`（`/dev/sda42`，自动启用）
- 启动缓存分区 104MiB FAT（`/dev/sda8`，`LABEL=P60EFI`）保持不动结构，仅替换 `EFI/BOOT/BOOTAA64.EFI` 为最终内核，`P60.DTB` 未改
- 内核：Linux **7.3.11 #14**（2026-12-26 14:08:17 CST，52,857,344 B，md5 `761aeb7523a29f1fc51458ec0442cc1a`）
- 冷启动后 `systemctl --failed` 为空；Denial、seatd、Wi-Fi、蓝牙、ModemManager、音频、SLPI、震动、显示服务全部 active
- DroidLoom Doctor：**READY（0 blockers）**（仅剩非阻塞 WARN：host LSM 仅 capability）
- DroidLoom Android：`Android is ready`，netd 稳定运行，应用目录含 Files / Settings / F-Droid
- F-Droid 已通过 `droidloomctl install` 安装成功（验证 APK 安装链路可用）

## 最终分区表（on-disk GPT）

| GPT # | 起点(4K 扇区) | 大小 | 文件系统/标签 | 用途 |
|---|---|---|---|---|
| 42 | 2,988,032 | 2GiB | swap `p60swap` | 原 Ubuntu 根分区，重建后转为 swap |
| 43 | 3,512,320 | 32GiB | ext4 `p60root` | Arch Linux ARM 根分区 |
| 44 | 11,900,928 | 112,805,883 扇区（≈423GiB 数据/430.3GiB 容量） | ext4 `p60data` | `/data`（固件备份、kexec 备份、DroidLoom 共享存储） |

启动流程不变：UEFI 从 cache FAT 启动 `EFI/BOOT/BOOTAA64.EFI` → 内嵌 initramfs v11 按 `LABEL=p60root` 挂载新根分区，`switch_root /newroot /sbin/init` → systemd。

## 内核与模块

### 最终配置变更（相对可用的 #12 nftables 内核）

新增：
- `CONFIG_NF_TABLES=y`（#12 已有）
- 策略路由（netd RouteController 必需）：`CONFIG_IP_ADVANCED_ROUTER=y`、`CONFIG_IP_MULTIPLE_TABLES=y`、`CONFIG_IPV6_MULTIPLE_TABLES=y`、`CONFIG_IPV6_SUBTREES=y`、`CONFIG_FIB_RULES=y`
- `CONFIG_NF_CONNTRACK_MARK=y`、`CONFIG_NF_CONNTRACK_ZONES=y`
- EROFS 内置：`CONFIG_EROFS_FS=y`（LZ4 0PADDING；XATTR/POSIX_ACL/SECURITY/BACKED_BY_FILE/ZIP）
- DMA-BUF heaps：`CONFIG_DMABUF_HEAPS=y`、`CONFIG_DMABUF_HEAPS_SYSTEM=y`、`CONFIG_DMABUF_HEAPS_CMA=y`

### 重要踩坑：不要开启 CONFIG_XFRM_USER

中间版本 #13 曾启用 `CONFIG_XFRM_USER=y`，结果启动后约 10 秒内核崩溃/卡死（USB gadget 掉线、显示 failsafe 反复重启）。根因：
- `CONFIG_XFRM` 会改变 `struct sock` 与 `struct net`（`netns_xfrm`）布局；
- 本机大量 P60 外置模块（msm/display、Wi-Fi、蓝牙、音频等）是按旧配置编译的，不匹配新布局，加载即崩。

最终 #14 已关闭 XFRM，只保留 DroidLoom 所需的策略路由等选项；并确认现有外置模块不直接使用 `net_generic()` 或受 `IP_MULTIPLE_TABLES` 影响的 netns 字段，冷启动稳定。

### 模块与文件

- 在 `/root/linux-7.3.11-p60`（WSL `p60build`）用 LLVM 18 编译 Image；`Image` 备份：`/root/p60-boot-backup/Image_7311_final`、`/data/kexec/Image_7311_final`
- 同步重建 netfilter/nft 模块并安装到 `/usr/lib/modules/7.3.11/extra/nft/`（24 个，含 `nft_ct`/`nft_nat`/`nft_masq`/`nft_redir`/`nft_compat`/`nft_synproxy`/`nf_conntrack`/`nf_nat`/`x_tables` 等），`depmod -a 7.3.11` 通过
- EROFS 已内置，移除 `/usr/lib/modules/7.3.11/extra/fs/erofs.ko`
- 自定义 P60 模块目录未动：`/opt/p60*`（含补回的 `/opt/p60-modules-7.3.11`）、`/root/p60displaytry`、`/root/p60power`、`/usr/lib/modules.off/7.3.11/extra/p60drm`
- 备份内核（cache 旧镜像）：`#11`（md5 `be3d31b2cc12955938c8d56e41fbb5f4`）、`#12`（md5 `5091085f1392dd0405374cfd750d6472`）、#13 routing 镜像均在 `/root/p60-boot-backup/` 与 `/data/kexec/`
- 6.17 回退备份已恢复到 `/data/kexec/cache_backup_617/`（含旧 BOOTAA64.EFI/P60.DTB/MANIFEST）

## Arch 系统配置

- 主机名 `p60-art`；`/etc/machine-info`：P60 Art；时区 Asia/Shanghai；locale `zh_CN.UTF-8`（同时生成 en_US.UTF-8）
- 用户 `p60`（UID 1000，组 wheel/video/render/input/audio/storage/tty/dialout/seat），root 与 p60 密码均为 `p60`；`sudo` 对 wheel 开放
- SSH：`sshd` 开启，drop-in `/etc/ssh/sshd_config.d/10-p60.conf` 允许 root/密码登录
- 网络：NetworkManager（`plugins=keyfile`、`dns=default`、WiFi 扫描 MAC 固定关闭）；USB gadget `usb0` 由 `p60-usb-gadget.sh` 配置 `192.168.42.1/24`；Wi-Fi `wlp1s0` 固定 MAC/配置 `p60wifi.nmconnection` 自动连接 `192.168.3.5/24`（凭据仅保存在设备 `/etc/NetworkManager/system-connections/p60wifi.nmconnection` 与 `/opt/p60wifi/wpa_supplicant.conf`，未入库）。systemd-networkd/resolved 已禁用
- `/etc/fstab`：`p60data→/data`、tmpfs `/tmp`、`p60swap`（见 `arch-2026-12-26/etc-fstab`）
- 驱动/服务：原 P60 自建 systemd 单元全部恢复并启用（power-adc、usb-phy、usb-gadget、display-up、touch、wifi-mods、bt-up、audio-up、slpi-up、modem、ipa、hapticd、steinerd、denial、qrtr-ns、tqftpserv、rmtfs、droidloomd、NetworkManager、bluetooth、ModemManager、upower、sshd、timesyncd 等）
- 安装应用：Epiphany 51.3 + GStreamer good/bad/libav + Noto CJK 字体 + foot 终端 + gnome-keyring + xdg-user-dirs + nftables + strace 等（共 528 包）
- 桌面：Denial Mobile 0.7.12（`/etc/denial/session.conf` 设 `DENIAL_SHELL_PROFILE=mobile`、`DENIAL_NO_VULKAN=1`），包内 Flutter 引擎/droidloom 适配器（`p60-hapticd`/`p60-steinerd` D-Bus）保留

### 关键修复：Denial 冷启动失败（DRM 权限）

现象：冷启动后 `deniald` 报 `Failed to open device: Permission denied`。分层原因与最终方案：
1. VT7 不是 active VT 时 logind 不给 seat 权限 → 新增 `p60-vt7.service`（在 logind 启动后 `sleep 1; chvt 7`，并在 `denial.service` drop-in 中 `After/Wants=p60-vt7`）
2. 自定义 `msm.fixed.ko` 由 `p60-display-up.service` 加载后才创建 `/dev/dri/card0`；在 systemd 263 上，若 `seatd.service`/`systemd-logind` 在 card0 出现前启动，其 `DeviceAllow=char-drm` 设备策略未覆盖 card0，open 返回 EPERM。修复：
   - `seatd.service.d/10-p60-runtime.conf`：`ReadWritePaths=/run`（Arch seatd 单元自带 ProtectSystem=strict，否则 `/run/seatd.sock` 创建失败）
   - `seatd.service.d/20-after-display.conf`：`After=p60-display-up.service`
   - `denial.service.d/30-p60-seatd.conf`：`Environment=LIBSEAT_BACKEND=seatd`，`Wants/After=seatd.service`
   - `p60` 加入 `seat` 组（`systemd-sysusers` 创建）
冷启动实测：Denial 在 ~26s 自动 active（deniald + Xwayland 运行），不再需要手动重启。

### 关键修复：WirePlumber 0.5 音频

Arch 的 WirePlumber 0.5.21 不再读取旧 `main.lua.d/51-p60-alsa.lua`（日志报 Old configuration file detected）。已移植为 `wireplumber.conf.d/51-p60-alsa.conf`（匹配 `device.name = "alsa_card.platform-p60-snd"`，关闭 ACP/UCM，启用 soft-mixer/ignore-dB）。验证 `wpctl status`：Sink「内置音频」+ Source「内置音频 (MultiMedia3 Capture)」，Web 播放流目标为 SM8450-HDK playback；`/proc/asound/cards` 为 `SM8450HDK`。

## DroidLoom（Android 17）

- 安装：`droidloom-base 0.1.0-49`、`droidloom-gui 0.1.0-74`、`droidloom-image/image/runtime 0.1.0-74`
- 首次配置：chroot 内以 `PKEXEC_UID` 不适用，直接运行 `/usr/lib/droidloom/droidloom-package-helper setup --uid 1000`，生成 `/etc/droidloom/cell.json`、`runtime.env`、`package-state.json` 与 `/etc/polkit-1/rules.d/49-droidloom.rules`；GPU 自动选中 `ae01000.display-controller (msm_dpu, /dev/dri/renderD128)`、`graphics_backend=drm`
- 系统服务 `droidloomd.service` 与用户服务 `droidloom.service` 均启用；Denial 启动后自动拉起 Android cell
- Doctor 修复内容：
  - `CONFIG_NF_TABLES=y`（解决 blocker）
  - `CONFIG_IP_ADVANCED_ROUTER/IP_MULTIPLE_TABLES/IPV6_MULTIPLE_TABLES`（解决 netd `RouteController` EOPNOTSUPP 崩溃）
  - `CONFIG_EROFS_FS`（系统/产品镜像为 EROFS+LZ4_0PADDING）
  - `CONFIG_DMABUF_HEAPS(_SYSTEM)`（移除 media DMA heap 警告，生成 `/dev/dma_heap/system`）
  - 其余 doctor 项全部 PASS；仅剩 host LSM capability 警告（非阻塞）
- 启动日志现象：`Droidloom Android cpuset backend unavailable` / `Unknown subsys name 'cpuset'` 为非阻塞警告（DroidLoom 未启用 cpuset 后端，基础运行正常）
- 验证：`droidloomctl status` → `cell u1000 is running ... Android is ready`；`droidloomctl applications` 列出 Files / Settings / F-Droid；`ps` 可见 `system_server`、`netd`、`zygote64`、`webview_zygote`、`surfaceflinger` 等
- APK 安装验证：下载官方 `F-Droid.apk`（13MB，已存 `O:\agent-tmp\p60-rebuild-20261226\F-Droid.apk`）→ 设备 `/tmp/F-Droid.apk` → `runuser -u p60 ... droidloomctl install /tmp/F-Droid.apk` → `APK installed successfully`，应用目录出现 F-Droid（`org.fdroid.fdroid/org.fdroid.IconActivity`）
- 常用：`droidloomctl install x.apk` / `droidloomctl launch <pkg>/<activity>` / `droidloomctl applications` / `droidloomctl status`（需用户环境 `XDG_RUNTIME_DIR=/run/user/1000`、`DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus`，以 `p60` 用户执行）

## 启动与硬件验证结果（最终冷启动 #14）

- `uname -a`：`Linux p60-art 7.3.11 #14 SMP PREEMPT Sat Dec 26 14:08:17 CST 2026 aarch64`
- 挂载：`/dev/sda43 → /`（32G，10G 用，21G 可用）；`/dev/sda44 → /data`（423G，余 418G）；`/dev/sda42 swap` 2G
- 服务：`systemctl --failed` 空；Denial active；droidloomd active；用户 droidloom.service active；pipewire/wireplumber/pipewire-pulse active；Wi-Fi `wlp1s0 192.168.3.5/24`；USB `usb0 192.168.42.1/24`；DroidLoom veth `dlh1000 10.177.0.1/30`
- 硬件：显示/GPU（msm.fixed + panel-p60-v41，DSI enabled/DPMS On，failsafe 正常解除）、触屏 p60thp、震动 AW86907（hapticd）、背光、Wi-Fi WCN6855、蓝牙（P60 Art powered）、ModemManager（modem0 已枚举，SIM 缺失状态）、SLPI/旋转/光感（steinerd）、IPA/rmnet、qrtr/tqftpserv/rmtfs、充电状态 `Charging`/100%、电源键 logind ignore + Denial 接管
- 电源键/充电修复（与 #11 相同）：`/etc/systemd/logind.conf.d/10-p60-powerkey.conf`；`qcom_battmgr.ko` 已含 BIT0/BIT1 互换补丁

## 已知限制 / 说明

- `systemd-logind` 在该自定义 DRM 栈 + systemd 263 下冷启动早期打开 card0 会 EPERM；已改用 `seatd` 后端并排程到 display-up 之后解决；保留 logind 会话用于电源/空闲集成
- DroidLoom Android 的 `cpuset` 控制器未启用（运行时警告，不影响运行）；host LSM 仅 capability（doctor 警告）
- `droidloomctl` 控制请求偶尔显示「another request may be in progress」等待提示，但命令最终完成（DroidLoom 0.1.0 的提示行为）
- 设备 Wi-Fi 访问 f-droid.org 超时；APK 可先在 PC 下载后用 `droidloomctl install` 安装（已实测）
- 旧 Ubuntu `/data` 上的非驱动资料未迁移（用户确认无需保留）；驱动/固件/配置均已迁入新根分区与 `/data/firmware`、`/data/kexec`
- 备份/归档位置（非 C 盘）：`O:\agent-tmp\p60-rebuild-20261226\`（旧系统 tar、旧 cache 原始镜像、内核/模块构建产物、最终 Image_7311_final、nft_modules_final.tar、F-Droid.apk 等）；设备端备份在 `/root/p60-boot-backup/` 与 `/data/kexec/`
- Wi-Fi 凭据从未写入归档或日志（仅设备本地 600 权限文件）

## 配套文件（`arch-2026-12-26/`）

- `etc-fstab`
- `p60-vt7.service`
- `denial.service.d/20-p60-vt7.conf`
- `denial.service.d/30-p60-seatd.conf`
- `seatd.service.d/10-p60-runtime.conf`
- `seatd.service.d/20-after-display.conf`
- `wireplumber.conf.d/51-p60-alsa.conf`
- `kernel-config-delta.txt`

## 回退方式

- 刷回上一版内核：在运行系统中挂载 cache（vfat，需经 loop 因 4Kn 扇区；`L=$(losetup -j /dev/sda8 | head -1 | cut -d: -f1)`），把 `/root/p60-boot-backup/BOOTAA64.EFI.7311-12`（#12）写入 `EFI/BOOT/BOOTAA64.EFI`，`sync` 后重启。若系统无法启动可从小米/高通急救环境或 UEFI 磁盘模式（用户已手动验证：磁盘模式会暴露 UFS 为 USB 大容量设备，Windows 可见 Disk 4 全部 44 个分区）离线写入 cache 分区（GPT #8，offset 150,994,944，size 109,051,904），但除非必要不要改动其他分区。
- 6.17 回退文件仍在 `/data/kexec/cache_backup_617/`。

## 后续修复（2026-12-26 15:00 左右，用户反馈）

### 1. Denial 设置滑动黑块 → 线性扫描输出

- `grim` 连续抓 29 帧滑动画面（`O:\agent-tmp\p60-rebuild-20261226\contact.png`）纯黑占比 0，说明黑块只发生在物理 KMS 扫描输出层（`XR30 Qcom_compressed` UBWC 缓冲），不在合成器截图里。
- 在 `/etc/denial/session.conf` 添加 `export FD_MESA_DEBUG=noubwc`（备份 `.bak_before_noubwc`）并重启 Denial；日志确认输出池改为 `DrmFourcc(XR30), modifier: Linear`。用户反馈黑块“少了”；如仍偶发可再试 `DENIAL_COMPOSER_CATCH_UP=redraw` 或 `DENIAL_PLANES=off`。

### 2. 触控不跟手 / 没有 120Hz 感觉 → 高频轮询驱动 v47

- 根因：`p60-touch-up.sh` 以 `poll_ms=20` 加载 v46 驱动，且 v46 用 250Hz jiffy 的 `schedule_delayed_work`；实际触摸采样间隔约 24 ms（≈42Hz），远低于 120Hz 屏幕。
- 新驱动 `src/p60thp_v47/p60thp_input.c`（模块 `/opt/p60touch/p60thp_input.ko`，备份 `.v46_bak`）：改用 kthread + `ktime`/`usleep_range` 高精度周期轮询（目标默认 8ms，可调 1..1000ms），移除每帧变化坐标的 `dev_info` 刷日志开销。
- `/usr/local/sbin/p60-touch-up.sh` 改为 `poll_ms=6`；实测轮询周期约 6.7 ms（≈149Hz），Denial 触摸审计 p50≈7.5ms、delivery p50≈0.1ms（原来的 24ms/42Hz）。
- 启动脚本备份：`/usr/local/sbin/p60-touch-up.sh.bak_before_120hz`。

### 3. 闪光灯不工作 → udev 权限

- Denial 的 flashlight 系统控制会直接写 `/sys/class/leds/white:flash-0..3/brightness`，失败才回退 logind `SetBrightness("leds", ...)`；原 sysfs 为 root:root 0644，p60 写入 EACCES，logind 也因策略/权限失败。
- 新增 `/etc/udev/rules.d/99-p60-flashlight.rules`（`white:flash-*` brightness `chgrp video` + `chmod 664`），已手动应用并验证 p60 可写、驱动 `flash_fault` 为空；重启后由 udev 自动生效。

### 4. 移动版终端

- 安装 `gnome-console 51.0-1`（命令 `kgx`，Denial 应用列表中文名“控制台”），已验证在 Denial 下启动窗口 `org.gnome.Console` 正常聚焦/绘制。
- 另外已安装 `vulkan-tools`；`vulkaninfo --summary`：`Turnip Adreno (TM) 730` / `turnip Mesa driver` / Mesa 26.3.3-arch1.1（Vulkan 1.4.363）；GPU debugfs `gpu-initialized:1`、`rbbm-status:0`、无 GPU/DRM fault。

### 5. 磁盘容量说明（Denial 设置显示“共 33.5 GB”）

- 物理 UFS 475.7GiB（512GB 标称）分区：sda1–41 厂商/安卓保护分区约 11.4GiB（均未动）；sda42 swap 2GiB；sda43 ext4 `p60root` 32GiB（Settings 的 `apps/settings/src/about.rs` 硬编码 `storage("/")`，因此“关于手机/存储”只显示根分区 33.5GB）；sda44 ext4 `p60data` **430.3GiB（df 423G，当前仅用 403M，余 418G）** 挂载在 `/data`。
- `/home/p60`（323M）与 `/var/lib/droidloom`（1.4G）目前仍在根分区；如需主目录/安卓数据使用大盘，可后续 bind 到 `/data`（需短暂停止 Denial/DroidLoom 或在 reboot 阶段迁移）。

## 后续修复 #2（2026-12-26 15:40–15:50，用户实测反馈）

### 1. 闪光灯物理点亮（已由用户确认正常）

- 根因：PM8350C 四个 flash current sink 在 P60 上按两组并联使用（原厂 DTBO `switch_0` mask 0x09 = 通道 1+4，`switch_1` mask 0x06 = 通道 2+3），单通道驱动无法点亮灯珠。
- 修改 `ubuntu/keys-led/flash/p60flash.dts`：
  - `led-0`: `led-sources = <1 4>`，`led-max-microamp = 1000000`，`flash-max-microamp = 1500000`
  - `led-1`: `led-sources = <2 3>`，同上
  - 节点名仍为 `white:flash-0` / `white:flash-1`（Denial 自动发现并同时控制）
- 重新编译 7.3.11 `p60flash.ko`（md5 `09fa6cd6ce40415d254716076a27c6b7`），部署 `/root/p60displaytry/7.3.11/p60flash.ko`（旧单通道版备份 `.bak_singlech_20261226`）；已入 repo `ubuntu/keys-led/flash/`。冷启动 overlay `ret=0`，`/proc/device-tree/.../led-sources` 为 1,4 与 2,3；用户确认“闪光灯正常了”。

### 2. Denial 设置显示实际整盘容量（511 GB）

- Settings 硬编码 `statvfs("/")` 和 `statvfs($HOME)` 只看 32GiB rootfs；新增 aarch64 `LD_PRELOAD` shim `/usr/lib/p60-storage-shim.so`（源码/二进制在 `src/p60-storage-shim/`），仅对 `/` 与 `/home/p60` 返回整块 UFS 统计：
  - `f_blocks * f_frsize` = `/sys/block/sda/size * 512` = **510,799,118,336 B**（Settings 十进制显示 **511 GB**；df 显示 476 GiB）
  - 可用 = rootfs `f_bavail` + `/data` `f_bavail`（当前合计约 467.5 GB）；其余（厂商分区、swap、ext4 元数据/保留块、已用文件）计入 used
- 启动方式：`/usr/local/bin/denial-settings-p60` 包装原始 `/usr/lib/denial-apps/settings` 并设置 `LD_PRELOAD`；`/etc/denial/session.conf` 追加 `export DENIAL_SETTINGS_BINARY=/usr/local/bin/denial-settings-p60`（备份 `/etc/denial/session.conf.bak_before_storage_shim`），不修改 denial 包文件，升级包不会覆盖。验证：`LD_PRELOAD=/usr/lib/p60-storage-shim.so df -B1 / /home/p60` 返回 510,799,118,336 B；服务环境变量已生效。未真正改动分区或文件系统。

### 3. SIM 卡不可用 → LTE 驻网 + 移动数据打通

三个独立问题逐步解决：

1. **核心根因：tqftpserv 太旧，不支持 TFTP `seek`/`rsize`**。SM8450 modem 启动时用 `rsize/seek` 分段读取 `/readonly/firmware/image/modem_pr/so/*.mbn` 与 MCFG；旧二进制忽略 `seek` 选项，导致平台 MCFG 加载失败：PDC 平台配置全 `Inactive`、DMS band capabilities 为空、`--dms-set-operating-mode=online` 一直返回 `DeviceNotReady`（与 ModemManager #484 / tqftpserv PR #10 相同，FP4 也是此原因）。从上游 `linux-msm/tqftpserv`（commit `eb4b9a0`）用设备端 gcc 重新编译（`gcc -DHAVE_XZ -DHAVE_ZSTD ... /usr/lib/libqrtr.so.1 -llzma -lzstd`），部署 `/usr/bin/tqftpserv`（md5 `aca9943458675b85d3d9a32bb94986b7`；旧版备份 `/root/p60-boot-backup/tqftpserv.bak_20261226`；源码与构建脚本在 `src/tqftpserv-seek-rsize/`）。启动日志确认 modem 发起 `rsize=52/160/7352... seek=52/4096/12288/229376...` 请求。移除临时 `-d` 调试 drop-in，生产不刷调试日志。
2. **双卡 Provisioning 会话**：P60 modem 开机不会自动建立 primary GW 会话；新增 `p60-sim-session.service` + `/usr/local/sbin/p60-sim-session-up.sh`（`After=p60-modem.service`，`Before=ModemManager.service`），等待卡 present 后执行 `qmicli ... --uim-change-provisioning-session="session-type=primary-gw-provisioning,activate=yes,slot=1,aid=A0000000871002FF86FFFF89FFFFFFFF"`。冷启动后 SIM 应用从 `detected` 变为 `ready`，`PIN1 disabled`。
3. **移动数据自动连接**：NetworkManager GSM profile `/etc/NetworkManager/system-connections/CMCC 移动数据.nmconnection`（`apn=cmnet`，`ipv4/ipv6 auto`，`autoconnect=yes`，无密码），快照在 `arch-2026-12-26/CMCC-mobile-data.nmconnection`。

最终冷启动验证（证据 `arch-2026-12-26/evidence-final.txt`）：
- `mmcli -m 0`：`state: connected`、`power on`、`access tech: lte`、`operator: 中国移动 (46000)`、`registration: home`、`packet service: attached`、信号 75–81%
- NetworkManager `qrtr0` 自动激活 `CMCC 移动数据`，`qmapmux0.0@rmnet_ipa0` 获得 IPv4 `10.x.x.x/30` + IPv6 地址与默认路由（metric 20700）
- 蜂窝接口验证：`ping -I qmapmux0.0 223.5.5.5` 0% loss（约 42ms），`curl --interface qmapmux0.0 http://223.5.5.5/` 返回 HTTP 404（TCP/HTTP 正常；域名解析到 198.18.* fake-IP，因此绑定蜂窝 curl 域名超时属代理 fake-IP 现象，非数据故障）
- 说明：ModemManager 仍显示 `lock: sim-pin2`，这是 MM 对普通 SIM `PIN2 enabled-not-verified` 的已知误判（并非真锁定），不影响驻网与数据。测试中手动 `simple-connect` + 同时 `nmcli up` 导致 MM 重复 Simple.Connect 崩溃过一次；冷启动由 NM 自动连接路径稳定，无崩溃。

### 4. 中文输入法（Fcitx5 + 拼音）

- 安装 `fcitx5 5.1.25-1`、`fcitx5-chinese-addons 5.1.16-1`（附带 Qt6 依赖）。
- 新增开机服务 `p60-fcitx5.service` + `/usr/local/bin/p60-fcitx5-start.sh`（`User=p60`，等待 `/run/user/1000/wayland-*` 与 session bus，执行 `/usr/bin/fcitx5`）。
- 用户配置 `/home/p60/.config/fcitx5/profile`：输入法组含 `keyboard-us` + `pinyin`，默认 `pinyin`；`conf/wayland.conf` 设 `Allow Overriding System XKB Settings=False`。
- Denial 已实现 Fcitx5 集成：`deniald` 占用 `org.fcitx.Fcitx5.VirtualKeyboard`，Fcitx5 占用 `org.fcitx.Fcitx5.VirtualKeyboardBackend` 并加载 `waylandim`/`virtualkeyboard`/`classicui`/`pinyin`；候选词/preedit 显示在 Denial 键盘候选条（`denial/input_method_panel_state`），键盘语言键切换 拼音 / English (US)。冷启动后 D-Bus 名称与进程均正常。
- 配置快照在 `arch-2026-12-26/fcitx5/`。注意：Denial 内置键盘本身仍按 XKB 布局；中文由 Fcitx5 外部输入法提供。

### 5. 触控模块日志清理与真实加载路径

- 发现 `p60-touch-up.sh` 优先使用 `/opt/p60touch/7.3.11/` 子目录，实际开机加载的是该目录下旧的 396136B 模块（带每帧 `TOUCH sumw=...` 日志），而不是 `/opt/p60touch/p60thp_input.ko` 的 v47 无日志版。
- 已用 v47 无日志版（md5 `d8d3c93b3d8ef0c0ab65a7bf9bb90640`）覆盖 `/opt/p60touch/7.3.11/p60thp_input.ko`（旧模块备份 `.bak_withlog_20261226`），并保持 `/opt/p60touch/p60thp_input.ko` 一致。冷启动验证 `poll_ms=6`、`dmesg` 中 `TOUCH sumw` 计数 0。

### 6. 其他系统状态

- 为编译 tqftpserv 在设备安装 `gcc 16.1.1`、`make`（约 260MB 装到 root，root 余约 18GB）；pacman mirrorlist 因 HTTPS 伪 IP/证书问题临时改为 `http://mi.us.mirror.archlinuxarm.org/$arch/$repo`（备份 `/etc/pacman.d/mirrorlist.bak_before_fcitx`）。
- 最终冷启动：`systemctl --failed` 0；`denial / droidloomd / seatd / ModemManager / NetworkManager / p60-fcitx5 / p60-sim-session / p60-touch / tqftpserv / rmtfs / qrtr-ns` 全部 active；DroidLoom `Android is ready`；Denial 环境含 `FD_MESA_DEBUG=noubwc` 与 `DENIAL_SETTINGS_BINARY=/usr/local/bin/denial-settings-p60`；闪光灯 `white:flash-0/1` 权限 `root:video 664`。
- 本次所有构建/暂存/证据均在 O 盘 `O:\agent-tmp\p60-fixes-20261226\`、`O:\agent-tmp\tqftpserv-src`、`O:\agent-tmp\qrtr-src`、`O:\agent-tmp\ModemManager-src` 及设备本地，没有向 C 盘写构建产物。

### 7. 2026-12-26 16:00 用户追加反馈

#### 7.1 “关于手机还是 33GB” → 修正包装路径

- 根因：Denial shell 直接启动 `/usr/lib/denial-apps/settings`，忽略 `DENIAL_SETTINGS_BINARY` 包装；原进程没有 `LD_PRELOAD`，所以仍显示 33GB。
- 修复：把原二进制改名为 `/usr/lib/denial-apps/settings.real`，在原路径放置 shim 包装 `/usr/lib/denial-apps/settings`（`LD_PRELOAD=/usr/lib/p60-storage-shim.so exec settings.real`）；`/usr/bin/denial-settings` 符号链接和 desktop Exec 都会经过包装。`/usr/local/bin/denial-settings-p60` 仍保留并改为 exec `.real`；新增 pacman hook `90-p60-settings-wrapper.hook` + `/usr/local/sbin/p60-settings-wrapper-fix.sh`，以后升级 `denial` 包后自动恢复包装（脚本在 repo `src/p60-storage-shim/`）。
- 验证：重新启动 Settings 后 `/proc/<pid>/maps` 中确认映射 `/usr/lib/p60-storage-shim.so`；`df` preload 仍返回 510,799,118,336 B。用户需重新打开设置→关于手机查看（旧的 Settings 进程已被结束）。

#### 7.2 截屏在安卓看不到 + 没有图库

- 根因 1：Denial 截屏保存到 `~/Pictures/Screenshots`（3 张已有），而 XDG 中文目录 `~/图片` 被 DroidLoom `share_user_folders` bind 到 Android `/data/media/0/Pictures`；`Pictures` 与 `图片` 不是同一目录，Android 看不到截屏。
- 修复 1：把已有截屏移到 `/home/p60/图片/Screenshots/`，并将 `/home/p60/Pictures` 改为指向 `图片` 的符号链接（`~/Pictures/Screenshots` 直接落入 Android 共享目录）。
- 根因 2：DroidLoom 的 compat 配置移除了 AOSP `Gallery2`（以及 `messaging`），原生 Denial Gallery 应用未安装；内置 Google Photos 在无 GApps 环境下不可用，用户没有图库。
- 修复 2：下载并安装 **Fossify Gallery 1.14.3**（APK 在 `O:\agent-tmp\p60-fixes-20261226\gallery-52-foss-arm64-v8a-release.apk`，sha256 `9fd3e3ba6843825728872cc9e7ca236450fb207c69fe7423b7aeb83dca42da67`），`droidloomctl install` 成功，应用列表中文名“图库”（`org.fossify.gallery/org.fossify.gallery.activities.SplashActivity.Green`），已启动验证窗口创建。
- 根因 3（更深层）：Android `dumpsys mount` 显示 `emulated;0 state=UNMOUNTABLE`；vold logcat 报 `Failed to open /dev/fuse: No such device` / `Failed to mount emulated fuse volume`，因此 MediaStore 查询报 `Volume external_primary not found`，任何图库/文件管理器都看不到共享目录。内核虽然 `CONFIG_FUSE_FS=m`，但设备没有安装/加载 `fuse.ko`。
- 修复 3：用 7.3.11 内核树重新构建 `fuse.ko`（md5 `bc1de0c44bf99ecabbe4c7771dce0b0d`，存 `arch-2026-12-26/fuse-7.3.11.ko`），安装 `/usr/lib/modules/7.3.11/extra/fuse.ko` 并 `depmod -a`；新增 `p60-fuse.service`（`After=local-fs.target`、`Before=droidloomd.service`，`modprobe fuse`）+ `droidloomd.service.d/10-p60-fuse.conf`（`Wants/After=p60-fuse.service`）。加载后 `/dev/fuse` 出现，重启 DroidLoom 后 `sm list-volumes all` = `emulated;0 mounted`；`adb shell content query --uri content://media/external/images/media` 已列出 3 张 Screenshot（`/storage/emulated/0/Pictures/Screenshots/...`），图库现在能看到截屏；已用 ADB 给 `org.fossify.gallery` 授予 `READ_MEDIA_IMAGES`（及其他媒体权限）。

#### 7.3 为什么设置没有移动网络、没有拨号/短信

- Denial Settings 的“移动网络”页读取 system bus 上的 Phonewave `dmail` 服务（`org.dmail.Modem1`、`org.dmail.Location1` 等）；当前只装了 `denial 0.7.12-1` 核心包，`/usr/lib/denial-apps/` 只有 `settings` 和 `polkit`，没有 `dmail`，所以该页不出现/不可用。
- 拨号/短信/通讯录是 `denial-apps` 仓库的 `phone` 应用（`org.denialwm.Calls`），依赖 Phonewave `dmail` 的 `Voice1`/`Messages1`；该仓库是独立 Cargo 工作区，手机安装走 Phonewave 的 `denial-apps` recipe，并未打包进 Arch `denial` 仓库（`denial.files` 中无 phone/gallery/camera 条目）。DroidLoom 明确“不做 telephony”，其 Android 侧也已移除 AOSP messaging。
- 当前蜂窝能力由 ModemManager + NetworkManager 提供（已注册 LTE、自动移动数据、已验证 ICMP/TCP）；若需 Denial 原生电话 UI，下一步需要移植 Phonewave `dmail`（Rust，自己实现 QMI/QRTR，不经 libqmi/ModemManager；需要为 P60 写 `/etc/dmail/device.toml`，参考 `phonewave/devices/aston/...`，并处理与现有 p60-modem/rmnet/IPA/rmtfs/tqftpserv 的衔接），并编译安装 denial-apps 的 `phone`/`gallery`/`camera` 等 GPUI 应用。这是独立较大工程，尚不能直接 `pacman -S` 获得。

#### 7.4 GPS / 相机现状

- GPS：内核配置有 `CONFIG_GNSS=m` 但无 `/dev/gnss*`、无 `/sys/class/gnss`；modem QMI LOC 服务可访问：`--loc-get-operation-mode` = standalone、`--loc-get-engine-lock` = all、`--loc-set-operation-mode=standalone`/`--loc-start`/`--loc-stop` 成功、`--loc-get-nmea-types` = none；但注册定位事件（`--loc-get-position-report`、`--loc-get-gnss-sv-info`、`--loc-follow-nmea`）都返回 QMI `InvalidArgument (48)`，无法拿到 GNSS/NMEA。后续可走：修改/替换 QMI LOC 事件注册 TLV（或旧版 libqmi 协议）、或使用 Phonewave dmail 的 Location1 实现，再接入 GeoClue/steinerd；尚无定位输出。
- 相机：当前 mainline 7.3.11 P60 无 `/dev/video*`，DTS 未启用 CAMSS/CCI/相机传感器/供电时钟，`denial-apps` 的 Camera 应用也未编译安装；需要完整 CAMSS+CCI+传感器（OV64B40/GC02M1/前置等）+libcamera 适配，属于较大内核移植工作，当前未开始。
