# P60 Art：冷启动验收修复、AW86907 振动、SN110 NFC、Type-C UCSI/PD、PCA6416 与 Plyra --quantum（2026-12-24 深夜）

> 设备：Huawei P60 Art (`MNA-AL00A` / SM8475 / cape) · Ubuntu 24.04 arm64 · 内核 `6.17.0-rc1-gc25f056e0c20-dirty #33`
> 本夜目标（用户全权委派）：验收并修复冷启动；把剩余能检测到的硬件尽量全部打通；需要人工/物理确认的留到明早。
> 文件落盘：全部在 **O 盘** `O:\agent-tmp\p60-art-mainline`、`O:\agent-tmp\p60-touch-work`；设备端新增大模块放 `/data/tools/p60-modules`，未写 C 盘。

## 0. 结果速览

| 项目 | 结果 | 关键证据 |
|---|---|---|
| Phosh 冷启动自动激活 | ✅ 已修复并连续冷启动通过 | 根因是旧 `phosh.service` `ExecStartPost` 在启动瞬间调用 `loginctl activate` 导致 phoc SIGHUP/scope 失败；改为独立 `p60-phosh-activate.service`，等 `phosh` 进程 + `wayland-0` 就绪后延迟 2s 激活；冷启动 session `Active=yes State=active` |
| 息屏/唤醒 | ✅ 改为背光最低亮度方案，避开 phoc DPMS 竞态 | `p60-screen-idle.py` 不再调用 `ScreenSaver.SetActive(true)`，60s 后直接写背光 0（实测约 2s 后停止在最低 1% = 40/4095，`dpms` 保持 On），触摸/测试信号立即恢复亮度；5s 加速测试 + `SIGUSR1` 唤醒恢复 3284 → sysfs/`grim` rc=0、无 phoc 错误；物理触摸唤醒待明早手感确认 |
| WiFi 冷启动 | ✅ 修复两个开机竞态 | `p60-wifi-mods.sh` 兼容连字符模块名和并发加载；`p60-bt-up.service` 不再拉旧 `p60-wifi.service`；最终冷启动单一 IP `192.168.3.245/24`、无残留 `udhcpc`/旧 `wpa_supplicant` |
| 亮度/音频 | ✅ 冷启动复验通过 | D-Bus Brightness 80→35→80，sysfs 3284→1459→3284；默认 Sink `Built-in Audio [vol:0.67]`，Source 正常 |
| 振动马达 AW86907 | ✅ 驱动/固件/接口打通（物理手感明早确认） | i2c1 @0x5a，chip id 0x04 (AW86907)，f0≈1771–1785Hz，`aw8690_haptic.bin` checksum pass，`/dev/haptics` + `/sys/class/leds/vibrator`，`p60-vibrate 100 4` 播放完成 |
| NFC SN110 | ✅ NCI 控制器、驱动、初始化与 RF 轮询打通（刷卡明早确认） | i2c9 @0x28，`/sys/class/nfc/nfc0`，`p60-nfc up` ACK 0，`START_POLL` ACK 0，GET_DEVICE: protocols=0x7e powered=1 rf=2 |
| Type-C PD / altmode | 🟡 UCSI/PD 协议栈打通；DP alt 输出需外接设备验证 | `port0`：PD 3.0、`power_role=source [sink]`、`data_role=host [device]`；`pmic_glink_altmode`/`typec_displayport`/`aux_hpd_bridge` 已加载；尚无 connector graph 所以 DP 视频未接 |
| PCA6416 GPIO 扩展 | ✅ 已探测（hall/天线检测线可读） | i2c0 @0x20 → `gpiochip8` 16 lines；hall=line4/5，ant_cable_det=line8；magnet 触发待明早 |
| 闪光/手电 | ✅ sysfs 注册与写入通过（肉眼明早确认） | `white:flash-0..3`，`brightness=1` 写入/回读/归零 rc=0 |
| Plyra `--quantum` | ✅ 构建并 84/84 自测通过 | AetherLang 0.3.2 `aethc` 在设备产出 ARM64 `.o`，Zig 0.13 WSL 交叉链接；`MOBILE_VEIL {"checks":84,"failures":[],"native":true}`；PCK 7.2MB |
| USB3 SuperSpeed | 🟡 控制器 max SSP，当前链路 high-speed | `udc a600000.usb maximum_speed=super-speed-plus current_speed=high-speed`；需 USB3 主机/线测试 |
| 蓝牙 RF TX | ❌ 未解决（见前序报告） | controller/hci0 正常，空口不可见；需外部设备/射频排查 |
| SLPI proximity `near_far` | 🟡 raw ADC 已通，near_far 仍 0 | 前序报告；阈值配置待校准资料，未再冒险改配置 |
| 相机 / Modem / GNSS / 指纹 | ❌ 主线缺口（未适配） | SM8450/P60 CAMSS、modem/IPA、GNSS、FPC 指纹均无主线驱动；列 blocked |
| `systemctl poweroff` | ⚠️ 已测：有序关机完成但自动重启（未保持断电） | 22:48 测试：systemd 正常到达 `poweroff.target`、卸载 `/data` `/home`、`systemd-shutdown` 执行；约 30s 后设备自动重启（新 boot id `43fddd5e-…`），非卡死；怀疑 USB 在线充电触发自动开机或 UEFI PSCI SYSTEM_OFF 行为，明早拔 USB 复测 |

