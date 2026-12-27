# P60 Art 一次打通：音频播放 + BlueZ 配对环境 + SLPI 传感器验证（2026-12-22）

> 设备：Huawei P60 Art（MNA-AL00A / SM8475）
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty #27`（未换内核、未刷写启动分区）
> 最终冷启动 boot ID：`e5d1dcab-d0c1-4901-a8a6-34aee3536a4d`
> 结果：✅ 扬声器播放输出（1 kHz 实音回采）✅ BlueZ 用户态就绪并扫描真实设备 ✅ gyro / ALS / mag 真实样本（accel 原有；proximity 为 on-change，静止无事件）

## 1. 音频播放输出（TFA9874 + Senary MI2S）

### 硬件结论
- P60 扬声器不是 WSA883x/WSA 路径。I2C-0 地址 `0x34` 有 **NXP TFA9874**（读回 revision `0x0c74`）。
- 数字音频走 LPASS **Senary MI2S / LPI I2S2**：LPI GPIO10 (SCK)、GPIO11 (WS)、GPIO15 (SD0)、GPIO16 (SD1)。
- 实际有效数据线是 **SD1（GPIO16）**；SD0 无声音。
- 输出格式：**48 kHz / S32_LE / 2ch**，BCLK 3,072,000 Hz（DSP/BE 侧 MFC 将 FE S16_LE 转成 32-bit I2S 槽）。
- DSP 接口按 WSA LPAIF 的 primary I2S 处理：`LPAIF_INTF_TYPE_WSA` + `I2S_INTF_TYPE_PRIMARY`（不是独立的 Senary I2S 类型）。

### 根因与修复
1. **Senary MI2S DAI 缺失**：主线 `q6dsp-lpass-ports.c` 无 Senary DAI，`q6apm-lpass-dais` 也没有时钟控制。
   - 增加 `SENARY_MI2S_RX=147` / `SENARY_MI2S_TX=148`，并加入 DAI 列表与 `q6i2s_ops`。
   - `APM_PORT_MAX` 127 → 149，覆盖新 DAI 索引。
2. **`audioreach_i2s_set_media_format` 未发送 `lpaif_type`**：本地 6.17 源码少了 `intf_cfg->cfg.lpaif_type = module->hw_interface_type;`，导致 WSA LPAIF 配置未下发；已补齐并重编 `snd-q6apm.ko`。
3. **MI2S BCLK 未开**：TFA9874 无时钟，PLL 不锁（寄存器 0x11 无 PLLS/CLKS）。
   - 移植 MI2S 时钟控制：`q6apm-lpass-dais` 从 DT child 获取 `bclk`/`mclk`，`q6i2s_set_sysclk` 设置并 enable。
   - 覆盖层在 `bedais` 下新增 `dai@93 { reg=<0x93>; clocks=<0xaf 0x0e 0x01>; clock-names="bclk"; }`（q6prmcc phandle=0xaf，`LPASS_CLK_ID_SEN_MI2S_IBIT=14`，`LPASS_CLK_ATTRIBUTE_COUPLE_NO=1`）。
   - 机器驱动 `sc8280xp_snd_hw_params` 对 SENARY 设置 `SND_SOC_DAIFMT_BP_FP`、MCLK/BCLK sysclk（48k*2*32=3,072,000）。
4. **BE 格式被 FE 的 S16_LE 保留**：`snd_mask_set_format()` 只置位不清理 mask；对 SENARY 分支先 `memset(fmt,0,...)` 再置 `S32_LE`，BCLK 才从 1,536,000 变为 3,072,000。
5. **拓扑图**：在 `SM8450-HDK.m4` 增加 `device147` Senary MI2S 图，使用 `subgraph-device-i2s-mfc-playback.m4`、`S32_LE`、WSA/PRIMARY、**SD1**、48 kHz 2ch；生成 `SM8450-HDK-tplg.bin`（含 MFC + I2S Sink）。
6. **TFA9874 驱动**：
   - `tfa9872.c` 增加 `SNDRV_PCM_FMTBIT_S32_LE`。
   - 为 revision `0x0c74` 内置 P60 ODM 的 `INIT_CHIP + POWER_ON_L` 寄存器序列（TDM 32-bit、增益/boost/class-D/中断、`0x70=0x87f0` 等）。
   - 驱动 probe 后寄存器与厂商配置一致；DAPM 播放时 `PWRUP/AMPE` 自动上电。
