# P60 Art SLPI/SSC 传感器恢复与固化记录（2026-12-22）

> 目标设备：Huawei P60 Art（MNA-AL00 / SM8475）
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 结论：SLPI remoteproc、FastRPC、hexagonrpcd 与 P60 传感器配置全部冷启动自动恢复；已读取真实加速度计样本。

## 1. 关键发现与修复

1. **SLPI 目标节点**：`/sys/firmware/devicetree/base/soc@0/remoteproc@2400000`，compatible `qcom,sm8450-slpi-pas`；使用 `/root/p60displaytry/p60slpiovl.ko` 启用节点并指定 `qcom/sm8450/slpi.mdt`。
2. **FastRPC 缺失**：内核配置已有 `CONFIG_QCOM_FASTRPC=m`，但设备上没有 `fastrpc.ko`。从 O 盘隔离构建树离线编译 `drivers/misc/fastrpc.ko`（内核内建依赖 `qcom_scm` / `rpmsg`；vermagic 匹配）并加载后生成 `/dev/fastrpc-adsp` 与 `/dev/fastrpc-sdsp`。
3. **SLPI 需要 AP 侧文件服务**：SLPI 的传感器配置通过 FastRPC/hexagonfs 向 AP 请求，必须由 `hexagonrpcd` 提供 `/vendor/etc/sensors/config`、`/odm/etc/sensors/config`、`/mnt/vendor/persist/sensors/registry`、`/vendor/etc/sensors/sns_reg_config`、`/sys/devices/soc0`。
4. **P60 设备配置来自 ODM 分区**：从 `H:\ohp60\work\full_backup_20261128\super.img` 的 LP 分区表中定位 `odm`（sector 15400960，1261568 sectors ≈616MB），用 `fsck.erofs` 提取；P60 设备专用传感器配置位于 `/etc/sensors/config/cape_*.json` 和 `/etc/sensors/config/sns_*.json`（SM8475 = cape）。
5. **socinfo 修正**：P60 使用 `hw_platform=QRD`、`soc_id=540`（SM8475_2）；此前写成 552 会导致 `cape_lsm6dso_0_config.json` / `cape_icm206xx_0_config.json` 不匹配。
6. **动态传感器配置问题**：`cape_dynamic_sensors.json` 会要求加载 `sns_lsm6dso_normal.so` / `sns_icm206xx_normal.so` / `sns_sh3201_normal.so`，但 P60 的 vendor/ODM 镜像中没有这些动态库；排除该文件后，SLPI 固件内置的 `lsm6dso` 静态驱动正常注册传感器。
7. **hexagonrpcd 写支持**：使用 Fimeg fork（含 registry 写支持、`sns_reg_version` 映射、延迟 truncate），并补充 `temp.json` 与 `/odm/etc/sensors/config` 映射；用 Zig 0.13 交叉编译为静态 aarch64 musl 程序，不依赖设备 `libc` 动态库版本或 `/tmp` 中的 musl loader。

## 2. 固化文件

设备持久化目录：

- `/opt/p60slpi/bin/hexagonrpcd`：静态 aarch64，SHA-256 `fd40c52205b7565d970468ca2900dc340d9b89bbaa4bfabee3110e7b3d6febf9`
- `/opt/p60slpi/modules/fastrpc.ko`：SHA-256 `3cccc30ea9977cc322fe47fd9b40db52724254935e7773373ad10f8753b904ac`
- `/opt/p60slpi/modules/p60slpiovl.ko`：SHA-256 `c1b3367d39308f9120796b14e6f2b6409e05c3c73bbf9022864b83cb8f4b6b56`
- `/opt/p60sensors/`：97 个文件
  - `sensors/config/`：62 个 vendor `waipio_*` / `sns_*` / `qsh_camera.json` 配置
  - `sensors/odm_config/`：20 个 ODM `cape_*` / `sns_*` 配置（已排除 `cape_dynamic_sensors.json`）
  - `sensors/registry/`：预置 `sns_reg_version`、`temp.json`、`sns_reg_ctrl`、`file1`、`file2`、`sns_reg_config`
  - `sensors/sns_reg_config` / `sensors/sns_reg.conf`
  - `socinfo/`：`hw_platform=QRD`、`soc_id=540`、`board_name=MNA_AL00_VD`、revision/platform 条目
