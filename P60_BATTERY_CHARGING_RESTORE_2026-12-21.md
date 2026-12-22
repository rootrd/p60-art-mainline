# P60 Art Ubuntu 电池与充电遥测恢复记录

> 日期：2026-12-21
>
> 目标设备：Huawei P60 Art，SSH `root@192.168.3.101`
>
> 本轮范围：当前 Ubuntu 24.04 运行时，仅加载匹配当前内核的模块、临时 DT overlay，并安装可回退 systemd 服务；**未刷写 boot/vendor_boot/dtbo，未加载 DRM/AUX bridge**。

## 1. 当前现场基线

只读核验：

- OS：Ubuntu 24.04
- Kernel：`6.17.0-rc1-gc25f056e0c20-dirty #27 SMP PREEMPT`
- cmdline：`earlycon=simplefb ... nomodeset ...`
- 当前有 `/dev/fb0`；无 `/dev/dri/card0`
- 初始无 `/sys/class/power_supply` 电源节点
- `/lib/modules` 当前被移至 `/lib/modules.off`，用于避免 d428 的 DRM/simplefb 冻结
- 已存在 Wi-Fi 相关 `qmi_helpers.ko`；未存在 PMIC GLINK、battmgr、ADSP transport 的已加载链

## 2. 根因定位

Round52 只加载 `p60powerovl → pmic_glink → qcom_battmgr` 时，临时出现了：

- `/sys/class/power_supply/qcom-battmgr-bat`
- `/sys/class/power_supply/qcom-battmgr-usb`
- `/sys/class/power_supply/qcom-battmgr-wls`

但属性读取均为 `EAGAIN`（shell 显示“资源暂时不可用”），且 `/sys/bus/rpmsg/devices` 为空。

进一步只读检查发现：

- `pmic_glink` 的 RPMSG 驱动匹配 `PMIC_RTR_ADSP_APPS`；
- 当前 Ubuntu DT 中 `pmic-glink` 节点已经由 overlay 加入，compatible 正确为：
  - `qcom,sm8450-pmic-glink`
  - `qcom,pmic-glink`
- 真正缺口是 ADSP/GLINK transport：没有 ADSP remoteproc，也没有 `PMIC_RTR_ADSP_APPS` RPMSG endpoint。

因此，本轮不是修改 battmgr 属性表，也不是加载 `qcom,sm8475-pmic-glink`；而是先恢复 P60 的 ADSP GLINK edge，再接上 PMIC GLINK/battmgr。

## 3. 成功运行时顺序

本轮使用与当前内核 vermagic 匹配的模块，关键顺序如下：

1. 已有或加载 `qmi_helpers.ko`；
2. `qcom_glink_smem.ko`；
3. `qcom_common.ko`；
4. `qcom_pil_info.ko`；
5. `qcom_sysmon.ko`；
6. `mdt_loader.ko`；
7. `qcom_q6v5.ko`；
8. `qcom_q6v5_pas.ko`；
9. `p60adspovl.ko`，启用 `remoteproc@3000000` 并指定 `qcom/sm8450/adsp.mdt`；
10. 等待 `remoteproc0` 进入 `running`；
11. `p60powerovl.ko`，加入 PMIC GLINK 节点；
12. `qcom_pdr_msg.ko`；
13. `pdr_interface.ko`；
14. `pmic_glink.ko`；
15. `qcom_battmgr.ko`。

加载 ADSP 后出现：

- `remoteproc0: adsp is now up`
- `/sys/bus/rpmsg/devices/3000000.remoteproc:glink-edge.PMIC_RTR_ADSP_APPS.-1.-1`
- 同一 GLINK edge 下还有 `PMIC_LOGS_ADSP_APPS`、`IPCRTR`、`adsp_apps` 等 endpoint

## 4. 真机验收结果

### 4.1 首次有效读取

- 电池：`status=Charging`
- `capacity=41`
- `voltage_now=3767063`（约 3.767 V）
- `current_now=511481`（约 +511 mA，充电方向为正）
- `temp=160`（约 16.0°C，内核值为十分之一摄氏度）
- USB：`voltage_now=5024000`（约 5.024 V）
- USB：`current_now=400000`（约 400 mA）
- USB：`online=1`
- 无线充电：`online=0`

