# P60 Art (MNA-AL00A / MNA-AL00) — 基带、IPA/rmnet 与全硬件核对（2026-12-25）

设备：**华为 P60 Art（SM8475/cape，4G LTE）**，运行自建 7.3.11 #11 内核 + Ubuntu 24.04 Phosh（`boot Image md5 be3d31b2cc12955938c8d56e41fbb5f4`）。本次没有重建内核 Image；基带/IPA 通过模块 + 运行时 DT overlay + 开机服务激活，已重启验证 >90 秒无 DOG 重启。

## 1. 基带（Modem / MPSS）——已激活并稳定

### 1.1 结果
- `remoteproc@4080000`（`qcom,sm8450-mpss-pas`）由 `p60modemovl.ko` 运行时 overlay 启用，固件 `qcom/sm8450/modem.mdt` 从 `/dev/sde6`（vfat 标签 `modem`，`/image/`）提取。
- 关键修复：
  1. 部署 `rmtfs_mem.ko`（来自内核树 `drivers/soc/qcom/rmtfs_mem.c`，设备 `/dev/qcom_rmtfs_mem1`），启动 `rmtfs -r -P -s` 服务 `modemst1/modemst2/fsg/fsc` 分区访问；
  2. 把 `/dev/sde6` 内 **`/image/modem_pr/mcfg`（约 38MB）** 一并复制到 `/data/firmware/qcom/sm8450/modem_pr` 并建立 `/lib/firmware/qcom/sm8450/modem_pr` 符号链接，供 `tqftpserv` 向 modem 提供 MCFG 配置。
  3. 上两项就绪后，`qcom_q6v5_pas ... DOG detects stalled initialization` 的 40 秒重启循环消失，`remoteproc` 状态稳定 `running`，`qrtr-lookup` 可见 Modem 全部 QMI 服务（DMS/NAS/UIM/WMS/Voice/Data Port Mapper 等）。
- QMI 实测（`qmicli -d qrtr://0`）：
  - `--dms-get-ids` 可读出 ESN/IMEI/MEID/IMEI SV（不在此公开具体值）；
  - `--dms-get-revision`：`MPSS.DE.1.0.c13-00092-WAIPIO_GENNNR_PACK-1.28156.2.30499.2`（2023-04-24 原厂 modem 固件）；
  - `--uim-get-card-status`：Slot 1 `error: no-atr-received (3)`，Slot 2 `error: unknown (11)`；ModemManager 也报告 `sim slot 1: none; slot 2: none (active)` — **当前两个卡槽均没有检测到 SIM 卡**。
  - 因此 `--dms-get-operating-mode` 为 `offline`，`--dms-set-operating-mode=online` 返回 `DeviceNotReady`；**待插入 SIM 后才能验证驻网、通话、短信和移动数据**（当前未宣称已驻网）。
- ModemManager 1.23.4（已安装，`--no-install-recommends`）现在能创建 modem 对象：
  - 端口：`qrtr0 (qmi)` + `rmnet_ipa0 (net)`；plugin `qcom-soc`；`physdev /sys/devices/platform/soc@0/3f40000.ipa`；`drivers: ipa, qrtr`；
  - 当前状态 `failed (sim-missing)`、`power state: off`，符合“无 SIM”的情况；`mmcli -m 0` 可见 hardware/firmware revision、`current: cdma-evdo, gsm-umts, lte`、IP `ipv4/ipv6/ipv4v6`。
  - 插卡后预期可直接由 MM 完成 enable/注册；如仍失败再继续查 SIM 供电/UIM。

### 1.2 开机持久化（已通过重新启动验证）
关键顺序（P60 的 `/lib/modules` 指向 `/data`，早期 `systemd-modules-load` 在 `/data` 挂载前运行，不能靠 modules-load.d）：

1. `p60-power-adc.service` 加载 ADSP/GLINK/`qmi_helpers`/`qcom_q6v5_pas` 等；
2. `p60-modem.service`（`/usr/local/sbin/p60-modem-up.sh`）：
   - 加载 `/opt/p60wifi/modules/7.3.11/qrtr.ko`、`/opt/p60audio/7.3.11/qrtr-smd.ko`；
   - `modprobe rmtfs_mem`、`modprobe p60modemovl`；
   - 等待 `/dev/qcom_rmtfs_mem1` 和按 `name=modem` 找到的 remoteproc（**不能用固定 remoteproc 编号**：overlay 加载时机不同可能是 remoteproc1 或 remoteproc2）；
   - `systemctl reset-failed/start qrtr-ns tqftpserv rmtfs`，确认三者 active；若失败则拒绝启动 modem（避免再次 DOG 循环）；
   - 写 `start` 启动 modem 并等待 `running`。
