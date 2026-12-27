# P60 Art 系统软件补齐：中文输入、应用套件、Plyra 全功能预览（2026-12-24 深夜续推）

> 接续 `P60_HARDWARE_NIGHT_2026-12-24.md`；设备由 USB 切到 **WiFi SSH**（`p60-wifi-ssh.sh`，缓存/扫描 `192.168.3.0/24`），电池约 20%→24% 充电中；不再调试硬件。
> 目标：补齐系统软件层（输入法/屏幕键盘、常用应用、Plyra 终端与 PIN/量子、桌面入口、系统中文环境）。
> 落盘：主机全部在 O 盘；设备新增大文件在 `/data`，rootfs 余约 142MB。

## 1. 磁盘清理（为系统软件腾空间）

- 移动 `/root/p60displaytry` → `/data/tools/p60-boot-modules`，原路径保留 symlink；`/opt/p60*`（audio/bt/wifi/slpi/sensors/adc/power/snd/touch/usb）→ `/data/p60-opt/` 并逐项 symlink（释放 rootfs ~150MB）。
  - 已核对：`data.mount` `Before=local-fs.target`；所有引用这些路径的服务（`p60-display-up/slpi-up/audio-up/bt-up/wifi-mods/power-adc/touch/usb-phy/usb-gadget`）均 `After=local-fs.target`，开机时 `/data` 已挂载。
- 清理 `/var/log/journal` 旧日志（原 100MB → 约 8MB）；apt 列表/缓存统一放 `/data/apt*`（`/var/lib/apt/lists -> /data/apt-lists`，新增 `/data/apt/cache/archives`）。
- rootfs 可用从 120MB → **142MB**（安装首批应用/输入法后）；`/data` 约 448GB 可用。
- 第二批系统工具/媒体应用安装前进一步移走大目录并建 symlink：
  - `/usr/share/doc`（23MB）→ `/data/p60-usr-share-doc`
  - `/usr/share/man`（13MB）→ `/data/p60-usr-share-man`
  - `/usr/share/ibus/dicts`（130MB，ibus-libpinyin 大词库；OSK 使用的 `/usr/local/bin/p60-pinyin-pipe` 依赖 `/usr/lib/aarch64-linux-gnu/libpinyin/data`，移动后实测正常）→ `/data/p60-usr-share-ibus-dicts`
  - `/usr/share/presage`（35MB，未使用 completer 数据）→ `/data/p60-usr-share-presage`
  - `data.mount` `Before=local-fs.target` 已核实；二次冷启动中这些 symlink 全部解析正常。
- 最终 rootfs 可用 **122MB**（94% 已用），`/data` 448GB 可用（已用 1.8GB）。

## 2. 中文输入法 / 屏幕键盘

### 2.1 安装

- 安装：`ibus`、`ibus-libpinyin`、`ibus-gtk3`、`ibus-gtk4`、`libpinyin-utils`（以及依赖 `libpinyin15`、`libpinyin-data` 2.8.1）。
- 开机自动启动：`org.freedesktop.IBus.session.GNOME.service` 已由 ibus 包链接到 `gnome-session.target.wants`（`/usr/bin/ibus-daemon --panel disable`）；`ibus list-engine` 可见 `libpinyin - Intelligent Pinyin`。
- 桌面输入源：`org.gnome.desktop.input-sources sources = [('xkb','us'), ('ibus','pipe:zh_CN')]`（最初测试的 `('ibus','libpinyin')` 会被 phosh-osk-stub 忽略，原因见下）。

### 2.2 Phosh OSK 的真实限制与解决方案

