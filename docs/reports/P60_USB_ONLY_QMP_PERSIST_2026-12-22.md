# P60 Art USB-only QMP 固化记录（2026-12-22）

> 目标设备：Huawei P60 Art（MNA-AL00）
> 当前 Ubuntu 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 目的：在不修改 `/lib/modules.off`、不修改 `/etc/modprobe.d/p60-nodrm.conf`、不引入 DRM/AUX bridge 的前提下，让已验证的 USB-only QMP + RNDIS/ACM gadget + SSH 在冷启动后自动恢复。

## 1. 固化前的在线验证

加载顺序：

```text
typec.ko
phy-qcom-qmp-usbc.ko
phy-qcom-qmp-combo.ko
```

在线结果：

- `/sys/class/udc/a600000.usb` 出现并绑定 gadget；
- gadget 状态 `configured`，速率 `high-speed`；
- USB 网卡 `usb0` 为 `192.168.42.1/24`；
- Windows 端出现 `Remote NDIS Compatible Device #3` 与 USB 串行 `COM21`；
- `192.168.42.1` ping、SSH 均通过；
- 没有加载 DRM/AUX bridge 模块。

## 2. 固化改动

设备和 O 盘工作产物：

- O 盘 staging：`O:\agent-tmp\p60-usb-persist\`
- O 盘原始构建产物：`O:\agent-tmp\p60-usb-split-build\artifacts\`
  - `phy-qcom-qmp-combo.ko` SHA-256 `e06cf3212cf51ad8b44445df50ad4c08d2bfab71720fbe9825ccd18b24005357`
  - `phy-qcom-qmp-usbc.ko` SHA-256 `85152c601741a3f6457948a8bfde7b59a21244a6f002d3fd7fb72a8b7ecaf7bd`
- 设备压缩模块目录：`/opt/p60usb/modules/`
  - `typec.ko.gz` SHA-256 `839baf2b07f4070cccc082de5726800ab51c063e6c898b4284186d9056fa3f42`
  - `phy-qcom-qmp-usbc.ko.gz` SHA-256 `a3409d30852d678423e62798d68c9b4509d7ffcb89e256fdfbdd8620c1237190`
  - `phy-qcom-qmp-combo.ko.gz` SHA-256 `c4cc3d95728e42162c24ea0cddeae6f073ebe69bc7799999c80b687e70ecda4f`
- 设备启动脚本：`/usr/local/sbin/p60-usb-phy.sh`，SHA-256 `9dd380df073f48b581e5b8b2763100b975cf27db52ec09e1d6c18c96d737bc19`
  - 启动时从 `/opt/p60usb/modules` 解压到 `/run/p60usb`（tmpfs），再按 `typec → phy_qcom_qmp_usbc → phy_qcom_qmp_combo` 执行 `insmod`；
  - 不调用 `modprobe`，不碰 `/lib/modules.off`；
  - 若发现 `drm` / `drm_kms_helper` / `aux_bridge` / `drm_mipi_dsi` 已加载则拒绝继续；
  - 等待 UDC 出现（最长 30 秒）。
- 启用 `p60-usb-phy.service`（原有 unit，原本 disabled），保留原有 `p60-usb-gadget.service` enabled。
- 新增 drop-in：`/etc/systemd/system/p60-usb-gadget.service.d/10-usb-phy.conf`
  ```ini
  [Unit]
  Wants=p60-usb-phy.service
  After=p60-usb-phy.service
  ```
- 设备内备份：`/opt/p60usb/backup/`（原脚本与原 unit 文件）；O 盘备份在 `O:\agent-tmp\p60-usb-persist\backup\`。

根分区空间提示：设备 `/` 为 2.0G ext4，普通可用空间接近 0；模块压缩后总占用约 664 KiB，脚本解压到 `/run` tmpfs，避免继续占用根分区大文件。

## 3. 冷重启验收

重启前 boot ID：`ae3069e38-daca-48e3-b454-06ef2e34060b`  
重启后 boot ID：`cc2c8d47-2a41-40ef-8e93-f6bf7322d336`

新 boot 日志：

```text
p60-usb-phy: begin
p60-usb-phy: loaded typec
p60-usb-phy: loaded phy_qcom_qmp_usbc
p60-usb-phy: loaded phy_qcom_qmp_combo
p60-usb-phy: UDC=a600000.usb ready
p60-usb-gadget: creating configfs gadget p60
p60-usb-gadget: bound UDC=a600000.usb
```

冷重启后结果：

- `p60-usb-phy.service`: enabled / active
- `p60-usb-gadget.service`: enabled / active
- `/sys/class/udc/a600000.usb`: `state=configured`, `current_speed=high-speed`
- `usb0`: `UP`, `192.168.42.1/24`
- 通过 `192.168.42.1` 的 USB SSH 登录成功
- Windows 端仍看到 RNDIS 与 `COM21`
- `/dev/fb0` 存在，`/dev/dri` 不存在；`drm`、`drm_kms_helper`、`aux_bridge`、`drm_mipi_dsi` 均未加载
- WiFi 服务也正常启动（新 DHCP 地址 `192.168.3.160`），作为第二管理通道
- 电池/充电遥测由 `p60-power-adc.service` 正常加载：`Charging`，`capacity=28`，USB `online=1`
  - 注：旧的 `p60-power-up.service` 仍会因缺少 `/opt/p60power/modules/qmi_helpers.ko` 报失败，但当前供电节点已由 `p60-power-adc.service` 提供，不是本次 USB 变更导致的退化。

## 4. 回退方式

不改启动分区，只回退文件/服务：

```sh
systemctl disable p60-usb-phy.service
rm -f /etc/systemd/system/p60-usb-gadget.service.d/10-usb-phy.conf
cp -a /opt/p60usb/backup/p60-usb-phy.sh.orig /usr/local/sbin/p60-usb-phy.sh
systemctl daemon-reload
# 重启后恢复到无 USB-only 模块的原有 no-DRM 基线
```

若要保留旧脚本而只禁用服务，执行前两行后重启即可；`p60-usb-gadget.service` 会因没有 UDC 启动失败，和本次实验前状态一致。

## 5. 结论与边界

- **当前已固化**：Ubuntu 冷启动后自动加载 USB-only QMP，恢复 UDC、RNDIS/ACM gadget 和 USB SSH。
- **未验证**：USB3 SuperSpeed、Type-C role/PD、DP alt-mode；当前 USB 实际速率为 `high-speed`。
- **下一步候选**：音频/ADSP 链路（历史 Round50 已有非零 VA DMIC PCM 证据，当前 ADSP 已运行但 `p60-audio-up.service` 被禁用且脚本/依赖需要重建），其次 ADC/thermal、蓝牙、GPU/DRM 与触控边缘校准。
