# P60 Art 2026-12-27：其余三颗摄像头打通 + 四摄相机 App + 双 TFA9874 底部扬声器 + 录音增益

> 设备：P60 Art（MNA-AL00A / SM8475），Arch Linux ARM aarch64，当前内核 `7.3.11 #31`（含四摄 DTB），Denial Mobile 0.7.12
> 接续文档：`P60_ART_CAMERA_AUDIO_2026-12-26.md`（IMX858 首颗打通、DMIC 2.4MHz 修复）、`P60_ART_AUDIO_DUAL_PA_2026-12-27.md`（音频硬件与调音详情）
> 本次改动目录：`ubuntu/camera-20261226/`、`ubuntu/audio-7311-20261226/`、`ubuntu/p60-pa2-init.py`；工作/备份文件 `O:\agent-tmp\p60-fixes-20261226`、`O:\agent-tmp\camtask`

## 1. 四颗摄像头全部可出图（内核驱动 + 用户态）

P60 Art 实际摄像头模块（通过 I2C 芯片 ID 实测确认）：

| 镜头 | 模块代号 | 传感器（芯片 ID） | I2C 地址 | CSI 链路 | 分辨率/模式 | 3-trio C-PHY link_freq |
|---|---|---|---|---|---|---|
| 超广（wide） | c918dyb_m060 | Sony IMX858（0x0858） | CCI0 m1，地址 0x1a | CSIPHY2 → CSID0 → VFE0 RDI0 | 3648x2736 RAW10 30fps | 1,234,290,000 |
| 主摄（main） | c924hpw_m030（兼容 c893ekr IMX888） | **Sony IMX789（0x0789）** | CCI0 m0，地址 0x1a | CSIPHY3 → CSID0 → VFE0 RDI0 | 4000x3000 RAW10 30fps | 2,124,070,000 |
| 长焦（tele） | c023mxw_m090 | **OmniVision OV64B（0x5664）** | CCI1 m0，地址 0x36 | CSIPHY0 → CSID0 → VFE0 RDI0 | 4000x3000 RAW10 30fps | 1,303,405,714 |
| 前摄（front） | c808utf_m030 | **Sony IMX688（0x0688）** | CCI1 m1，地址 0x10 | CSIPHY4 → CSID0 → VFE0 RDI0 | 4160x3120 RAW10 30fps | 1,299,020,000 |

### 1.1 驱动实现
- 新增通用传感器驱动 `p60cam.c` + `p60_modes.h`（`p60cam.ko`，md5 `7e9b530964f92a1a76ddb9031065ddad`）：
  - 支持 `sony,imx888`（主摄节点，探测时自动识别 0x0789 切到 IMX789 模式表）、`ovti,ov64b`、`sony,imx688`；`imx858.ko` 继续单独驱动超广。
  - 每个传感器的寄存器表 = **vendor `initSettings`**（关键 PHY/PLL/CSI 初始化，如 0x0111/0x0136/0x0137/0x0101）+ **vendor mode regSetting**（c924hpw 313+193 条、OV64B 1805+168 条、IMX688 85+158 条、IMX888 2408+149 条）。缺 initSettings 时主摄/长焦无数据、前摄全黑；补齐后全部正常出帧。
  - 电源/复位：主摄用 ET5907 LDO5/6/7 + PM8010j L1/L7 + GPIO25；长焦用 ET5907 LDO3/LDO5 + PM8010j L2/L5/L6 + PM8350B GPIO8 复位 + TLMM GPIO71 power；前摄用 ET5907 LDO1/6/7 + PM8010j L3/L4/L6 + GPIO108 复位 + GPIO123 power；MCLK 均设 19.2MHz。
  - 支持 V4L2 曝光/增益控制（Sony 用 0x0202/0x0204 + group hold；OV64B 用 0x3501/0x3502/0x3508）与 `link_frequency`/`pixel_rate`/`vblank` controls。
  - 子设备名唯一化：`p60cam-imx789 <bus>-<addr>`、`p60cam-ov64b ...`、`p60cam-imx688 ...`（i2c 总线编号可能随 probe 顺序变化，用户态按前缀查找，不写死 bus 号）。