3. `p60-ipa.service`（`/usr/local/sbin/p60-ipa-up.sh`）：
   - 确保 `qmi_helpers`、`rmnet` 已加载；`modprobe ipa`（打过 v5.1 补丁的 `ipa.ko`）→ `modprobe p60ipaovl`（添加 IPA DT 节点）；
   - 等待 `/sys/bus/platform/drivers/ipa/3f40000.ipa` 与 `/sys/class/net/rmnet_ipa0`。
4. `ModemManager.service` drop-in `After=p60-modem.service p60-ipa.service`。
5. `Waydroid` 宿主机模块从 `modules-load.d` 迁到 `p60-waydroid-modules.service`（After `/data`），`waydroid-container.service` After 它；`rmtfs/tqftpserv/qrtr-ns` 单独自启动已禁用，统一由 `p60-modem.service` 启动。

验证：重启后 `systemctl --failed` 0 个失败；uptime 94 秒时 `remoteproc` 仍 `running`，`dmesg` 无 `DOG detects stalled initialization`；`qmicli --dms-get-ids` 正常；`rmnet_ipa0` 存在；Waydroid 所需 `veth/ip_tables/nfnetlink` 等已加载。

## 2. IPA v5.1 + rmnet 数据通道（SM8450/SM8475 新补丁）

主线 7.3.11 树没有 SM8450 IPA v5.1 支持；采用 LKML 2026-09 Esteban Urrutia 的 SM8450 IPA 补丁系列（base commit `a9d7ced84989...`）：

- `[PATCH] net: ipa: Add IPA_MEM_STATS_DROP_MODEM memory region`（`ipa_mem.c/.h`）
- `[PATCH v2 1/3] dt-bindings: net: qcom,ipa: Add SM8450 compatible`
- `[PATCH v2 2/3] net: ipa: Add IPA v5.1 configuration data`（新增 `ipa_data-v5.1.c` 等）
- `[PATCH v2 3/3] arm64: dts: qcom: sm8450: Add IPA node`（**仅收录作参考，未应用到当前内核树**，因为现有 Image 的 DTB 是旧版 `sram@146aa000` 布局）

实现细节：
- 已应用前三个补丁到内核树 `/root/linux-7.3.11-p60`，`M=drivers/net/ipa` 编译出 `ipa.ko`（md5 `16f5bdebee48680dba04f92bc5ab691f`），部署到 `/data/p60-system/modules/7.3.11/extra/ipa.ko`；`rmnet.ko` 同目录部署。
- 从 `/dev/sde6` 的 `/image/ipa_fws.{mdt,b00..b04}` 复制到 `/data/firmware/qcom/sm8450/` 并符号链接到 `/lib/firmware/qcom/sm8450/`；overlay 设置 `firmware-name = "qcom/sm8450/ipa_fws.mdt"`。
- `p60ipaovl.ko` 运行时 overlay：
  - 添加 `/soc@0/ipa@3f40000`（`qcom,sm8450-ipa`，reg/reg-names、apps-smmu iommus、GIC/SMP2P 中断、rpmh IPA clock、interconnect、`qcom,qmp`、`qcom,smem-states`、`memory-region`、`sram`）；
  - 当前 base DTB（`sm8475-huawei-p60.dts`）里 `memory@8b900000`、`ipa-ap-to-modem`、`ipa-modem-to-ap` 没有 phandle，且 overlay 不允许给已有节点新增 phandle；因此 `p60ipaovl.ko` 在 apply 前给这 3 个已有节点分别写入固定 phandle `0x60000001/0x60000002/0x60000003`（运行时 `np->phandle`），再 apply overlay；
  - IPA 的 `sram` 直接新增一个 `/soc@0/modem-tables@146a8000` 新节点（`reg=<0 0x146a8000 0 0x2000>`，新节点可带本地 phandle），避免修改旧版 DTB 的 `sram@146aa000` 布局。
- 验证：重启后 `ipa 3f40000.ipa: IPA driver initialized` → `received modem running event` → `IPA driver setup completed successfully`；`/sys/class/net/rmnet_ipa0` 生成；ModemManager 识别为 net 端口。日志中仍有 `unexpected init_completed response`（IPA QMI 握手后的一条响应），但 setup 成功、rmnet 端口存在；**因无 SIM，移动数据实际收发尚未实测**。

