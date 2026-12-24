# P60 Art 系统软件补齐：中文输入、应用套件、Plyra 全功能预览（2026-12-24 深夜续推）

> 接续 `P60_HARDWARE_NIGHT_2026-12-24.md`；设备由 USB 切到 **WiFi SSH**（`p60-wifi-ssh.sh`，缓存/扫描 `192.168.3.0/24`），电池约 20%→24% 充电中；不再调试硬件。
> 目标：补齐系统软件层（输入法/屏幕键盘、常用应用、Plyra 终端与 PIN/量子、桌面入口、系统中文环境）。
> 落盘：主机全部在 O 盘；设备新增大文件在 `/data`，rootfs 余约 142MB。

## 1. 磁盘清理（为系统软件腾空间）

- 移动 `/root/p60displaytry` → `/data/tools/p60-boot-modules`，原路径保留 symlink；`/opt/p60*`（audio/bt/wifi/slpi/sensors/adc/power/snd/touch/usb）→ `/data/p60-opt/` 并逐项 symlink（释放 rootfs ~150MB）。
  - 已核对：`data.mount` `Before=local-fs.target`；所有引用这些路径的服务（`p60-display-up/slpi-up/audio-up/bt-up/wifi-mods/power-adc/touch/usb-phy/usb-gadget`）均 `After=local-fs.target`，开机时 `/data` 已挂载。
- 清理 `/var/log/journal` 旧日志（原 100MB → 约 8MB）；apt 列表/缓存统一放 `/data/apt*`（`/var/lib/apt/lists -> /data/apt-lists`，新增 `/data/apt/cache/archives`）。
- rootfs 可用从 120MB → **142MB**（安装应用/输入法后）；`/data` 约 448GB 可用。

## 2. 中文输入法 / 屏幕键盘

### 2.1 安装

- 安装：`ibus`、`ibus-libpinyin`、`ibus-gtk3`、`ibus-gtk4`、`libpinyin-utils`（以及依赖 `libpinyin15`、`libpinyin-data` 2.8.1）。
- 开机自动启动：`org.freedesktop.IBus.session.GNOME.service` 已由 ibus 包链接到 `gnome-session.target.wants`（`/usr/bin/ibus-daemon --panel disable`）；`ibus list-engine` 可见 `libpinyin - Intelligent Pinyin`。
- 桌面输入源：`org.gnome.desktop.input-sources sources = [('xkb','us'), ('ibus','pipe:zh_CN')]`（最初测试的 `('ibus','libpinyin')` 会被 phosh-osk-stub 忽略，原因见下）。

### 2.2 Phosh OSK 的真实限制与解决方案

- 读 `phosh-osk-stub 0.38` 源码（`O:\agent-tmp\phosh-osk-stub-src`）确认：它**不接 IBus 总线**；`insert_ibus_layout()` 要求输入源 id 形如 `engine:lang`，且 `engine` 必须是其内置 **completer**（pipe/presage/hunspell/fzf/varnam）。默认 id `libpinyin` 因不含冒号报 `ibus layout 'libpinyin' has no language - ignoring`。
- 方案：使用 `pipe` completer + 自编 `p60-pinyin-pipe`：
  - C 源码 `ubuntu/night-20261224/system-software/pinyin_pipe.c`（直接声明 libpinyin ABI，避免引入 glib 开发头；`pinyin_init` + `pinyin_parse_more_full_pinyins` + `pinyin_guess_sentence` + `pinyin_guess_candidates`）。
  - WSL Zig 0.13 交叉链接设备 `/usr/lib/aarch64-linux-gnu/libpinyin.so.15.0.0` → ARM64 二进制 `p60-pinyin-pipe`（20KB，NEEDED `libpinyin.so.15`）。
  - 设备路径 `/usr/local/bin/p60-pinyin-pipe`；输入 preedit 从 stdin 读，候选中文按行输出 stdout。
- GSettings：
  - `sm.puri.phosh.osk.Completers.Pipe.command = '/usr/local/bin/p60-pinyin-pipe'`
  - `sm.puri.phosh.osk completion-mode = ['manual']`
  - `org.gnome.desktop.input-sources sources = [('xkb','us'), ('ibus','pipe:zh_CN')]`
  - p60 用户 autostart 覆盖 `/home/p60/.config/autostart/sm.puri.OSK0.desktop`：
    `Exec=/usr/bin/env POS_DEBUG=force-completion /usr/bin/phosh-osk-stub --allow-replacement`（强制开启补全栏；否则需手动点 OSK 里的补全开关）。
- 验证：
  - `p60-pinyin-pipe`：`nihao` → `你好`/你/尼/呢…；`ni` → 你/尼/呢…；`zhongguo` → 中国/中过/中/种…（stderr 有 libpinyin 的 user.conf 无害提示）。
  - OSK 调试日志（手动带 `G_MESSAGES_DEBUG` 启动验证后已移除调试 env）：
    `pos-completer-pipe-DEBUG: Using command '/usr/local/bin/p60-pinyin-pipe'`
    `pos-input-surface-DEBUG: Adding osk for layout 'ibus:zh_CN'`
  - 重启 Phosh 后 `phosh-osk-stub` 进程环境含 `POS_DEBUG=force-completion`，无 layout 警告。
- **使用方式（明早实机触摸确认）**：文字输入框唤起键盘 → 在 OSK 语言/布局菜单切换到 `zh_CN` → 用 QWERTY 输入拼音 → 补全栏出现中文候选 → 点选上屏；`en` 布局仍是英文。IBus 也作为普通桌面输入法栈保留，但 OSK 的中文走 pipe→libpinyin 路径。

