# P60 Art 完整 Linux：12GB 内存解锁、512GB 存储启用、Phosh 移动 UI 与背光/息屏（2026-12-24）

> 最新补完（亮度调节/音频/WiFi NetworkManager/中文覆盖/Plyra 预览）见 **[P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md](P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md)**；本文中“WiFi 快捷开关未整合/亮度滑块待确认”等条目已被该报告更新。

> 设备：Huawei P60 Art (`MNA-AL00A` / SM8475 / cape) · Ubuntu 24.04 arm64
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty #33 SMP PREEMPT Thu Dec 24 20:59:30 CST 2026`
> 目标：解锁完整 12GB RAM 与 512GB 存储，安装移动 Linux 界面（Phosh），并处理屏幕 1 分钟息屏、背光与剩余硬件盘点。

## 结论速览

| 项目 | 结果 |
|---|---|
| 12GB 内存 | ✅ 内核 `#33` 启动恢复 vendor DT 高区；`MemTotal 10,896,972 kB`（~10.4GiB），可用 ~9.4GiB（原 655MB） |
| 512GB 存储 | ✅ `sda43` 462.3GB 重建为 ext4 `p60data`，挂 `/data`（450GB 可用），`/home` bind 到 `/data/home`；rootfs 2GB 剩余 321MB |
| 移动 UI | ✅ **Phosh 0.38 / Phoc 0.38** 开机自启，scale=3（406×900 逻辑），`--unlocked` 免锁屏；XFCE/lightdm 保留为回退 |
| 触控/应用 | ✅ 用户实机触摸操作 Phosh，打开 Mobile Settings / Thunar；触控驱动全屏 40×18 正常 |
| 背光 | ✅ 新面板模块 `panel-p60-mna-c07-v41.ko` 注册 `/sys/class/backlight/p60-backlight`（DCS 0x51，0–4095） |
| 1 分钟息屏 | ✅ `p60-screen-idle.service` 60s 无触摸 DPMS Off；触摸经 evdev 立即唤醒；面板 unprepare 发送 DCS 0x28/0x10 真正关屏 |
| 时间同步 | ✅ 安装启用 `systemd-timesyncd`，已连上 `ntp.ubuntu.com` |

## 1. 12GB 内存解锁（根因与修复）

### 根因

- Mu UEFI（Project Silicium / p60win）的 EFI 内存图只把 ~651.5MiB 低地址标为 Conventional，高区只给出两个与实际 RAM 不符的 Reserved 窗口（`0x100000000` 3GiB、`0x830000000` 256MiB）。
- Linux arm64 EFI 启动路径 `drivers/firmware/efi/efi-init.c: reserve_regions()` 会 `memblock_remove(0, PHYS_ADDR_MAX)` 丢掉 DT `/memory`，只使用 EFI mmap，因此只剩 655MB。
- Vendor 运行时 FDT 的 `/memory` 实际描述 12GB 布局（与 vendor 内核日志 `On node 0 totalpages: 3088895` 一致）：
  - `0x80000000–0xea000000`（1.656GiB）
  - `0xf1700000–0x100000000`（233MiB）
  - **`0x800000000–0x839900000`（921.6MiB）**
  - **`0x840000000–0x900000000`（3GiB）**
  - **`0x900000000–0xa80000000`（6GiB）**
- 之前 v36 回收 UEFI 假窗口 `0x830000000–0x83fffffff` 时在 `0x83ffff000` 触发 SError，因为该范围已超出 DT 真实 RAM 上界 `0x839900000`。

### 修复（`system/legacy-ubuntu/full-linux/p60-highmem-f2fs.patch`）

1. `drivers/of/fdt.c` 新增 `early_init_dt_add_memory_above(floor)`：解析 DT `/memory`，把 ≥floor 的区域通过 `early_init_dt_add_memory_arch()` 加回 memblock。
2. `drivers/firmware/efi/efi-init.c: reserve_regions()` 末尾：对 `huawei,p60-art`，`memblock_remove(0x100000000, 0xf00000000)` 清掉 EFI 高位假描述，再调用 `early_init_dt_add_memory_above(0x100000000ULL)` 恢复 DT 高 10.1GiB。
3. `.config` 同时启用 `CONFIG_F2FS_FS=y` 与 `CONFIG_UNICODE=y`（为旧 f2fs 分区尝试；最终 sda43 重建为 ext4）。

### 验收

