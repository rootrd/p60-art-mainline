# P60 Art (MNA-AL00A / SM8475) — mainline Linux full-driver bring-up

Private working archive: docs, patches, evidence, driver sources and small module binaries from the P60 Art mainline port (2026-12-15 → 2026-12-27).

## 2026-12-27：COSMIC/Flatpak 相机直连修复 + Denial Settings 锁屏预览花屏/滑动闪烁修复

- **Flatpak COSMIC Camera 直接调用四摄**（commit `84577d2`）：根因是 `/dev/dma_heap/*` 默认 0600 导致 libcamera SoftwareIsp 无法分配 DMA-BUF，以及 `p60-camera` 退出后残留 media graph ENABLED 链路造成 link EBUSY。已加 udev 规则 `/etc/udev/rules.d/99-p60-dma-heap.rules`（`SUBSYSTEM=="dma_heap", MODE="0666"`），并修改 `p60-camera.c` 的 `cam_stop()` 退出时 `media-ctl -d /dev/media0 -r`。验证 COSMIC Camera 能通过 libcamera simple pipeline + softISP + Debayer 显示/使用四摄。
- **Denial Settings「锁屏」预览花屏 + 缓慢上下滑动闪烁**：实测实际锁屏与主屏预览正常，损坏发生在 Settings（GPUI/wgpu Vulkan Turnip）的 `backdrop_blur` compute 路径（锁屏预览 `lock_veil` 与顶部玻璃栏都使用）；Turnip Adreno 730 上 compute 模糊产生块状错误。新增仅对 Settings 生效的显式 Vulkan layer `VK_LAYER_P60_no_rgba16_storage`（隐藏 `RGBA16F` 的 `STORAGE_IMAGE` 特性），迫使 GPUI 走 fragment render-pass 模糊路径；经两个 Settings 启动路径（`/usr/local/bin/denial-settings-p60` 与桌面入口 `/usr/lib/denial-apps/settings` 的 pacman hook 包装脚本）加载。之后进一步定位平滑滑动时残留的黑块帧为 **Turnip tiled GMEM 路径**在半透明窗口连续重绘时产生，在包装脚本中仅对 Settings 加 `TU_DEBUG=sysmem` 后 60fps 慢速滚动录屏黑帧为 0（Wallpaper 页 0/138、首页 0/242）；Denial 原配置（`DENIAL_NO_VULKAN=1` + `FD_MESA_DEBUG=noubwc`）保持不变。
- 详见 **[P60_ART_CAMERA_AUDIO_2026-12-27.md](../reports/P60_ART_CAMERA_AUDIO_2026-12-27.md)**（第 1.5 节）与 **[P60_ART_SETTINGS_BLUR_2026-12-27.md](../reports/P60_ART_SETTINGS_BLUR_2026-12-27.md)**；文件在 `system/arch-2026-12-26/`。

## 2026-12-26 深夜：Arch Linux ARM 干净重建 + 扩大分区 + Denial Mobile + DroidLoom

