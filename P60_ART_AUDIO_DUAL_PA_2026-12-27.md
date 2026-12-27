# P60 Art 2026-12-27：双 Smart PA 底部扬声器修复（两颗 TFA9874）+ 录音复核

> 设备：P60 Art（MNA-AL00A / SM8475），Arch Linux ARM aarch64，7.3.11 #28 Denial Mobile
> 关联文档：`P60_ART_CAMERA_AUDIO_2026-12-26.md`
> 工作目录：`O:\agent-tmp\p60-fixes-20261226`、`O:\agent-tmp\audiotask`

## 1. 结论更正：底部 PA 是第二颗 TFA9874 @ i2c-1 0x35，不是 AW88261

前次文档依据 stock DTBO fragment 87 认为“TFA9874 + AW88261 共用 0x34”，本次通过实测寄存器与 I2C 扫描纠正：

- 旧运行态（芯片已被唤醒时）`i2cdetect -y -r 1` 显示总线上除 `0x34`(UU) 外还有 `0x35` 响应；`0x0e` 也响应，`0x3e` 为 USB eUSB2 repeater。冷启动时 0x35 需先经 GPIO11 复位释放才会响应（见第 6 节）。
- 直接读取 `0x35`：`reg 0x03 = 0x0c74`（TFA9874 revision）、`reg 0x00 = 0x0001`（TFA9874 SYS_CTRL0 缺省），不是 AW88261 的 `reg 0x00 = 0x2113`。
- `0x0e` 是 TFA9874 的通用地址（ADS 无关，两颗同时收到会冲突，读数与 0x35 接近但不一致）；`0x35` 是 ADS1 拉高时的第二个 TFA9874（数据手册地址表 0x34–0x37）。
- stock DTBO fragment 87 中 `smartpa@34` / `smartpa@35` 各自有 `pa_num_by_same_i2c_addr = 2` 和 `smartpa0`(TFA9874, `version_regs 0x03 -> 0x0c74`) / `smartpa1`(AW88261, `0x00 -> 0x2113`)：这是同一 I2C 地址的**候选芯片描述**（驱动读 version 匹配实际型号），不是同时挂两颗；本机两个地址都匹配 TFA9874。
- 原厂 ODM 配置也对应两颗 TFA9874：`tfa9874_0_configs.xml`（slot 0 / POWER_ON_L，CONTROL_MASK 0x01）和 `tfa9874_1_configs.xml`（slot 1 / POWER_ON_R，CONTROL_MASK 0x10）。内核树里虽然自带上游 `sound/soc/codecs/aw88261.c`，但本机无需启用。
- 复位/中断：stock DT 中 @34 TFA9874 用 TLMM GPIO178(reset)/GPIO187(IRQ)，@35 TFA9874 用 TLMM GPIO11(reset)/GPIO8(IRQ)。当前主线这些脚均未被占用（UNCLAIMED）；**冷启动时 0x35 处于复位/未唤醒状态，必须把 GPIO11 主动驱动为低（低脉冲）后才响应 I2C，高电平或不驱动时 0x35 不响应**（实测见第 6 节）；GPIO178/187/8 未改动。

## 2. 原厂 slot 配置差异（tfa9874_0 vs tfa9874_1）

`INIT_CHIP` 仅 5 个寄存器不同：

| reg | channel 0 (L/top) | channel 1 (R/bottom) |
|---|---|---|
| 0x70 DCDC_CTRL0 | 0x87f0 | 0x87e0 |
| 0x74 DCDC_CTRL4 | 0x50a8 | 0x5098 |
| 0x75 DCDC_CTRL5 | 0x9028 | 0x8d28 |
| 0x26 TDM_CFG6  | 0x0010 (SPKS=0) | 0x1001 (SPKS=1) |
| 0x27 TDM_CFG7  | 0x0001 | 0x0000 |

`POWER_ON_R` 比 `POWER_ON_L` 多一句 `0x02 mask 0x0010 <- 0x0000`（清 SYS_CTRL2 bit4）；其余增益 17 dB（0x61 mask 0x03c0=0x0100）、0x22/0x00/0x01/0x48 相同。

结论：两颗 PA 共享同一路 Senary MI2S 立体声流（S32_LE 48k 2ch）；顶部 0x34 取 slot 0（左声道），底部 0x35 取 slot 1（右声道）。当前单 codec DAI link（codec = &tfa9874@0x34）不需要改动即可让 0x35 解码右声道。

