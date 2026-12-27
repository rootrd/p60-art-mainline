# P60 下一阶段硬件目标清单（2026-12-25 早更新）

> **2026-12-25 早 内核升级评估（见 [P60_KERNEL_UPGRADE_20261225.md](P60_KERNEL_UPGRADE_20261225.md)）**：当前运行 6.17.0-rc1 liuqin 分支无更新版本；内核官网 mainline 7.4 / stable 7.3.11。已在 WSL 移植 P60 DTS/补丁到 **7.3.11** 并 **Image + 全部 1305 个 in-tree 模块编译通过**（Image sha256 `60da644e…`、含内嵌 DTB；`msm.ko`/`qcom_battmgr.ko` 等链接成功）。**尚未做启动/kexec 测试、未改 `/dev/sda8`，设备仍跑 #33**；下一步需重建 ~30+ 外置 P60 模块/overlay（panel/touch/WiFi/BT/SLPI/audio/NFC/typec/haptics）与 kexec 验证，之后再考虑 7.4。


> **2026-12-24 深夜系统软件（见 [P60_SYSTEM_SOFTWARE_2026-12-24.md](P60_SYSTEM_SOFTWARE_2026-12-24.md)）**：补齐中文输入（IBus/libpinyin + 自编 libpinyin pipe completer 接入 Phosh OSK，`('ibus','pipe:zh_CN')`，`POS_DEBUG=force-completion`）、应用套件（计算器/时钟/天气/文本编辑器/图像查看器/NetSurf + 中文翻译包）、Plyra 桌面入口与 **preview-quantum-full**（quantum 84/84 + PTY 终端 helper + PBKDF2 PIN helper 均实测）、系统 locale；`/root/p60displaytry`、`/opt/p60*` 与 `/usr/share/{doc,man,ibus/dicts,presage}` 移至 `/data` 符号链接（2026-12-24 两次冷启动复验通过：IBus/OSK/screen-idle 自启、`pipe:zh_CN` 无警告、全部符号链接正常、Plyra PCK 哈希一致）。第二批系统工具/媒体应用已补：设置、系统监视器、文件压缩器、字符、字体、磁盘、地图、文档查看器、音乐播放器，并补齐中文 app grid 名称。剩余：`--linux-apps`（Rust/Smithay 交叉工具链）、日历（rootfs 空间不足）、软件商店（无 snap/packagekit 后端）、明早触摸验证中文 OSK 输入、应用启动、Plyra 终端/PIN。

> **2026-12-24 通宵续推（先看 [P60_HARDWARE_NIGHT_2026-12-24.md](P60_HARDWARE_NIGHT_2026-12-24.md)）**：修复冷启动 Phosh 激活（独立 `p60-phosh-activate.service`，删除旧 30 drop-in）、屏息 DPMS 竞态（背光 0 方案）、WiFi 双服务竞态（`p60-bt-up` 改依赖 `p60-wifi-mods`）；打通 **AW86907 振动**（`/dev/haptics`、`p60-vibrate`、固件 `aw8690_haptic.bin`）、**SN110 NFC**（`nfc0`，DEV_UP/START_POLL ACK，`p60-nfc`）、**Type-C UCSI/PD 3.0**（`port0`、altmode 模块）、**PCA6416 GPIO 扩展/hall 线**；**Plyra `--quantum` 构建完成且 84/84 自测通过**（`/data/plyra-mobile/build/preview-quantum`，启动脚本优先 quantum）。剩余人工/物理项：振动/NFC 刷卡/闪光/RGB/触摸唤醒/PD 充电/USB3/DP 扩展坞/Hall 磁铁/`systemctl poweroff`；仍 blocked：蓝牙 RF TX、SLPI `near_far`、相机 CAMSS、Modem/GNSS、FPC 指纹、STWLC88 无线充电/AS7341（I2C 不 ACK/无驱动）。

> **2026-12-24 深夜补完**：**亮度调节**（Phosh session 未激活根因 + `p60-activate-phosh-session.sh`/`30-p60-activate-session.conf`，D-Bus 35/80 验证）、**音频调节**（WirePlumber legacy ALSA + Sink 43 + 播放路由 `SENARY_MI2S_RX Audio Mixer MultiMedia1`）、**WiFi NetworkManager**（`wlp1s0:connected:p60wifi`，含凭据 profile 仅存设备）、**中文覆盖**（Phosh zh_CN + `phosh-mobile-settings` 自制 zh_CN 翻译）、**Plyra Mobile 预览已直接运行**（Godot 4.8 + Vulkan Turnip Adreno 730，中文玻璃磁贴/快捷面板截图归档）。详见 **[P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md](P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md)**。待新会话冷启动复验以上配置。

