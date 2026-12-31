# P60 Art (MNA-AL00A / SM8475) Mainline Linux

华为 **P60 Art** 主线 Linux 移植工程仓库：驱动源码与模块、内核补丁/配置、系统配置、安装脚本、原始日志和开发报告。

| 项目 | 当前内容 |
|---|---|
| 设备 | 华为 P60 Art（**MNA-AL00A / MNA-AL00**，非标准版 P60） |
| SoC | 高通骁龙 8+ Gen 1（SM8475） |
| 当前开发系统 | **Arch Linux ARM aarch64** + Denial Mobile 0.7.12 + DroidLoom（Android 17） |
| 当前内核 | **Linux 7.3.11 #31** aarch64（mainline + P60 Art 补丁） |
| 最近更新 | 2026-12-27 |

> 仓库只保存脚本、源码、补丁、配置、日志和小体积模块，**不包含完整系统镜像、UFS 全盘镜像和 Wi-Fi 凭据**。

## 快速入口

- **[当前状态与硬件支持表](docs/STATUS.md)**
- **[软件/内核版本信息](docs/VERSIONS.md)**
- **[安装与刷机指南](docs/INSTALL.md)**
- **[文档总索引](docs/README.md)**
- **[驱动与内核目录说明](drivers/README.md)**
- **[系统配置快照说明](system/README.md)**
- **[日志/证据目录说明](logs/README.md)**
- **[安装包发布目录](releases/README.md)**

## 当前进展（2026-12-27）

| 模块 | 状态 | 说明 |
|---|---|---|
| 显示 / GPU | ✅ | DSI-1 1220×2700 @ 120Hz，Adreno 730（Turnip Vulkan / GLES）；背光、DPMS、显示位置/缩放/旋转；Settings 花屏/滚动闪烁修复，硬件 `GAMMA_LUT` 重置工具 |
| 触控 | ✅ | Synaptics S3911，`p60thp` v50（坐标低通滤波 + 拒绝低压力幽灵触点 + 新触点 3 帧防抖），40×18 网格，多指 protocol B 10 slots |
| 音频 | ✅ | 上下双 TFA9874 扬声器、立体声 DMIC 录音（+18dB）、WirePlumber 0.5；无杂音/小音量问题 |
| 相机 | ✅ 基础 | 四摄全部出图：IMX858 超广（逆时针 90° 修正）、IMX789 主摄、OV64B 长焦、IMX688 前摄；`p60-camera` 四摄切换/拍照；Flatpak COSMIC Camera 可直连 libcamera；对焦/色彩算法未继续深挖 |
| Modem / SIM | ✅ 数据 / 🟡 语音 | MPSS/QMI、IPA v5.1、ModemManager、LTE 数据（中国移动 `cmnet`）已打通；`gnome-calls`/`chatty` 已安装，语音/短信按实网复测 |
| Wi-Fi | ✅ | WCN6855 ath11k + NetworkManager；USB SSH `root@192.168.42.1`，Wi-Fi 固定地址 `192.168.3.5`（凭据不归档） |
| 蓝牙 | 🟡 | WCN6855 UART/固件加载、`hci0`、BlueZ 5.72、扫描与配对可用；对外广播/Inquiry 射频可见性仍有历史未解问题 |
| GPS / GNSS | 🟡 | libqmi AFW 补丁 + qmi-proxy + ModemManager + GeoClue 已打通，室内使用 GeoIP 回退；室外真实 GNSS fix 待实测 |
| 传感器 | ✅ | SLPI/SSR：加速度、陀螺仪、环境光、磁场；自动旋转、自动亮度正常；距离遮挡触发可用（`near_far` 标志仍待完善） |
| 电源 / 充电 | ✅ | 电池/充电显示、电源键/音量键、logind 配置、ADC/热管理；有序 reboot/poweroff 偶发卡住，可使用 sysrq 强启 |
| 震动 / 灯 | ✅ | AW86907 震动（`p60-hapticd`）、PM8350C RGB LED、四通道闪光灯、双 TFA9874 |
| 存储 / Android | ✅ | 512GB UFS 全盘可用：Arch root 32GiB、`/data` 423GiB、swap 2GiB；DroidLoom Android 17 就绪，Android 内显示 512GB |
| 桌面 / 输入 | ✅ | Denial Mobile 0.7.12、DroidLoom Android 17、Fcitx5 中文拼音、Denial 虚拟键盘、Epiphany/视频音频修复 |
| NFC / Type-C | 🟡 | SN110 NFC 与 Type-C UCSI/PD 驱动已打通；实体卡刷卡/扩展坞等物理验证有限 |

### 已知问题 / 边界

- 相机：仅保证四摄出图和切换，**不继续深挖对焦马达与原厂色彩算法**；原厂相机是 Android CAMX/HAL3 + 私有 DSP/算法库，绑定 vendor msm 内核，无法直接移植，复用其调参数据 + libcamera/softISP 是可行路线。
- 蓝牙：控制器和扫描正常，但对外广播射频可见性仍待解决。
- GPS：需要室外实际天空测试。
- Modem/IPA：历史冷启动偶发上电/固件崩溃（约 1/4 次），重启后恢复。
- 有序 `reboot`/`poweroff` 在 DRM 下可能卡住，调试时用：
  `sync; echo 1 > /proc/sys/kernel/sysrq; echo b > /proc/sysrq-trigger`