## 3. 已实施的持久化方案（最小改动，不改内核驱动/overlay）

- 新增 `/usr/local/sbin/p60-pa2-init.py`（md5 `f252dae18575d21005d6d5574dc051e8`）：
  1. 先操作 TLMM GPIO11（stock DTBO smartpa@35 的 hw_reset）：用 `gpioset --chip gpiochip0 11=0` 保持约 100 ms 后释放，唤醒冷启动后处于复位状态的 0x35 PA（见第 6 节）；
  2. 若 `/sys/bus/i2c/devices/1-0035` 不存在，向 `/sys/bus/i2c/devices/i2c-1/new_device` 写入 `tfa9874 0x35`，等待 tfa987x 驱动绑定（超时后尝试显式写 `/sys/bus/i2c/drivers/tfa987x/bind`）；
  3. 通过 `/dev/i2c-1`（I2C_SLAVE / I2C_SLAVE_FORCE）读取 rev（带重试）确认 0x0c74，写入上表 5 个寄存器与 POWER_ON_R 序列，回读校验。
  - 可重复执行（幂等）；驱动 probe 时仍会用 L 配置初始化 0x35，本脚本随后切到 R 配置。
  - 实测 PA 会随 I2S 时钟自动上电/掉电：播放中 `reg 0x00 = 0x0018`，停止后 `0x0010`；下一次播放自动恢复 0x0018，无需每次播放前写寄存器。
- `/usr/local/sbin/p60-audio-up.sh`（md5 `11e1b6f912925d45b7cb1602c010ac45`）：在声卡 SM8450HDK 就绪后调用 `python3 /usr/local/sbin/p60-pa2-init.py`，成功/失败写入 `/var/log/p60-audio-up.log`。
  - 备份：设备 `/root/p60-boot-backup/p60-audio-up.sh.pre-pa2`、`/usr/local/sbin/p60-audio-up.sh.bak_before_pa2`。
- 仓库同步（未提交 git）：`ubuntu/p60-audio-up.sh`、`ubuntu/audio-7311-20261226/p60-audio-up.sh`、`ubuntu/p60-pa2-init.py`、`ubuntu/audio-7311-20261226/p60-pa2-init.py`。
- 未改动：`snd-soc-tfa9872.ko`、`p60audioout.ko`、`p60vaovl*`、`snd-soc-sc8280xp.ko`、任何相机模块。

## 4. 验证结果（单次运行态；重启前）

测试工具（均在 O 盘 `p60-fixes-20261226/` 与设备 `/tmp`，已清理）：
- `p60-tone.py`：驱动 hw:0,0 播 S16_LE 48k 2ch 正弦，可选 left/right/both、频率、幅度、时长；
- `p60-cap.py` / `p60-recanalyze.py` / `p60-recanalyze2.py`：从 hw:0,2 采集并算 RMS/峰值/Goertzel/L-R 相关性；
- `p60i2c.py`：raw I2C 16-bit big-endian 读写。

关键数据（1 kHz、幅度 12000 S16、2s 左右）：
- 仅 0x34（top，L 配置）播放 left-only：回采 LEFT_1KHZ≈156 / RMS≈302（峰值 673）。
- 0x35 设为 R 配置后：
  - right-only（只激励底部）：LEFT_1KHZ≈485 / RMS≈951（峰值 2318）；
  - left-only（只激励顶部）：LEFT_1KHZ≈156 / RMS≈302；
  - both：LEFT_1KHZ≈377 / RMS≈737（两扬声器声波在麦克风处部分相位抵消，故低于 right-only）。
- 重复播放（模拟冷启动：删除 1-0035 → 运行 p60-pa2-init.py → 连续两次 right-only，不在播放前写寄存器）：两次均测得 1kHz≈474 / 502，RMS≈922/984，证明 0x35 在每次流开始时自动上电并输出右声道。
- 寄存器回读：`0x35: rev=0x0c74, 0x26=0x1001, 0x27=0x0000, 0x70=0x87e0, 0x74=0x5098, 0x75=0x8d28, 0x61=0x013c`；播放中 `0x00=0x0018`，停止后 `0x00=0x0010`。
- 顶部扬声器路径、VA 录音路径未改动；声卡仍为 `SM8450HDK`，PCM 设备不变。

## 5. 录音复核与采集增益（已应用 +18 dB）

### 5.1 2.4 MHz 修复后的录音质量（0 dB 时）

