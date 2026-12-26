# P60 Art 2026-12-26 夜：CAMSS/IMX858 相机主摄打通 + 录音修复 + 底部扬声器定位

> 设备：P60 Art（MNA-AL00A / SM8475），Arch Linux ARM aarch64，7.3.11 主线内核（当前运行 `7.3.11 #28`，带相机 DT/overlay 的构建），Denial Mobile 0.7.12
> 仓库交付目录：`ubuntu/camera-20261226/`、`ubuntu/audio-7311-20261226/`、`ubuntu/p60-audio-up.sh`、`ubuntu/p60-audio-mix-ioctl.py`
> 工作/备份文件（非 C 盘）：`O:\agent-tmp\p60-art-mainline`（本仓库）、`O:\agent-tmp\p60-fixes-20261226`（诊断脚本、抓图、旧模块备份、cache 分区备份）

## 1. 相机首颗模组 IMX858：已可完整出图（主线 CAMSS + IMX858）

### 1.1 已打通链路
- 传感器：Sony IMX858，I2C `1-001a`（重启枚举后为 `3-001a`），CCI0 master1，MCLK3（实际 19.2 MHz）。
- 供电：ET5907 相机 PMIC（`et5907-regulator.ko`，I2C `1-0035`，RESET GPIO73，LDO2/4/5，VIN5 来自 PMR735A S3E 2.2 V）。
- MIPI：**2-trio C-PHY** → `msm_csiphy2` → `msm_csid0` → `msm_vfe0_rdi0` → `/dev/video0`。
- 格式：`SBGGR10_1X10` / `3648x2736`，RAW10，MIPI 行长 4560 B，完整帧 12,476,160 B，约 30 fps。
- 传感器输出 `link_frequencies = <1234290000>`（V4L2 link_freq 是 trio symbol rate 的一半）。

### 1.2 根因：CSIPHY 2.1.3 C-PHY delta 表选错档（之前一切“链路脏”的源头）
- Qualcomm CSIPHY 2.1.3 的 C-PHY delta 表按 **每 trio 带宽（bit/s）** 索引：`required = symbol_rate × 2.28 = 2 × link_freq × 2.28`。
- 旧调试代码强行写 `cphy_delta_idx=12`（3.876 G），与实际 `link_freq=1234290000` 需要的 `1234290000 × 2 × 228 / 100 = 5.628 Gbps` 不符；导致几乎全部 packet 校验失败（RX 状态含 bit29 `CCIF_VIOLATION`、unbounded frame、SOT/EOT/PH_CRC、lane FIFO overflow，仅约 2k pkts/s）。
- 修正为自动选档：`required = div_u64((u64)link_freq * 2 * 228, 100)`，在降序 `cphy_delta_table` 里选第一个 `required <= rate` 的档；5.628 G → idx16（5.700 G）。
- 扫描验证：idx13 失败；idx14–idx25 均干净；idx16 可稳定收完整帧。生产代码已删除所有 `cphy_delta_idx/settle/trio_mask/delta_mask/exit_style` 等调试 module_param。

### 1.3 CSID680 修复
- RAW10 VC0 C-PHY 的 `CSI2_RX_CAPTURE_CTRL` 正确值为 `0x02b002b5`（`LONG_PKT_EN | dt<<4 | vc<<10 | CPHY_PKT_EN | dt<<20 | vc<<26`）。
- 上游宏 `CSI2_RX_CAPTURE_CTRL_CPHY_PKT_DT` 在本树中写反为 `GENMASK(20,25)`，已改为 `GENMASK(25,20)`。
- `RDI_CFG1` 默认只保留 timestamp/byte counter/packing 位（`0x8015`），不再打开未配置的 DROP/CROP 使能；RDI decode 使用 `PAYLOAD_ONLY` + `RDI_CFG1_PACKING_MIPI`。
- **RUP 归属修复**：采用上游提交 `cb036f0b44cb`（“media: qcom: camss: Issue stream-on REG_UPDATE from CSID”）思路——`csid_configure_stream()` 在 RX 配置完成后调用 `csid_reg_update()`，VFE 侧通过 `vfe_upstream_csid_has_reg_update()` 跳过过早的 stream-on reg_update。