## 3. 应用套件与中文化

- 安装（`--no-install-recommends`，全部在 rootfs，总增约 100MB）：
  - `gnome-calculator`（计算器）、`gnome-clocks`（时钟）、`gnome-weather`（天气）、`gnome-text-editor`（文本编辑器）、`eog`（图像查看器）、`netsurf-gtk`（NetSurf 浏览器；Ubuntu noble 的 firefox 是 snap 过渡包，未装）。
  - 中文翻译：`language-pack-gnome-zh-hans`（7.9MB）；emoji：`fonts-noto-color-emoji`。
  - 已有：Thunar 文件管理、UXTerm/xterm、Phosh Mobile Settings（自制 zh_CN 完整翻译）、Plyra 移动预览。
- 系统 locale：`/etc/default/locale` 设 `LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`；Phosh 进程仍由 `20-p60-locale.conf` 保持中文。
- 实测：
  - Phosh 应用网格已出现中文名称：`计算器 / 时钟 / 天气 / 图像查看器 / 文本编辑器 / Plyra 移动预览` 等（截图 `ubuntu/full-linux/phosh_appgrid_chinese_20261224.png`）。
  - `gnome-calculator` 以 p60 启动成功，界面显示中文“基本”菜单（截图 `ubuntu/full-linux/gnome_calculator_zh_20261224.png`）。
- 桌面入口：新增 `/usr/local/share/applications/plyra-preview.desktop`（`Name[zh_CN]=Plyra 移动预览`，Exec=`/usr/local/bin/plyra-preview-start.sh`）。

## 4. Plyra 全功能预览（quantum + terminal + pin）

- 构建产物：`/data/plyra-mobile/build/preview-quantum-full/`（PCK 7.6MB，`files=252`，SHA-256 `0b2815af5d55afeace37b011eebef8fdd104852aa4b81a383779645e9675ba85`）；`start-mobile` 参数：
  `--plyra-handheld --plyra-pack … --plyra-veil=090b4a8b… --plyra-pin=894d0b3d…`。
- **终端 helper**：
  - `plyra_terminal.c` + libvterm 经 WSL Zig 交叉编译为 `plyra-terminal-linux-arm64`（387KB，NEEDED libc/libpthread/libutil）。
  - 设备实测协议：`printf 'input ZWNobyBoaQo=\nclose\n' | plyra-terminal…` 输出 `{"type":"ready",…"shell":"/bin/bash"}`、`screen` 事件与 `{"type":"exit","code":0}`。
  - 新 PCK 已包含 `assets/terminal/bin/plyra-terminal-linux-arm64` 与 manifest（不再 `--no-terminal`）。
- **PIN helper**：
  - 设备 `aethc` 编译 `pin-linux.aeth + pin.aeth` 为 `local_pin.o`；WSL Zig 链接设备 `libcrypto.so.3` → `plyra-pin`（11KB）。
  - 设备实测：6 位 PIN + 16 字节 salt → 32 字节 PBKDF2-HMAC-SHA256（rc=0）；非法 PIN（含字母）→ rc=2。
  - 新 PCK 的 `native/plyra-pin` 与 launcher `--plyra-pin=<sha>` 已启用。
- **量子**：同前 `MOBILE_VEIL {"checks":84,"failures":[],"native":true}` 在新 PCK 上复测通过；实际运行加载 `libplyra_veil.so`/`libaether_veil.so`，`MOBILE_SHELL_READY touch_first=true`。
- `/usr/local/bin/plyra-preview-start.sh` 优先顺序：`preview-quantum-full` → `preview-quantum-term` → `preview-quantum` → `preview`（全部保留回退）。
- **未做**：`--linux-apps`（Rust/Smithay + Wayland/Pixman/xkbcommon 交叉 Toolchain 未搭建，设备无 Rust；标为下一步）。`--pin` 为实验性本地 UI PIN，不替代系统会话锁。

## 5. 冷启动与注意事项

- 移动 `/opt` 与 `/root/p60displaytry` 到 `/data` 后尚未做一次完整冷启动复验；已用 systemd 依赖核验：`data.mount Before=local-fs.target`，引用这些路径的 9 个 p60 服务全部 `After=local-fs.target`，风险低。建议电量更充足时（或明早）重启确认，并顺便验证：
  - `/opt/p60*`、`/root/p60displaytry` symlink 在早期启动可用（display/audio/WiFi/SLPI/BT/USB 全部正常）；
  - IBus/OSK autostart、`pipe:zh_CN` 布局、中文应用名称与 Plyra 全功能启动。
- 设备电量：测试期间 `24% Charging`（USB online=1）；本轮操作已尽量控制 CPU（无重型设备端编译），Plyra/计算器已停止；主机侧 Zig 编译不耗设备电。

## 6. 明早系统软件人工确认

1. 打开文本编辑器/计算器/时钟/天气/图像查看器/NetSurf，确认中文名称与应用可启动。
2. 文本输入框唤起 OSK → 切到 `zh_CN` → 输入 `nihao`/`zhongguo` 看中文候选并点选上屏；确认 `en` 可切回英文。
3. 运行 Plyra 移动预览（桌面入口或 `/usr/local/bin/plyra-preview-start.sh`）：
   - 打开终端 app，确认能进入 bash 并有交互输出（PTY helper）；
   - 设置→壁纸选 Aether Veil / Ink Tide，确认量子动态背景与 4–14 qubits；
   - 如启用实验性 PIN，测试解锁 PIN 流程（本地 UI PIN）。
4. 检查应用网格是否有明显未汉化/不可用项，记录后续补包。
5. 重启后确认系统软件与 `/data` 符号链接均正常。