- 5 s 无播放底噪：L RMS=3.06 / R RMS=3.07（≈ -80 dBFS），峰值 44，无 >250 尖峰；L/R 相关 0.9927、diff_rms=0.37（两路是同一 DMIC 时钟/数据 pin 对上的 L/R 通道，非完全相同）。
- 1 kHz 回采（amp=8000）：RMS≈485/492，Goertzel@1k≈244，谐波 2k≈15、3k≈30（-23 dB）、4k≈10；L/R 相关 0.998。
- 频率扫描（amp=8000，Goertzel 峰值）：300 Hz=10.6、500=67、1k=244、2k=172、4k=934、6k=1198 —— 低频滚降来自扬声器/腔体与 150 Hz HPF，不是录音故障。
- 结论：底噪本身很干净，之前“杂音重”主因已由 2.4 MHz 修复解决；录音“声音小”是链路数字增益为 0 dB（stock `mixer_paths.xml` 同样是 `VA_DEC0 Volume=84`，但 stock 的 ACDB/SmartPA DSP 处理链会在后面补偿，主线绕过了这些处理）。

### 5.2 VA_DEC0/DEC1 Volume 采集增益实测与持久化

- 控件：`VA_DEC0 Volume` / `VA_DEC1 Volume`（`snd-soc-lpass-va-macro.c`，写 `CDC_VA_TX0_TX_VOL_CTL=0x40C` / `CDC_VA_TX1_TX_VOL_CTL=0x48C`，signed 8-bit dB：raw 84 = 0 dB，1 LSB = 1 dB，范围 -84..+40 dB；`amixer/ioctl raw = dB + 84`）。
- 实测（1 kHz 回采 amp=2000，两声道 RMS）：

| raw | dB | reg 0x40c/0x48c | 回采 RMS |
|---|---|---|---|
| 84 | 0 | 0x00 | 138.8 |
| 92 | +8 | 0x08 | 343.9 |
| 100 | +16 | 0x10 | 853.8 |
| 108 | +24 | 0x18 | 2114.0 |
| 114 | +30 | 0x1e | 4180.9 |

  每 +8 dB 回采约 ×2.48，增益完全线性且生效（注：此前文档草稿里“84→96 仅 +0.65 dB”是我测试命令变量转义错误导致 amixer 未实际设值，已作废）。
- 削波检查（+18 dB，raw 102，reg=0x12）：
  - 1 kHz amp=8000：RMS 4086（两声道），正弦峰值约 5778；t=0 采集启动单样本尖峰 11803；
  - 1 kHz amp=12000：RMS 6115，正弦峰值约 8648；t=0 采集启动瞬态达 32767（仅瞬态削波，正弦本身未削波）。
- 已持久化：`/usr/local/sbin/p60-audio-mix-ioctl.py`（md5 `65247434ddd7bc401a7883ad1a2bd994`）新增 `CAPTURE_GAIN_RAW = 102`（+18 dB），在 DEC0/DEC1 使能后写入 `VA_DEC0/1 Volume`；由 `p60-audio-up.sh` 启动时自动执行。repo 同步 `ubuntu/p60-audio-mix-ioctl.py`；设备备份 `/root/p60-boot-backup/p60-audio-mix-ioctl.py.pre-gain`。
- 应用后实测：`amixer numid=1/2 = 102`，regmap `0x40c/0x48c = 0x0012`；1 kHz amp=8000 → RMS 4086；left-only (amp=6000) RMS 1526、right-only RMS 4326（底部 PA 离麦更近），无削波；5 s 底噪在 +18 dB 下 RMS 约 54–69（含环境声），仍远低于语音电平。
- PipeWire/WirePlumber：默认 source volume = 1.00（`@DEFAULT_AUDIO_SOURCE@`），sink 0.45；桌面/应用侧采集音量已是 100%，不是“录音小”的原因，因此提高 VA_DEC 硬件增益对所有录音应用生效。
- 未改 `vdd-micb-supply`（仍为 0x107=vreg_bob 3.03 V）；未发现电源问题证据。
- 启动瞬态说明：采集开始时偶发单样本尖峰（0 dB 约 1.5k，+18 dB 约 17k，clip 前仅一个样本）；“先开采集、0.4 s 后播放”时播放开始 t≈0.44 s 有单次 pop（0 dB 约 1.4k–1.6k；+18 dB 约 5.7k），去掉底部 PA 仍存在，属顶部 PA/DAPM 启动 pop，不是底部 PA 引入。对用户听感影响小；如需可后续加软件淡入。