- ET5907 增加 LDO1/LDO6/LDO7 节点（LDO1 1.128V、LDO6 2.0V、LDO7 2.85V；注意 LDO7 驱动 10mV 步进，2.848V 会被 regulator core 判为不可支持，实测需设为 2.85V）；PM8010j L2 改为 1.144V。
- **CAMCC/CAMSS 高频时钟**：主摄 2.124GHz link_freq 需要 CSIPHY/CSID/camnoc 600MHz。在 `camcc-sm8450.c` 的 `cphy_rx_clk_src` / `csi0phytimer_clk_src` / `csid_clk_src` / `camnoc_axi_clk_src` 频率表新增 `600000000`（PLL0_OUT_EVEN），并在 `camss.c` 的 SM8450 CSIPHY/CSID/VFE 时钟候选表加入 600MHz；否则报 `Pixel clock is too high for CSIPHY/CSID/VFE`。
  - 更新模块：`camcc-sm8450.ko`（md5 `d4c6fe40219cd21542ad8c8da9d32326`）、`qcom-camss.ko`（md5 `b3e28683eb4af90d7a4abc8a1a2233dd`）。
- DTB：`sm8475-huawei-p60.dts` 新增 3 颗传感器节点、CSIPHY0/3/4 endpoint、pinctrl、ET5907 LDO；新节点全部使用高位显式 phandle，`phcmp2.py` 对 base `Image_7311_final` 验证 `mismatches 0`；启动镜像为 `Image_cam_31`（内核 `7.3.11 #31`，O 盘 `O:\agent-tmp\p60-fixes-20261226\cam-test\Image_cam_31`，cache 分区已写入并校验）。

### 1.2 实测结果（重启后）
- `et5907-regulator` 注册 7 路 LDO 正常，`imx858`、`p60cam` 均自动加载（`/etc/modules-load.d/p60-camera.conf`：et5907-regulator、imx858、qcom-camss、p60cam；已执行 depmod）。
- 探测日志：`detected IMX789 (0x0789)`、`detected ov64b chip id 0x5664`、`detected imx688 chip id 0x0688`。
- 四路均通过 V4L2 单帧 DQBUF：
  - wide 3648x2736 bpl 4560，12,476,160 B；
  - main 4000x3000 bpl **5008**（VFE 16 字节行对齐，非 5000），15,024,000 B；
  - tele 4000x3000 bpl 5008，15,024,000 B；
  - front 4160x3120 bpl 5200，16,224,000 B（默认曝光下很暗，提高 exposure/gain 后正常成像，确认前摄看到天花板灯具）。
- 保存的实拍验证图：`O:\agent-tmp\camtask\app_wide.png`（清晰超广）、`app_main.png`（主摄闪光，近距失焦模糊）、`app_tele.png`（长焦闪光，模糊）、`app_front.png`（前摄天花板/墙面）。
- 说明：主摄/长焦目前**未接对焦马达（VCM）**，默认固定焦点在近距离桌面测试时模糊；远距/超距测试待用户确认。其余镜头“可出图/可切换/可拍照”已打通。

### 1.3 四摄相机 App（`/usr/local/bin/p60-camera`，74240 B，md5 `d7cadb0d031ac18fb042c3e1caae84a6`）
- GTK3 界面支持四摄：顶部“镜头: 超广/主摄/长焦/前摄”按钮循环切换，“旋转”按钮每按一次顺时针旋转 90°（针对不同模组安装方向），拍照保存 PNG 到用户 Pictures，闪光灯开关（rear）。
- 命令行：`p60-camera --cam wide|main|tele|front [--snapshot 路径]`（可无界面抓图）。
- 动态适配每路分辨率/行 stride/旋转/缩放（预览最长边 ≤720x960）；掩码 AWB（排除过曝/暗像素，修复闪光灯下偏绿）、黑电平 64、gamma 0.68、轻微饱和度、自动曝光/增益（按不同镜头曝光上限）。
- IMX858 视角修正：把 2026-12-26 的 90° CCW 错误方向反转 180°，现为 **顺时针 90°**（默认 rotation=90°），修复用户反馈“上下颠倒”；每颗镜头默认 90°，可用“旋转”按钮校正；后续可把用户确认后的角度写入默认值。
- `/usr/local/sbin/p60-camera-up.sh [wide|main|tele|front]`：按芯片名查找 media entity，动态配置 CSIPHY/CSID0/VFE0 RDI0 链路与 `SBGGR10_1X10/WxH` 格式，不写死 i2c 总线号。
- `/usr/share/applications/p60-camera.desktop`：桌面入口 “P60 Camera”。

