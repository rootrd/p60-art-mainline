# P60 Art 2026-12-26 夜：浏览器视频无声根因修复 + Denial GLES 回退 + Waydroid 安卓软件流程 + 强震动

> 设备：P60 Art（MNA-AL00A / SM8475），Ubuntu 24.04 ARM64，mainline 7.3.11 #11，Denial Mobile 0.7.12-1
> 关联文档：`P60_ART_DENIAL_BROWSER_2026-12-26.md`、`P60_ART_MOBILE_ADAPTERS_2026-12-26.md`、`P60_ART_WAYDROID_POWER_2026-12-25.md`

## 1. Epiphany/WebKitGTK 视频画面正常但无声——已修复并实测扬声器出声

### 现象与排查
- 用户反馈：Epiphany 播放视频画面正常但无声音。
- 实证：WebKitGTK/Epiphany 实际已把音频送到 PipeWire：
  - 流：`epiphany output_FL/output_FR -> SM8450-HDK:playback_FL/FR [active]`；
  - sink `Built-in Audio` 未静音，音量 0.55；
  - 因此不是 WebKit 解码/权限问题，而是扬声器硬件路径静音。

### 根因（7.3.11 与 6.17 的差异）
1. **BCLK 时钟未绑定**：7.3.11 的 `q6apm-lpass-dais` 改为在 **probe 时** 从 DT 子节点 `dai@93` 读取 `mclk/bclk` 并缓存（6.17 旧补丁是运行时懒查找）。原 `p60-audio-up.sh` 先加载 `q6apm_lpass_dais`，之后才加载 `p60addphandle` + `p60audioout`（后者才创建 `dai@93`），导致 `priv[SENARY_MI2S_RX].bclk = NULL`；`q6i2s_set_sysclk()` 发现 sysclk 为 NULL 后静默返回 0，BCLK 从未打开。
2. **BE 格式/BCLK 频率不对**：7.3.11 的 `sc8280xp_be_hw_params_fixup()` 没有 6.17 补丁里的 SENARY 特判，统一强制 `S16_LE`；因此 BCLK = 48000×2×16 = **1,536,000 Hz**，而 P60 的 Senary MI2S 拓扑/TFA9874 使用 32-bit 槽，需要 48000×2×32 = **3,072,000 Hz**。BCLK 不对导致 TFA9874 无法进入正常工作状态（寄存器 0x10/0x11/0x14 时钟/DCDC 状态异常），扬声器无声。

### 修复
- `p60-audio-up.sh`（同时更新 `ubuntu/p60-audio-up.sh` 与 `drivers/audio/linux-7.3.11/p60-audio-up.sh`）：
  - 保留 7.3.11 版本化模块目录逻辑；
  - 加载 `q6prm`/`q6prm_clocks` 后，等待 APR/GPR 服务；随后 **先加载 `p60addphandle` + `p60audioout`**（创建 `dai@93` 与 p60-snd 节点），等待 `q6prm-lpass-clock` 绑定，**最后才加载 `q6apm-lpass-dais`**；
  - `snd_soc_tfa9872` 提前到 `snd_soc_sc8280xp` 之前加载，保证 card probe 时 codec 已就绪。
- 7.3.11 `sound/soc/qcom/sc8280xp.c`：在 `sc8280xp_be_hw_params_fixup()` 增加：
  - `cpu_dai->id == SENARY_MI2S_RX` 时 `snd_mask_none(fmt)` 后设置 `SNDRV_PCM_FORMAT_S32_LE`，其它 DAI 保持 S16_LE。
- 重建模块：`drivers/audio/linux-7.3.11/snd-soc-sc8280xp.ko`，361,024 B，sha256 `45d8f15427e29efa1aa13e9b9e97f3299294f2caf2b4817d6d0fd1ee6ca7ff12`；设备安装到 `/opt/p60snd/modules/7.3.11/snd-soc-sc8280xp.ko`，原模块备份 `.bak_before_s32`。
- 7.3.11 的 `p60audioout.ko` 原本已使用 7.3.11 正确 phandle（`dai@93 clocks=<0xb0 0x0e 0x01>`，overlay 的 `p60audioout-7311.dts` 已归档）；此前补丁的 6.17 模块已恢复原样，不影响 6.17 回退。