- `/usr/local/sbin/p60-slpi-up.sh`：SHA-256 `6fa9778f4c9edef86a0ac4ffbced77ba1422e7fd4fdd98442446974bb60fecf0`
- `/etc/systemd/system/p60-slpi-up.service`：SHA-256 `785bc3f7edf2e2a803acf87062f2ce5fa440d35fea202875afba0cb2db5770d4`

`p60-slpi-up.service` 关键配置：

```ini
After=local-fs.target p60-power-adc.service p60-audio-up.service
Wants=p60-power-adc.service p60-audio-up.service
Before=multi-user.target
Type=simple
ExecStart=/usr/local/sbin/p60-slpi-up.sh
Restart=on-failure
RestartSec=3
```

启动脚本逻辑：等待 ADSP remoteproc0 running → `insmod p60slpiovl.ko` → 等待 remoteproc1 running → `insmod fastrpc.ko` → 等待 `/dev/fastrpc-sdsp` → `exec hexagonrpcd -f /dev/fastrpc-sdsp -d sdsp -s -R /opt/p60sensors`。

## 3. 冷启动验收

冷启动 boot ID：`9412078a-071a-4e21-8a99-765628ce2fdc`

服务状态：

```text
p60-usb-phy.service     active
p60-usb-gadget.service  active
p60-wifi.service        active
p60-audio-up.service    active
p60-bt-up.service       active
p60-power-adc.service   active
p60-slpi-up.service     active
```

SLPI / FastRPC：

- `/sys/class/remoteproc/remoteproc1/state = running`
- `/dev/fastrpc-adsp`、`/dev/fastrpc-sdsp` 存在
- `hexagonrpcd` 进程运行于 `/opt/p60slpi/bin/hexagonrpcd ... -R /opt/p60sensors`
- dmesg：`remoteproc1: remote processor slpi is now up`

SSC 传感器枚举（QRTR service 0x190 / node 9 port 0x10）：

```text
accel       name=acc_s001_004        available=True
gyro        name=gyro_s001_004       available=True
ambient_light name=als_s001_003      available=True
proximity   name=ps_s001_003         available=True
mag         name=mag_s002_001        available=True
motion_detect name=lsm6dso           available=True
sensor_temperature name=s001_004     available=True
```

真实加速度流（10 Hz 请求，连续样本）：

```text
ATTR accel acc_s001_004 True 27
ACK txn 3 client 0
SAMPLE values=0.074178,0.334995,8.652447 status=0x0 ts=1974953757
SAMPLE values=0.090927,0.380459,9.846465 status=0x0 ts=1975680093
...
SAMPLE values=0.090927,0.387637,9.858429 status=0x3 ts=1996774554
```

静止时 Z 轴约 `9.85 m/s²`（约 1g），X/Y 接近 0；证明是真实 LSM6DSO 加速度传感器数据而非虚拟占位。

其他状态：

- `/dev/fb0` 存在，`/dev/dri` 不存在，未加载 DRM/AUX
- USB UDC `a600000.usb` 仍 `configured`
- 声卡 `0 [SM8450HDK]` 仍存在
- `hci0` 仍存在

## 4. 回退方式

```sh
systemctl disable --now p60-slpi-up.service
rm -f /etc/systemd/system/p60-slpi-up.service
rm -f /usr/local/sbin/p60-slpi-up.sh
# 保留 /opt/p60sensors 与 /opt/p60slpi 作为离线产物，或按需删除
systemctl daemon-reload
# 重启清除 live overlay 和 p60slpiovl/fastrpc 模块
```

## 5. 边界

- 已验证 SLPI 启动、FastRPC、hexagonrpcd 与 `accel` 真实数据；`gyro`、ALS、proximity、mag 等已枚举且 `available=True`，但本轮只对 accel 做了样本流验证。
- 本方案未调整内核 DT 静态节点，仅运行时 overlay；不刷写任何启动分区。
- 设备根分区曾因 systemd journal 占满写失败，已通过 `journalctl --vacuum-size=10M` 释放约 184MB；当前根分区约剩 65MB。
