# P60 Art (MNA-AL00) — Waydroid/Android 13 + power/charging + software (2026-12-25)

设备：**华为 P60 Art (MNA-AL00 / MNA-AL00A，SM8475/cape)**，不是标准版 P60。
本次工作全部在 7.3.11 主线内核上完成；物理屏、触摸、按键、亮度、音频、蓝牙、NFC、LED/闪光灯、SLPI、Waydroid 均已实机验证/保持可用。

## 1. 根分区扩容（不移动分区，全部搬 `/data`）

根分区 `/dev/sda42` 只有 2GB，原先只剩 28MB。没有动 UFS 分区表，改用 `/data`（447GB 可用）承载大目录，并写入 `/etc/fstab` bind mount（重启后自动生效）：

- `/root/*.xwd`（14 个旧调试截图，约 176MB）归档到 `/data/backups/root-old-xwd-20261225/`
- `/data/p60-system/usr-share-{fonts,icons,locale,locale-langpack,help,poppler,i18n,ibus-table,perl,backgrounds,X11,mime,gtk-3.0,gtk-4.0,themes,gnome-shell,gtksourceview-5,tcltk,gnome-maps,color,groff,ibus-libpinyin,libwacom,ghostscript,help-langpack,iso-codes,xml,libgweather-4}` → 对应 `/usr/share/*`（`bind,x-systemd.requires-mounts-for=/data`）
- 根分区由 99% 降至约 95%，可用约 100MB；`/data` 仍有 443GB 可用。

脚本：`ubuntu/waydroid-20261225/storage_migrate_share.sh`、`storage_migrate_share2.sh`。

## 2. 软件安装

已在 Ubuntu 24.04 + Phosh 上安装并验证（rootfs 空间优先 `--no-install-recommends`）：

- 桌面：Epiphany (GNOME Web)、mpv、Totem (GNOME Videos)、GNOME Console (`kgx`)、Flatpak + GNOME Software Flatpak 插件
- 工具：`git vim nano curl wget htop btop tmux jq ripgrep fd-find p7zip-full rsync tcpdump nmap i2c-tools usbutils wireless-tools iw powertop python3-pip python3-venv ca-certificates gnupg`
- 原有 Phosh/桌面应用保留（Nautilus、软件商店、日历、天气、计算器、时钟、文本编辑器、图像/文档查看器、Lollypop、Thunar、xfce4-terminal 等）
- Flatpak 数据目录 `/var/lib/flatpak`、`/var/lib/swcatalog`、`/var/cache/swcatalog` 已移到 `/data` 并符号链接。

## 3. Waydroid（Android 13 容器）

**结论：可以“直接跑安卓”，采用 Waydroid 1.6.3 + LineageOS 20 arm64 VANILLA 系统镜像 + MAINLINE vendor 镜像（非原生双系统）。**

### 3.1 内核

- 当前 UEFI 启动 Image：`7.3.11 #11 SMP PREEMPT Fri Dec 25 23:06:23 CST 2026`，md5 `be3d31b2cc12955938c8d56e41fbb5f4`（`ubuntu/waydroid-20261225/build_compat_image2.sh` 构建）。
- 新增/确认的配置与参数：
  - `CONFIG_ANDROID_BINDER_IPC=y`、`CONFIG_ANDROID_BINDERFS=y`、`CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`
  - `CONFIG_PSI=y`（Waydroid/Android 13 lmkd 需要 `/proc/pressure`；已验证存在）
  - `CONFIG_COMPAT=y`（原本已开）+ 内核 cmdline 增加 **`allow_mismatched_32bit_el0`**：SM8475 只有 3 个 Cortex-A710（CPU4-6）支持 AArch32，X2/A510 不支持；不加该参数内核会把 32 位 EL0 全局禁用，导致 `/vendor/bin/hw/android.hardware.audio.service`、`mediaserver`、`boringssl_self_test32` 等全部 `Exec format error`，netd/audio 起不来。加参数后内核把 32 位任务固定到 A710 核，Android 13 的 32 位 HAL 正常启动。
- 已 flash 到 `/dev/sda8` FAT cache 的 `EFI/BOOT/BOOTAA64.EFI`；旧镜像备份：
  - `/data/kexec/BOOTAA64.EFI.prod7_bak`（7.3.11 #7，md5 `1b41687f...`）
  - `/data/kexec/BOOTAA64.EFI.binder_psi_bak`（只含 binder+PSI，md5 `9486a51f...`）
  - `/data/kexec/Image_prod7`、`/data/kexec/Image_7311_binder_compat2`（md5 `be3d31b2...`）
  - #33 稳定回退：`/data/kexec/cache_backup_617/`（6.17 Image/DTB/BOOTAA64.EFI）
