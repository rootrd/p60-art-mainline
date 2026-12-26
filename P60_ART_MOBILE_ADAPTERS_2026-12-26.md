# P60 Art Denial Mobile 自用适配层（2026-12-26）

在已跑通的 **Ubuntu 24.04 + Linux 7.3.11 + Denial Mobile 0.7.12** 上补齐手机硬件服务适配层，不刷 Arch/Linux Perpetua，保留现有全部硬件驱动。

## 1. 适配层组成

### 1.1 `p60-hapticd.service` / `/usr/local/sbin/p60-hapticd.py`
- 实现系统总线 D-Bus 服务 **`org.hapticd`**，对象 `/org/hapticd/Haptics`，接口 `org.hapticd.Haptics1`（Denial 期望的连接边界）：
  - 属性 `MaxDurationMs = 200`；
  - `ListEffects(actuator) -> as` 返回空列表，让 Denial 走 `PlayPattern()` 使用其自带的触控短震模板；
  - `PlayEffect(actuator, effect, intensity) -> t` 与 `PlayPattern(actuator, a(ud)) -> t` 通过工作线程写入 P60 AW86907 `/dev/haptics` 字符设备。
- 关键适配：AW86907 驱动的 `LONG_HAPTIC_RTP_MAX_ID = 2999`，编码 `ms*100+amp` 必须 **>2999（即 ≥30ms）** 才进入长震 RAM 分支；Denial 的短触控模板为 10–25ms，直接写会误入 RTP 分支并请求不存在的 `aw869xx_50.bin`。daemon 将短于 30ms 的脉冲提升到 30ms，并按强度映射 amp（1 最强）。
- 验证：Denial 启动时会读取 `MaxDurationMs` 并多次调用 `ListEffects`；手动以用户 `p60` 调用 `PlayPattern("", [(15,0.5)])` 返回 id，`dmesg` 显示 `aw869xx_long_vibrate_work_routine gain = 0x70`、`vibrator_duration_distinguish duration = 30`，正常触发振动。

### 1.2 `p60-steinerd.service` / `/usr/local/sbin/p60-steinerd.py`
- 实现系统总线 D-Bus 服务 **`org.steinerd`**，对象 `/org/steinerd`，接口 `org.steinerd.Sensors1`（Denial 优先使用 steinerd 而非 iio-sensor-proxy）：
  - `Claim(sensor)` / `Release(sensor)` 支持 `orientation`、`light`、`proximity`；
  - 属性：`HasOrientation`、`Orientation`（`normal` / `bottom-up` / `left-up` / `right-up`）；`HasLight`、`Light`（double）；`HasProximity`、`Near`（bool）。
- 数据来自 SLPI/FastRPC SSC（通过 `/usr/local/lib/p60-ssc-probe.py` 的 AF_QIPCRTR 协议）：
  - `orientation`：`acc_s001_004`（SUID `0x9b418d19f8d7ba44:0x2fbb6afc01727ea6`）10Hz，按加速度 x/y 判断屏幕哪条边朝上；平放时保持上一方向。
  - `light`：`als_s001_003`（SUID `0xef49dfb91c177728:0x57069a9c48dd76bd`）5Hz 7 通道；当前用通道 0 作为近似 lux（供 Denial 自动亮度使用，必要时可再校准）。
  - `proximity`：`ps_s001_003`（SUID `0x1c451146e9d70645:0x340e699861080aa2`）5Hz 解析 msg769 raw ADC，>600 判为 near，用于通话贴耳熄屏。
- 关键稳定性适配：
  - SLPI 冷启动后传感器服务约 **60 秒**才就绪，过早请求返回 `sns_result=5`；daemon 在 Claim 保持期间每 2 秒重试建流，就绪后自动开始出数；
  - 多个线程并发做 QRTR `NEW_LOOKUP` 广播会导致内核 `qrtr_bcast_enqueue` 卡在 D 状态；改为**主线程只发现一次 SSC endpoint**（通过后写入 `/run/p60-ssc-endpoint` 复用），各传感器线程只发点对点流请求；
  - 需要 D-Bus 系统策略 `/etc/dbus-1/system.d/p60-adapters.conf` 允许 root 拥有 `org.steinerd`/`org.hapticd` 并允许默认用户调用/接收。
- 验证：重启后 `org.steinerd` 被 Denial 自动 `Claim(orientation)`，日志显示 `orientation stream active client=0`、`accel initial x=-0.720 y=3.321 z=7.927`；手动 `Claim(light)` 后 `Light` 从初始 100 更新为 152.0；`Claim(proximity)` 流正常启动，`Near` 为 false；`systemctl --failed` 为 0。

### 1.3 开机与依赖
- `p60-steinerd.service`：`After=p60-slpi-up.service p60-power-adc.service`，`Wants=p60-slpi-up.service`，`Before=denial.service`。
- `p60-hapticd.service`：`After=p60-display-up.service p60-audio-up.service`，`Before=denial.service`。
- `/etc/systemd/system/denial.service.d/10-p60-adapters.conf`：`After/Wants=p60-steinerd.service p60-hapticd.service`。
- 已 `enable` 两个适配服务；重启后两者 active。

## 2. 通话/短信应用（无 SIM，仅安装与启动验证）
- 已从 Ubuntu 24.04 源安装：
  - `gnome-calls 46.0-1ubuntu1` → 桌面项 `org.gnome.Calls.desktop`（Name=Calls，`Exec=gnome-calls %u`，`X-Purism-FormFactor=Workstation;Mobile`）
  - `chatty 0.8.2-1ubuntu2` → 桌面项 `sm.puri.Chatty.desktop`（Name=Chats，`Exec=chatty %u`，`X-Purism-FormFactor=Workstation;Mobile`）
- 两者均由 Denial 启动并在 `denialctl windows` 中显示窗口（`gnome-calls "通话"`、`sm.puri.Chatty "Chats"`），说明 XDG/Wayland/Xwayland 集成正常。
- **未插 SIM**：ModemManager 当前仍 `failed (sim-missing)`，实际蜂窝注册、通话音频路由、短信收发需插入 SIM 后实测（此前已验证 QMI/ModemManager/IPA/rmnet 控制面）。

## 3. 当前能力与仍需验证的项
- 已由适配层提供：Denial 触感反馈（短震/点击/重按模板）、自动旋转数据源（待用户手持旋转验证方向映射）、自动亮度数据源（在 Denial Settings 开启自动亮度后生效，lux 为近似值）、通话贴耳 proximity 数据源（待遮挡测试/阈值校准）。
- 已有基础服务可被 Denial 直接使用：WiFi/蓝牙（NetworkManager）、电池/充电（UPower + qcom_battmgr）、音量/音频（PipeWire/WirePlumber）、亮度（p60-backlight sysfs）、相机/指纹无主线驱动仍不可用、SIM 驻网/通话/短信与通话音频待插卡验证。
- 安装包 `O:\P60Art-Install-20261226` 为更早快照，未包含 Denial/视频解码/适配层；需要时重新生成镜像。

## 4. 文件（仓库 `ubuntu/denial-20261226/adapters/`）
- `p60-hapticd.py`、`p60-steinerd.py`
- `p60-hapticd.service`、`p60-steinerd.service`
- `p60-adapters.conf`（D-Bus 系统策略）
- `install_adapters.sh`（把脚本/单元/D-Bus 策略安装到设备并重启服务）
- `p60-ssc-probe.py`（SSC QRTR 协议探测库）