- 如果重新开启夜间模式或大幅调色后屏幕偏橙，说明 DSI-1 硬件 `GAMMA_LUT` 残留；运行 `system/arch-2026-12-26/p60-gamma-reset.sh` 重置即可（不会修改设置文件）。
- 内核**禁止开启 `CONFIG_XFRM_USER`**：会改变 `struct sock/net` 布局，导致 P60 原厂外置模块崩溃。

## 仓库结构

```text
.
├── README.md                     # 本文件
├── docs/
│   ├── README.md                 # 文档总索引
│   ├── STATUS.md                 # 当前状态 / 硬件支持矩阵
│   ├── VERSIONS.md               # 版本表（当前开发系统 + 历史发布）
│   ├── INSTALL.md                # 安装/刷机说明与免责声明入口
│   ├── reports/                  # 2026-12-21 ~ 2026-12-27 阶段性开发报告
│   └── history/                  # 历史 round 研究、旧版 README、Ubuntu 时期文档
├── drivers/
│   ├── kernel/                   # 7.3.11 内核补丁/配置/构建脚本 + 上游补丁
│   ├── display/                  # DRM/GPU/panel/overlay/显示脚本
│   ├── audio/                    # 7.3.11 音频模块、拓扑、脚本
│   ├── camera/                   # CAMSS/传感器内核驱动 + p60-camera 用户态
│   ├── modem/                    # IPA/Modem + libqmi GNSS 补丁 + tqftpserv
│   ├── touch/                    # p60thp v44~v49、模块、验证脚本
│   ├── power/                    # 电源/充电模块与 overlay
│   ├── input/ haptics/ nfc/      # 按键/LED、震动、NFC
│   ├── sensors/ bluetooth-wifi/  # SLPI 传感器、蓝牙/Wi-Fi 驱动与脚本
│   ├── usb-typec/ i2c/ misc/     # USB/Type-C、I2C/GPIO 扩展、杂项
│   └── kernel/upstream-patches/  # 参考上游补丁（ego_wiki_patches）
├── system/
│   ├── arch-2026-12-26/          # 当前 Arch Linux ARM 系统配置快照
│   ├── denial/                   # Denial 桌面服务/适配脚本
│   ├── waydroid/                 # 早期 Ubuntu Waydroid 配置与脚本
│   └── legacy-ubuntu/            # Ubuntu 24.04 + Phosh 时期配置与证据
├── src/
│   └── p60-storage-shim/         # 用户态 512GB 存储显示 LD_PRELOAD 补丁
├── logs/
│   ├── build/                    # 内核编译日志
│   ├── evidence/                 # 各阶段硬件验证证据
│   └── system/                   # 系统级启动/验证日志
└── releases/
    └── installer-2026-12-26/     # Ubuntu 24.04 Phosh + Waydroid 安装包脚本/教程
```

## 安装与刷机

- **重要**：解锁 Bootloader、备份数据、刷机存在变砖/数据丢失风险；请先阅读 **[安装指南](docs/INSTALL.md)** 与 **[免责声明](releases/installer-2026-12-26/免责声明.txt)**。
- 仓库中现成的一键刷机包对应 **[installer-2026-12-26](releases/installer-2026-12-26/README_安装教程.md)**（Ubuntu 24.04 Phosh + Waydroid Android 13，内核 7.3.11 #11 快照）；当前设备开发系统为之后重建的 **Arch Linux ARM + Denial + DroidLoom**，重建过程见 `docs/reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md`。
- 仓库不包含 `.img` 大镜像，需按发布目录内脚本自行生成或从外部镜像源获取。

## 主要开发报告

- [2026-12-27 Denial 显示修复 + 相机/音频收尾](docs/reports/P60_ART_CAMERA_AUDIO_2026-12-27.md)
- [2026-12-27 Settings 锁屏预览花屏/滚动闪烁/硬件 GAMMA_LUT 修复](docs/reports/P60_ART_SETTINGS_BLUR_2026-12-27.md)
- [2026-12-26 Arch 重建 + 32GiB root + Denial + DroidLoom](docs/reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md)
- [2026-12-26 相机多摄/录音/底部扬声器](docs/reports/P60_ART_CAMERA_AUDIO_2026-12-26.md)
- [2026-12-25 基带 IPA / ModemManager](docs/reports/P60_ART_MODEM_IPA_2026-12-25.md)
- [全部报告索引](docs/README.md)

## 说明

- 本仓库是个人移植工作的工程归档，文档按日期记录当时状态；**最新状态以 [docs/STATUS.md](docs/STATUS.md) 为准**。
- 2026-12-20 之前的历史 round 记录保留在 [docs/history/rounds/](docs/history/rounds/) 与 [docs/history/round-notes/](docs/history/round-notes/)。
- 仓库不保存任何 Wi-Fi 密码、SIM/运营商凭据或 `/data/kexec/cache_backup_617/` 外的用户数据。