> **2026-12-24 晚新增完成**：**12GB RAM 解锁**（内核 #33，MemTotal ~10.4GiB）、**512GB `/data` 启用**（sda43 重建 ext4 p60data，450GB 可用，`/home` bind）、**Phosh 0.38 移动桌面开机自启**（scale=3，`--unlocked`，触摸可用）、**DCS 背光 `/sys/class/backlight/p60-backlight`**、**60 秒息屏 + 触摸唤醒**（`p60-screen-idle.service`）、`systemd-timesyncd`。详见 `P60_FULL_LINUX_PHOSH_2026-12-24.md`。
>
> **2026-12-24 夜间续推**：**电源/音量上键已启用并经用户实测正常**（`p60keysovl.ko` + `qcom-pon.ko`，事件设备 `gpio-keys`/`pmic_pwrkey` 冷启动自加载；电源键/音量上键、Phosh 电源菜单、息屏按键唤醒、长按关机/重启均正常）；**PM8350C RGB LED 已启用**（`/sys/class/leds/p60-rgb`，max 511，`blue green red`，写入测试通过并关灯）；**PM8350C 闪光/手电已启用**（`p60flash.ko` + `led-class-flash/leds-qcom-flash`，`white:flash-0..3` 已注册、未点亮）；**`systemctl reboot` 有序重启连续两次成功**（32s/26s，journal 正常到 reboot.target；`poweroff` 待测）；**Vulkan Turnip Adreno 730 已验证**；详见 `P60_KEYS_LED_REBOOT_2026-12-24.md`。

## 2026-12-24 晚剩余计划（按优先级）

### B. 后续移动 UI：Plyra Mobile（用户 2026-12-24 指定；全部剩余硬件/稳定性项完成后开始尝试）
- 仓库：`https://github.com/J-x-Z/plyra-mobile`（已浅克隆到 `O:\agent-tmp\plyra-mobile`，~50MB，GPL-3.0-only）。
- 目标：触摸优先的 Linux 桌面/手机 shell，**ARM64 GNU/Linux (glibc) + Wayland + Vulkan**；Godot 引擎（README 要求 **Godot 4.8**）+ **Vulkan**（mobile renderer）。
- 特性：实时渲染的模拟量子动态背景（**AetherLang 0.3.2 SDK + aethc/LLVM**，量子线路在本机普通 CPU 上模拟量子态；Aether Veil 8/14 qubits，125ms 采样插值驱动 Godot shaders）；磁贴布局参考 **Windows 10 / Windows 10 Mobile** 开始屏幕；后台概览/快捷面板参考 **Samsung One UI**；玻璃材质参考 **Apple 公开设计资源**；解锁丝束散开动效灵感来自 Bungie《命运 2》，由 Plyra 自有着色器实时绘制；**生物电解锁未实装**，研究参考 IEEE TMC 2024-01 *Touchscreens Can Reveal User Identity: Capacitive Plethysmogram-Based Biometrics*（DOI 10.1109/TMC.2022.3214846）。
- 前置：Phosh 0.38 继续作稳定回退；**已安装 `mesa-vulkan-drivers 25.2.8` + `vulkan-tools`，`vulkaninfo --summary` 验证 Turnip Adreno (TM) 730 / Vulkan API 1.4.318 / DRIVER_ID_MESA_TURNIP（证据 `system/legacy-ubuntu/full-linux/evidence_vulkan_turnip_20261224.txt`）**；Godot 4.8 ARM64 二进制放 O:/data（不要放 C:）；Python 3.11+/`cc`/中文字体；`--quantum` 需 AetherLang SDK（`aethc` on PATH）；`--linux-apps` 需 Rust/Cargo + Wayland/Pixman/xkbcommon 开发库；`--pin` 需 OpenSSL 开发库；终端为 C PTY + libvterm。
- 启动时机：**A（按键）及 1-5 剩余硬件/稳定性项全部完成后**；先跑 `python3 tools/mobile/preview.py --handheld`（`--no-terminal` 可跳过 `cc`），再逐步启用 `--quantum`/`--linux-apps`，最后评估作为 Phosh 替代会话接入。

