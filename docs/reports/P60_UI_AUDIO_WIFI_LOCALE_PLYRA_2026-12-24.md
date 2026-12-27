# P60 Art：亮度/音频/WiFi 打通、中文覆盖与 Plyra Mobile UI 预览（2026-12-24 晚）

> **2026-12-24 通宵更正（见 [P60_HARDWARE_NIGHT_2026-12-24.md](P60_HARDWARE_NIGHT_2026-12-24.md)）**：
> - 原文第 1 节的 `30-p60-activate-session.conf` 在冷启动会与 session 初始化竞态导致 phoc 退出；**已删除该 drop-in**，改为独立 `p60-phosh-activate.service` 延迟激活。
> - 原文“Sink 43”对象号随会话变化（冷启动为 39/44，语义为默认 `Built-in Audio`）；`--quantum` 已完成（AetherLang 0.3.2 + Zig 交叉链接，84/84 自测通过），不再“待 cc”。
> - 息屏改用背光 0 方案，避免 phoc DPMS-off 竞态；详见新报告。

> 设备：Huawei P60 Art (`MNA-AL00A` / SM8475 / cape) · Ubuntu 24.04 arm64 · 内核 `#33`
> 前序基线：`P60_FULL_LINUX_PHOSH_2026-12-24.md`、`P60_KEYS_LED_REBOOT_2026-12-24.md`
> 用户反馈：亮度调节、音频调节、WiFi 连接未打通，设置中文未覆盖，要求直接启动 Plyra UI。

## 结果速览

| 项目 | 结果 | 关键验证 |
|---|---|---|
| 亮度调节 | ✅ 已打通（Phosh/gsd-power 滑块后端） | D-Bus 设 35 → sysfs `1459`/属性 35；设 80 → `3284`/属性 80 |
| 音频调节/输出 | ✅ PipeWire 硬件 sink + 音量控制 | 默认 Sink 43 `Built-in Audio`，`wpctl set-volume 0.55` 生效，Plyra 音频流 active |
| WiFi 连接 | ✅ NetworkManager 接管并已连上 `p60wifi` | `wlp1s0:connected:p60wifi`，`192.168.3.236/24`，WiFi SSH 可达 |
| 设置中文 | ✅ Phosh 中文 locale + Mobile Settings 自制 zh_CN 翻译 | `LANG=zh_CN.UTF-8`；`移动设置/合成器/锁屏/反馈` 等 50 msgids |
| Plyra Mobile | ✅ Godot 4.8 + Vulkan Turnip 预览运行，中文磁贴/快捷面板可见 | PID 7298，`MOBILE_SHELL_READY touch_first=true`；用户已触摸操作 |

## 1. 亮度：根因是 Phosh 的 logind session 未激活

- 表面现象：背光节点 `/sys/class/backlight/p60-backlight/brightness` 已是 `root:video 0664`，`p60` 直接写 sysfs 成功（`echo 3000` rc=0），但 Phosh/gsd-power 的 D-Bus `Brightness` 属性写入后 sysfs 不变、属性停在 50。
- 调试 `gsd-power` 发现它并非走 helper，而是优先走 logind 的 `org.freedesktop.login1.Session.SetBrightness`（对象 `/org/freedesktop/login1/session/auto`）。
- 根因：`phosh.service` 在 tty7 启动，但启动后内核活动 VT 仍是 `tty1`（`/sys/class/tty/tty0/active=tty1`），于是 logind 中 p60 的 phosh session（Id=73, TTY=tty7）是 `Active=no / State=online`，而 root 的 ttyGS0 session 1 却是 active。`Session.SetBrightness` 对非活动 session 拒绝，gsd-power 异步调用忽略错误，所以滑块看起来“无效”。
- 修复：
  1. 新增 `/usr/local/sbin/p60-activate-phosh-session.sh`：轮询 `loginctl list-sessions` 找到 `p60/tty7` session 并 `loginctl activate`；
  2. `/etc/systemd/system/phosh.service.d/30-p60-activate-session.conf`：`ExecStartPost=+/usr/local/sbin/p60-activate-phosh-session.sh`，开机 Phosh 启动后自动激活会话；
  3. 保留 `/etc/udev/rules.d/99-p60-backlight.rules`（`chgrp video` + `chmod 664`），方便直接 sysfs 调试；
  4. 补装标准包 `pkexec 124-2ubuntu1.24.04.4`（15KB，作为非 logind 路径的兜底；`gsd-backlight-helper` 保持发行版 0755）。