```text
dmesg:
[0.000000] efi: p60: restoring high DRAM ranges from DT /memory
[0.000000] OF: fdt: memory: adding DT region 0x800000000-0x8398fffff
[0.000000] OF: fdt: memory: adding DT region 0x900000000-0xa7fffffff
[0.000000] OF: fdt: memory: adding DT region 0x840000000-0x8ffffffff
[0.072046] Memory: 10849280K/11647232K available (... 757172K reserved, 32768K cma-reserved)

MemTotal: 10896972 kB
free -m: total 10641 MiB, available ~9408 MiB
/sys/kernel/debug/memblock/memory:
27: 0x0000000800000000..0x00000008398fffff 0 NONE
28: 0x0000000840000000..0x0000000a7fffffff 0 NONE
```

设备端镜像：`/dev/sda8` (P60EFI cache) `EFI/BOOT/BOOTAA64.EFI`，md5 `1c04057ff5fd169dfc1593f575a5dc65`（48,118,272 B）。O 盘备份：
- `O:\agent-tmp\p60_imgs_out\Image_memfix2_20261224`（#33，同 md5）
- `O:\agent-tmp\p60_imgs_out\Image_memfix_20261224`（#32，仅内存补丁，md5 `24039819675fa641ace0333e0a4e422f`）
- `O:\agent-tmp\p60_imgs_out\BOOTAA64.EFI.before_memfix_20261224`（#27 原稳定镜像，md5 `d428d44f67d2bbd6c7d2714d64404b01`）

## 2. 512GB 存储启用与 rootfs 空间

- `/dev/sda` 475.7GiB 全盘可见；`sda42` 2GB ext4 是 Ubuntu rootfs（`p60root`），`sda43` 462.3GB 原为 HarmonyOS vendor f2fs `userdata`。
- 尝试非破坏挂载：内核 `#33` 启用 F2FS+UNICODE 后可读出 superblock（编码 `utf8-12.1.0`），但旧 FS checkpoint 损坏；`fsck.f2fs -f` 修复后仍因 vendor 5.10 根 inode `i_extra_isize=48 > max 36` 被 mainline 6.17 拒绝（`Failed to read root inode`）。
- 该旧 Android userdata 分区已无法被 mainline 兼容，且是废弃系统数据；已备份 4MiB superblock 到 `/data/backups/sda43_sb_20261224.bin`，随后重建为 ext4：
  - `mkfs.ext4 -F -L p60data -m 1 /dev/sda43`（454GiB 可用）
  - `/etc/fstab`: `LABEL=p60data /data ext4 defaults,noatime 0 2` + `/data/home /home none bind 0 0`
  - 已将 `/home` 内容迁入 `/data/home` 并 bind；`/var/lib/apt/lists -> /data/apt-lists`，`/var/cache/apt -> /data/apt-cache`；旧根分区备份（`msm.spp2.ko`、`p60_modules.tar.gz`、superblock 备份）迁入 `/data/backups/`。
- 结果：`/data` 454G、已用 280M、可用 450G；rootfs 剩余 311–321M（~84% 已用，原 94% / 51M）。rootfs `/home` 保留原副本，作为 bind 失败时的回退。
- 冷启动验证通过（`evidence_cold_boot_20261224.txt`）：`findmnt /data` → `/dev/sda43` ext4；`findmnt /home` → `/dev/sda43[/home]` ext4 bind（fstab 使用 `bind,x-systemd.requires-mounts-for=/data` 生成 `RequiresMountsFor=/data`）；rootfs 311M 可用。

## 3. Phosh 移动 Linux UI

安装的 Ubuntu noble 包（`--no-install-recommends`）：`phosh 0.38.0-1`、`phoc 0.38.0+ds-1`、`phosh-osk-stub 0.38.0-1`、`phosh-mobile-settings 0.38.0-1`、`phosh-mobile-tweaks`、`gnome-session-bin/common`、`gnome-settings-daemon`、`upower`、`polkitd`、`dbus-user-session`、`xwayland`、`librsvg2-common`、`grim`、`adwaita-icon-theme` 等。

关键配置：