### 1.4 VFE680 修复
- RDI0 使用 write-master WM24（`RDI_WM=24`）。
- line-based 模式：`en_cfg=1`，`cfg0=(height<<16)|(stride>>4)`，`cfg1=0`，`cfg2=stride`，`fincr=stride*height`，packer=0，prefetch=1/max=0xffffffff，完整 32-bit IOVA 地址。
- 已验证不需要 MIPI_RAW bit16，不做全局 reset；VFE top/RDI 配置与下游参考实现一致。

### 1.5 IMX858 驱动与验证
- 使用从原机固件提取的 3648x2736 RAW10 模式寄存器表；上电时序/复位 GPIO93 稳定工作（日志 `imx858 3-001a: power_on done: inclk=19200000 reset_logical=0 reset_raw=1`）。
- 曝光/增益是 2-control cluster（`exposure` 8..6252 为主控，`analogue_gain` 0..978）；必须用 `VIDIOC_S_EXT_CTRLS` 同时下发；`imx858_set_ctrl` 仅在 `pm_runtime_get_if_in_use()` 时写寄存器，流式采集期间 runtime PM 保持 active 才生效。
- 实测传感器暗电平约 **64**（不是 16），MIPI RAW10 解包必须是 `(byte[k] << 2) | ((byte[4] >> (2*k)) & 3)`（高 8 位在前 4 字节，低 2 位在第 5 字节）。
- 完整帧验证：`DQBUF` 12,476,160 B；VFE violation 计数 0；RX 状态 `0x00400037`（干净）；满速约 122,832 pkts/1.2 s。
- 最终截图：`snap9f.png`（闪光灯，锐利、有颜色）、`snap5.png`（无闪光暗帧）、`final_snap.png`（2026-12-26 23:46 复测，242,083 B）；均在 `O:\agent-tmp\p60-fixes-20261226`（仓库 `.gitignore` 排除 png/raw）。
- 说明：`imx858.c` 仍保留一些默认关闭的调试 module_param 与大模式表，不影响生产抓帧；后续可清理。

### 1.6 用户态相机程序（已安装到设备）
- `/usr/local/bin/p60-camera`：GTK3 查看器 + 拍照工具（`--snapshot <path>` 可无界面抓图）。
  - 4×4 BGGR 合并 → 912×684 预览；AWB、黑电平 64、gamma 0.75、自动曝光（曝光行优先、增益兜底）；
  - “拍照”保存 PNG 到 Pictures；`闪光灯` 切换 `/sys/class/leds/white:flash-0|1/brightness`（100/0）；退出时关灯。
  - 需要以用户 `p60` 在 Wayland 会话运行：`XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-1 GDK_BACKEND=wayland p60-camera`。
- `/usr/share/applications/p60-camera.desktop`：桌面启动器 “P60 Camera”（已安装，admin 桌面应用列表可见）。
- `/usr/local/sbin/p60-camera-up.sh`：配置 media0 链路 `imx858 -> msm_csiphy2 -> msm_csid0 -> msm_vfe0_rdi0` 及全 pad 格式 `SBGGR10_1X10/3648x2736`。
- `/usr/local/bin/p60-rawgrab`：抓原始帧的辅助程序（源码 `rawgrab.c`）。

### 1.7 持久化与冷启动验证
- `/lib/modules/7.3.11/extra/camera/`：
  - `qcom-camss.ko`：7,495,224 B，md5 `f52a9f1beaa53e74394c17aa3472775b`（生产清理版）；
  - `imx858.ko`：467,640 B，md5 `6808a95aa16abe83a7a01b3b9470b772`；
  - `et5907-regulator.ko`：md5 `02306c002d5ec55fe869e90d212d7c74`。