- **方案 A 整机重建完成**：旧 Ubuntu 24.04 根分区废弃，重建为 **Arch Linux ARM aarch64 + Denial Mobile 0.7.12 + DroidLoom 0.1.0-74（Android 17）**；保留全部 P60 7.3.11 驱动/固件/覆盖层与电源键/充电修复。
- **分区扩大**：`/dev/sda43` 根分区 2GiB→**32GiB** ext4 `p60root`；`/dev/sda44` 数据分区 **423GiB** ext4 `p60data`（挂 `/data`）；旧 `sda42` 2GiB 根分区改为 **2GiB swap** `p60swap`。启动 cache（`sda8` FAT）仅替换 `EFI/BOOT/BOOTAA64.EFI`，DTB 不变。
- **最终内核 7.3.11 #14**（md5 `761aeb7523a29f1fc51458ec0442cc1a`）：在 #12 nftables 基础上补齐 DroidLoom 所需 `CONFIG_IP_ADVANCED_ROUTER/IP_MULTIPLE_TABLES/IPV6_MULTIPLE_TABLES`、`NF_CONNTRACK_MARK/ZONES`、内置 `EROFS_FS`、`DMABUF_HEAPS_SYSTEM/CMA`。**不要开启 `CONFIG_XFRM_USER`**——它会改变 `struct sock/net` 布局导致原 P60 外置模块崩溃（#13 已验证）。
- **Denial 冷启动修复**：`p60-vt7.service`（logind 后 chvt7）+ `seatd` 后端（`ReadWritePaths=/run`、`After=p60-display-up.service`、`LIBSEAT_BACKEND=seatd`），解决 DRM TakeDevice EPERM；冷启动自动 active。
- **WirePlumber 0.5 音频修复**：旧 Lua 配置迁到 `wireplumber.conf.d/51-p60-alsa.conf`；`wpctl` 显示内置音频 Sink/Source，Web/Denial 播放正常。
- **DroidLoom Android 17**：Doctor **READY（0 blockers）**；冷启动自动启动 Denial→DroidLoom→Android，`droidloomctl status` = `Android is ready`；F-Droid APK 已通过 `droidloomctl install` 安装验证，应用目录含 Files/Settings/F-Droid。已知非阻塞警告：cpuset 后端不可用、host LSM 仅 capability。
- **验证**：冷启动 `systemctl --failed` 空；Wi-Fi `192.168.3.5`、USB `192.168.42.1`、DroidLoom veth `10.177.0.1/30`；显示/触屏/震动/背光/Wi-Fi/BT/ModemManager/SLPI/IPA/qrtr/音频全部 active；`/data/kexec/cache_backup_617/` 保留 6.17 回退。
- 完整报告见 **[P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md](../reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md)**，配置快照见 `system/arch-2026-12-26/`；构建产物与旧系统备份位于 `O:\agent-tmp\p60-rebuild-20261226\`。

## 2026-12-26 15:50 后续修复：闪光灯并联通道 / 整盘容量显示 / SIM LTE 数据 / Fcitx5 中文输入

- **闪光灯物理点亮**：原厂 PM8350C 四通道实际按两组并联（`led-sources = <1 4>`、`<2 3>`）；重编 `p60flash.ko`（md5 `09fa6cd6…`）后 `white:flash-0/1` 正常点亮，用户已确认。
- **Settings 显示实际 511GB**：`src/p60-storage-shim/`（aarch64 LD_PRELOAD 拦截 `/`、`/home/p60` 的 `statvfs`）返回整块 UFS 510,799,118,336 B，可用量合计 root+`/data`；Denial shell 直接启动 `/usr/lib/denial-apps/settings`，已改为 `settings.real` + 原路径包装脚本（含 pacman hook `90-p60-settings-wrapper.hook`），重新打开设置即可看到 511GB。
- **安卓图库/截屏**：Denial 截屏保存在 `~/Pictures/Screenshots`，而 Android 共享目录是 XDG `~/图片`；已将 `Pictures` 改为指向 `图片` 的符号链接并迁移截屏。DroidLoom 移除了 AOSP Gallery2/messaging，已安装 Fossify Gallery 1.14.3（`org.fossify.gallery`，中文名“图库”，APK 在 `O:\agent-tmp\p60-fixes-20261226\`）。另补装 7.3.11 `fuse.ko` 并加 `p60-fuse.service`（Before droidloomd）修复 vold `emulated;0 UNMOUNTABLE`（`/dev/fuse` 缺失）；Android MediaStore 已能索引 `/storage/emulated/0/Pictures/Screenshots/` 截屏。
- **SIM/LTE/移动数据打通**：根因是旧 `tqftpserv` 不支持 TFTP `seek/rsize`，导致 MCFG 平台配置加载失败、modem `DeviceNotReady`；已换用上游最新版（源码/二进制在 `drivers/modem/tqftpserv/`，md5 `aca99434…`）。新增 `p60-sim-session.service` 在每次开机绑定 primary GW 会话（slot1/app1），并配置 NetworkManager `CMCC 移动数据`（APN `cmnet`，自动连接）。冷启动后 `mmcli`：`state: connected` / `lte` / `中国移动` / `registration: home` / `packet service: attached`；`qmapmux0.0` 自动拿到 IPv4/IPv6 并验证 `ping -I qmapmux0.0 223.5.5.5` 0% 丢包。
- **中文输入法**：安装 `fcitx5 + fcitx5-chinese-addons`，新增 `p60-fcitx5.service`（等待 Denial Wayland socket，运行用户 p60）；默认输入法 `pinyin` + `keyboard-us`，Denial 已接管 `org.fcitx.Fcitx5.VirtualKeyboard`，候选条与语言键可用。配置见 `system/arch-2026-12-26/fcitx5/`。
- **触控无刷日志 v47 生效**：`p60-touch-up.sh` 优先加载 `/opt/p60touch/7.3.11/`，已把该目录旧带日志模块替换为无日志 v47（md5 `d8d3c93b…`），冷启动 `poll_ms=6` 且 `TOUCH sumw` 日志为 0。
- 冷启动复验：`systemctl --failed` 0；Denial/DroidLoom(Android ready)/ModemManager/NetworkManager/Fcitx5/全部 p60 服务 active。详细记录追加在重建报告“后续修复 #2”。

## 2026-12-26 16:50 后续修复 #3：多指触控 v48 / Android 512GB / 深色模式 / GPS（GeoClue）

- **多指触控 v48**：`drivers/touch/thp/v48/`（md5 `11282701477ba0c9eb7f77800a128596`，40x18 4 连通分量 + 局部峰值拆分 + 最近邻跟踪 + protocol B 10 slots）；冷启动已加载，`poll_ms=6`、`TOUCH sumw=0`、无空闲幽灵事件。真实多指捏合/拖动待用户物理确认。
- **Android 存储 64GB→512GB**：DroidLoom 数据迁到 `/data/droidloom` 并 bind 到 `/var/lib/droidloom`（`/etc/fstab` + `droidloomd.service.d/20-p60-data.conf`），删除旧 `.old` 释放 rootfs 2.5GiB。冷启动 Android `/data` 422G、可用 415G，`dumpsys mount` total 512000000000；MediaStore/图库/截屏保持正常。
- **深色模式持久化**：`xdg-desktop-portal` 冷启动早于 `denial-portal` 导致回退 gtk；新增用户 drop-in `10-p60-after-denial.conf`（After/Wants denial-portal.service）。冷启动 `color-scheme = 1`、Android `ui_night_mode=2`、`Night mode: yes`。
- **GPS/GNSS 打通**：SM8450 GNSS 要求 QMI LOC Register Events 携带 AFW 客户端 TLV；基于 upstream libqmi 1.39.1 打补丁（`drivers/modem/libqmi-gnss/`，含 codegen 自动 AFW 三 TLV + qmicli start+follow 合并），部署 `/opt/p60-libqmi` + `/usr/local/libexec/qmi-proxy` + ModemManager drop-in；开机 `p60-gps-nmea.service` 预置 NMEA types=all。安装 GeoClue 2.8.2；Denial portal 自动注册为 GeoClue agent，客户端测试可返回位置（室内为 GeoIP 回退 23.13,113.27 ±25km），`mmcli` 可见 GPS NMEA；室内 0 卫星，真实 GNSS fix 待室外实测。NetworkManager WWAN 状态置 true 后冷启动自动 LTE + 移动数据 ping 通。
- **相机（已调查未出图）**：确认 P60 Art 传感器 IMX888/IMX858/OV64B/IMX688 均无 mainline 7.3.11 驱动；7.3.11 有 CSID680/VFE680 代码但缺 SM8450 CAMSS 资源表、CSI2 PHY 驱动与 `CONFIG_SM_CAMCC_8450`，上游 Waipio CAMSS 系列尚未合入；已提取厂商 dtbo/vendor_dlkm camera.ko/ODM sensor 模块到 `O:\agent-tmp\p60-fixes-20261226\` 并归档分析。详见重建报告第 8 节与 `system/arch-2026-12-26/gps/README.md`。
- **已知偶发**：一次冷启动（观察 1/4 次）出现 modem 上电固件崩溃（`mcpm_modem_offline` → `ipa_hwp_init` 循环），重启后恢复；后续可考虑给 ModemManager 上电加延迟或重置 IPA。详见报告 8.7 节。

## 2026-12-26 夜：视频音频修复 / Denial GLES / Waydroid 安卓软件 / 强震动

- **Epiphany 视频无声根因修复**：7.3.11 下 `q6apm-lpass-dais` 在 probe 时读取 `dai@93` 的 bclk/mclk，原加载顺序使 `bclk=NULL`；且 `sc8280xp_be_hw_params_fixup()` 缺 SENARY 特判，BE 变成 S16_LE（BCLK 1.536 MHz）而非 TFA9874 所需 S32_LE（3.072 MHz）。已调整 `/usr/local/sbin/p60-audio-up.sh` 加载顺序并重编 7.3.11 `snd-soc-sc8280xp.ko`（SENARY 强制 S32_LE，sha256 `45d8f154…`）。重启后 BCLK 3.072 MHz 已启用；VA DMIC0 回采 1 kHz 主峰 161.5（底噪 1.6），Epiphany 测试视频 440 Hz 音轨扬声器可回采。文件见 `drivers/audio/linux-7.3.11/`。
- **Denial Settings 滑动黑屏调查/缓解**：用自写 raw-Wayland 虚拟指针滚轮 + 临时 `p60virtouch.ko` 触摸注入，逐帧 `grim` 未抓到黑帧，dmesg 无 DRM/GPU fault、背光稳定；按 Adreno/Turnip Stagecraft 已知问题（#435/#455）在 `/etc/denial/session.conf` 加 `DENIAL_NO_VULKAN=1` 切 GLES 并验证 Settings 正常（待用户实测确认）。临时自动化协议开关已关闭，测试模块已卸载。
- **Waydroid 安卓软件**：`/home/p60/.config/autostart/waydroid-session.desktop` 已配置 session 自启；`waydroid show-full-ui` 与单独应用窗口（实测 F-Droid 独立窗口）正常；安装方式=F-Droid/Aurora Store 或 `waydroid app install *.apk`。
- **震动加强**：`p60-hapticd.py` 非零强度固定 amp=1（gain 0x80），短模板时长 `max(45, min(120, ms*2))`；实测 `effect_id=4501, gain=0x80, duration=45`；仓库适配层已同步。
- **蓝牙**：`qca/wcnhp*.bin` 缺失时驱动回退 `hpbtfw21.tlv`/`hpnv21g.bin` 成功，`hci0 UP RUNNING PSCAN ISCAN`、BlueZ powered。
- **电源键/充电显示修复**：logind 默认 `HandlePowerKey=poweroff` 抢了电源键导致关机变重启，已加 `/etc/systemd/logind.conf.d/10-p60-powerkey.conf` 设为 `ignore`，交回 Denial DPMS/电源菜单；P60 battery firmware `battery_state` BIT0/BIT1 与主线相反，互换后重建 `qcom_battmgr.ko`（sha256 `daae1146…`），插 PC USB 验证 `status=Charging`/UPower charging/`battery-full-charging-symbolic`。文件见 `drivers/power/power-20261226/`。
- 完整报告见 **[P60_ART_AUDIO_ANDROID_DENIAL_2026-12-26.md](../reports/P60_ART_AUDIO_ANDROID_DENIAL_2026-12-26.md)**。

## 2026-12-25 早 内核升级评估

**Linux 7.3.11 移植编译通过（未启动/未刷机）**：当前手机仍运行 6.17.0-rc1 `liuqin` 分支（无更新版）；内核官网最新为 mainline 7.4 / stable 7.3.11。已在 WSL 将 P60 DTS 与关键补丁移植到 **7.3.11**，`Image`（52,046,336 B，sha256 `60da644e…`，内嵌 P60 DTB）和 **全部 1305 个 in-tree 模块**（vermagic `7.3.11`，含 `msm.ko`、`qcom_battmgr.ko`、q6apm 等）编译链接通过；补充修复了 7.3 下 `qcom_battmgr.c` 缺少 `<linux/of.h>` 的编译错误。**尚未做 kexec/启动测试，未写 `/dev/sda8`，设备保持 #33 稳定运行**；下一步需重建外置 P60 模块/overlay（panel/touch/WiFi/BT/SLPI/audio/NFC/typec/haptics）并安全启动验证。补丁/脚本/日志见 `drivers/kernel/linux-7.3.11/`，完整评估见 **[P60_KERNEL_UPGRADE_20261225.md](../reports/P60_KERNEL_UPGRADE_20261225.md)**。

## ⚠️ 2026-12-24 最新状态（先看这个）

**2026-12-24 通宵续推（冷启动修复 + 剩余硬件 + Plyra --quantum）**：
- **Phosh 冷启动修复**：旧 `phosh.service.d/30-p60-activate-session.conf` 的 `ExecStartPost` 会与 session 启动竞态导致 phoc SIGHUP；已删除并改为独立 `p60-phosh-activate.service`（等 `phosh` 进程 + `wayland-0` 就绪 2s 后激活），冷启动稳定 `Active=yes`。
- **息屏/唤醒修复**：phoc 的 DPMS-off 偶发 `Failed to commit power mode change to 0` 会冻结显示并和 gsd-power 自动变暗竞态；改为 `p60-screen-idle.py` 通过背光 sysfs 0 息屏、触摸恢复亮度（`idle-dim=false`），不再调用 `ScreenSaver.SetActive(true)`。
- **WiFi 冷启动修复**：`p60-wifi-mods.sh` 兼容连字符模块名/并发加载；`p60-bt-up.service` 不再拉起旧 `p60-wifi.service`，消除重复 `wpa_supplicant/udhcpc` 与双 IP；冷启动单 IP。
- **已打通**：**AW86907 振动**（vendor 驱动移植到 6.17、`aw8690_haptic.bin`、`/dev/haptics`、`p60-vibrate`）、**SN110 NFC**（主线 NFC/NCI/NXP-NCI + i2c9 DT，`nfc0`，`DEV_UP`/`START_POLL` ACK）、**Type-C UCSI/PD**（PD 3.0，`port0`）、**PCA6416** GPIO 扩展与 hall/ant 线可读、闪光灯 sysfs 测试；**Plyra `--quantum`** 已构建并 84/84 自测通过（`MOBILE_VEIL {"checks":84,"failures":[],"native":true}`），启动脚本默认优先 quantum 预览。
- 仍需人工/物理确认：振动强度、NFC 刷卡片、闪光灯/RGB 灯珠、触摸唤醒、PD 充电/DP 扩展坞/USB3、Hall 磁铁、`systemctl poweroff`。详见 **[P60_HARDWARE_NIGHT_2026-12-24.md](../reports/P60_HARDWARE_NIGHT_2026-12-24.md)**。

**2026-12-24 深夜系统软件补齐（WiFi SSH）**：安装 IBus+libpinyin；因 `phosh-osk-stub 0.38` 不接 IBus 总线（只支持 `engine:lang` completer），自编 `p60-pinyin-pipe`（libpinyin C ABI，Zig 交叉链接）接入 OSK `pipe` completer，输入源改为 `('ibus','pipe:zh_CN')`，OSK 强制补全并验证布局加载；安装 `gnome-calculator/clocks/weather/text-editor/eog/netsurf-gtk` + `language-pack-gnome-zh-hans`，应用网格已中文；新增 Plyra 桌面入口；Plyra 构建 **preview-quantum-full**（quantum + PTY 终端 helper + PBKDF2 PIN helper，三者设备实测通过，量子 84/84），launcher 优先该版本；`--linux-apps` 仍待 Rust/Smithay 交叉工具链。追加第二批系统工具/媒体应用：`gnome-control-center`（设置）、`gnome-system-monitor`、`file-roller`、`gnome-characters`、`gnome-font-viewer`、`gnome-disk-utility`、`gnome-maps`、`evince`、`lollypop`，并给移动设置/NetSurf 加中文 desktop 覆盖；仍缺日历（约 157MB）、软件商店与 `--linux-apps`。为腾空间把 `/root/p60displaytry`、`/opt/p60*` 及 `/usr/share/{doc,man,ibus/dicts,presage}` 移到 `/data` 并建符号链接、清理旧 journal，rootfs 最终余约 122MB。**两次冷启动复验通过**（boot `fc986bb4-…` / `1677445b-…`，WiFi SSH DHCP `.247`→`.248` 自动扫描）：Phosh session `Active=yes`，系统/用户服务与 IBus/OSK/`p60-screen-idle` 全部自启，`pipe:zh_CN` 无布局警告，全部 `/data` 符号链接正常，新增应用本地化名称中文，Plyra PCK 哈希一致；主机 WiFi SSH 扫描修复为 `py -3`。另修复冷启动后无桌面：Phoc 首次原子提交在会话激活前失败且不重试（DRM plane 停在 fbcon）；`p60-activate-phosh-session.sh` 现会在激活后检查 `allocated by = phoc`，失败则自动重启 `phosh.service` 并重激活（2026-12-25 冷启动实测自动恢复成功，截图 `system/legacy-ubuntu/full-linux/screenshot_coldboot_fixed_20261225.png`）。详见 **[P60_SYSTEM_SOFTWARE_2026-12-24.md](../reports/P60_SYSTEM_SOFTWARE_2026-12-24.md)**。

**2026-12-24 深夜补完（亮度/音频/WiFi/中文/Plyra UI，历史记录）**：**Phosh 亮度调节已打通**（根因：Phosh 在 tty7 启动但活动 VT 仍是 tty1，logind 中 p60 session 处于 `online/Active=no`，导致 gsd-power 的 `Session.SetBrightness` 失败；修复 `p60-activate-phosh-session.sh` + `phosh.service.d/30-p60-activate-session.conf`，D-Bus 设 35/80 后 sysfs 1459/3284 验证通过；另加 `99-p60-backlight.rules` 并补装 `pkexec`）；**音频调节已打通**（WirePlumber `51-p60-alsa.lua` 强制 legacy ALSA，默认 Sink 43 `Built-in Audio` 与 `wpctl set-volume` 生效，Plyra 音频流 active；持久混音脚本增加 `SENARY_MI2S_RX Audio Mixer MultiMedia1` 播放路由）；**WiFi 已交给 NetworkManager**（`p60-wifi-mods.service` 加载模块，`wlp1s0:connected:p60wifi` IP `192.168.3.236/24`，旧 `p60-wifi.service` 保留回退；`p60wifi.nmconnection` 含凭据仅存设备未归档）；**中文覆盖**（Phosh `LANG=zh_CN.UTF-8`，并自行翻译编译 `phosh-mobile-settings 0.38` 的 `zh_CN.mo`，50 msgids）；**Plyra Mobile 预览已直接运行**（Godot 4.8 + Vulkan Turnip Adreno 730，中文玻璃磁贴首页/快捷面板编辑截图已归档；`--quantum` 仍待 C 编译器等）。详见 **[P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md](../reports/P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md)**。以上最新配置尚未做冷启动复验。

**完整 Linux 里程碑（2026-12-24 晚，内核 `#33`）**：**12GB 内存解锁**（`MemTotal 10,896,972 kB` / 可用 ~9.4GiB；Mu UEFI 内存图不全，内核补丁恢复 vendor DT 高 10.1GiB）；**512GB 存储启用**（旧 HarmonyOS f2fs `sda43` 损坏且 mainline 不兼容，重建为 ext4 `p60data` 挂 `/data` 450GB 可用，`/home` bind 到 `/data/home`，rootfs 剩余 321MB）；**Phosh 0.38 移动桌面开机自启**（phoc scale=3，`--unlocked`，`lightdm` 已禁用但保留 XFCE 回退），触摸实机操作 Mobile Settings/Thunar 通过；**背光 `/sys/class/backlight/p60-backlight`**（DCS 0x51，0–4095）与**1 分钟息屏/触摸唤醒**（`p60-screen-idle.service` + 面板 DCS 0x28/0x10 真关屏）；`systemd-timesyncd` 已启用。详见 **[P60_FULL_LINUX_PHOSH_2026-12-24.md](../reports/P60_FULL_LINUX_PHOSH_2026-12-24.md)**。剩余硬件：蓝牙 RF 可见性、相机 CAMSS/Modem/GNSS/NFC/振动（主线未适配）、USB3/PD、SLPI `near_far`；电源/音量上键、RGB/闪光灯、有序 reboot 已打通（见下）。