## 3. 全硬件激活核对（2026-12-25 重启后实机状态）

| 硬件/功能 | 状态 | 说明 / 待用户实测 |
|---|---|---|
| 显示 DPU/DSI/面板/背光 | ✅ 已激活 | 7.3.11 #11 + `p60-display-up.service`；面板 `panel-p60-mna-c07`，Phosh 桌面可用，背光可调；当前 brightness 40/4095 |
| 触摸 | ✅ 已激活 | Synaptics S3911，`/dev/input/event*`，`p60-touch.service`；之前已验证全屏 |
| GPU Adreno 730 | ✅ 已激活 | `msm`/GPU 驱动 + 固件；Phosh/Waydroid 可渲染 |
| 按键（音量/电源） | ✅ 已激活 | 音量 +/- 与电源键已修复验证 |
| WiFi WCN6855（ath11k） | ✅ 已激活 | `wlp1s0` 已连接，SSH 走 WiFi (192.168.3.5)；MAC 固定为 `02:60:00:00:00:02` |
| 蓝牙 WCN6855 | ✅ 控制器已激活；🟡 射频配对/音频待实测 | `hci0` UART `UP RUNNING PSCAN ISCAN`，地址 `02:60:00:00:00:01`，Name `P60 Art`，QCA 固件加载；当前 `Pairable: no`（可 `bluetoothctl pairable on` 后实测） |
| 音频（ADSP/q6APM/VA DMIC/TFA9874） | ✅ 已激活 | 声卡 `SM8450-HDK / Huawei P60`；`p60-audio-up.service` active；此前已实测播放/录音；Android 32 位 audio HAL 已随 compat Image 可运行 |
| SLPI/SSC 传感器 | 🟡 部分 | `p60-slpi-up.service` active；加速度/陀螺/磁力/光感/距感走 SLPI FastRPC；接近传感器 `near_far=0`；无 iio-sensor-proxy 自动旋转 |
| 电池/充电/电量 | ✅ 已激活 | 打过补丁的 `qcom_battmgr.ko`；`input_current_limit=500000`；USB 在线；当前 75%、放电约 0.5A（PC USB 500mA 带载不足，需 PD 充电器边玩边充） |
| 振动 AW86907 | ✅ 已激活 | 原厂 XML/RTP 固件 + `p60-vibrate` 默认 amp=1（gain 128 最大） |
| RGB/通知 LED + 闪光灯 | ✅ 驱动 sysfs 已激活；🟡 物理闪光待实测 | `p60-rgb` max 511；`white:flash-0..3` max 255、`flash_strobe` 可写；用户之前反馈“没看到闪光灯”，仍需物理确认亮度/电流 |
| NFC NXP | ✅ 驱动已激活；🟡 物理刷卡待测 | `/sys/class/nfc/nfc0` 存在；PN553/PN557 I2C 驱动与轮询 helper 正常；无 `/dev/nfc*` 字符设备属该驱动正常形态 |
| USB 复合 gadget（RNDIS+ACM） | ✅ 已激活 | `usb0` up；`p60-usb-gadget.service` active |
| Type-C / UCSI / PD / DP / USB3 | 🟡 控制器已就绪，外部功能待实测 | UCSI port0 在线（`host/device`、`source/sink` 角色可读）；DP altmode/PD 高功率/USB3 需外部设备实测 |
| **基带 Modem（LTE 4G）** | ✅ 固件/QMI 已激活；🟡 驻网待插 SIM | `remoteproc` running，QMI DMS/NAS/UIM/Voice/WMS/Data Port Mapper 在线，IMEI/固件版本可读；**卡槽无 SIM**，当前 offline/`sim-missing`；插卡后测注册/通话/短信 |
| **IPA / rmnet 移动数据** | ✅ 驱动/rmnet_ipa0 已激活；🟡 数据待插 SIM 实测 | IPA v5.1 setup completed，`rmnet_ipa0` 存在；ModemManager 已识别 qrtr0+rmnet_ipa0 端口 |
| GNSS | 🟡 QMI LOC 服务部分可用 | 无 `/dev/gnss`、无 mainline GNSS 驱动；modem LOC 服务可 `--loc-set-operation-mode=standalone`、engine-lock 读写、`--loc-start/--loc-stop`、NMEA 类型设置；但 `--loc-get-gnss-sv-info/--loc-get-position-report/--loc-follow-nmea` 报 `QMI protocol error (48) InvalidArgument`（libqmi 1.35.2 与固件 LOC 事件注册不匹配），尚未取得定位/SV/NMEA |
| Camera / CAMSS | ❌ 未激活 | mainline 无 P60 CAMSS 适配；设备无 `/dev/video*` |
| 指纹 / 霍尔传感器 | ❌ 未支持 | 无主线驱动/未在 DT 暴露 |
| eMMC/UFS、RTC、PCIe、ADC/热敏 | ✅ 基本可用 | UFS `/data` 454GB；ADC 19 通道；RTC 时间可由网络同步 |