## 1. 冷启动验收与修复

### 1.1 Phosh 自动激活（真正根因）

- 原提交 `2c1d667` 的 `phosh.service.d/30-p60-activate-session.conf` 使用 `ExecStartPost=+/usr/local/sbin/p60-activate-phosh-session.sh`。
- 冷启动复验发现：脚本在 Phosh 刚启动时立刻调用 `loginctl activate`，与 session/scope 初始化竞争；表现为 logind `Failed to start session scope ... No such process`，`phoc` 每次启动约 5s 后 `code=killed, signal=HUP`，Phosh 无限重启、无 p60 会话。
- 修复：
  - 删除 `30-p60-activate-session.conf`；
  - 新增独立 `p60-phosh-activate.service`（`After/Wants=phosh.service`、`Before=graphical.target`、`WantedBy=graphical.target`、`RemainAfterExit=yes`），已 enable；
  - `p60-activate-phosh-session.sh` 等到 `pgrep -u 1000 -x phosh` 且 `/run/user/1000/wayland-0` 存在后再 `sleep 2`，然后 `loginctl activate`；最多轮询 30s。
- 冷启动验证（多次）：Phosh active，session p60/tty7 `Active=yes State=active`，`tty0/active=tty7`，`p60-phosh-activate.service active (exited)`。

### 1.2 60 秒息屏/唤醒：放弃 phoc ScreenSaver DPMS，改背光 0

- 现象与复现：冷启动后约 60s，`p60-screen-idle.py` 调 `ScreenSaver.SetActive(true)`，phoc 报 `Failed to commit power mode change to 0`（偶发但多次冷启动复现），之后 `dpms` 停在 On、`grim` 超时/输出冻结；即使设置 `idle-dim=false`、无自动变暗，仍会在部分冷启动触发。
- 根因：phoc/wlroots 在该 MSM/DSI 面板上的 output-power-manager DPMS-off `wlr_output_commit()` 失败（嵌入式 DRM 常见 EBUSY 竞态）；一旦失败，compositor 输出状态卡死。
- 最终方案（`p60-screen-idle.py` 已重写）：
  - 不再调用 `ScreenSaver.SetActive(true)`，不触发 phoc DPMS；
  - 60s 无触摸时将 `/sys/class/backlight/p60-backlight/brightness` 写 0（p60 属 video 组，节点 `root:video 0664`；`dpms` 保持 On，DRM/Phosh 状态不动）；
  - 同时保存 gsd-power 的 D-Bus `Brightness` 属性（写 sysfs 0 后 gsd-power 会把属性同步成 0）；收到 `p60thp` evdev 事件（或 `SIGUSR1` 测试信号）时同时恢复 D-Bus 属性与 sysfs（属性 80 → sysfs 3284），并尽力 `SetActive(false)`；收到 SIGTERM（关机）且处于息屏时先恢复亮度再退出，避免 `systemd-backlight` 把 1% 存成下次开机亮度；启动时若发现属性为 0 则从 `~/.local/state/p60-screen-idle.brightness` 恢复上次非零亮度（默认 80）；
  - 另保留 p60 用户 dconf `org.gnome.settings-daemon.plugins.power idle-dim false`，避免 gsd-power 自动变暗干扰息屏/唤醒。