**2026-12-24 夜间续推**：**电源/音量上键已启用并通过用户实测**（`p60keysovl.ko` + `qcom-pon.ko`：`event1=gpio-keys KEY_VOLUMEUP`、`event2=pmic_pwrkey KEY_POWER`，开机自启；电源键/音量上键、Phosh 电源菜单、息屏按键唤醒、长按关机/重启均正常）；**PM8350C RGB LED 已启用**（`/sys/class/leds/p60-rgb`，max 511，`blue green red`，亮度/颜色写入通过，已关灯；灯珠位置明早确认）；**`systemctl reboot` 有序重启连续两次成功**（32s/26s，日志正常到 reboot.target，failsafe 兜底未触发；`poweroff` 留明早电源键验证后测）；其余硬件（AW869xx 振动、NXP SN110 NFC、GNSS/相机/Modem blocked）盘点见 **[P60_KEYS_LED_REBOOT_2026-12-24.md](../reports/P60_KEYS_LED_REBOOT_2026-12-24.md)**；**PM8350C 闪光/手电驱动也已启用**（`white:flash-0..3`，未点亮，用户低亮度自查）。Plyra 前置检查：已装 `mesa-vulkan-drivers` + `vulkan-tools`，`vulkaninfo --summary` 识别到 **Turnip Adreno (TM) 730 / Vulkan 1.4.318**（证据 `system/legacy-ubuntu/full-linux/evidence_vulkan_turnip_20261224.txt`）；Godot 4.8 等其余前置见计划。