### A. 电源键 / 音量键（✅ 2026-12-24 夜已打通并用户实测正常）
- **2026-12-24 夜完成并实测**：`p60keysovl.ko` 启用 `pon_pwrkey`（KEY_POWER）并添加 PM8350 gpio6 `gpio_keys/vol_up`（KEY_VOLUMEUP）；先加载 overlay 再加载 `qcom-pon.ko` 让 PON populate pwrkey；已写入开机脚本；冷启动后输入设备为 `event1 gpio-keys`、`event2 pmic_pwrkey`。**用户实测电源键/音量上键、Phosh 电源菜单、息屏按键唤醒、长按关机/重启全部正常**；`systemctl reboot` 已两次成功，`systemctl poweroff` 可继续测。
- 原始现状：`/proc/bus/input/devices` 只有 `p60thp`（event0）和 `Headset Jack`（event1），**无电源/音量键输入设备**。
- 根因/线索：
  - 电源键：主线 `pmk8350.dtsi` 的 `pon_pwrkey` (`compatible="qcom,pmk8350-pwrkey"`, `linux,code=KEY_POWER`) 明确 `status = "disabled"`，P60 DTS 未 enable；驱动 `CONFIG_INPUT_PM8941_PWRKEY=y` 已内建，`/sys/bus/platform/drivers/pm8941-pwrkey` 已注册但无设备。vendor runtime FDT 的 pwrkey 有 `interrupts=<0 0x13 7 3>` + `pm8010-reset-gpios`。
  - 音量键：vendor runtime FDT 有根节点 `gpio_keys`（`compatible="gpio-keys"`，`pinctrl-0=<key_vol_up>`，PMIC gpio6，active-low，`linux,code=KEY_VOLUMEUP=0x73`，wakeup）；主线 P60 DTS 无此节点；`CONFIG_KEYBOARD_GPIO=y` 已内建。
- 计划：用 DT overlay（或下次内核 DTB）enable `&pon_pwrkey` 并添加 `gpio_keys/vol_up`（PMIC gpio6 + pinctrl bias-pull-up）；加载验证 `/proc/bus/input/devices`、`evtest` 键值、Phosh 电源菜单/长按关机、息屏时按键唤醒。
- 验收：电源键/音量上键产生 input 事件；息屏可按键唤醒；长按电源正常关机/重启（结合有序关机问题）。

> 已完成（此前）：音频播放输出（TFA9874 + Senary MI2S）、BlueZ 用户态与扫描、SLPI gyro/ALS/mag 真实样本验证、**触控全屏 40×18 修复与冷启动固化**、**SLPI proximity 遮挡触发原始数据验证**（msg769 raw_adc，near_far 仍 0）、**GPU + DRM/KMS 打通与冷启动固化**（Adreno 730 `gpu-initialized: 1`、Xorg glamor FD730、freedreno ES 3.2、1220×2700@120Hz、USB/WiFi/触控/音频/SLPI/BT 服务在线）。蓝牙对外不可见已完成初步归因（TX 射频侧）。

## 推荐顺序

### 1. GPU/DRM 有序关机/重启卡顿与长稳
- 现状：GPU + DRM/KMS 已冷启动固化并稳定运行（sysrq 立即重启验证通过）；此前 DRM/GPU 已加载状态下 `systemctl reboot` 曾卡在关机阶段（sshd 已停、USB RNDIS 仍 ping、SSH 拒绝），需长按电源；今晚未再冒锁死风险复测。
- 目标：定位 msm/DSI/panel 或 systemd 服务（lightdm/p60-wifi/p60-display-up）在有序 shutdown 时的阻塞点；加安全的 shutdown quirk 或 ExecStop 顺序，使 `systemctl reboot` / `poweroff` 可正常完成。
- 验收：DRM/GPU 在线时正常 `systemctl reboot` 能回到系统、USB/WiFi/DRM 自动恢复；`poweroff` 能干净断电。
- 风险：中；测试前保留 sysrq b/强启与 `p60-display-up` 回退路径，不要把正常重启卡死留给用户。
- 详见 `P60_GPU_DRM_BRINGUP_2026-12-24.md`。