- 验证：
  - `P60_IDLE_SECONDS=5` 加速测试与正常 60s 测试：`screen off after idle (saved=3284)`，brightness 降到 **40/4095（约 1%，实测直接写 0 后约 2s 会被桌面/背光栈回写到 40）**、`dpms=On`、无 phoc `power mode` 错误；该亮度接近黑屏但非完全 0，若明早觉得仍偏亮，下一步需查 40 写入者或修 phoc DPMS-off 竞态恢复 DCS 真关屏；
  - `kill -USR1` 测试唤醒：brightness 恢复 3284，`dpms=On`，`grim` rc=0（72KB 截图）；真实触摸走同一 `wake()` 路径，明早手感确认；
  - 代价：息屏时面板仍保持扫描（不是 DCS sleep），省电略弱于原 DCS off，但牺牲少量待机功耗换取可靠息屏/唤醒；后续可再修 phoc 的 DPMS-off 竞态恢复 DCS 真关屏。
  - 备注：手动快速 D-Bus 0↔80 调试时 phoc 曾打印 `connector DSI-1: Atomic commit failed`（其它驱动偶发 atomic 失败），但 grim rc=0、显示正常；正常 60s 息屏路径未再出现 `Failed to commit power mode change`。

### 1.3 WiFi 冷启动竞态（旧服务泄漏）

- 问题 1：`p60-wifi-mods.sh` 的 `loaded()` 未把 `-` 转 `_`，且并发加载时 `insmod` 返回 `File exists` 会误判失败（`libarc4`、`pci-pwrctrl-pwrseq`、`p60wcnreg`、`qrtr-mhi` 等）。已修复为规范化模块名，并在 `insmod` 失败后复查 `/proc/modules` 与 `/sys/module/*` 接受并发加载。
- 问题 2：`p60-bt-up.service` 仍 `Wants/After=p60-wifi.service`，冷启动拉起旧 WiFi 服务，旧 `wpa_supplicant -c /opt/p60wifi/wpa_supplicant.conf` + `busybox udhcpc` 与 NetworkManager 并行运行，出现两个 IPv4 地址/两条默认路由。
- 修复：`p60-bt-up.service` 改为 `After/Wants=p60-wifi-mods.service`；旧 `p60-wifi.service` 保持 disabled/inactive（脚本保留 fallback）。
- 验证：最终冷启动 `p60-wifi-mods active`、`p60-wifi inactive`、`p60-bt-up active`、无旧 `udhcpc/wpa_supplicant` 进程，`wlp1s0` 仅 `192.168.3.245/24`（NetworkManager 单一租约）。

### 1.4 最终整合冷启动（boot id `b5f7ddb8-9768-4a6d-b7d3-4c5a48c821de`）

- units：`phosh active`、`p60-phosh-activate active`、`p60-display-up active`、`p60-wifi-mods active`、`NetworkManager active`。
- modules（全部 loaded）：`p60i2covl`、`p60pcaovl`、`awhaptic`、`nfc`、`nci`、`nxp_nci`、`nxp_nci_i2c`、`typec_ucsi`、`ucsi_glink`、`typec_displayport`、`pmic_glink_altmode`、`aux_hpd_bridge`、`aux_bridge`。
- 设备节点：`/dev/i2c-0/1/2`、`1-005a`、`2-0028`、`0-0020`、`/dev/haptics`（`root:input 0660`）、`/sys/class/leds/vibrator`、`/sys/class/nfc/nfc0`、`/sys/class/typec/port0`。
- 亮度 D-Bus 80→35→80：sysfs `3284→1459→3284`；音频 Sink 44/Source 45；WiFi 单 IP；`LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`；`idle-dim=false`；`p60-screen-idle active`。
- 残余错误均为已知非阻塞：DT overlay memory leak 警告、缺少 `pam_lastlog.so`、BlueZ SAP/RFCOMM 权限/协议提示、PipeWire 探测未用 PCM 的通道错误。

### 1.5 `systemctl poweroff` 实测（2026-12-24 22:48）

- 操作：USB 连接 PC（RNDIS 在线）时 `insmod p60failsafe.ko seconds=90` 后 `systemd-run --on-active=3 --unit=p60-poweroff-test systemctl poweroff`。
- 日志：`The system will power off now!` → 到达 `poweroff.target` → 卸载 `/data` `/home`、停止服务 → `systemd-shutdown[1]: Syncing filesystems... / Sending SIGTERM...`，随后 journal 停止；**系统在约 28 秒后自动重新启动**（新 boot id `43fddd5e-64d0-46ea-902a-12f08555c4a7`），期间 SSH 曾断开、USB RNDIS 短暂无响应，随后恢复；Phosh/模块在重启后自动恢复。p60failsafe 90s 未触发（关机流程 ~30s 内完成）。
- 结论：**有序关机流程本身正常，不是此前担心的“关机卡死”**；但设备没有保持断电，而是重启。可能原因：
  1. 供电在线（USB/充电器）时 PMIC/UEFI 关机后自动开机/充电启动；
  2. Mu UEFI 的 PSCI SYSTEM_OFF 被实现为复位（需对照 vendor poweroff/PMIC 路径）。