### 实测验证（重启后）
- `dmesg`：`tfa987x 0-0034: Chip revision: 0x0c74`、`p60audioout: applied TFA9874 + Senary MI2S card overlay`。
- `clk_summary`：`LPASS_CLK_ID_SEN_MI2S_IBIT enable_cnt=1 rate=3072000 owner=dai@93 bclk`。
- 直接 1 kHz 播放 + VA DMIC0 回采：`LEFT_1KHZ = 161.5`（底噪约 1.6），`PLAYED_FRAMES 96000`，PCM 硬件 `format S16_LE 2ch 48k`（BE 内部 S32_LE）。
- Epiphany 本地 H.264+AAC 440 Hz 测试视频：stream `epiphany -> playback_FL/FR [active]`，扬声器回采到 440 Hz 主峰及 880/1320 谐波（sink 音量 1.0 时 440 Hz Goertzel≈5.4，背景≈0.3–0.5；TFA 寄存器 `00=0018, 11=e2fa, 13=850f, 14=0148`）。默认 sink 音量恢复 0.55，建议用音量键适当调高。
- 仓库文件：`drivers/audio/linux-7.3.11/{p60-audio-up.sh, sc8280xp-senary-s32-7311.patch, snd-soc-sc8280xp.ko, build_snd-soc-sc8280xp_s32.sh, p60audioout-7311.dts}`。

## 2. Denial 设置上下滑动“随机黑屏”调查与缓解

### 已做的复现/取证
- 编写 raw-Wayland `wlr_virtual_pointer` 客户端（`virtptr.py`，滚轮滚动）；另在 WSL 构建了测试用 `p60virtouch.ko`（MT Type-B 虚拟触摸屏，/dev/p60virtouch，仅用于注入真实触摸滑动）。
- 在 Denial Settings 页面做两轮压力滚动并逐帧 `grim` 抓图分析：
  - 滚轮滚动 72 帧，触摸滑动 64 帧；
  - 画面平均亮度最低 18.4，最大黑像素占比 0.20；没有出现黑色帧；
  - 期间 `dmesg` 无 DRM/DPU/DSI/GPU fault，背光一直 1730，`deniald` 无 WARN/ERROR；`p60-steinerd` 在滚动时没有 light claim（自动亮度处于关闭，自动旋转处于锁定）；无 DPMS 事件。
- 结论：**Denial 合成缓冲区/日志层面抓不到黑帧**；如果物理屏仍黑，最大嫌疑是 Adreno 730 的 Turnip/Vulkan 路径偶发显示问题（与上游 issue #435 Adreno 680 Turnip Stagecraft glitch/flicker、issue #455 Adreno 640 Stagecraft GPU fault 同类；#435 中 `DENIAL_NO_VULKAN=1` 切 GLES 可规避）。

### 已应用的缓解
- `/etc/denial/session.conf` 追加 `export DENIAL_NO_VULKAN=1`（备份 `.bak_before_novulkan`）。
- 重启 Denial 后确认：日志 `DENIAL_NO_VULKAN: the shell and output frames render with GLES`、`Using the Impeller rendering backend (OpenGLES)`，`created hardware GLES context role=compositor`；Settings 启动、触摸滚动、`grim` 截图均正常。
- 注意：Settings 的 GPUI 是独立 Wayland 客户端，仍通过 wgpu 使用 Vulkan（禁用 Vulkan 会直接 panic：`Failed to create surface for any enabled backend`，无法切 GLES）。所以：
  - 若黑屏来自 Denial 合成器（Stagecraft/Vulkan 扫描输出），GLES 回退应可消除；
  - 若黑屏只发生在 Settings 应用自己的 wgpu/Vulkan 绘制，仍需进一步处理：备选切换 `DENIAL_PLANES=off`（禁用直接扫描/硬件 plane 组合）、`DENIAL_COMPOSER_CATCH_UP=redraw`，或升级 Mesa/Turnip。