7. **新声卡覆盖层 `p60audioout.ko`**：
   - 在 `i2c@994000` 创建 `nxp,tfa9874@34`（自动触发 `snd_soc_tfa9872` probe）。
   - 在根节点创建 `p60-snd`：保留 VA DMIC capture DAI link，新增 `Senary MI2S Playback` link（CPU `<0x50002002 0x93>`，codec TFA9874）。
   - 在 `bedais` 下新增 `dai@93` 时钟节点。
   - `p60-audio-up.sh` 现在先加载 `snd-soc-tfa9872.ko`，再加载 `p60audioout.ko`；并设置 LPI GPIO10/11/15/16 为 `i2s2_clk/i2s2_ws/i2s2_data/i2s2_data`。

### 验收证据
- 启动后 7 个既有服务 + `bluetooth.service` 全部 active；`/dev/fb0` 存在，`/dev/dri` 不存在，无 DRM/AUX 模块。
- `/proc/asound/cards`：`0 [SM8450HDK]`；`hw:0,0` 48 kHz S16_LE playback。
- 播放 2 s 1 kHz 正弦：`PLAYED_FRAMES 96000 ELAPSED 1.853`，`SET_PARAMS_RC 0`。
- 同时 VA DMIC capture（`hw:0,2`）144000 帧，频谱在 **1000 Hz 处主峰 139.4**（底噪约 1.6），证明扬声器实际发声；仅 capture 时也输出非零 PCM。
- 已知小问题：`DRAIN_RC -5`（drain 返回 -EIO），但 96000 帧均已写出、声音正常；`DROP/CLOSE` 返回 0。

### 设备落盘与校验
- `/opt/p60snd/snd-soc-tfa9872.ko`：SHA-256 `c1840d9245a7aba82a7e62799fd1091ebe39c2e2d41c907450217b69e10aefb2`
- `/opt/p60snd/p60audioout.ko`：SHA-256 `3b105f2c3166ac72e3cf0b7a5eac398f7f7ffdf66f88c70c36262c83eb40d45d`
- `/opt/p60audio/modules/q6apm-lpass-dais.ko`：SHA-256 `26703633a053bd7d9205b7e5afa0778ed389a792866cbaaeb23eee9001e0f7db`
- `/opt/p60audio/modules/snd-q6apm.ko`：SHA-256 `e46e29e29e7423cbe90827b8e07d9e9215ea02afe9720813b5d0bae648b88bdf`
- `/opt/p60audio/modules/snd-q6dsp-common.ko`：SHA-256 `09530874c2ab6ae574d45d6c4ba24a594460cac9fb8bc32abbf9a44d68806e8e`
- `/opt/p60snd/modules/snd-soc-sc8280xp.ko`：SHA-256 `f523a2f61b182390a486ec521c29edac6d02b14001064bf1d0afdafbd6a950cb`
- `/usr/lib/firmware/updates/qcom/sm8450/SM8450-HDK-tplg.bin`：SHA-256 `3270e4ec2b706861435836ae85a2c462b260bdd5b72cc59e0740e17841ce115a`
- `/usr/local/sbin/p60-audio-up.sh`：SHA-256 `b6f6d721526b9e840a9c33a0b261ce4a1f42706248a7d3a22a8bd7478a87e89e`
- 回退备份：`/opt/p60audio/backup/snd-q6apm.ko.pre-tfa`、`/opt/p60audio/modules/{q6apm-lpass-dais,snd-q6dsp-common}.ko.pre-tfa`、`/opt/p60snd/modules/snd-soc-sc8280xp.ko.pre-tfa`、`/opt/p60snd/backup/SM8450-HDK-tplg.bin.pre-tfa`、`/opt/p60audio/backup/p60-audio-up.sh.pre-tfa`（旧 `p60cardovl110.ko` 仍在 `/opt/p60snd/`，未删除）。
- 内核补丁与产物在仓库：`ubuntu/p60-senary-mi2s-tfa9874.patch`、`ubuntu/p60audioout.dts`、`ubuntu/p60-topology-senary.patch`、`drivers/audio/topology/SM8450-HDK-tplg.bin`、`drivers/audio/modules/`、`ubuntu/p60audio-*.py`。

## 2. 蓝牙 BlueZ 用户态