- `/etc/modules-load.d/p60-camera.conf`：`et5907-regulator` / `imx858` / `qcom-camss`。
- 原 `/etc/modprobe.d/p60cam-blacklist.conf`（会 blacklist et5907_regulator/imx858）已移至 `/root/p60-boot-backup/p60cam-blacklist.conf.pre29`。
- 回退备份：`/root/p60-boot-backup/qcom-camss.ko.pre29clean`、`imx858.ko.pre29` 等。
- 重启后自动加载 ET5907 + IMX858 + CAMSS，`imx858 1-001a/3-001a` 绑定，`p60-camera --snapshot` 可直接抓图；已复测通过。
- DTB 需包含 P60 相机节点（本仓库 `ubuntu/camera-20261226/kernel/sm8475-huawei-p60.dts`）；新增节点全部使用高位显式 phandle，`phcmp2.py` 对 base `Image_7311_final` 验证 `mismatches 0`，不破坏厂商 overlay 兼容。

### 1.8 相机尚未完成部分（诚实说明）
- 目前只打通 **IMX858 这一颗模组**（DT 注释为超广角 c918dyb，实际走 CCI0 m1/CSIPHY2）。
- 其余摄像头（IMX888 主摄、OV64B 长焦、IMX688 前摄等）尚未移植驱动/DT/上电时序；对焦马达、EEPROM、闪光灯校准也未接。
- 原厂 3A/降噪/锐化/HDR 等算法尚未移植；当前用户态只是简单 AWB/AE/gamma 的 raw 出图，不是原厂画质。
- 因此“相机”在“能出图”层面已打通，但“完整多摄 + 原厂算法”仍需后续工作。

## 2. 录音“声音小、杂音重”：已修复并验证双声道

### 2.1 根因
1. **DMIC 时钟分频错误**：VA macro 的 `qcom,dmic-sample-rate` 原为 `600000`（对应 DIV16，寄存器 0x84=0x0b），DMIC 几乎输出全零/极小信号；改为 `qcom,dmic-sample-rate = <2400000>`（DIV4，0x84=0x05）后信号正常。
2. **overlay / 驱动加载顺序竞态**：原脚本先 `p60vaovl` 把 codec 节点 status 置 okay，但此时 `p60vaovl2/3/4` 尚未 apply，VA macro probe 时看不到 sample-rate 和 pinctrl 属性，日志出现 `qcom,dmic-sample-rate dt entry missing`，驱动回退错误分频且 DMIC 引脚未配置。
   - 修正顺序：先 `pinctrl-lpass-lpi`、`pinctrl-sm8450-lpass-lpi`，再 `p60vaovl2`（2.4 MHz）→ `p60vaovl3`（LPI pinctrl states）→ `p60vaovl4`（动态补 pinctrl-names/pinctrl-0），然后 `snd-soc-lpass-macro-common`、`snd-soc-lpass-va-macro`，最后才 `p60vaovl`。
3. **DMIC 引脚被手工 pinmux 抢占**：启动脚本末尾原先把 gpio6–9 也写进 `pinmux-select`，覆盖了 VA macro pinctrl 配置；已移除，只保留 I2S2 的 gpio10/11/15/16。DMIC 引脚由 pinctrl state 负责（debugfs gpiochip8 确认 gpio6/8 out 1 8mA、gpio7/9 in 1 8mA、均无 pull）。
4. **只有左声道**：`p60-audio-mix-ioctl.py` 只打开了 DEC0 / DMIC MUX0；已增加 `VA_AIF1_CAP Mixer DEC1` 与 `VA DMIC MUX1 = DMIC1`，恢复立体声采集。

### 2.2 验证结果（重启后）
- `p60vaovl2.ko` 已替换为 2.4 MHz 版本（233,208 B，md5 `ec89378ea21210fec584f8921a31a40c`，备份 `p60vaovl2.ko.pre29`）。
- `/var/log/p60-audio-up.log`：`p60vaovl2/3/4 apply ret=0`、`p60vaovl4: pinctrl-0 set ret=0`、`VA_AIF1_CAP Mixer DEC1 new=[1]`、`VA DMIC MUX1 new=[2] (DMIC1)`、`SENARY_MI2S_RX Audio Mixer MultiMedia1 old=[1,0] new=[1,0]`、`success: card= 0 [SM8450HDK]`。
- 1 kHz 扬声器回采 WAV：双声道均检测到主峰（左 `rms=251.5 / mag1k=369`；右声道同样非零），确认不再单声道/全零。
- 仍待用户用真实人声复测“声音小/杂音重”的主观改善；当前修复的是硬件时钟/分频/引脚/路由层面的根因，若仍偏小可继续调 DMIC 增益（VA macro 增益控制在 ALSA 中）。