**后续 UI 目标（已启动预览）**：**Plyra Mobile**（`github.com/J-x-Z/plyra-mobile`，Godot 4.8 + Vulkan，ARM64 GNU/Linux glibc/Wayland；AetherLang 量子模拟壁纸、Win10/Win10 Mobile 磁贴、One UI 概览/快捷面板、Apple 玻璃材质、Destiny 2 风格解锁着色器；生物电解锁未实装，参考 IEEE TMC 2024-01 论文）。Godot 4.8 ARM64 与 AetherLang 0.3.2 已安装到设备 `/data/tools/`，预览包 `/data/plyra-mobile/build/preview` 已运行并显示中文界面（截图见新报告）；`--quantum`/`--linux-apps`/`--pin` 前置尚待补。详见 `P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md` 与 `NEXT_TARGETS_20261222.md`。

**GPU + DRM/KMS 已在当前 Ubuntu 打通并完成冷启动固化**：`p60-display-up.service` 开机自动按顺序加载 `p60gpuovl` → `p60nomodeset` + `p60dispfix`（含 GPU SMMU `iommu@3da0000` 启用）→ 历史 `msm.spp2.ko` → `panel-p60-mna-c07`；`/dev/dri/card0` + `renderD128`、DSI-1 1220x2700@120Hz（enabled/DPMS On）、`gpu-initialized: 1`、Xorg modesetting + `glamor X acceleration enabled on FD730`、EGL/GLES `GL_VENDOR: freedreno` / `GL_RENDERER: FD730` / OpenGL ES 3.2 Mesa 25.2.8 全部通过。冷启动后 USB、WiFi、触控、音频、SLPI、蓝牙控制器服务均保持 active，USB SSH + WiFi SSH 均在。详见 **[P60_GPU_DRM_BRINGUP_2026-12-24.md](../reports/P60_GPU_DRM_BRINGUP_2026-12-24.md)**。注意：有序 `systemctl reboot` 在 DRM 加载下仍可能卡住，请用 `sync; echo b > /proc/sysrq-trigger` 或强启；WiFi IP 每重启变化，`p60-ssh.sh` 自动全扫 `192.168.3.0/24`。