### 1.4 本次遇到的问题与修复（备忘）
- 有序 `reboot` 曾卡在关机阶段（已知关机卡顿），SSH 停了但内核仍运行；后续测试改用 `sync; echo 1 > /proc/sys/kernel/sysrq; echo b > /proc/sysrq-trigger` 强制重启，稳定。
- 紧急恢复时 cache 曾误写 Image_cam_26（#27），已通过 UFS 大容量模式（PhysicalDrive4 cache 分区 offset 150994944）写回 `Image_cam_27`（#28），最终再升级到 `Image_cam_31`（#31）；cache 备份在 O 盘 `camtask/cache30_cur_orig.img` 等。
- ET5907 LDO7 2848000 约束报错 → 改 2850000；缺 vendor initSettings → 生成表时先写 initSettings；CSIPHY/CSID/camnoc 600MHz → 扩 CAMCC/CAMSS 频率表；底片 stride 5008 → App 从 `VIDIOC_S_FMT` 返回读取 bytesperline，不再硬编码。

## 2. 音频：底部扬声器打通 + 录音增益 + 原厂调音数据

详见 `P60_ART_AUDIO_DUAL_PA_2026-12-27.md`。

### 2.1 底部扬声器
- 更正硬件结论：本机是**两颗 TFA9874**（非 AW88261）：顶部 i2c-1 0x34（TDM slot 0/左）、底部 i2c-1 0x35（ADS1 拉高，TDM slot 1/右），0x0e 为通用地址。
- 冷启动 0x35 处于复位状态：TLMM GPIO11 拉低/低脉冲 ~80ms 唤醒（高电平复位）。新增 `/usr/local/sbin/p60-pa2-init.py`：GPIO11 脉冲、sysfs 实例化 0x35、绑定 tfa987x、写入 stock `tfa9874_1` 的 R 配置（0x70=0x87e0、0x74=0x5098、0x75=0x8d28、0x26=0x1001、0x27=0x0000 + POWER_ON_R 8 条）。
- `/usr/local/sbin/p60-audio-up.sh` 在声卡就绪后调用该脚本；08:26 冷启动日志确认 `bottom PA (tfa9874@0x35) configured`。用户实测上下扬声器均有声；left-only RMS≈1545，right-only RMS≈4218。

### 2.2 录音音量
- 2.4MHz DMIC 修复后底噪很干净（5s RMS≈3，约 -80dBFS），“声音小”是采集链路数字增益 0dB（raw 84=0dB）。
- `p60-audio-mix-ioctl.py` 增加 `VA_DEC0/VA_DEC1 Volume` 设置 `CAPTURE_GAIN_RAW=102`（+18dB，regmap 0x40c/0x48c=0x0012）；实测 0/+8/+16/+24/+30dB 线性有效，回采 0dB RMS139 → 30dB RMS4181；+18dB 下 1kHz amp8000 RMS≈4086 无削波，冷启动自动生效。
- 已知小问题：播放开始有单次 pop（去掉底部 PA 仍在，属顶部 PA/DAPM 启动特性）、采集 t=0 单个样本尖峰，后续可选软件淡入。

### 2.3 原厂调音/音效数据
- 双 TFA9874 寄存器配置与 ODM `tfa9874_0/1_configs.xml` 完全一致（47/47 + R 5+8 条）；4 个 ODM XML 归档于 `ubuntu/audio-7311-20261226/odm/`。
- `MNA_common_smartpa_algo.xml`（SmartPakit 算法 NV 表）、`acdb_cal.acdb`（Q6 ACDB 二进制）、HD record/voip 算法为私有格式/需原厂库，无法直接移植，已在文档第 8 节说明。