- 请用户实测上下滑动 Settings；若仍黑屏，告知触发频率/现象即可继续试下一档。
- 测试用 Denial `automation.protocols=true`（为了让 wtype/虚拟指针注入）已删除恢复默认，`p60virtouch.ko` 已 `rmmod` 并从设备移除（源码/ko 仅留在 O: 诊断目录）。

## 3. Waydroid 安卓软件安装与自启

- 现有 Waydroid 1.6.3 + LineageOS 20（Android 13）VANILLA + MAINLINE vendor；`waydroid-container.service` active。
- 手动验证：
  - `waydroid session start` 后 `waydroid status` 为 `Session: RUNNING / Container: RUNNING / IP 192.168.240.112 / Wayland display wayland-1`；
  - `waydroid show-full-ui` 在 Denial 下显示 Android 桌面（app_id `Waydroid`）；
  - `waydroid app launch org.fdroid.fdroid` 在未打开全屏 UI 时直接弹出 `app_id=waydroid.org.fdroid.fdroid` / title `F-Droid` 的独立窗口；F-Droid 界面正常、可联网加载应用列表。
- 已配置开机自启：
  - `/home/p60/.config/autostart/waydroid-session.desktop`：`Exec=/usr/bin/waydroid session start`；
  - 由 Denial 启动后激活的 `xdg-desktop-autostart.target` 拉起，生成 user unit `app-waydroid\x2dsession@autostart.service`；
  - 已验证 daemon-reload 后手动启动该 unit 可把 Session 拉起为 RUNNING；最终冷启动验证见文末。
  - 仓库文件：`system/waydroid/waydroid-session.desktop`。
- 安装/使用方式：
  1. 在 Denial 应用列表打开 **Android (Waydroid)**（`/usr/share/applications/waydroid-full-ui.desktop`），进入 Android 桌面/抽屉；预装 F-Droid、Aurora Store、Chromium、Magisk、计算器、通讯录、时钟、文件、图库、设置、音乐、相机等；在 F-Droid/Aurora 中下载安装应用即可。
  2. Denial 应用列表中也预置了 `waydroid.<package>.desktop` 快捷项（F-Droid、Aurora Store、Chromium 等），点击即按应用窗口方式启动。
  3. 命令行：`sudo waydroid app install /path/to/app.apk`；`waydroid app list`；`waydroid app launch <package>`；`waydroid app remove <package>`；APK 文件也已关联 `waydroid.app.install.desktop`。
- 说明：P60 Art 是自用 Ubuntu + 主线内核路线，使用 Waydroid 提供 Android 13 兼容层；Denial 官方整机的 DroidLoom/原生安卓集成不适用于本 DIY 镜像。Android 内没有基带 SIM/通话（基带留给 Ubuntu ModemManager）、相机无驱动；网络通过 Waydroid NAT 共享。

## 4. 震动加强（已生效，待用户手感确认）

- `/usr/local/sbin/p60-hapticd.py`：非零强度一律 `amp=1`（AW86907 最大 gain `0x80`），短模板时长 `ms = max(45, min(120, ms*2))`。
- 实测 `PlayPattern('', [(15, 0.444)])` → `dmesg`：`effect_id=4501`，`long_vibrate_work_routine gain=0x80`，`vibrator_duration_distinguish duration=45`。
- 仓库 `system/denial/adapters/p60-hapticd.py` 已同步；若手感仍偏弱可再把下限提到 60 ms（一行参数）。

## 5. 蓝牙固件日志说明