- `/etc/phosh/phoc.ini`: `[output:DSI-1] scale = 3` → 1220×2700 物理屏映射 406×900 逻辑手机界面。
- `lightdm.service` 已 disable（原 Xorg/XFCE 回退保留）；`phosh.service` 已 enable，systemd 直接以 UID 1000 (p60) 在 tty7 启动 `phoc -S -C /etc/phosh/phoc.ini -E ... gnome-session --session=phosh`。
- `/etc/systemd/system/phosh.service.d/10-p60-display.conf`: `After=p60-display-up.service`、`Wants=p60-display-up.service`。
- `/etc/systemd/user/sm.puri.Phosh.service.d/10-p60-unlocked.conf`: `ExecStart=/usr/libexec/phosh --unlocked`（开机免锁屏/免密码进入主屏）。
- p60 用户 dconf：`org.gnome.desktop.session idle-delay=0`（Phosh 自身 DPMS 息屏后触摸不会唤醒，改由用户服务接管）、`org.gnome.desktop.screensaver lock-enabled=false`、`org.gnome.desktop.lockdown disable-lock-screen=true`、背景指向 `xfce-teal.jpg`。
- **`p60-screen-idle.service`**（`/etc/systemd/user/` + `/usr/local/bin/p60-screen-idle.py`，p60 用户 systemd 服务，开机自启）：监听 `/dev/input/event0`，60 秒无触摸调用 `org.gnome.ScreenSaver.SetActive(true)` 触发 DPMS Off/面板 sleep；任意触摸事件立即 `SetActive(false)` 唤醒并恢复面板。实测 Phosh 自身 60s 息屏后触摸只到内核 evdev、Phosh 不唤醒，因此用此服务接管；`SetActive(true/false)` 与面板 `unprepare/prepare` 已实测可关屏/恢复。
- `/usr/local/sbin/p60-display-up.sh`（源 `drm_full_up.sh`）：加载 `panel-p60-v41.ko`（优先于 lanes2 备份）；末尾根据 `phosh.service` enabled 状态启动 Phosh，否则启动 lightdm；`p60-display-up.service` 改为 `After=local-fs.target network.target systemd-udev-settle.service`、`Before=graphical.target`。
- 依赖补全：`dbus-user-session`（`/run/user/1000/bus`，Phosh/gnome-session 必需）、`xwayland`、`librsvg2-common`（SVG 图标加载）。

验收（截图见 `system/legacy-ubuntu/full-linux/phosh_*.png`、证据 `evidence_full_linux_20261224.txt`）：
- 冷启动 `p60-display-up.service` 日志：`loading panel from /root/p60displaytry/panel-p60-v41.ko` → `starting phosh.service (mobile UI)` → `DSI enabled=enabled dpms=On` → `gpu-initialized: 1`；`lightdm inactive`，`phosh active`。
- Phosh app grid / Mobile Settings / Thunar 正常显示中文；用户通过触摸打开 Mobile Settings、Thunar，`dmesg` 有 `p60thp: TOUCH ...` 原始点击事件，触控与 UI 交互确认可用。
- 开机默认 `--unlocked` 直接进入桌面；抓图 `phosh_boot_appgrid_20261224.png` 为 app grid。

## 4. 背光、1 分钟息屏与面板省电

面板模块 `panel-p60-mna-c07-v41.ko`（源码 `system/legacy-ubuntu/full-linux/panel-p60-mna-c07-v41.c`，md5 `0f007d8e98860baab67c8a968faa9297`）相对旧 lanes2 二进制补丁：
1. `dsi->lanes = 2` 直接写入源（不再依赖二进制 patch）；`p60_default_mode.clock = 421563`（与最终工作模块一致；旧源 210781 是历史差异）。
2. 注册 backlight class：`/sys/class/backlight/p60-backlight`，`max_brightness=4095`，初始 4095；`update_status` 发送 MIPI DCS `0x51` 亮度命令；`prepare` 后同步恢复亮度。
3. `unprepare` 发送 DCS `0x28`（display off）+ 20ms、`0x10`（sleep in）+ 120ms，DPMS off/60 秒息屏时真正关闭面板，而非仅停扫描输出。

验证：
- 亮度写入 `2048`/`4095` 均返回 0，`brightness`/`actual_brightness` 同步变化，dmesg 无 MIPI/面板错误。
- Phosh `SetActive(true)` → `dpms=Off`；`SetActive(false)` → `dpms=On`，面板重新 prepare 成功，`grim` 截图恢复 UI（`phosh_mobile_settings_20261224.png` 为唤醒后界面）；60 秒无操作自动进入 `GetActive=true` / `dpms=Off`。
- 回退：`/root/p60displaytry/panel-p60-lanes2.ko` 保留；`drm_full_up.sh` 在缺少 v41 时自动使用它。