- 明早复测：拔掉 USB 线后执行 `sync; systemctl poweroff`，观察是否保持关机；若仍自动重启，再查 UEFI/PMIC 关机路径（保留 `p60failsafe` 兜底）。

## 2. AW86907 振动马达（已打通，物理手感明早确认）

- 硬件：vendor `aw869xx_haptic@5A` @ `qupv3_se1_i2c` (`i2c@984000`)；reset GPIO42，irq GPIO98；实际芯片 `AW86907`（chip id `0x04`）。
- 驱动来源：Huawei 开源内核 `mna_src/.../drivers/vibrator/aw86907/aw869xx.c`（+ `aw_vibrator/aw8692x.c`、`haptic_hv.c`、`haptic_common.c`、`vibrator_event.c` 一起合入 `awhaptic.ko`）。
- 针对主线 6.17 的移植修复（源码在 `O:\agent-tmp\p60-touch-work\awhaptic`）：
  - `FW_ACTION_HOTPLUG` → `FW_ACTION_UEVENT`；
  - `hrtimer_init` + `.function` → `hrtimer_setup`；
  - `SND_SOC_DAIFMT_CBS_CFS` → `SND_SOC_DAIFMT_CBC_CFC`，`symmetric_rates` → `symmetric_rate`；
  - `snd_soc_unregister_component` 宏改为 wrapper 调 `snd_soc_unregister_component_by_driver(dev, NULL)`；
  - `i2c_driver.probe/remove` 适配 6.17 签名（probe 去掉 id 参数，remove 返回 void）；
  - `GPIOF_DIR_IN`→`0`，去掉已删除的 `devm_gpio_free`（devm 管理）；
  - 修正 vendor `aw869xx_haptic_brightness_set()` 中 `if (cdev) return;` 反了的 bug（改 `!cdev`）；`ram_update` sysfs 只读会溢出 PAGE_SIZE，**不要 cat 该属性**。
- 设备端文件：
  - 模块 `/data/tools/p60-modules/awhaptic.ko`（1.9MB，启动脚本在 DRM 后等待 `snd_soc_core` 再加载）；
  - 固件 `/lib/firmware/aw8690_haptic.bin`（7KB；`aw8692x_ram.bin` 备用 4KB）；
  - 设备树 overlay 在 `p60i2covl.ko` 内：启用 i2c1 并添加 `aw869xx_haptic@5A`（TLMM phandle `0x94`，reset 42，irq 98，vendor 参数）；
  - udev `/etc/udev/rules.d/99-p60-haptics.rules` 将 `/dev/haptics` 设为 `root:input 0660`（p60 在 input/video 组）。
- 接口：
  - `/dev/haptics`：写入十进制 `duration_ms * 100 + amplitude(0..8)`；`p60-vibrate [ms] [amp]` 封装（默认 100ms/amp4）；
  - `/sys/class/leds/vibrator/*`：vendor 大量调试属性（f0、vmax、seq、reg 等）。
- 验收：
  - probe 成功，f0 校准 `lra_f0=1771 cont_f0=1778`，`lra_resistance=4502`；
  - `ram_loaded: loaded aw8690_haptic.bin - size 7081 / check sum pass 0x2498 / ram firmware update complete!`；
  - `p60-vibrate 100 4` → `aw869xx_file_write effect_id=10004` → `aw869xx_irq chip playback done` → `HAPTIC_STOP entered standby`（约 100ms 后自动停止）。
  - **物理振动强度/位置需明早实测**。

## 3. NXP SN110 NFC（控制器/NCI/RF 轮询已打通，刷卡明早确认）

- 硬件：vendor `nfc@28` @ `i2c@a84000` (i2c9)；VEN GPIO34，FIRMWARE GPIO45，INT GPIO46；`nfc_chip_type=sn110u`。
- 主线驱动：启用 `CONFIG_NFC=m`、`CONFIG_NFC_NCI=m`、`CONFIG_NFC_NXP_NCI=m`、`CONFIG_NFC_NXP_NCI_I2C=m`，在 WSL 用同一 6.17 构建树编译 `nfc.ko`、`nci.ko`、`nxp-nci.ko`、`nxp-nci_i2c.ko`。注意构建需 `LOCALVERSION=` 且清理 `.mod.*`，否则 vermagic 会变成 `-dirty+`（已在脚本中固化）。
- 设备树：
  - 组合 overlay `p60i2covl.ko`：启用 `geniqup@ac0000` 与 `i2c@a84000`，添加 `nfc@28`（`nxp,nxp-nci-i2c`，enable-gpios GPIO34，firmware-gpios GPIO45，interrupts GPIO46 level high）。
  - 启动脚本加载 `nfc`→`nci`→`nxp-nci`→`nxp-nci_i2c`；节点 `/sys/class/nfc/nfc0` 自动出现。