- `qca/wcnhpbtfw21.tlv` / `qca/wcnhpnv21g.bin` 文件缺失导致内核先报 `-2`，但 QCA 驱动自动回退到现有 `qca/hpbtfw21.tlv` / `qca/hpnv21g.bin` 成功：
  - `QCA FW build version: BTFW.HSP.2.1.0-00660-USB_UART_PATCHZ-6`
  - `QCA setup on UART is completed`
  - `hci0 UP RUNNING PSCAN ISCAN`，`bluetoothctl show`：`Powered: yes / Pairable: yes`。
- 因此该报错不影响蓝牙使用；未额外伪造 wcn 文件。

## 6. 持久化与回退
- 音频：`/usr/local/sbin/p60-audio-up.sh`（可回退 `/usr/local/sbin/p60-audio-up.sh.bak_before_audio_order`）；`/opt/p60snd/modules/7.3.11/snd-soc-sc8280xp.ko`（回退 `.bak_before_s32`）。
- Denial：`/etc/denial/session.conf` 的 `DENIAL_NO_VULKAN=1`（回退 `.bak_before_novulkan`）；Settings 配置 `automation` 键已移除。
- Waydroid：`/home/p60/.config/autostart/waydroid-session.desktop`。
- 根分区剩余约 141MB，`/data` 约 441GB 可用；测试临时文件/模块已从设备清理。

## 7. 最终冷启动验证（2026-12-26 10:39 重启后）
- 6 个关键服务全部 active：`p60-audio-up`、`p60-steinerd`、`p60-hapticd`、`denial.service`、`waydroid-container`、`bluetooth.service`。
- 音频加载顺序日志确认：`APR services ready` → `loaded p60addphandle` → `loaded p60audioout` → `loaded q6apm_lpass_dais` → `loaded snd_soc_tfa9872` → `loaded snd_soc_sc8280xp` → `success: card=0 [SM8450HDK]`。
- 音频播放回采复验：`PLAYED_FRAMES 96000`，VA DMIC0 `LEFT_RMS 344.0`、`LEFT_1KHZ 143.2`（底噪约 1.6）；BCLK `LPASS_CLK_ID_SEN_MI2S_IBIT` rate=3,072,000 owner `dai@93 bclk`（流结束后自动 unprepare，rate 保持）。
- Denial 日志：`DENIAL_NO_VULKAN: the shell and output frames render with GLES` + `Using the Impeller rendering backend (OpenGLES)`。
- Waydroid 自启成功：启动 15 秒内 `waydroid status` 即 `Session: RUNNING / Container: RUNNING / IP 192.168.240.112`，`app-waydroid\x2dsession@autostart.service` active。
- 清理确认：`devtools` 临时包、`/dev/p60virtouch`、`/home/p60/vtest`、automation 配置键均已移除；rootfs 141MB 空闲，`/data` 441GB 空闲。
- 待用户实测确认：① 音量调高后 Epiphany 视频实际出声；② Settings 上下滑动在黑屏缓解后的表现；③ 强震动手感。

## 8. 用户反馈“电源键变重启 / 插线不显示充电、拔线显示充电”——已定位修复

### 8.1 电源键重启
- 根因：`systemd-logind` 仍在 `event1 (pmic_pwrkey)` 监听系统电源键，且默认 `HandlePowerKey=poweroff`；Denial 虽配置 `powerButtonAction=Dpms / powerButtonLongPressAction=powerMenu`，但系统级 logind 同时响应，按下电源键触发 logind 关机流程（P60 上表现为关机后立即重启/被当成重启）。
- 修复：新增 `/etc/systemd/logind.conf.d/10-p60-powerkey.conf`：
  `[Login] HandlePowerKey=ignore HandlePowerKeyLongPress=ignore`。
- 重启后验证 D-Bus：logind `HandlePowerKey` / `HandlePowerKeyLongPress` 均为 `ignore`；电源键交由 Denial 处理（短按 DPMS 息屏/唤醒，长按 Denial 电源菜单）。
- 仓库：`drivers/power/power-20261226/10-p60-powerkey.conf`。