**此前 2026-12-23 成果仍然有效**：SLPI proximity 遮挡触发已验证（msg769 `raw_adc` 基线 ~541 → 遮挡 654–810 → 松开 453–509；`near_far` 仍为 0）；蓝牙“可扫描但对外不可见”已收敛到射频发射侧（HCI 广播命令成功但空中无包），仍需 P60 射频前端/BDF 或硬件排查。详见 [P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md](../reports/P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md) 与 [P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md](../reports/P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md)。

**2026-12-22 基线（历史）：手机跑 Ubuntu 24.04 + d428 (DRM=m) 内核，用 no-DRM 的 USB-only 路径恢复 USB，完成音频播放/采集、蓝牙控制器与 BlueZ 用户态、ADC/电池、SLPI/SSC 传感器和全屏触控。**

- ✅ 显示：**2026-12-24 起为 DRM/KMS + Adreno 730 GPU**（`/dev/dri/card0` + `renderD128`，Xorg modesetting + glamor FD730，1220x2700@120Hz）；此前 simplefb + Xorg fbdev 为历史基线
- ✅ USB：USB-only QMP（`typec → qmp-usbc → qmp-combo`，不依赖 DRM）+ RNDIS/ACM gadget；UDC `a600000.usb`，`usb0=192.168.42.1/24`，USB SSH 已验证
- ✅ 音频采集：ADSP/q6/APR + `SM8450HDK` 声卡；VA DMIC0 录音非零 PCM（4800 帧，peak 3144/21165，nonzero 4598/4769）
- ✅ 音频播放：**TFA9874 (I2C 0x34, rev 0x0c74) + Senary MI2S (LPI I2S2, SD1)**；48 kHz / S32_LE / 2ch，BCLK 3.072 MHz；1 kHz 播放由 VA DMIC 回采到 1000 Hz 主峰 139.4（底噪 1.6）
- ✅ 电池/充电与 ADC/thermal：`p60-power-adc.service` 自动恢复；电池状态/容量/电压/电流/USB online、19 路 IIO、37 个 thermal 节点
- 🟡 蓝牙：WCN6855 UART `serial@894000` @3.2Mbps + QCA 固件下载完成；`hci0`、BD_ADDR `01:00:00:00:60:02`，HCI 命令、LE scan 与扩展广播 HCI 命令全部成功；**BlueZ 5.72 已安装并自启，adapter powered，真实扫描发现多台设备**；但 PC/手机/Pad 均收不到 P60 广播/Inquiry 响应（已排除 GPIO82/XO/2.8V 天线开关/NVM/固件/地址/ WiFi 关联），TX 射频通路待查
- ✅ SLPI/SSC 传感器：`remoteproc1` running（`qcom/sm8450/slpi.mdt`）+ FastRPC + `hexagonrpcd`；`accel`、`gyro`、`ambient_light`、`mag` 均读到真实样本；**`proximity` msg769 遮挡触发已验证：静止 raw_adc ≈541，遮挡 654–810，松开 453–509；`near_far` 仍 0**
- ✅ 触控：**`p60thp_input` v46 全屏 40×18 网格修复**；修正 4 字节偏移/15→18 行截断/横竖轴映射/CTM，四角四边中心 9/9 验收通过，冷启动自动加载
- ❌ 相机 CAMSS、Modem 仍未恢复；GPU/DRM 已于 2026-12-24 打通，有序关机卡顿仍待查