- 工具：`/usr/local/bin/p60-nfc {info|up|poll|down|watch [sec]}`（Python AF_NFC generic netlink；`watch` 打印 `TARGETS_FOUND` 事件）。
- 验收（最终冷启动）：
  - `info`：`name=nfc0 index=0 protocols=0x7e powered=0 rf=2`；
  - `up` → `ACK 0`，`info powered=1`；
  - `poll` → `START_POLL ACK 0`（NCI RF discovery 命令已被 SN110 接受）；
  - `down` → `ACK 0`，`powered=0`。
- **明早需用 NFC 卡片/手机贴背面上部确认 `TARGETS_FOUND` 与实际 ID 读取**；未刷 vendor SN110 固件，当前为芯片自带 NCI 固件路径。

## 4. Type-C UCSI/PD、DP altmode 与 USB3 状态

- 启用并构建模块：`TYPEC_UCSI=m`、`UCSI_PMIC_GLINK=m`、`TYPEC_DP_ALTMODE=m`、`QCOM_PMIC_GLINK=m`（已有）：
  - `/data/tools/p60-modules/typec_ucsi.ko`、`ucsi_glink.ko`、`typec_displayport.ko`、`pmic_glink_altmode.ko`；
  - `aux-bridge.ko`、`aux-hpd-bridge.ko` 从 `/lib/modules.off/.../extra/p60drm/` 加载（在 DRM 初始化之后）。
- 当前状态：
  - `/sys/class/typec/port0` 存在：`usb_power_delivery_revision=3.0`、`power_role=source [sink]`、`data_role=host [device]`、`power_operation_mode=default`；接 PC USB 时 `port0-partner` 存在，但 partner `supports_usb_power_delivery=no`（PC 口可能非 PD/仅 Type-C 电流）。
  - `pmic_glink_altmode` 已 probe（无报错），但当前 `pmic-glink` DT 只有 compatible、没有 `connector@0` graph/端口节点，**尚未创建 DP HPD bridge / typec mux**；因此 DP Alt Mode 视频输出未配置完整，需要后续补 connector graph + mux/PHY 绑定并用扩展坞实测。
  - USB gadget：`/sys/class/udc/a600000.usb` `state=configured current_speed=high-speed maximum_speed=super-speed-plus`；USB2 RNDIS/ACM 稳定。SuperSpeed 需 USB3 主机/线实测；当前未破坏 USB2 基线。
- 明早测试：PD 充电器插上后看 `power_role`/`power_operation_mode`/充电功率；USB-C 转 DP 显示器看 `drm` 新 connector/DP bridge（预期当前可能无输出）；USB3 线连 PC 看 `current_speed`。

## 5. PCA6416 GPIO 扩展、Hall、Flash 及其他外设

- PCA6416 @ i2c0 `0x20`：`p60pcaovl` overlay + 内建 `gpio-pca953x` 驱动，`/dev/gpiochip8` 16 lines；`gpio4`/`gpio5` = vendor `huawei,hall-ak8789` 的 N/S 极，`gpio8` = `ant_cable_det`（vendor `ant_cable_detect`）。当前读数（未加磁铁）：line4=1、line5=1、line8=0；工具 `gpio_read.py`（O 盘）通过 GPIO chardev v2 读取。
  - **Hall 尚未映射为 input 事件/SW_LID**；明早可用 `python3 /data/.../gpio_read.py /dev/gpiochip8 4 5`（或 `/sys/kernel/debug/gpio` 周边）加磁铁看翻转；后续可写 gpio-keys/用户守护接入锁屏。
- 闪光/手电：`/sys/class/leds/white:flash-0..3`（max 255，brightness/flash_strobe 可写）；`echo 1 > .../white:flash-0/brightness`、回读 1、归零 rc=0；物理发光/灯珠位置明早确认（建议低亮度）。
- RGB LED：`/sys/class/leds/p60-rgb`（max 511，blue/green/red）此前已写入/关闭；位置/颜色明早确认。
- i2c1 的其它 vendor 器件：
  - `ams,as7341@39`（颜色/闪烁传感器）与 `st,stwlc88@61`（无线充电 RX）在总线上 **不 ACK**（`ENXIO`）；当前无主线驱动且可能未上电/未贴片；`0x35` 可读（ET5907，疑似 Camera LDO，未接驱动）。
  - `stwlc88` 驱动未移植；无线充电线圈/功率测试需硬件与专用驱动，当前列为待后续/blocked。