## 5. 时间同步

- 设备无 RTC，启动默认假时间 `2026-10-15`，导致 apt 认为镜像 Release 未生效/过期。
- 已安装并 enable `systemd-timesyncd`；WiFi 连通后状态 “Contacted time server 185.125.190.56:123 (ntp.ubuntu.com)”，apt 需先将系统时间调到当前（本次手动 `date -u -s`）以完成安装。重启后依赖 timesyncd 自动校正（无 RTC 时启动初段仍为镜像假时间）。

## 6. 剩余硬件 / 明早人工项

| 项目 | 状态 | 说明 / 明早需要 |
|---|---|---|
| 蓝牙对外可见（RF TX） | ❌ 未通 | controller/hci0/BlueZ 扫描正常，但手机/Pad/PC 搜不到；已归因 TX 侧/可能 BDF/射频前端；需要明早用真实外部设备/抓空口或硬件检查，今晚未动 |
| 相机 CAMSS | ❌ blocked | 6.17 主线无 SM8450/P60 CAMSS 适配，无 `/dev/video*`；需驱动移植 |
| Modem / 通话 | ❌ blocked | 无 modem remoteproc/QRTR 适配；主线缺口 |
| GNSS / NFC | ❌ 未适配 | DT 无节点/无 `/dev/gnss*` `/dev/nfc*`；需 DT+驱动 |
| LED / 振动 / 闪光灯 | 🟡 RGB LED + 闪光/手电驱动已通；振动待适配 | RGB：`/sys/class/leds/p60-rgb`（max 511，`blue green red`）；闪光/手电：`p60flash.ko` + `led-class-flash/leds-qcom-flash` → `/sys/class/leds/white:flash-0..3`（已注册、未点亮，低亮度物理测试待用户）；振动：AW869xx@i2c@984000(0x5A/5B) 主线无驱动。详见 `P60_KEYS_LED_REBOOT_2026-12-24.md` |
| SLPI proximity `near_far` | 🟡 部分 | 遮挡 raw_adc 变化已验证（~541→654–810→453–509），但 `near_far` 仍 0；改阈值曾破坏 raw 输出已回滚，需 TCS3718 vendor 校准/阈值资料 |
| USB3 / Type-C PD / DP alt | ❌ 未做 | 当前 USB2 gadget/RNDIS/ACM 稳定基线 |
| 有序 reboot/poweroff | ✅ reboot 已验证；poweroff 待测 | 2026-12-24 夜带 `p60failsafe.ko seconds=45` 兜底连续两次 `systemctl reboot` 成功（32s/26s，未触发 failsafe，journal 正常到 `reboot.target`）；此前卡死未复现。`systemctl poweroff` 留明早电源键验证后测；保留 sysrq b 兜底 |
| Phosh WiFi 快捷开关 | ⚠️ 未整合 | 使用自定义 `p60-wifi.service`+wpa_supplicant；未装 NetworkManager，Phosh 顶栏无 WiFi 控制（WiFi/SSH 本身正常） |
| 电源键 / 音量键 | ✅ 已启用并用户实测正常 | `p60keysovl.ko`（overlay 启用 pmk8350 pwrkey + PM8350 gpio6 gpio_keys vol_up）+ `qcom-pon.ko`（populate pwrkey）；`event1=gpio-keys KEY_VOLUMEUP`、`event2=pmic_pwrkey KEY_POWER`，冷启动自加载；**用户实测电源键/音量上键、Phosh 电源菜单、息屏按键唤醒、长按关机/重启全部正常** |
| 自动旋转 | ⚠️ 未适配 | SLPI 传感器未接 iio-sensor-proxy；靠触屏/Phosh UI 操作 |
| 背光/息屏物理效果 | 🟡 需用户确认 | sysfs 与 DPMS/面板关屏链路已验证；明早可肉眼确认亮度变化与 60s 灭屏唤醒手感 |

## 7. 产物与归档