**下一目标建议见 [NEXT_TARGETS_20261222.md](../reports/NEXT_TARGETS_20261222.md)**：GPU/DRM 已打通；下一步可做有序关机/重启卡顿排查、蓝牙射频发射（可信设备配对仍需指定）、SLPI proximity `near_far` 阈值与长稳。

完整当前状态见 **[STATUS_20261222_ubuntu_usb_audio_bt_slpi.md](../reports/STATUS_20261222_ubuntu_usb_audio_bt_slpi.md)**（2026-12-24 GPU/DRM 更新见其顶部说明）；本轮详细记录：
- [P60_FULL_LINUX_PHOSH_2026-12-24.md](../reports/P60_FULL_LINUX_PHOSH_2026-12-24.md) — **12GB RAM 解锁、512GB `/data`、Phosh 移动桌面、背光/1 分钟息屏、剩余硬件盘点**（`system/legacy-ubuntu/full-linux/`）
- [P60_GPU_DRM_BRINGUP_2026-12-24.md](../reports/P60_GPU_DRM_BRINGUP_2026-12-24.md) — **GPU + DRM/KMS 打通、phandle/SMMU/加载顺序修复、开机自启与冷启动验收**
- [P60_TOUCH_FULL_GRID_FIX_2026-12-22.md](../reports/P60_TOUCH_FULL_GRID_FIX_2026-12-22.md) — 触控全屏 40×18 修复、9 点验收与冷启动固化
- [P60_DRM_GPU_SPLIT_PLAN_2026-12-22.md](../reports/P60_DRM_GPU_SPLIT_PLAN_2026-12-22.md) — DRM/GPU 依赖拆分与逐项 bring-up 计划（阶段 0–7）
- [P60_AUDIO_BT_SENSORS_ONE_SHOT_2026-12-22.md](../reports/P60_AUDIO_BT_SENSORS_ONE_SHOT_2026-12-22.md) — 音频播放/BlueZ/传感器一次打通
- [P60_USB_ONLY_QMP_PERSIST_2026-12-22.md](../reports/P60_USB_ONLY_QMP_PERSIST_2026-12-22.md)
- [P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md](../reports/P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md)
- [P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md](../reports/P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md)
- [P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md](../reports/P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md) — 蓝牙对外不可见排查（GPIO82 语义/电源轨/NVM/固件/PC 抓包）
- [P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md](../reports/P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md) — SLPI proximity 遮挡触发证据与脚本
- [P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md](../reports/P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md)
- 设备侧脚本/unit/补丁/小模块在 `ubuntu/`（音频播放补丁 `ubuntu/p60-senary-mi2s-tfa9874.patch`、拓扑 patch、`p60audioout.dts`、`audio-modules/`；GPU/DRM 脚本与模块在 `drivers/display/drm-gpu/`）