- 设备原无 BlueZ；`apt-get` 因依赖版本（`libelf1t64` 0.190-1.1ubuntu0.2）无法直接解析。改为从 Ubuntu Ports 镜像离线取包手工安装：
  - `bluez 5.72-0ubuntu5`
  - `libasound2t64 1.2.11-1build2`
  - `libasound2-data 1.2.11-1build2`
  - `libdw1t64 0.190-1.1ubuntu0.2`
  - 离线 deb 保存在 `O:\agent-tmp\p60-bt-persist\debs\`
- `bluetooth.service` 已 **enabled + active**，重启后仍自启。
- `bluetoothctl show`：`Controller 02:60:00:00:00:01 (public)`，`Powered: yes`，`Pairable` 可设置；mgmt interface 1.23 initialized。
- 真实扫描验证（`bluetoothctl --timeout 12 scan on`）发现 4 个设备：
  - `D8:E2:3F:24:01:BB U-RFR01BA`
  - `4F:0E:6E:A3:90:D4`
  - `65:A3:BC:9E:2E:E5`
  - `72:51:04:FB:E4:E3`
- 未对未知近场设备执行 `pair/connect`（避免打扰陌生设备）；BlueZ 用户态、adapter、扫描链路已就绪，只差指定一台真实设备进行配对/连接验收。
- 内核侧 raw HCI 初始化仍由原 `p60-bt-up.service` 完成（QCA 固件、hci0）。

## 3. SLPI / SSC 传感器

- 保留原有 SLPI remoteproc + FastRPC + hexagonrpcd 固化；新增/下发辅助工具：
  - `/opt/p60slpi/tools/p60-ssc-probe.py`、`p60-ssc-discover.py`、`p60-ssc-read.py`、`p60-ssc-read-any.py`、`p60-ssc-attrs.py`
  - 仓库 `ubuntu/` 同步：`p60-ssc-read-any.py`、`p60-ssc-attrs.py`
- 注意：SLPI 冷启动后传感器服务需要几十秒初始化；过早查询会得到 `sns_result=5` 或 UID_COUNT=0，等待约 1 分钟后即恢复。不要在 FastRPC 活跃时 `systemctl restart p60-slpi-up`，会造成设备异常重启（本轮复现一次，随后冷启动恢复）。
- 实测（当前冷启动 boot `e5d1dcab...`）：
  - `accel`：`acc_s001_004`，`available=True`，S16/SSC 样本约 `0.08, 0.38, 9.85 m/s²`（Z≈1g）。
  - `gyro`：`gyro_s001_004`，51 个样本，静止约 `-0.006, 0.002, -0.001 rad/s`（启动段有变化）。
  - `ambient_light`：`als_s001_003`，19 个样本，7 通道值如 `168, 4000, 2, 388, 384, 220, 940`（随环境变化）。
  - `mag`：`mag_s002_001`，19 个样本，约 `-150.4, -110.4, -28.8`（真实三轴变化）。
  - `proximity`：`ps_s001_003`，`available=True`，支持速率 `[1,2,5,10,20]`；流请求无错误但静止状态 0 个样本（on-change 特性，需要遮挡/接近变化才有事件）。
- 结论：四类目标中 gyro / ALS / mag 已拿到真实样本；proximity 已确认可用与流可接受，尚未做物理遮挡触发样本。

## 4. 清理与回退

- 设备 `/tmp` 中测试脚本和日志已清理；`journalctl --vacuum-size=10M`；当前根分区约 64MB 空闲。
- 所有新音频服务/模块均在 `/opt` 持久化，不依赖 `/tmp`；未修改 `/lib/modules.off`、`/etc/modprobe.d/p60-nodrm.conf`，无 DRM 加载。
- 若需回退音频改动：恢复上述 `.pre-tfa` 备份并重启（旧拓扑与旧 `p60cardovl110.ko` 仍在设备上，旧版 `p60-audio-up.sh.pre-tfa` 指向旧链路）。

## 5. 下一阶段建议

1. **触控边缘/全屏坐标**（当前仍只有中央 1:1 有效区，优先级最高）。
2. **蓝牙真实配对/连接**（指定一台可信设备后完成 pair/connect 与 profile 验证）。
3. **SLPI proximity 遮挡触发采样 / 传感器持续采样稳定性**（需要现场遮挡或传感器触发场景）。
4. **GPU / DRM 显示栈**（高价值高风险，需单独可回退启动/DT 实验，避免冻结当前 simplefb）。
5. 其他：LED/振动/背光盘点、USB3/Type-C role/PD/DP alt-mode；相机 CAMSS、Modem 仍为 blocked。