- 验证：激活后 `/sys/class/tty/tty0/active = tty7`、session 73 `Active=yes / State=active`；通过 `busctl --user set-property org.gnome.SettingsDaemon.Power ... Screen Brightness` 设 35/80，sysfs 分别变为 `1459`/`3284`，D-Bus 属性同步返回 35/80。当前保留亮度 80。
- 尚未做：重启后确认 `ExecStartPost` 自动激活；若开机时 session 尚未出现，脚本有 10×0.5s 重试。

## 2. 音频：PipeWire/WirePlumber 硬件输出与音量

- 持久混音脚本 `/usr/local/sbin/p60-audio-mix-ioctl.py` 增加播放路由：`SENARY_MI2S_RX Audio Mixer MultiMedia1 = [1,1]`（TFA9874/Senary MI2S 播放）。
- WirePlumber 配置 `/etc/wireplumber/main.lua.d/51-p60-alsa.lua`：对 `alsa_card.platform-p60-snd` 关闭 ACP/UCM，使用 legacy ALSA + 软件音量：
  `api.alsa.use-acp=false`、`api.alsa.use-ucm=false`、`api.alsa.soft-mixer=true`、`api.alsa.ignore-dB=true`。
- 验证：`wpctl status` 中 Device 42 `Built-in Audio [alsa:pcm]`、默认 Sink 43 `Built-in Audio [vol:1.00]`、Source 41 `Built-in Audio (MultiMedia3 Capture)`；`wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.55` 生效；`pw-play /tmp/p60_test.wav` rc=0；Plyra Mobile 音频流 `output_FL/output_FR -> SM8450-HDK:playback_FL/FR [active]`。
- 仍需用户确认：扬声器实际听感（硬件出声在前期已用 DMIC 回采验证 1kHz 主峰，当前为 PipeWire 路由与音量层面验证）。

## 3. WiFi：NetworkManager 接管

- 安装 `network-manager 1.46.0-1ubuntu2.9` + `wpasupplicant`。
- `/usr/local/sbin/p60-wifi-mods.sh`：仅加载 WCN6855/ath11k 所需模块并等待 `wlp1s0` 出现，随后退出交给 NetworkManager（原脚本保留为 fallback）。
- `/etc/systemd/system/p60-wifi-mods.service`（oneshot, RemainAfterExit）+ `/etc/systemd/system/NetworkManager.service.d/10-p60-wifi-mods.conf`（`After/Wants=p60-wifi-mods.service`）；旧 `p60-wifi.service` 已 disable。
- 连接配置 `/etc/NetworkManager/system-connections/p60wifi.nmconnection` 由设备端 `/opt/p60wifi/wpa_supplicant.conf` 生成（chmod 600，**含凭据，未归档/未入 Git**）。
- 验证：`nmcli device status` → `wlp1s0:connected:p60wifi`；`ip -4 addr show wlp1s0` → `192.168.3.236/24`；WiFi SSH 可达；Phosh 顶栏 WiFi 图标已显示连接。
- 尚未做：重启后验证 NM 自动连接；用户可在 Phosh 快捷面板确认 WiFi 开关/网络列表。

## 4. 中文覆盖

- Phosh 主界面：`/etc/systemd/system/phosh.service.d/20-p60-locale.conf` 设置 `LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`（原 `phosh.service` 强制 `C.UTF-8`），已确认 phosh 进程环境为 zh_CN。
- `phosh-mobile-settings 0.38` 上游仅有 de/fr，没有 zh_CN：已编写 `zh_CN.po`（50 条 msgid 全翻译）并用 msgfmt 编译 `zh_CN.mo`（md5 `bcb3eff70d16edfacfa37d94ca7ced7c`），安装到 `/usr/share/locale/zh_CN/LC_MESSAGES/phosh-mobile-settings.mo`。
- gettext 验证通过：`Mobile Settings → 移动设置`、`Compositor → 合成器`、`Lockscreen → 锁屏`、`Feedback → 反馈`、`Lockscreen widgets → 小组件` 等。
- 截图/实机：Plyra 内置 UI 已全中文（见下）；Phosh Mobile Settings 中文界面可打开验证（进程曾运行于 PID 7963）。