- SLPI 传感器：accel/gyro/mag/ALS/proximity 通过 `/opt/p60slpi`/hexagonrpcd 正常；proximity raw_adc 遮挡响应已验证，但 `near_far` 字段仍为 0（阈值/校准待查，未再改配置以免破坏 raw）。
- 音频/耳机：PipeWire Sink/Source 正常，TFA9874 芯片探测正常；耳机/USB-C 音频切换与双扬声器校准未单独验证，列明早物理项。
- 相机（CAMSS/6×CSIPHY）、Modem（`remoteproc-mss@04080000`）、GNSS（modem/SLPI 路径）、FPC 指纹（`huwei_fingerprint`，reset GPIO41，use_tp_irq）：均属主线 6.17 缺失/未适配，列 blocked；未做虚假“打通”。

## 6. Plyra Mobile `--quantum`（已构建并 84/84 自测通过）

- 环境：
  - 设备侧 `aethc 0.3.2`：`/data/tools/aetherlang/aetherlang-v0.3.2-linux-aarch64/`；Godot 4.8：`/data/tools/godot/Godot_v4.8-stable_linux.arm64`；
  - 源码：`/data/plyra-mobile`；构建产物：`/data/plyra-mobile/build/preview-quantum/`（7.2MB PCK + `native/` sidecar）；
  - 旧普通预览 `build/preview` 保留。
- 构建流程（避免 rootfs 安装编译器）：
  1. 设备上 Godot `--headless --dump-gdextension-interface` 生成 `gdextension_interface.h`；
  2. 设备上 `aethc … --target aarch64-unknown-linux-gnu --emit-obj` 生成 `veil.o`、`aether_veil.o`；
  3. WSL `p60build` 用 **Zig 0.13.0**（`O:\agent-tmp\zig\zig-linux-x86_64-0.13.0\zig`）`-target aarch64-linux-gnu` 交叉编译/链接 `libplyra_veil.so`（29K）与 `libaether_veil.so`（168K），无 rootfs 编译工具；
  4. `preview_quantum.py`（`preview.py` 的 native() 改为复制预编译 sidecar）在设备上以 p60 运行：
     `python3 tools/mobile/preview_quantum.py --handheld --quantum --no-terminal --output build/preview-quantum`
     生成 PCK SHA-256 `95ee4ffda80dca52022ae59ae320165a192f95699e5e7dd79ada3fdd7f582bcc`；
  5. 启动脚本 `start-mobile` 内含 `--plyra-veil=090b4a8b4db9542ba991980377f3d31d57d5ec7d0cc84494e89cb6f43fb29b26`。
- 验收：
  - 运行时 `/proc/<pid>/maps` 同时加载 `libplyra_veil.so` 与 `libaether_veil.so`；
  - 无头自测：
    `MOBILE_VEIL {"checks":84,"failures":[],"native":true}`（覆盖 4–14 qubits、125ms 插值、不同刷新率、frozen/no-catchup、两侧 SHA-256 完整性等 84 项）；
  - 实机 Wayland/Vulkan：`MOBILE_SHELL_READY touch_first=true`；截图 `system/legacy-ubuntu/full-linux/plyra_quantum_20261224.png`（中文玻璃磁贴 UI）；
  - 默认背景仍是 Silk，用户在 Plyra `设置 → 壁纸 → Aether Veil / Ink Tide` 里选择后才切换量子动态背景（README 设计）。
- 启动：`/usr/local/bin/plyra-preview-start.sh` 已改为优先 `preview-quantum/start-mobile`，不存在则回退 `preview/`。

## 7. 剩余/可检测硬件清单与状态