## Status 2026-12-20 (Ubuntu switch snapshot — historical)

**以下为 12-20 切换 Ubuntu 后的历史快照，其中 USB/音频/ADC/蓝牙/SLPI/SSC 已于 12-22 恢复。**

- ✅ 显示：simplefb + Xorg fbdev 1220x2700，XFCE 4.18 中文桌面正常（无 /dev/dri）
- 🟡 触摸：只有屏幕中央 1:1（x 84–1004, y 130–2479）；边缘够不到、原因待查（怀疑 40×19 网格被截断成 600）
- ✅ WiFi ath11k + SSH root
- ❌ USB / 音频 / ADC / SLPI / 蓝牙 / SSC / 相机 当时均未恢复
- 为了不让 drm 自动加载（加载后 simplefb 画面会冻结），`/lib/modules` 已挪到 `/lib/modules.off`，并拉黑 qmp-combo/typec/aux_bridge

**仍然欢迎帮助的问题**：drm 加载导致 simplefb 冻结、a6d8 Xorg OOM、GPU/DRM 显示栈恢复（触控边缘/全屏问题已于 2026-12-22 修复）。
→ 详细见 **[STATUS_20261220_ubuntu_touch_help_wanted.md](../reports/STATUS_20261220_ubuntu_touch_help_wanted.md)**（复现/证据/猜想都在里面，欢迎 issue / PR）


> No OS/disk images are included. Kernel Image / rootfs / firmware images are intentionally not committed; see round docs for their reproduction steps.

## Status 2026-12-19 morning (Debian + DRM=y kernel — historical)
- ✅ Display: 1220x2700 @120Hz (DPU+DSI CPHY+DSC 2 slices), XFCE on top, DPMS 120s auto-sleep
- ✅ GPU: Adreno 730 initialized (`gpu-initialized: 1`) with the P60 vendor-signed a730_zap.mbn extracted from vendor erofs
- ✅ Audio: ADSP/q6APM + VA DMIC0 non-zero PCM capture
- ✅ Battery/charging via pmic-glink + qcom_battmgr (current sign patched for huawei,p60-art)
- ✅ ADC/thermal: 19 IIO channels (pm8350/pm8350b/pmk8350/pmr735a)
- ✅ WiFi WCN6855 ath11k (wlp1s0, DHCP)
- ✅ SLPI remoteproc running
- ✅ Touch: Synaptics S3911 0xc0 1590B frame → 40x19 capacitance grid → centroid → evdev ABS_MT; `/dev/input/event1`; X input device id=7
- 🟡 Bluetooth WCN6855: hci0 created, UART 0xfc00 (QCA version) still times out — in progress
- 🟡 Phone UI: XFCE 2x scaling, top bar 36px, dock 64px icons, desktop icons hidden; launcher/full-screen polish pending
- ❌ SSC sensor userspace, Camera CAMSS — pending/limited by mainline support