### 4.2 独立服务启动与重复采样

新服务：`p60-power-up.service`，路径：

- `/etc/systemd/system/p60-power-up.service`
- `/usr/local/sbin/p60-power-up.sh`
- 模块 staging：`/opt/p60power/modules/`
- 日志：`/var/log/p60-power-up.log`

服务状态：

- `systemctl enable p60-power-up.service`：成功
- `systemctl start p60-power-up.service`：成功，`status=0/SUCCESS`
- `systemctl restart p60-power-up.service`：成功，幂等复用已加载模块

重复采样（2026-12-21 16:44 UTC，服务重启后）：

| 时间 | 状态 | 容量 | 电压 | 电流 | 温度 | USB 电压 | USB 电流 | USB online |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 16:44:04 | Charging | 40% | 3.758305 V | +551765 µA | 17.0°C | 5.023 V | 397000 µA | 1 |
| 16:44:06 | Charging | 40% | 3.761419 V | +507819 µA | 17.0°C | 5.023 V | 397000 µA | 1 |
| 16:44:08 | Charging | 40% | 3.761808 V | +454107 µA | 17.0°C | 5.024 V | 397000 µA | 1 |

电压、电流在连续采样中变化，证明不是一次性缓存；电流符号与 `Charging` 一致。

### 4.3 显示安全检查

- `/dev/fb0`：仍存在
- `/dev/dri/card0`：不存在
- `drm`、`drm_kms_helper`、`drm_mipi_dsi`、`msm`、`aux_hpd_bridge`、`phy_qcom_qmp_combo`：未加载
- 本轮未触发已知 d428 的 DRM/simplefb 冻结问题

## 5. 已安装产物与校验

所有模块 vermagic 均为：

`6.17.0-rc1-gc25f056e0c20-dirty SMP preempt mod_unload aarch64`

安装目录 `/opt/p60power/modules/` 中包含：

- `pmic_glink.ko`
- `qcom_battmgr.ko`
- `p60powerovl.ko`
- `qcom_glink_smem.ko`
- `qcom_common.ko`
- `qcom_pil_info.ko`
- `qcom_sysmon.ko`
- `mdt_loader.ko`
- `qcom_q6v5.ko`
- `qcom_q6v5_pas.ko`
- `p60adspovl.ko`
- `qcom_pdr_msg.ko`
- `pdr_interface.ko`

没有安装或加载 `aux-hpd-bridge.ko`，没有把 `/lib/modules` 恢复，也没有启用原先包含 DRM 依赖的 `p60-audio-up.service`。

## 6. 回退与未完成项

- 本轮没有自动重启；当前成功状态依赖本次运行时已加载模块和 overlay。
- `p60-power-up.service` 已 enable，因此下次正常启动会尝试自动恢复同一链路；首次真正冷启动验证尚未执行。
- 需要后续单独确认：重启后服务排序、ADSP 固件加载时间、power_supply 节点出现时间，以及与当前 Wi-Fi/触摸服务的并行关系。
- 如果需要回退，可执行：

```bash
systemctl disable --now p60-power-up.service
rm -f /etc/systemd/system/multi-user.target.wants/p60-power-up.service
systemctl daemon-reload
```

当前已加载的模块/overlay 若无法安全移除，重启回到无持久化模块状态即可；本轮未改任何启动分区。

## 7. 结论

**电池与充电遥测在当前 Ubuntu 运行时已恢复到 L3：**

- 电池状态、容量、电压、电流、温度可读；
- 充电状态为 `Charging`，电流为正；
- USB 电压、电流和 `online=1` 可读；
- 连续采样值动态变化；
- 服务可重复启动；
- 没有加载 DRM，simplefb 未受影响。

关键修复不是改写 battmgr，而是把 P60 的 ADSP/GLINK transport 作为前置依赖恢复，并保持 `sm8450/pmic-glink` property layout。