### 1.5 第三方相机 App（Flatpak COSMIC Camera / libcamera）直接调用
- 现象：已安装的 COSMIC Camera（`io.github.cosmic_utils.camera`，内置 libcamera 0.8.0 + softISP）能枚举四颗摄像头，但启动时报 `DmaBufAllocator: Could not open any dma-buf provider`、`disabling software debayering`，或 `Failed to setup link ... Device or resource busy`。
- 根因一：`/dev/dma_heap/*` 默认 0600 root:root，Flatpak 沙箱内映射为 nfsnobody 无权限，libcamera SoftwareIsp 无法分配 DMA-BUF。修复：`/etc/udev/rules.d/99-p60-dma-heap.rules`：`SUBSYSTEM=="dma_heap", MODE="0666"`（仓库存档 `ubuntu/camera-20261226/userspace/99-p60-dma-heap.rules`），`udevadm control --reload-rules && udevadm trigger --subsystem-match=dma_heap`。
- 根因二：`p60-camera` 退出时未复位 media graph，残留 ENABLED 链路导致 libcamera 配置 link 时报 EBUSY。修复：`p60-camera.c` 的 `cam_stop()` 末尾执行 `media-ctl -d /dev/media0 -r`（切换镜头/退出/CLI 抓拍均释放链路），重编译安装（74240 B，md5 `d7cadb0d031ac18fb042c3e1caae84a6`）。
- 验证：先运行 `p60-camera --cam wide --snapshot`（退出后 media graph 无动态 ENABLED 链路），再直接启动 Flatpak COSMIC Camera；日志出现 `configuring streams: (0) 1440x1080-ABGR8888/sRGB (1) 4000x3000-SBGGR10_CSI2P/RAW`（main）及 `3648x2736`（wide），`SoftwareIsp ... Input ... stride 5008/4560`、`Debayer ...`、`EGL: GL_RENDERER: FD730`，预览正常。
- 仍存日志噪声：libcamera 对 p60cam/imx858 的 sensor crop rectangle ioctl 不支持而回退 active area，以及缺少 sensor tuning yaml（grey-world AWB）；不影响出图，后续可选补 selection API。
- 关于原厂相机：原厂是 Android CAMX/HAL3 + vendor 私有算法/DSP/ACDB，绑定高通 msm camera 内核驱动，不能直接搬到 mainline Arch/Linux；可复用路径是提取的 sensor init/mode/AF/调音数据 + libcamera/softISP，目前 COSMIC Camera 已能通过 libcamera 直接使用四摄。

## 3. 持久化与文件位置
- 设备内核模块：`/lib/modules/7.3.11/extra/camera/{p60cam.ko,camcc-sm8450.ko,qcom-camss.ko,imx858.ko,et5907-regulator.ko}`；启动配置 `/etc/modules-load.d/p60-camera.conf`（4 项）。
- 设备用户态：`/usr/local/bin/p60-camera`、`/usr/local/bin/p60-rawgrab`、`/usr/local/sbin/p60-camera-up.sh`、`/usr/share/applications/p60-camera.desktop`；音频 `/usr/local/sbin/{p60-audio-up.sh,p60-audio-mix-ioctl.py,p60-pa2-init.py}`。
- 设备备份：`/root/p60-boot-backup/`（旧镜像/旧模块/旧脚本），cache 当前 Image `Image_cam_31`，备份 O 盘 `O:\agent-tmp\camtask\cache30_cur_orig.img`、`cache30_cur.img`（含 #28 回滚版）等。
- 仓库：`ubuntu/camera-20261226/{kernel,userspace}` 已同步新版源码/模块/App；音频同步在 `ubuntu/audio-7311-20261226/`、`ubuntu/p60-audio-*`、`ubuntu/p60-pa2-init.py`；未向 C 盘写构建产物/大文件。