- 内核补丁：`system/legacy-ubuntu/full-linux/p60-highmem-f2fs.patch`（`drivers/of/fdt.c`、`include/linux/of_fdt.h`、`drivers/firmware/efi/efi-init.c`）
- 内核配置：`system/legacy-ubuntu/full-linux/config_memfix2.txt`、`config_memfix2.diff`（仅 F2FS/UNICODE 等 13 项差异）
- 面板模块：`system/legacy-ubuntu/full-linux/panel-p60-mna-c07-v41.c` / `.ko`（md5 `0f007d8e98860baab67c8a968faa9297`）；旧 lanes2 备份 `.ko.backup`
- 启动脚本/服务：`system/legacy-ubuntu/full-linux/drm_full_up.sh`、`p60-display-up.service`、`10-p60-display.conf`、`10-p60-unlocked.conf`、`phoc.ini`、`fstab`、`p60-screen-timeout.sh/.desktop`
- 息屏服务：`system/legacy-ubuntu/full-linux/p60-screen-idle.py`、`p60-screen-idle.service`
- 后续移动 UI 目标：**Plyra Mobile**（见下节；浅克隆 `O:\agent-tmp\plyra-mobile`，约 50MB）
- 证据：`system/legacy-ubuntu/full-linux/evidence_full_linux_20261224.txt`、`phosh_*.png`
- O 盘暂存：`O:\agent-tmp\p60_workspace\memfix\`、`O:\agent-tmp\p60_workspace\v41\`、`O:\agent-tmp\p60_imgs_out\`
- 关系：显示/GPU 基线见 `P60_GPU_DRM_BRINGUP_2026-12-24.md`；USB/WiFi/音频/SLPI/蓝牙控制器基线见 `STATUS_20261222_ubuntu_usb_audio_bt_slpi.md`。

## 8. 下一阶段移动 UI 目标：Plyra Mobile（全部剩余硬件/稳定性完成后启动）

- 仓库：`https://github.com/J-x-Z/plyra-mobile`（GPL-3.0-only；已浅克隆到本机 `O:\agent-tmp\plyra-mobile`，约 50MB）
- 定位：触摸优先的 Linux 桌面/手机 shell，目标平台 **ARM64 GNU/Linux (glibc) + Wayland + Vulkan**；当前 Phosh 0.38 保留为稳定基线，待剩余硬件与稳定性项完成后再开始移植/运行尝试。
- 特性/设计：
  - **Godot 引擎（README 要求 Godot 4.8）+ Vulkan**（project.godot `renderer/rendering_method="mobile"`）；
  - 实时渲染的**模拟量子**动态背景：**AetherLang 0.3.2 SDK + `aethc`（LLVM 后端）**，量子线路在本机普通 CPU 上模拟量子态；Aether Veil 场景 8/14 qubits，125ms 采样插值驱动 Godot 着色器；Plyra 内置 Veil/Ink Tide；
  - 磁贴布局参考 Windows 10 / Windows 10 Mobile 开始屏幕（横向玻璃磁贴墙）；后台概览与快捷面板参考 Samsung One UI；
  - 玻璃材质参考 Apple 公开设计资源；解锁丝束散开动效灵感来自 Bungie《命运 2》，由 Plyra 自己的着色器实时绘制；
  - 生物电解锁**未实装**；研究参考 IEEE TMC 2024-01 论文 *Touchscreens Can Reveal User Identity: Capacitive Plethysmogram-Based Biometrics*（DOI 10.1109/TMC.2022.3214846）。
- 运行前置（启动时核对）：
  - ARM64 Ubuntu 24.04 glibc 已满足；Wayland 由 Phoc/Phosh 提供；**Mesa Vulkan freedreno/turnip 已在 P60 Adreno 730 验证通过**：`mesa-vulkan-drivers 25.2.8` + `vulkan-tools`，`vulkaninfo --summary` → `Turnip Adreno (TM) 730`，Vulkan API `1.4.318`，`DRIVER_ID_MESA_TURNIP`（证据 `system/legacy-ubuntu/full-linux/evidence_vulkan_turnip_20261224.txt`）；
  - 安装 **Godot 4.8 ARM64 Linux 二进制**（放 O:/data，不写 C:）、Python 3.11+、`cc`、中文字体（已有文泉驿）；
  - 预览命令：`python3 tools/mobile/preview.py --handheld`（可选 `--no-terminal`）；`--quantum` 需要先构建/安装 AetherLang SDK 并把 `aethc` 放 PATH；`--linux-apps` 需要 Cargo 及 Wayland/Pixman/xkbcommon 开发库（Rust/Smithay helper）；`--pin` 需要 OpenSSL 开发库；
  - 终端为本地真实 shell（C PTY 适配 + libvterm）；本地预览不接管登录/电源；完整手机会话/锁屏/方向等后续再接入。