- 启动/升级注意：本机 kexec 路径已实测不可用（新/旧 7.3.11 Image 经 kexec 均会在 systemd 早期死亡并 watchdog 回 UEFI）；可靠的启动测试方式是通过运行中的 rootfs 挂 `losetup --sector-size 512 /dev/loopX /dev/sda8` + `mount -t vfat` 热更新 `EFI/BOOT/BOOTAA64.EFI` 后正常重启。
- 干净 Image 的配置保存在 `ubuntu/waydroid-20261225/config_7.3.11_p60_compat.txt`（提交为 `config_7.3.11_p60.txt`）。构建模块时额外启用 netfilter/iptables 模块的配置在 `config_7.3.11_modules_waydroid.txt`。

### 3.2 Android 镜像（放在 `/data`）

下载校验（Windows 主机侧从 SourceForge `use_mirror=netix` 拉到 `O:\agent-tmp\waydroid-dl`，再 scp 到设备；直连 SourceForge 在设备上很慢）：

| 文件 | SHA256 | 解压位置 |
|---|---|---|
| `lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip` (912,267,974 B) | `5fb8179ed4455f45919c5a2bfbfdd1591619295994ad321217f03bb1dcfc53a7` | `/data/waydroid-extra/images/system.img` (1.9G) |
| `lineage-20.0-20261022-MAINLINE-waydroid_arm64-vendor.zip` (147,676,229 B) | `89d5fb9a5c977adcc9fc7755483d3762c397b9c8579524f9d1df052b51c83fb3` | `/data/waydroid-extra/images/vendor.img` (403M) |

- `/etc/waydroid-extra/images` → `/data/waydroid-extra/images`（Waydroid 预装镜像路径，`waydroid init -f` 不会再联网下载）。
- `/var/lib/waydroid` → `/data/waydroid`（容器 rootfs/overlay/lxc 数据全部在 `/data`）。
- Android 版本：LineageOS 20 / Android 13；型号显示为 `Huawei P60 Art (MNA-AL00)`；`sys.boot_completed=1`；Waydroid 状态显示 IP `192.168.240.112`。
- 已安装 F-Droid（`/data/waydroid/F-Droid.apk`，`waydroid app install` 成功）；桌面启动器 `/usr/share/applications/waydroid-full-ui.desktop`（名称 **Android (Waydroid)**，Exec `waydroid show-full-ui`）。
- 手动启动（用户 `p60` 会话）：
  ```bash
  systemctl start waydroid-container.service
  waydroid show-full-ui   # 或点应用列表里的 Android (Waydroid)
  ```

### 3.3 必需的宿主内核模块（Waydroid/Android netd）

根分区原本没有 `/lib/modules`。已把模块放到 `/data/p60-system/modules/7.3.11/extra/`，`/usr/lib/modules` → `/data/p60-system/modules`，`/lib/modules/7.3.11` 可被 depmod/modprobe 识别。**2026-12-25 更正**：早期 `systemd-modules-load.service` 在 `/data` 挂载前运行，`/etc/modules-load.d/p60-waydroid.conf` 开机加载不可靠；现已改为 `p60-waydroid-modules.service`（见 `P60_ART_MODEM_IPA_2026-12-25.md` 和 `ubuntu/modem-ipa-20261225/`），以下模块列表仍有效：

- 容器：`bridge veth overlay`（依赖 `llc stp` 等）
- iptables legacy（Ubuntu `iptables-legacy`/Android netd 使用，需要 `CONFIG_NETFILTER_XTABLES_LEGACY=y` 的 `x_tables.ko`）：`ip_tables iptable_filter iptable_nat iptable_mangle iptable_raw ip6_tables ip6table_filter ip6table_mangle ip6table_raw nf_conntrack nf_defrag_ipv4 nf_defrag_ipv6 nf_nat xt_nat xt_MASQUERADE xt_CHECKSUM xt_tcpudp xt_bpf xt_policy xt_mark`
- Android netd NFLOG/NFNETLINK：`nfnetlink`（因内核把 `NETFILTER_NETLINK` 定义为 bool，当前 Image 未内置，这里用外部 `nfnetlink.ko` 提供 `nfnetlink_log.ko` 所需符号）、`nfnetlink_log`
- 构建脚本：`build_waydroid_modules.sh`、`build_netfilter_modules2.sh`、`build_netd_modules.sh`、`build_ipv6_defrag.sh`，产物在 `O:\agent-tmp\p60_workspace\waydroid-modules-7311`（设备 `/data/p60-system/modules/7.3.11/extra`）。