| 硬件（vendor FDT / sysfs） | 状态 | 说明 |
|---|---|---|
| SM8475 / 12GB RAM / Adreno 730 | ✅ | 内核 #33，12GB 解锁，Turnip Vulkan 1.4.318 |
| DSI 面板 1220×2700@120Hz / DCS 背光 | ✅ | panel-p60-mna-c07 v41，亮度 D-Bus 已验证 |
| p60thp SPI 触控 | ✅ | 40×18 全屏校准；触摸唤醒待明早手感 |
| PMK8350 pwrkey / PM8350 vol_up / Headset Jack | ✅ | event1/2/3；按键用户此前已实测 |
| PM8350C RGB LPG LED | ✅（物理待确认） | `/sys/class/leds/p60-rgb` |
| PM8350C Flash/Torch ×4 | ✅ 驱动/sysfs（物理待确认） | `/sys/class/leds/white:flash-0..3` |
| AW86907 振动 | ✅（手感待确认） | `/dev/haptics`、`p60-vibrate`、LED class |
| TFA9874 + Senary MI2S 音频 | ✅ | PipeWire Sink/Source 冷启动自动出现；扬声器听感待确认 |
| WCN6855 WiFi (ath11k) | ✅ | NetworkManager 自动连 p60wifi，冷启动单 IP |
| WCN6855 Bluetooth | 🟡 | hci0 控制器/BlueZ 正常；空口 TX 不可见未解决 |
| NXP SN110 NFC | ✅ NCI/RF 轮询（刷卡待确认） | `/sys/class/nfc/nfc0`、`p60-nfc` |
| Silicon Labs/WCN 无线充电？STWLC88 | 🟡/blocked | i2c1 0x61 不 ACK；无主线驱动；`qcom-battmgr-wls online=0` |
| AMS AS7341 色彩传感器 | ❌/待确认 | i2c1 0x39 不 ACK（可能未上电/未贴片） |
| PCA6416 GPIO 扩展 / Hall AK8789 lines | 🟡 | `gpiochip8`，hall=4/5、ant=8 可读；未映射 input/SW_LID，磁铁测试明早 |
| SLPI 传感器 accel/gyro/mag/ALS/proximity | 🟡 | raw 数据正常；proximity `near_far` 仍 0 |
| USB DWC3 gadget / RNDIS / ACM | ✅ USB2 | UDC high-speed；SSP 能力在，需 USB3 实测 |
| Type-C UCSI / PD | ✅ 协议栈 | `port0` PD 3.0、dual role；PD 充电器实测明早 |
| DP Alt Mode | 🟡 模块已载 | 缺 connector graph/DP bridge 配置；需扩展坞后续推进 |
| 相机 CAMSS / CSIPHY ×6 / 多摄 | ❌ blocked | 主线无 SM8450/P60 CAMSS 适配 |
| Modem / 通话 / GNSS | ❌ blocked | 无 P60 modem/IPA/QRTR 适配；GNSS 依赖 modem/SLPI |
| FPC 指纹（`fpc,fingerprint`） | ❌ blocked | 无主线驱动；reset GPIO41，use_tp_irq |
| RTC6226 FM / ToF (vl53l1/vi5300/tof8801) | 未贴片/disabled | vendor FDT 中有备选节点，未见硬件 ACK/必要驱动 |
| PMK8350 RTC / thermal 33 zones / hwmon | ✅ | rtc0 存在但无电池保持；timesyncd 校时；热区正常 |

## 8. 明早需要人工/物理测试的清单

1. **重启后 UI**：冷启动进入 Phosh 中文桌面；触摸、亮度滑块、音量、WiFi 图标、`Mobile Settings` 中文、`Plyra` 预览。
2. **振动**：`p60-vibrate 120 4`（或 `p60-vibrate 200 6`）感受马达强度/位置；确认不是只有驱动日志而是真实振动。
3. **NFC**：`p60-nfc up` → `p60-nfc poll` → 拿 NFC 卡片/手机贴背面上部；可另开 `p60-nfc watch 30` 看 `TARGETS_FOUND`；测完 `p60-nfc down`。若 SN110 自带固件不能读卡，下一步需移植 vendor SN110 固件/配置。
4. **闪光/手电 & RGB**：低亮度 `echo 1 > /sys/class/leds/white:flash-0/brightness; echo 0 > ...` 看灯珠位置/颜色；`p60-rgb` 同理。
5. **息屏**：静置 60s 背光降至 0（屏幕接近全黑；`dpms` 保持 On）→ 触摸立即恢复亮度/唤醒（若发现仍有微亮或唤醒失败，记录日志）。
6. **充电/Type-C**：插 PD 充电器看 `cat /sys/class/typec/port0/power_role` / `power_operation_mode` 与充电功率；USB-C→DP 扩展坞看是否出画面（当前预计未配置完整）；USB3 线连 PC 看 `/sys/class/udc/a600000.usb/current_speed`。
7. **Hall/磁吸保护套**：用磁铁靠近正面顶部/背面，读 PCA6416 line4/5 是否翻转（`gpio_read.py` 或后续 input 映射）。
8. **Plyra quantum**：运行 `/usr/local/bin/plyra-preview-start.sh` 或桌面 Plyra；进入 设置→壁纸 选 **Aether Veil / Ink Tide**，确认量子动态背景、4–14 qubits 调节、切换流畅。
9. **`systemctl poweroff`**：今晚 USB 在线测试结果为“有序关机后自动重启”；明早请**拔掉 USB 线**再 `sync; systemctl poweroff`，确认是否能保持断电，并用电源键重新开机。若仍自动重启，记录现象，下一步查 UEFI/PMIC poweroff 路径。
10. **蓝牙**：用手机/PC 搜 `p60` 并尝试配对；当前预期仍搜不到（RF TX 问题需单独排查）。