## 5. Plyra Mobile 预览直接启动

- 设备端已就绪：
  - Godot `4.8.stable.official.6b1d9928d` ARM64：`/data/tools/godot/Godot_v4.8-stable_linux.arm64`
  - AetherLang SDK 0.3.2：`/data/tools/aetherlang/aetherlang-v0.3.2-linux-aarch64/`（`aethc 0.3.2`）
  - 源码：`/data/plyra-mobile`；预览包：`/data/plyra-mobile/build/preview/plyra-mobile.pck`
- 启动方式：以 p60 用户执行归档脚本 `system/legacy-ubuntu/full-linux/plyra-preview-start.sh`（设置 `XDG_RUNTIME_DIR=/run/user/1000`、`WAYLAND_DISPLAY=wayland-0`、`DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus`、`GODOT=/data/tools/godot/Godot_v4.8-stable_linux.arm64`，在 `/data/plyra-mobile/build/preview` 运行 `./start-mobile`）；后台启动用 `setsid ./start-mobile > /data/plyra-mobile/build/preview.log 2>&1 < /dev/null &`。
- 日志确认：`Vulkan 1.4.318 - Forward Mobile - Using Device #0: Qualcomm - Turnip Adreno (TM) 730`；`MOBILE_SHELL_READY touch_first=true external_backend=unavailable scene_transport=unavailable`。
- 界面证据：`plyra_preview_home_20261224.png`（中文玻璃磁贴首页）、`plyra_quickpanel_zh_20261224.png`（中文快捷面板编辑：状态概览/网络与音频输出/显示调节/声音与材质/快捷按钮/通知）。
- 待办：`--quantum` 需要 C 编译器（设备当前无 `cc/gcc/clang/ld/as/make`）构建 AetherLang 本地库；`--linux-apps` 需 Rust/Cargo + Wayland/Pixman/xkbcommon 开发库；`--pin` 需 OpenSSL 开发库。当前 preview 以 `--no-terminal`/默认方式运行（Plyra 界面已可用触摸）。

## 6. 归档与未决项

- 新增归档（`system/legacy-ubuntu/full-linux/`）：`99-p60-backlight.rules`、`51-p60-alsa.lua`、`20-p60-locale.conf`、`30-p60-activate-session.conf`、`p60-activate-phosh-session.sh`、`p60-wifi-mods.sh`、`p60-wifi-mods.service`、`10-p60-wifi-mods.conf`、`zh_CN.po`、`zh_CN.mo`、`plyra-preview-start.sh`、`evidence_ui_audio_wifi_20261224.txt`、`plyra_preview_home_20261224.png`、`plyra_quickpanel_zh_20261224.png`；更新 `ubuntu/p60-audio-mix-ioctl.py`。
- 敏感文件：`/etc/NetworkManager/system-connections/p60wifi.nmconnection`、`/opt/p60wifi/wpa_supplicant.conf` 含 WiFi 凭据，**仅存设备，不入 GitHub**。
- 下次开机/新会话优先验证：
  1. 冷启动后 Phosh session 是否自动 active、亮度 D-Bus 是否可直接调（`p60-activate-phosh-session.sh`）；
  2. PipeWire 是否自动出现 Sink 43、默认 sink 与音量可用（WirePlumber 51-p60-alsa.lua）；
  3. NetworkManager 是否通过 `p60-wifi-mods.service` 自动连接 `p60wifi` 并拿到 IP；
  4. Phosh Mobile Settings 中文界面、Plyra 预览自启/启动脚本；
  5. `systemctl poweroff` 实测、AW869xx 振动、SN110 NFC、SLPI near_far、蓝牙 RF、USB3/PD/DP alt、相机/Modem（blocked）。
- 磁盘：C 盘未产生新文件；设备 rootfs `/dev/sda42` 剩余约 162MB；所有工作/归档在 O 盘 `O:\agent-tmp\p60-art-mainline`。