### 8.2 充电显示反了
- 根因：P60 Art（SM8475）battery firmware 的 `battery_state` 位定义与主线注释相反：实际 **BIT(0)=charging, BIT(1)=discharging**；原驱动按主线注释映射（BIT0→Discharging、BIT1→Charging），导致插线时实际在充电却显示放电/不显示充电，拔线时显示充电。`BATT_STATUS` 属性路径同样反了。
- 修复：7.3.11 `drivers/power/supply/qcom_battmgr.c` 两处状态映射互换；重建模块 `drivers/power/power-20261226/qcom_battmgr.ko`（329,768 B，sha256 `daae114655c34da4b6786a60ac8b29380995232f991e34bc11a90cc8d8bbfb42`），设备安装 `/root/p60power/7.3.11/qcom_battmgr.ko`，旧模块备份 `.pre_status_swap`。
- 重启后插着 PC USB 验证：`qcom-battmgr-bat/status=Charging`，UPower `state: charging`、`icon-name: battery-full-charging-symbolic`、`capacity 100%`；此前同一状态为 Discharging。注意 PC SDP 输入限流 500mA，重载/Waydroid 时净电流仍可能瞬时负值，真正的快充需要 PD 充电器（当前 UCSI 仅默认 5V/500mA 档）。
- 仓库：`drivers/power/power-20261226/qcom_battmgr-p60-status-swap.patch`、`qcom_battmgr.ko`。

## 9. 当前系统改造清单（回答“改造了什么/为何感觉乱”）
- 内核/驱动：mainline 7.3.11 #11（含 binder/PSI/compat），UEFI cache FAT 启动；P60 外置 `.ko`/device-tree overlay/用户态脚本集中在 `/opt/p60*`、`/root/p60power`、`/data/p60-system`（显示 panel/GPU SMMU、触摸 p60thp、WiFi/BT WCN6855、SLPI 传感器、TFA9874/Senary MI2S 音频、Modem MPSS+IPA、UCSI/PD、按键、振动、battery/ADC），由 systemd 服务串起：`p60-display-up`、`p60-power-adc`、`p60-audio-up`、`p60-slpi-up`、`p60-modem`、`p60-ipa`、`p60-bt-up`、`p60-waydroid-modules`、`p60-steinerd`、`p60-hapticd`。
- 用户空间：Ubuntu 24.04 ARM64（rootfs 2GB `/dev/sda42` + `/data` 460GB，很多 `/usr/lib`/`/usr/share` 目录 bind 到 `/data/p60-system` 省空间）；桌面经历 Phosh → Plyra 预览 → 当前 Denial Mobile 0.7.12（官方 Ubuntu noble 包 + Flutter engine），额外装过 GNOME/XFCE/Phosh/Plyra 遗留组件、Epiphany/mpv/编码器、Flatpak、Waydroid 1.6.3+LineageOS 20、gnome-calls/chatty 等。
- 因此“乱”来自多轮桌面/组件叠加、rootfs bind-mount hack 与自定义驱动模块，不是驱动本身不可用。
- 后续两条路线：
  1. **推荐：干净重建 Ubuntu 24.04 + 现有 P60 驱动栈 + 仅 Denial Mobile + Waydroid + 电话/短信**，移除 Phosh/XFCE/Plyra/GNOME 遗留与临时脚本，整理 `/opt`/`/data`，生成新的可复现镜像与安装包；保留全部已验证硬件能力，工作量中等。
  2. **Denial 官方系统（Perpetua 内核 + Arch Linux ARM + fastboot/init_boot）适配**：P60 Art 不在 Denial 支持列表，当前驱动是围绕 7.3.11+Ubuntu 外部模块/overlay/systemd 构建的，需要把显示/触摸/WiFi/BT/SLPI/音频/基带 IPA/UCSI/按键/振动/电量全部重移植到 Perpetua+Arch，且现有 UEFI cache FAT + p60root/p60data 分区与 fastboot A/B 安装器不兼容；周期长、风险高，相机/指纹仍无驱动。不建议作为快速方案，但可作为独立实验项目。