## 6. 冷启动验证与 GPIO11 复位问题

### 6.1 2026-12-27 08:20 冷启动（内核 #28，相机恢复后的第一轮）

- `/var/log/p60-audio-up.log`：`pa2: 1-0035 driver not bound` → `warning: bottom PA init failed`；`/sys/bus/i2c/devices/1-0035` 存在但 `tfa987x` probe 报 `Failed to read revision register: -6`（ENXIO），`i2cget -y 1 0x35` 失败、`i2cdetect` 不显示 0x35。
- 根因：第二颗 TFA9874（0x35）冷启动后处于复位/未唤醒状态，必须操作 TLMM **GPIO11**（stock DTBO smartpa@35 的 `hw_reset`）。实测：
  - GPIO11 驱动为低 → 0x35 恢复 I2C 响应（rev 0x0c74）；
  - GPIO11 驱动为高 → 0x35 复位、不响应；
  - 低脉冲 ~80 ms 后释放 → 芯片保持响应（驱动前的旧 boot 中 GPIO11 为 out high 但 0x35 仍响应，应是历史状态残留，冷启动不可依赖）。
- 修复：`p60-pa2-init.py` 增加 `pulse_gpio11_low()`：在 instantiate 1-0035 前用 `gpioset --chip gpiochip0 11=0` 保持约 100 ms 后终止释放；随后 new_device → 等待/显式 `tfa987x/bind` → rev 读取重试 → 写 R 配置。
- 模拟冷启动验证通过：delete 1-0035 → 拉高 GPIO11 使芯片复位（i2cget 失败）→ 运行新 `/usr/local/sbin/p60-pa2-init.py` → `pa2: 0x35 rev=0x0c74 regs=00=0018 ... 26=1001 27=0000 70=87e0 74=5098 75=8d28`，驱动绑定、无残留 gpioset 进程。
- 设备已安装新脚本：`/usr/local/sbin/p60-pa2-init.py` md5 `f252dae18575d21005d6d5574dc051e8`；备份 `/root/p60-boot-backup/p60-pa2-init.py.pre-gpio`。repo 同步 `ubuntu/p60-pa2-init.py` 与 `ubuntu/audio-7311-20261226/p60-pa2-init.py`。
### 6.2 2026-12-27 08:26 第二次冷启动（修复后，验证通过）

- 新 boot id `4b849805-9a4c-417a-bc08-09094b583efe`，`up 0 min`。
- `/var/log/p60-audio-up.log` 08:26:25：
  - `pa2: 0x35 rev=0x0c74 regs=00=0018 02=22c8 26=1001 27=0000 61=013c 70=87e0 74=5098 75=8d28`
  - `p60-audio: bottom PA (tfa9874@0x35) configured`
  - `p60-audio: mixer configured`
  - `p60-audio: success: card= 0 [SM8450HDK] ...`
- `/sys/bus/i2c/devices/1-0035` 存在并绑定 `tfa987x`；无残留 gpioset/arecord/p60-tone 进程（GPIO11 已释放为 output 状态）。
- 录音增益冷启动自动生效：`amixer numid=1/2 = 102`，regmap `0x40c/0x48c = 0x0012`（+18 dB）。
- 冷启动后实测（+18 dB，1 kHz amp=6000，2 s 采集）：
  - left-only（顶部）：RMS≈1545（t=0 启动尖峰 26311）；
  - right-only（底部）：RMS≈4218（t=0 启动尖峰 32767，单样本）；
  - both：RMS≈3283；
  - 3 s 环境底噪：RMS≈74（t=0 单样本尖峰 22259）。
  - 结论：底部 PA 冷启动自动配置成功，双扬声器与 +18 dB 录音增益在重启后均正常。
- 播放开始 pop 复核（先采集 0.5 s，再播 1 kHz amp=4000 1 s，+18 dB）：t≈0.524 s 出现单次 5565 峰值（折合 0 dB 约 700），t=0 采集启动单样本尖峰 3665，停播 t≈1.551 s 约 367。与重启前结果一致；此前已测去掉底部 PA 该 pop 仍在，属顶部 PA/DAPM 启动 pop，不是底部 PA 引入，未影响正常播放。

### 6.3 回退方式