- 读 `phosh-osk-stub 0.38` 源码（`O:\agent-tmp\phosh-osk-stub-src`）确认：它**不接 IBus 总线**；`insert_ibus_layout()` 要求输入源 id 形如 `engine:lang`，且 `engine` 必须是其内置 **completer**（pipe/presage/hunspell/fzf/varnam）。默认 id `libpinyin` 因不含冒号报 `ibus layout 'libpinyin' has no language - ignoring`。
- 方案：使用 `pipe` completer + 自编 `p60-pinyin-pipe`：
  - C 源码 `system/legacy-ubuntu/system-software/pinyin_pipe.c`（直接声明 libpinyin ABI，避免引入 glib 开发头；`pinyin_init` + `pinyin_parse_more_full_pinyins` + `pinyin_guess_sentence` + `pinyin_guess_candidates`）。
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
  - Phosh 应用网格已出现中文名称：`计算器 / 时钟 / 天气 / 图像查看器 / 文本编辑器 / Plyra 移动预览` 等（截图 `system/legacy-ubuntu/full-linux/phosh_appgrid_chinese_20261224.png`）。
  - `gnome-calculator` 以 p60 启动成功，界面显示中文“基本”菜单（截图 `system/legacy-ubuntu/full-linux/gnome_calculator_zh_20261224.png`）。
- 桌面入口：新增 `/usr/local/share/applications/plyra-preview.desktop`（`Name[zh_CN]=Plyra 移动预览`，Exec=`/usr/local/bin/plyra-preview-start.sh`）。

### 3.1 第二批系统工具与媒体应用（补充）

- 安装（`--no-install-recommends`）：`gnome-control-center`（设置：Wi-Fi/蓝牙/显示/声音/电源/用户等面板）、`gnome-system-monitor`（系统监视器）、`file-roller`（文件压缩器）、`gnome-characters`（字符）、`gnome-font-viewer`（字体）、`gnome-disk-utility`（磁盘）、`gnome-maps`（地图）、`evince`（文档查看器/PDF）、`lollypop`（音乐播放器）。
- 中文 desktop 覆盖（`/usr/local/share/applications/`，避免 app grid 仍显示英文）：`mobi.phosh.MobileSettings.desktop` → `移动设置`、`netsurf-gtk.desktop` → `NetSurf 浏览器`（`Lollypop` desktop 已有 `Name[zh_CN]=Lollypop`，保留）。
- 实测（p60，`LANG=zh_CN.UTF-8 LANGUAGE=zh_CN:zh`，Gio `DesktopAppInfo.get_display_name()`，证据 `system/legacy-ubuntu/full-linux/evidence_system_software_apps_20261224.txt`）：计算器、时钟、天气、文本编辑器、图像查看器、NetSurf 浏览器、Thunar 文件管理器、设置、系统监视器、文件压缩器、字符、字体、磁盘、地图、文档查看器、Lollypop、移动设置、Plyra 移动预览 全部为中文/可识别名称。
- 仍缺：`gnome-calendar`（约需 157MB，rootfs 空间不足）；软件商店 `gnome-software` 无 snap/packagekit 后端未装；`--linux-apps` 待 Rust/Smithay 交叉工具链。`gnome-control-center` 仅验证了版本与本地化名称，面板交互留明早实机确认。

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

## 5. 冷启动复验与注意事项

- **已通过冷启动复验**（2026-12-24 15:31 UTC 重启，`boot_id fc986bb4-f618-42da-ae38-34576dcea5e6`，WiFi SSH `192.168.3.247`；同时 USB RNDIS 在线；证据 `system/legacy-ubuntu/full-linux/evidence_coldboot_system_software_20261224.txt`）：
  - 系统服务 `phosh`、`p60-phosh-activate`、`p60-display-up`、`p60-wifi-mods`、`p60-bt-up`、`p60-audio-up`、`p60-slpi-up`、`p60-power-adc`、`NetworkManager` 全部 active；p60 logind session `Active=yes State=active Type=wayland`。
  - `/root/p60displaytry` 与 11 个 `/opt/p60*` 符号链接在冷启动全部解析正常（`display/audio/WiFi/SLPI/BT/USB` 服务均按预期启动）。
  - 用户级 `org.freedesktop.IBus.session.GNOME` 与 `p60-screen-idle` 均 active；`ibus-daemon --panel disable` 与 `phosh-osk-stub --allow-replacement` 自动启动，OSK 环境含 `POS_DEBUG=force-completion`、`LANG=zh_CN.UTF-8`、`WAYLAND_DISPLAY=wayland-0`。
  - 输入源保持 `[('xkb','us'), ('ibus','pipe:zh_CN')]`，Pipe command `/usr/local/bin/p60-pinyin-pipe`，completion-mode `['manual']`；当前 boot journal 中 `has no language - ignoring`（phosh-osk-stub 0.38 的 `g_warning`）计数 0；`p60-pinyin-pipe` 实测 `nihao→你好/你/尼/呢…`。
  - `p60-screen-idle.py` 冷启动恢复亮度 `prop=80`，60 秒后自动背光息屏（`saved_sysfs=3284 prop=80`），进程与用户 unit 正常在线。
  - 应用中文包在位：`eog`/`gnome-calculator`/`gnome-clocks`/`gnome-text-editor` 的 `zh_CN.mo`，`gnome-weather` 为 desktop `Name[zh_CN]=天气` + `org.gnome.Weather.mo`；Plyra `preview-quantum-full` PCK SHA-256 与重启前一致（`0b2815af5d55afeace37b011eebef8fdd104852aa4b81a383779645e9675ba85`）。
  - 磁盘：`/` 142MB 可用（93%），`/data` 448GB 可用；电池 25–26% `Charging`。