### 3.1 需要用户配合的物理测试
1. **插入 SIM 卡**（Slot 1 或 Slot 2），重启/等 ModemManager 初始化后测试：`mmcli -m 0` 是否 `registered`、4G 图标/拨号/短信；如仍 `sim-missing`，再查 SIM 供电/卡槽方向。
2. 蓝牙：`bluetoothctl pairable on` 后用手机/耳机配对，测试耳机音频。
3. 闪光灯：触发 `white:flash-0..3` / `flash_strobe`，确认物理可见亮度。
4. 振动/接近传感器/自动旋转（如有需要可装 iio-sensor-proxy）。
5. Type-C：PD 充电器、DP 视频输出、USB3 数据（当前仅做了控制器枚举）。
6. NFC：贴卡测试。
7. GNSS：到室外窗边用 QMI LOC 测试；若需完整 GNSS 定位，下一步可升级 libqmi 或继续修 LOC event 注册。

## 4. 本次新增文件 / 复现资料

`ubuntu/modem-ipa-20261225/`：
- `build_modem_overlay.sh` — 构建 `p60modemovl.ko`（启用 modem remoteproc + firmware-name）
- `build_rmtfsmem.sh` — 从内核树构建 `rmtfs_mem.ko`
- `apply_build_ipa_v51.sh` — 应用 SM8450 IPA v5.1 补丁并构建 `ipa.ko`
- `build_ipa_overlay.sh` — 构建 `p60ipaovl.ko`（IPA DT overlay + 3 个 phandle 修补）
- `patches/ipa-0001-ipa_mem-stats-drop-modem.patch`、`ipa-0002-dt-bindings-sm8450.patch`、`ipa-0003-net-ipa-v5.1.patch`、`ipa-0004-dts-sm8450-ipa.patch`
- `p60-modem-up.sh`、`p60-ipa-up.sh`、`p60-waydroid-modules.sh`
- `p60-modem.service`、`p60-ipa.service`、`p60-waydroid-modules.service`
- `rmtfs-wait.conf`、`ModemManager-p60.conf`、`waydroid-container-p60.conf`

设备侧数据：
- `/data/firmware/qcom/sm8450/{modem.mdt,modem.b00..b31,modem_pr/}`（来自 `/dev/sde6`）
- `/data/firmware/qcom/sm8450/ipa_fws.{mdt,b00..b04}`（来自 `/dev/sde6`）
- `/data/p60-system/modules/7.3.11/extra/{p60modemovl,rmtfs_mem,ipa,rmnet,p60ipaovl}.ko`
- 原始 `sm8450.dtsi` 保留未应用 `ipa-0004`（现有 Image 内 DTB 是旧版布局）；如未来重建内核 Image，可直接将 IPA 节点写入 `sm8450.dtsi/sm8475-huawei-p60.dts` 并去掉 `p60ipaovl` phandle hack，同时可把 `CONFIG_IP_MULTIPLE_TABLES=y` 一并打开。

上游参考：
- [SM8450 IPA v2 patch series (lore)](https://lore.kernel.org/netdev/20260909-sm8450-ipa-v2-0-2deb8b4e91a5@proton.me/)
- [ipa-modem-drop dependency (lore)](https://lore.kernel.org/all/20260909-ipa-modem-drop-v1-1-0c9664f09c4a@proton.me/)
- [LKML cover mirror](https://lkml.iu.edu/hypermail/linux/kernel/2609.1/03148.html)

## 5. 备注
- `/etc/modules-load.d/p60-waydroid.conf`（旧版）已被 `p60-waydroid-modules.service` 取代；不要同时在早期 modules-load 里加载位于 `/data` 的模块。
- 本次未在 C 盘落任何构建产物/大文件；构建在 WSL `/dev/sdd`，设备数据在 `/data`，O 盘仅放脚本/补丁（`O:\agent-tmp\`）。