- 回退底部 PA：`cp /root/p60-boot-backup/p60-audio-up.sh.pre-pa2 /usr/local/sbin/p60-audio-up.sh` 并删除 `/usr/local/sbin/p60-pa2-init.py`（不影响顶部扬声器与录音）。
- 回退录音增益：`cp /root/p60-boot-backup/p60-audio-mix-ioctl.py.pre-gain /usr/local/sbin/p60-audio-mix-ioctl.py`（恢复 0 dB）。
- 后续可选（非必须）：把第二颗 PA 以 DT 节点 + 多 codec DAI link 方式接入，或把 GPIO11 复位交给驱动/DT gpio-hog；当前方案已最小可用且不触碰内核模块。
- 若后续遇到 AW88261 机型（variant），内核树已有 `sound/soc/codecs/aw88261.c`（CONFIG_SND_SOC_AW88261 未启用），需另启用/写 DT；本机 MNA-AL00A 实测不需要。

## 7. 磁盘/工作目录

- 所有源码/脚本/文档/测试均在 **O 盘**：`O:\agent-tmp\p60-art-mainline`（仓库工作树）、`O:\agent-tmp\p60-fixes-20261226`（p60-pa2-init.py、p60i2c.py、p60-tone.py、p60-recanalyze*.py）、`O:\agent-tmp\audiotask`（执行脚本/输出）。
- WSL 临时分析文件在 p60build 的 `/root/audiotask/`（smartpa.ko 等，未写 C 盘）。
- 设备端持久化文件（2026-12-27）：
  - `/usr/local/sbin/p60-audio-up.sh`（md5 `11e1b6f912925d45b7cb1602c010ac45`，新增调用 p60-pa2-init.py）
  - `/usr/local/sbin/p60-pa2-init.py`（md5 `f252dae18575d21005d6d5574dc051e8`，含 GPIO11 低脉冲唤醒 + bind 兜底 + R 配置）
  - `/usr/local/sbin/p60-audio-mix-ioctl.py`（md5 `65247434ddd7bc401a7883ad1a2bd994`，新增 VA_DEC0/1 Volume=102/+18 dB）
  - 备份：`/root/p60-boot-backup/p60-audio-up.sh.pre-pa2`、`p60-pa2-init.py.pre-gpio`、`p60-audio-mix-ioctl.py.pre-gain`；`/usr/local/sbin/p60-audio-up.sh.bak_before_pa2`
  - 测试临时文件已从设备 `/tmp` 清理，无残留 gpioset/arecord/p60-tone 进程。

## 8. 原厂音效/调音数据调研（用户要求“音效去扒原厂数据”）

数据来源：`O:\agent-tmp\p60_odm_extract`（原机 ODM 分区）与 `O:\agent-tmp\p60_vendor_extract`（原机 vendor 分区）。

### 8.1 可直接应用且已对齐：双 TFA9874 寄存器配置

- `etc/audio/customize/tfa9874_0_configs.xml`（顶部 0x34，CONTROL_MASK 0x01，slot 0 / POWER_ON_L）：
  - `INIT_CHIP` 40 条 + `POWER_ON_L` 7 条 = 47 条寄存器序列；
  - 已逐条比对：当前设备 `snd-soc-tfa9872.ko` 内置 `tfa9874_p60_init[]` 与 XML **47/47 完全一致**（寄存器、mask、value 全部相同）。
- `etc/audio/customize/tfa9874_1_configs.xml`（底部 0x35，CONTROL_MASK 0x10，slot 1 / POWER_ON_R）：
  - `INIT_CHIP` 与 channel 0 仅 5 个寄存器不同：`0x70=0x87e0, 0x74=0x5098, 0x75=0x8d28, 0x26=0x1001, 0x27=0x0000`；
  - `POWER_ON_R` 8 条（比 POWER_ON_L 多 `0x02 mask 0x0010 <- 0`）；`p60-pa2-init.py` 写入的正是这 5 条 + 8 条，与 XML 完全一致。
- `etc/audio/customize/smartpa_dual_spk_playback_route_configs.xml`：AUDIO_MODE_NORMAL / RINGTONE / VOICE 下 speaker 均走 `SMARTPA_MUSIC` + `POWER_ON_L/R` + `POWER_OFF_L/R`，与当前播放路径一致。
- `etc/audio/customize/MNA_chip_model.xml`：`01-02=tfa9874`、`06-02=aw88261` 等型号映射（解释 stock DTBO smartpa@34/35 下两个候选子节点）。
- 其余场景（`VOICE_HANDFREE_POWER_ON_R` 低噪声模式 + 0x76 6V boost + 2dB、MMI/AT 校准场景不同增益等）当前音乐播放未使用，后续做通话/校准时可再移植。
- `aw88261_0/1_configs.xml`：给 AW88261 变体用；本机实测为两颗 TFA9874，不适用。