- **二次冷启动复验通过**（2026-12-24 15:42 UTC，`boot_id 1677445b-5f49-4700-8737-02096eae7346`，证据 `system/legacy-ubuntu/full-linux/evidence_coldboot2_system_software_20261224.txt`）：
  - 新增 `/usr/share/{doc,man,ibus/dicts,presage}` 符号链接与 `/opt/p60*`、`/root/p60displaytry` 全部解析正常。
  - 系统/用户服务、Phosh session、IBus/OSK/`p60-screen-idle` 全部 active；OSK `POS_DEBUG=force-completion`、`LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`；`invalid-layout-warnings=0`；`p60-pinyin-pipe` 输出正常。
  - 新增应用本地化名称全部为中文/可识别（见 3.1）；Plyra `preview-quantum-full` PCK 哈希不变；rootfs 122MB 可用；电池 24% `Charging`（`current_now` ≈0.75A）。
  - WiFi DHCP 从 `192.168.3.247` 变为 `192.168.3.248`，主机 `p60-wifi-ssh.sh` 修正后的 `py -3` 扫描自动发现并连接（缓存更新为 `.248`），验证了助手修复。
- 主机侧 WiFi SSH 修复：`p60-ssh.sh` / `p60-wifi-ssh.sh` 的 `/24` 扫描原先调用 WindowsApps 的 `python3` stub（exit 49），导致 DHCP 换 IP 后扫描失败；改为 `py -3`（Python 3.13）后，缓存 `.246` 过期时可自动扫描并连接 `.247`，缓存已更新为 `192.168.3.247`。脚本位于 `O:\agent-tmp\p60-touch-work\`（主机侧，不入库）。
- 说明：OSK 中文候选的实际触摸点选交互仍需人工操作，列入明早清单；本轮冷启动已验证组件自启动、布局无警告及 libpinyin 管道输出。
- 设备电量：测试期间约 24–26% `Charging`（USB online=1）；本轮操作已尽量控制 CPU（无重型设备端编译），Plyra/计算器已停止；主机侧 Zig 编译不耗设备电。

### 5.1 自动挂起循环（2026-12-25 凌晨发现并临时禁用）

- 设备空闲约 15 分钟后，gsd-power 按默认 `sleep-inactive-{ac,battery}-type='suspend'`（timeout 900s）请求 logind 挂起；P60 进入 `PM: suspend entry (deep)` 后约 2 秒立即 `PM: suspend exit` 被唤醒，logind 在空闲状态下反复重试（16:06:03 / 16:06:19 / 16:06:42 …），期间 WiFi 掉线、SSH 超时（主机 ping 间歇丢失），电量从 24% 降至 22%。
- 处理：以 p60 用户设置 `sleep-inactive-ac-type='nothing'`、`sleep-inactive-battery-type='nothing'`、对应 timeout=0（dconf 持久化）。设置后 journal 无新 suspend 记录，主机 ping `192.168.3.248` 6/6 成功，电量 22%→23% `Charging`，Phosh/OSK/IBus/屏幕息屏服务均正常。
- 保留 `p60-screen-idle` 60 秒背光息屏；若后续需要真正休眠省电，需先定位立即唤醒源（可能 rtc/触屏/USB/PMIC/蓝牙等）再重新启用。

### 5.2 冷启动后看不到桌面：Phoc 首帧原子提交失败与自动恢复（2026-12-25 凌晨）

- 现象：2026-12-24 15:42（boot `1677445b-…`）冷启动后 Phosh/OSK/IBus 服务全部 active、session `Active=yes`，但面板无桌面（黑屏/仅 fbcon），`grim` 截屏超时；`/sys/kernel/debug/dri/0/state` 显示 plane 仍为 `allocated by = [fbcon]`。journal 15:42:26 有 5 次 `phoc: connector DSI-1: Atomic commit failed: ??????` 和 `phosh: Failed to set gamma for DSI-1`，发生在 `p60-activate-phosh-session.sh` 执行 `loginctl activate`（15:42:27）之前；之后 phoc 不再重试。
- 恢复/根因验证：`systemctl restart phosh.service` + 重新激活 session 后，新 phoc 正常接管 plane（`allocated by = phoc`），`grim` 截图成功；触屏唤醒日志正常（`wake by touch`）。推断：冷启动时 phoc 在 logind session/VT7 尚未 active 时做首次 modeset/atomic commit 失败，随后不会重试；第二次启动时 session 已 active 即成功。
- 永久修复：`system/legacy-ubuntu/full-linux/p60-activate-phosh-session.sh`（设备 `/usr/local/sbin/p60-activate-phosh-session.sh`）在激活 session 后等待 2s，检查 `/sys/kernel/debug/dri/0/state` 是否包含 `allocated by = phoc`；若不是则自动 `systemctl restart phosh.service` 并重新等待 phosh/wayland、激活新 session（最多重试一次）。`p60-phosh-activate.service` `TimeoutStartSec` 40→75。
- 冷启动实测（2026-12-25 00:25 本地 / 2026-12-24 23:25 UTC，boot `8ebfc142-ab60-43bb-9f82-c76064fed027`，WiFi IP `.251` 自动扫描）：脚本日志 `phoc did not commit a plane (attempt 0); restarting phosh.service`，最终 phoc 2269 接管 plane，Phosh session `Active=yes`，OSK/IBus/`p60-screen-idle` active，电池 99% Charging；截图 `system/legacy-ubuntu/full-linux/screenshot_coldboot_fixed_20261225.png` 显示中文应用网格。恢复过程约 28s（热重启清理 + systemd 5s 重启）；后续可考虑提前切 VT7 消除这 28s。
- 证据：`system/legacy-ubuntu/full-linux/evidence_phoc_coldboot_recovery_20261225.txt`；恢复后手动截图 `screenshot_after_recover_20261225.png`。
- 注意：屏幕 60 秒无操作后会自动背光息屏（属正常行为），轻触屏幕即可恢复亮度；若冷启动后触摸亮屏仍无画面，说明 Phoc 首帧失败，当前脚本会自动重启恢复。

## 6. 明早系统软件人工确认

1. 打开文本编辑器/计算器/时钟/天气/图像查看器/NetSurf/设置/系统监视器/文件压缩器/字符/字体/磁盘/地图/文档查看器/Lollypop，确认中文名称与应用可启动；重点试 `设置` 的 Wi-Fi/蓝牙/显示/声音面板（`gnome-control-center` 首次启动会经 D-Bus 激活 accounts-daemon/colord 等）。
2. 文本输入框唤起 OSK → 切到 `zh_CN` → 输入 `nihao`/`zhongguo` 看中文候选并点选上屏；确认 `en` 可切回英文。
3. 运行 Plyra 移动预览（桌面入口或 `/usr/local/bin/plyra-preview-start.sh`）：
   - 打开终端 app，确认能进入 bash 并有交互输出（PTY helper）；
   - 设置→壁纸选 Aether Veil / Ink Tide，确认量子动态背景与 4–14 qubits；
   - 如启用实验性 PIN，测试解锁 PIN 流程（本地 UI PIN）。
4. 检查应用网格是否有明显未汉化/不可用项，记录后续补包；已知仍缺日历、软件商店与 `--linux-apps`。
5. 两次冷启动已验证系统软件与 `/data` 符号链接正常；明早可再次确认电池充电、屏幕唤醒后应用网格显示。