## Key docs
- `P60_ART_SETTINGS_BLUR_2026-12-27.md` — **2026-12-27 最新**：Denial Settings 锁屏预览花屏（GPUI backdrop_blur compute 路径在 Turnip/Adreno 730 损坏 → 仅 Settings 生效的 Vulkan layer `VK_LAYER_P60_no_rgba16_storage`）与缓慢滑动残留黑帧/闪烁（Turnip tiled GMEM 路径 → Settings 包装脚本 `TU_DEBUG=sysmem`，双启动路径持久化）；附 DSI-1 硬件 `GAMMA_LUT` 残留导致物理屏幕发橙的根因与重置工具 `system/arch-2026-12-26/p60-gamma-reset.sh`
- `P60_ART_CAMERA_AUDIO_2026-12-27.md` — **2026-12-27**：其余三颗摄像头打通（主摄 IMX789、长焦 OV64B、前摄 IMX688；四摄可切换 App、旋转/颜色修正、CAMCC/CAMSS 600MHz、ET5907/PM8010 电源与 initSettings）；Flatpak COSMIC Camera/libcamera 直连修复（dma_heap udev + media graph 复位，1.5 节）；音频双 TFA9874 底部扬声器、GPIO11 冷启动、录音 +18dB 增益、原厂调音 XML 对齐
- `P60_ART_CAMERA_AUDIO_2026-12-26.md` — **2026-12-26**：CAMSS/IMX858 首颗相机模组打通（C-PHY 带宽自动选档、CSID680/VFE680 修复、GTK3 相机与抓图、冷启动自动加载）；录音无声/单声道修复（DMIC 2.4MHz 分频、pinctrl/overlay 顺序、DEC1+MUX1 立体声）；底部扬声器双 SmartPA 根因定位
- `P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md` — **2026-12-26 最新**：Arch Linux ARM 干净重建（32GiB root + 423GiB data + 2GiB swap）、最终 7.3.11 #14 内核（策略路由/EROFS/DMA-BUF heaps，去 XFRM）、Denial + seatd + VT7 冷启动修复、WirePlumber 0.5 音频、DroidLoom Android 17 + F-Droid 安装验证
- `P60_ART_MOBILE_ADAPTERS_2026-12-26.md` — **2026-12-26**：Denial Mobile 自用适配层（`p60-hapticd` AW86907 触感、`p60-steinerd` SLPI 旋转/光感/距感、`gnome-calls`/`chatty` 安装与启动验证）
- `P60_ART_DENIAL_BROWSER_2026-12-26.md` — 2026-12-26：桌面由 Phosh 切换为 Denial Mobile（Ubuntu 24.04 ARM64 官方包，`DENIAL_SHELL_PROFILE=mobile`，开机自启验证）；修复 Epiphany/WebKitGTK 视频缺 GStreamer 解码器与 h264parse
- `P60_ART_INSTALLER_2026-12-26.md` — **2026-12-26 最新**：完整安装包/一键刷入教程（镜像位于 `O:\P60Art-Install-20261226\`，含解锁/备份/免责声明、校验值与恢复方法；仓库保存脚本/教程）
- `P60_ART_MODEM_IPA_2026-12-25.md` — 2026-12-25：基带 MPSS/QMI 激活（rmtfs_mem + MCFG + overlay）、SM8450 IPA v5.1/rmnet、ModemManager、全硬件核对与待测项
- `P60_ART_WAYDROID_POWER_2026-12-25.md` — 2026-12-25：Waydroid Android 13（binder/PSI/32bit compat）、充电/耗电调教、振动原厂参数、rootfs 扩容与软件安装
- `STATUS_20261222_ubuntu_usb_audio_bt_slpi.md` — 2026-12-22 当前状态（USB/音频/蓝牙/SLPI/触控固化）
- `NEXT_TARGETS_20261222.md` — 下一阶段硬件目标与推荐顺序
- `P60_AUDIO_BT_SENSORS_ONE_SHOT_2026-12-22.md` — 音频播放 + BlueZ + 传感器一次打通
- `P60_USB_ONLY_QMP_PERSIST_2026-12-22.md` — USB-only QMP 固化
- `P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md` — VA DMIC 音频固化
- `P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md` — 蓝牙 WCN6855 固化
- `P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md` — SLPI/SSC 传感器固化
- `p60_master_driver_checklist_20261218.md` — 全设备调查 + 驱动适配总清单
- `round49_display_120hz_lit_20261218.md` — 120Hz display
- `round50_audio_nonzero_pcm_20261218.md` — VA DMIC capture
- `round52_battery_charger_telemetry_20261218.md` — battery/charger
- `round53_touch_thp_autoload_20261218.md` — touch autoload
- `round55_night_gpu_adc_slpi_ui_20261218.md` — GPU solved / ADC / SLPI / UI
- `round56_bluetooth_hci0_timeout_20261218.md` — BT progress
- `round58_touch_working_20261219.md` — touch decode & evdev verified
- `round54_touch_report_enable_20261218.md` — touch enable-report experiments
- `openharmony7_port_feasibility_20261219.md` — OpenHarmony 7 port research
- `src/` — latest WSL driver source trees (p60thp_v46 = full-screen touch, p60thp_v45 = previous touch, p60bttry, p60gputry, p60slpitry, p60powertry, p60aliascan, p60thp_v44dbg)

## Device tree overlays / boot model
P60 boots the kernel as EFI BOOTAA64.EFI from the `cache` vfat partition. Runtime DT overlays are applied by small modules built in `src/`: display/gpu (p60gputry), power (p60powertry: pmic-glink), SLPI (p60slpitry), BT UART18 (p60bttry), touch (p60thpovl in docs), ADC v44, etc. Latest audio overlay `p60audioout` adds TFA9874 i2c node + p60-snd card + Senry MI2S bclk child.

## Notes
- Docs include long evidence logs and test commands used during bring-up.
- Module `.ko` binaries and small firmware pieces appear where needed for reproduction; kernel images, rootfs tarballs, full firmware images are excluded.