### 8.2 不可直接应用到主线链路的原厂音效/算法数据

- `etc/audio/customize/MNA_common_smartpa_algo.xml`（1.8 MB）：华为 smartpakit 扬声器保护/算法 NV 参数表：
  - 3 组 VENDOR（AAC_NONE / GK_NONE / NONE_NONE），每组 10 个 NV（ID 30016–30026：SMARTPA_MUSIC_MONO / MUSIC / INCALL_WB / VOIP / RINGTONE / RINGTONE_HS_SPK / LOWPOWER / MMI_SPK / EP / ALGO_EXTEND），每个 7490 个 16-bit 值；
  - 可读范围参数：`NORMAL_RANGE {4,12,0,0,200,2000,...}`、`LOW_RANGE {2,16,...}`、`CALIB_RANGE {5.75,8.25,5.75,8.25}`（扬声器阻抗校准范围 Ω）、`FADE_PARAM {10,100,0,0,0,15000}`；
  - 这是给 ADSP `capi_v3_inhouse_smartpa.so` / Android `libsmartpakit.so` 的私有算法参数，不是 TFA 寄存器序列，脱离原厂算法库无法复现。
- `etc/acdbdata/normal/acdb_cal.acdb`（1.7 MB，头部 "ACDB"）+ `workspaceFileXml.qwsp`：Qualcomm ACDB 校准库，内含 `inhouse_smartpa_rx/tx`、`huawei_ecns`、`sound_booster`、`karaoke`、`ultrasound`、aptx 等模块的二进制调音数据；主线 q6apm 链路目前不加载 ACDB，也无 QACT 工具解析，未应用。
- `etc/audio/mixer_paths.xml`：stock 走 WSA/WCD（WSA RX0/RX1 MUX AIF1_PB 等）；与 VA capture 相关仅有 `VA_DEC0 Volume=84`（0 dB）、`VA_DEC0 MODE=ADC_DEFAULT`（低功耗路径 ADC_LOW_PWR）。无额外 VA 数字增益，“原厂录音更响”主要来自 ACDB/ADSP 处理链，而不是此处。
- `etc/audio/audio_cust_config.xml` 与 `etc/audio/algorithm/algorithm_normal.xml`：stock 录音使用 `RecordScene`/`module_record_tx`（3 麦/HD record、波束成形 `hdrec_bf_data.prm`、voip/asr 算法）；`algorithm_normal.xml` 中内置麦 preprocessing GAIN 均为 `Enable=false / 0 dB`（仅 headset 有 -6 dB 等），说明原厂也没有对内置麦加软件 GAIN，靠的是 ADSP/ACDB 侧处理。
- `etc/audio/volume/audio_policy_volumes.xml`、`default_volume_tables.xml`：Android 音量曲线（如 FULL_SCALE_VOLUME_CURVE、SILENT -9600），仅作参考，不是驱动参数。
- `vendor/etc/audio/sku_*` 与 `vendor/etc/audio/audio_effects.xml`：通用 vendor 配置/效果库清单，无 P60 专用调音值。

### 8.3 结论

- 能复现并已复现的原厂音效数据：**双 TFA9874 的初始化/上电/DCDC/TDM slot/增益寄存器（100% 对齐 ODM XML）**；播放路径 POWER_ON_L/R 一致。
- 不能直接复现的部分：smartpakit 私有算法 NV 表、ACDB 二进制校准、HD record/voip 算法、Android audio effect 库。若后续要进一步“音效调音”，可行方向是在 PipeWire/ALSA 层做软件 EQ/DRC，或从 ACDB 反解 speaker EQ/DRC 参数（工作量大、格式未公开），不建议当前阶段投入。

### 8.4 仓库归档

原厂 4 个小 XML 已归档到仓库 `ubuntu/audio-7311-20261226/odm/`：`tfa9874_0_configs.xml`、`tfa9874_1_configs.xml`、`smartpa_dual_spk_playback_route_configs.xml`、`MNA_chip_model.xml`。大文件 `MNA_common_smartpa_algo.xml`、`acdb_cal.acdb` 未复制（仍在 `O:\agent-tmp\p60_odm_extract\etc\audio\customize\` 与 `...\etc\acdbdata\normal\`）。