### 2.3 持久化文件
- `/usr/local/sbin/p60-audio-up.sh`（md5 `83d43d8a949b4e721dbafdbe96797e7c`，备份 `/root/p60-boot-backup/p60-audio-up.sh.pre29`）。
- `/usr/local/sbin/p60-audio-mix-ioctl.py`（md5 `3307c4a7c99ca3f258b5cfbea0d82dbf`）。
- `/opt/p60snd/7.3.11/p60vaovl2.ko`（2.4 MHz 版）。
- 仓库同步：`ubuntu/p60-audio-up.sh`、`ubuntu/audio-7311-20261226/p60-audio-up.sh`、`ubuntu/p60-audio-mix-ioctl.py`、`ubuntu/audio-7311-20261226/p60vaovl2.dts`、`ubuntu/audio-7311-20261226/p60vaovl2.ko`。

## 3. 底部扬声器没有声音：已定位根因，尚未实现

### 3.1 根因（来自原机固件 DTBO 与 I2C 探测）
- 原机 P60 Art 是**双 Smart PA**：TFA9874 + AW88261，两颗芯片共用 I2C 地址 `0x34`，复位 GPIO178、IRQ GPIO187（原厂 DTBO fragments 82–87 配置了 dual smartpakit）。
- 当前主线只加载了 `snd-soc-tfa9872.ko`（驱动 TFA9874，chip revision `0x0c74`），内核/DT 中没有 `CONFIG_SND_SOC_AW88261` 或双 PA 复位复用方案；AW88261（chip id `0x2113`）未被驱动/上电，因此底部扬声器无声。
- 顶部扬声器由 TFA9874 驱动正常；底部是第二颗 PA（AW88261）通道。
- 另：`p60vaovl2.dts` 的 `vdd-micb-supply = <0x107>` 解析为 `vreg_bob` ~3.03 V，是否应为 1.8 V 尚未确认（与底部扬声器无直接关系，仅记录）。

### 3.2 后续实现方向
- 在 P60 专用双 PA 驱动/overlay 中按原厂时序分别复位两颗 PA（共享地址的芯片需要 reset/mux 分别使能），并给 AW88261 添加 I2C 驱动/DT 节点与 DAIs。
- 在音频拓扑/路由中增加底部 PA 的 DAPM 路径与第二路 MI2S/TDM 或双 PA 级联；验证时可用 `i2cdetect`/寄存器读取分别确认两颗芯片。
- 当前仅完成诊断，未改代码；用户可先使用顶部扬声器。

## 4. 待办清单
1. 底部扬声器：双 Smart PA（TFA9874 + AW88261）驱动/复位/路由实现。
2. 相机其余传感器（IMX888/OV64B/IMX688）、对焦马达/EEPROM、原厂 3A/tuning 移植。
3. 用户复测录音真实人声质量；必要时调 DMIC 增益并确认 `vdd-micb-supply` 电压。
4. 清理 `imx858.c` 调试参数与旧模式表（可选）。
5. GPS 室外真实定位；蓝牙对外射频排查。

## 5. 磁盘与备份说明
- 所有构建/源码/模块/脚本/诊断文件都在 **O 盘**：`O:\agent-tmp\p60-art-mainline`、`O:\agent-tmp\p60-fixes-20261226`；WSL 内核树在 `p60build` 发行版（`/root/linux-7.3.11-p60`，非 C 盘虚拟盘）。
- 设备根分区持久化：模块在 `/lib/modules/7.3.11/extra/camera/` 与 `/opt/p60snd/7.3.11/`，脚本在 `/usr/local/sbin/`、`/usr/local/bin/`，启动项在 `/etc/modules-load.d/p60-camera.conf`，桌面项在 `/usr/share/applications/p60-camera.desktop`。
- 设备关键备份：`/root/p60-boot-backup/`（旧模块与旧脚本）；cache 分区镜像备份在 O 盘 `O:\agent-tmp\p60-fixes-20261226\cache23\part8_orig.img` / `part8_new.img`。
- 未向 C 盘写入构建产物或大文件。