**已知内核限制与绕过**：当前 7.3.11 Image 没启用 `CONFIG_IP_MULTIPLE_TABLES`/`CONFIG_IP_ADVANCED_ROUTER`，Android netd 的 `RouteController` 初始化报 `Operation not supported`，不会自动加默认路由。已通过 Android vendor overlay 启动服务 `/vendor/etc/init/p60-route.rc` + `/vendor/bin/p60-route.sh` 在 eth0 拿到 DHCP 地址后执行 `ip route add default via 192.168.240.1 dev eth0`，实测容器重启后自动补路由，Android shell 可解析 DNS（如 `google.com` → IP）并访问外网。后续若重编 Image 可加 `CONFIG_IP_MULTIPLE_TABLES=y` 去掉这个 workaround。
- 注：Android 在有窗口活动时 CPU/软件合成负载较高，PC USB 口（SDP 500mA）边用边充可能只够维持/缓慢掉电；息屏或停掉 Waydroid 时电流为正（充电）。要边玩边充请用 PD 充电器。

## 4. 电池/充电与耗电调教

发现 `qcom_battmgr` / PMIC GLINK 有两个问题：
1. USB 输入限流默认 **100mA**（`qcom-battmgr-usb/input_current_limit=100000`），PC USB 接入时设备净耗电导致电池反而缓慢掉电。
2. `BATT_STATUS` 属性读取路径直接把固件位图当 Linux 枚举用，且 `power_now` 单位/数值异常（显示 42W 级）。

修复（源码 `qcom_battmgr_patched.c`，补丁脚本 `fix_battmgr_power.py`，模块 `/root/p60power/7.3.11/qcom_battmgr.ko`，md5 `b0b99e615643b37c367eadfd7d309f46`，原模块备份 `.bak_before_patch`）：
- 正确翻译 `BATT_STATUS` 固件位图（BIT1=charging、BIT0=discharging）；
- 去掉旧的 P60 电流符号取反（当前 P60 固件充电电流为正、放电为负）；
- `POWER_NOW` 由电压×电流重新计算（µW）；
- 新增 `POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT` 写接口，通过 PMIC GLINK `BATTMGR_USB_PROPERTY_SET (0x33)` 下发并回写缓存。
- 验证：`echo 500000 > /sys/class/power_supply/qcom-battmgr-usb/input_current_limit` 成功，回读 500000；息屏/低负载时电池 `current_now` 转正且 `charge_counter` 上升；PC USB 500mA 下 Android 重载时仍可能净放电（正常）。
- 持久化：`/usr/local/sbin/p60-power-adc-up.sh` 在 battmgr 加载后自动设 500000mA 限流（仅当当前值 <500000 时提高，不覆盖 PD 高功率协商）；`/etc/udev/rules.d/99-p60-usb-icl.rules` + `/usr/local/sbin/p60-usb-icl.sh` 处理 USB 热插拔；`p60-usb-gadget.sh` 增加 `MaxPower=500`（原先 configfs 默认 2mA）。
- 振动：原厂 `vibrator_effect_config.xml` 与 `aw869xx_0..6.bin` RTP 固件已放入设备 `/etc/vibrator/`、`/lib/firmware/`；`p60-vibrate` 默认 amplitude 从 4（gain 0x50=80/128）改为 **1（gain 0x80=128，最大）**，dmesg 已确认 `long gain = 128`。
- 低功耗现状：`p60-screen-idle` 60s 息屏后显示 CRTC inactive/`mdss_gdsc off`、CPU 休眠正常；屏幕关闭静置时实测约 0.4W（~0.1A@4.1V）级别；内核 cmdline 里的 `clk_ignore_unused pd_ignore_unused` 仍保留（去掉可能进一步省电但需单独验证显示/音频/BT，目前未冒险改生产启动）。

## 5. 备注与后续

- 本次未写 C 盘构建产物/缓存；WSL 构建树在 `/dev/sdd`，设备侧数据在 `/data`，O 盘只放脚本/配置/临时下载（`O:\agent-tmp\waydroid-dl` 可删）。
- 原厂显示器色彩标定未在 ODM/vendor 分区找到 P60 专用文件（ODM `/etc/display` 只有 README，vendor 只有通用 qdcm JSON），暂未应用；后续可从 vendor `libsdmd`/displayengine 二进制或设备 persist 继续挖。
- 已知可改进：内核加 `CONFIG_IP_MULTIPLE_TABLES=y` 让 netd 自行管理 Android 路由；Android 音频/媒体 32 位 HAL 现已随 `allow_mismatched_32bit_el0` 启动，实际声音输出未在 Android 内细测；Waydroid 无 GAPPS（VANILLA），可在 Android 内用 F-Droid 或自行安装 APK。