## 9. 归档、回退与磁盘

- 设备端新增/修改配置：
  - 删除 `/etc/systemd/system/phosh.service.d/30-p60-activate-session.conf`；新增 `/etc/systemd/system/p60-phosh-activate.service`（enabled），更新 `/usr/local/sbin/p60-activate-phosh-session.sh`；
  - `/etc/systemd/system/p60-bt-up.service` 改 `p60-wifi-mods.service`；`/etc/systemd/system/p60-wifi-mods.service` 与 `/usr/local/sbin/p60-wifi-mods.sh` 保持 enabled/新脚本；
  - `/usr/local/sbin/p60-display-up.sh`（= repo `drm_full_up.sh`）新增：`p60i2covl`/`p60pcaovl`/NFC/Type-C 模块加载；`awhaptic`/`typec_displayport`/aux HPD/altmode 在 DRM+snd 后加载；
  - 新模块目录 `/data/tools/p60-modules/`（约 8.7MB）：`p60i2covl.ko`、`p60pcaovl.ko`、`awhaptic.ko`、`nfc.ko`、`nci.ko`、`nxp-nci.ko`、`nxp-nci_i2c.ko`、`typec_ucsi.ko`、`ucsi_glink.ko`、`typec_displayport.ko`、`pmic_glink_altmode.ko`；
  - `/lib/firmware/aw8690_haptic.bin`、`/lib/firmware/aw8692x_ram.bin`；
  - `/usr/local/bin/plyra-preview-start.sh`（优先 quantum）、`/usr/local/bin/p60-vibrate`、`/usr/local/bin/p60-nfc`；`/etc/udev/rules.d/99-p60-haptics.rules`；
  - p60 dconf：`org.gnome.settings-daemon.plugins.power idle-dim false`；
  - Plyra 产物 `/data/plyra-mobile/build/preview-quantum/`、`/data/plyra-mobile/build/quantum-native/`、`/data/plyra-mobile/tools/mobile/preview_quantum.py`。
- 回退：
  - 移除 `p60-phosh-activate.service` 可回到手动 `loginctl activate`；恢复 `p60-bt-up.service` 旧依赖会重新引入旧 WiFi 双服务，**不要恢复**；
  - 设置 `idle-dim true` 会重新触发 60s 息屏 DPMS commit 竞态（除非应用层修复 phoc）；
  - 不加载 `p60i2covl`/`p60pcaovl`/`awhaptic` 等模块即回到原基线，不影响显示/网络；
  - 原配置备份：`/data/p60-coldboot-config-backup-20261224.tar.gz`；旧普通预览 `/data/plyra-mobile/build/preview` 保留。
- 磁盘：所有主机产物在 O 盘；设备 rootfs 余约 138MB（新模块已放 /data），`/data` 余约 449GB；C 盘未新增产物。

## 10. 证据文件

- `system/legacy-ubuntu/full-linux/evidence_integrated_coldboot_20261224.txt`（最终冷启动完整输出）
- `system/legacy-ubuntu/full-linux/evidence_night_20261224.txt`（本夜关键命令汇总/模块哈希/测试输出）
- `system/legacy-ubuntu/full-linux/plyra_quantum_20261224.png`（Plyra quantum 实机截图）
- `system/legacy-ubuntu/full-linux/phosh_mobile_settings_coldboot_20261224.png`（冷启动中文 Mobile Settings 截图）
- `system/legacy-ubuntu/full-linux/plyra_preview_coldboot_20261224.png`（冷启动 Plyra 普通预览截图）
- 源码/构建脚本：`ubuntu/night-20261224/`（overlay、awhaptic 移植源码/补丁、NFC/Type-C 构建脚本、Plyra quantum 构建脚本、辅助工具）
- 设备端原始日志：`/root/drm_full_up.log`、`/data/plyra-mobile/build/preview-quantum.log`、dmesg/journal 可按本报告命令复现。