### 2. 蓝牙对外不可见 / 射频发射排查
- 现状：WCN6855 controller/QCA 固件/`hci0` + BlueZ 5.72 用户态全部就绪，LE scan RX 与扩展广播 HCI 命令全部成功；但 PC/手机/Pad 收不到 p60 的任何 BLE/经典广播。已排除 GPIO82 方向、XO 时序、2.8V `pmr735a_l7` 天线开关、vendor/上游 NVM 与固件、BD address、BlueZ advertising instance、WiFi 关联共存。
- 关键更正：GPIO82 是 WCN 输出的 `SW_CTRL`，host 必须 input，不可用模块强制输出高。
- 下一步：先验证 mainline ath11k 通用 ELF BDF 与 P60 `mona_wcn6856_al00_va_bdwlan.bin`（旧 CLD 格式）对 GRFC/天线开关的差异；若仍无解按 BT PA/天线硬件通路排查。详见 `P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md`。
- 风险：中；不要再在未确保自动恢复的情况下停 WiFi 服务/卸载 ath11k 驱动。

### 3. SLPI proximity near/far 阈值与长稳
- 现状：遮挡触发 raw_adc 已明确（静止 ~541 → 遮挡 654–810 → 松开 453–509），`near_far` 仍恒 0；工作实例与重复实例/ALS 已区分。
- 目标：确认 TCS3718 threshold/calibration 或 P60 实际 proximity 判定路径，使 `near_far` 翻转；确认长时间流稳定。
- 验收：遮挡/移开出现 near/far 状态变化，且不破坏 ALS/accel/gyro/mag。
- 风险：低；目标配置文件已备份并验证恢复方法（见 `P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md`）。

### 4. 其他
- USB3 SuperSpeed / Type-C role / PD / DP alt-mode：单独推进，保留 USB2 O 盘固化基线。
- LED / 振动 / 闪光灯 / 背光：先做 DT/sysfs 盘点（GPU/DRM 已带 msmdrmfb，可继续看背光 sysfs/亮度控制）。
- 相机 CAMSS、Modem：仍是主线支持缺口，暂列 blocked。
- 音频后续：耳机/USB-C 数字音频、第二扬声器/双 PA 校准、音量/低功耗路由按需继续。
- GMU 低功耗/动态调频：快照中 `gmu` IRQ 计数 0、`sync_state() pending due to 3d6a000.gmu` 暂未影响显示/GL，后续调频/休眠前复查。
- WiFi 动态 IP：`p60-ssh.sh` 已自动全扫 `192.168.3.0/24`；如需固定 IP 再查 DHCP 绑定/静态方案（USB `192.168.42.1` 固定）。

## 已完成

- ✅ **GPU + DRM/KMS 打通与冷启动固化（2026-12-24）**：`p60dispfix` 动态 phandle + 启用 GPU SMMU `iommu@3da0000`；`p60gpuovl` 在 msm 前加载；停 lightdm → 加载依赖/GPU/display/msm/panel → 起 lightdm；`p60-display-up.service` 开机自动完成。验收：`/dev/dri/card0`+`renderD128`、DSI-1 1220x2700@120 enabled/On、`gpu-initialized: 1`、Xorg glamor FD730、EGL freedreno FD730 ES 3.2；USB/WiFi/触控/音频/SLPI/BT 服务全部在线。记录见 `P60_GPU_DRM_BRINGUP_2026-12-24.md`。
- ✅ 触控全屏 40×18 修复：`p60thp_input` v46 + identity CTM；四角/四边/中心 9/9 点通过；冷启动自动加载。记录见 `P60_TOUCH_FULL_GRID_FIX_2026-12-22.md`。
- ✅ SLPI proximity 遮挡触发原始数据：msg769 `raw_adc` 基线 ~541 → 遮挡 654–810 → 松开 453–509（两轮可复现），`near_far` 仍 0；记录见 `P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md`。
- 🟡 蓝牙对外可见性：已归因到 TX 射频侧（HCI 命令成功但空中无包），记录见 `P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md`，尚未完成真实配对。

## 建议下一轮直接开工

GPU/DRM 已打通后，优先排查 **DRM/GPU 在线时的有序 `systemctl reboot`/`poweroff` 卡顿**（稳定性收尾，风险中，先准备回退）；之后按需推进蓝牙可信设备真实配对/射频 TX 或 SLPI proximity `near_far` 阈值。
