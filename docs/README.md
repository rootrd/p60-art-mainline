# 文档索引

## 快速入口

| 文档 | 内容 |
|---|---|
| [STATUS.md](STATUS.md) | 当前状态、硬件支持矩阵、已知问题、注意事项 |
| [VERSIONS.md](VERSIONS.md) | 当前 Arch 开发系统版本、历史 installer 快照版本、驱动版本归档 |
| [INSTALL.md](INSTALL.md) | 安装/刷机说明、免责声明入口、当前 Arch 系统重建链接 |
| [../drivers/README.md](../drivers/README.md) | 驱动与内核目录说明 |
| [../system/README.md](../system/README.md) | Arch 系统配置快照、Denial/Waydroid/legacy 目录说明 |
| [../logs/README.md](../logs/README.md) | 构建日志与硬件验证证据目录说明 |
| [../releases/README.md](../releases/README.md) | 安装包发布目录说明 |

## 阶段性开发报告（docs/reports/）

按时间倒序，最新的在前：

| 日期 | 文档 | 主题 |
|---|---|---|
| 2026-12-27 | [P60_ART_TOUCH_OPTIMIZE_2026-12-27.md](reports/P60_ART_TOUCH_OPTIMIZE_2026-12-27.md) | 触控 v49：真实触控抓包、原厂 S3911/THP 资料检查、低血压幽灵触点拒绝与质心低通滤波 |
| 2026-12-27 | [P60_ART_SETTINGS_BLUR_2026-12-27.md](reports/P60_ART_SETTINGS_BLUR_2026-12-27.md) | Settings 锁屏预览花屏/滚动闪烁、Vulkan layer + `TU_DEBUG=sysmem`、硬件 GAMMA_LUT 发橙修复 |
| 2026-12-27 | [P60_ART_CAMERA_AUDIO_2026-12-27.md](reports/P60_ART_CAMERA_AUDIO_2026-12-27.md) | IMX789/OV64B/IMX688 相机、COSMIC Camera 直连、底部 TFA9874 扬声器、录音 +18dB |
| 2026-12-27 | [P60_ART_AUDIO_DUAL_PA_2026-12-27.md](reports/P60_ART_AUDIO_DUAL_PA_2026-12-27.md) | 双 SmartPA 音频调试 |
| 2026-12-26 | [P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md](reports/P60_ART_ARCH_DROIDLOOM_REBUILD_2026-12-26.md) | Arch Linux ARM 干净重建、扩大分区、Denial + DroidLoom、512GB 存储、GPS |
| 2026-12-26 | [P60_ART_CAMERA_AUDIO_2026-12-26.md](reports/P60_ART_CAMERA_AUDIO_2026-12-26.md) | IMX858 首摄、CAMSS/CSID/VFE、录音无声修复、底部 SmartPA 定位 |
| 2026-12-26 | [P60_ART_AUDIO_ANDROID_DENIAL_2026-12-26.md](reports/P60_ART_AUDIO_ANDROID_DENIAL_2026-12-26.md) | 视频音频修复、Denial GLES、Waydroid、震动加强、蓝牙、电源键 |
| 2026-12-26 | [P60_ART_MOBILE_ADAPTERS_2026-12-26.md](reports/P60_ART_MOBILE_ADAPTERS_2026-12-26.md) | Denial Mobile 自用适配层（hapticd/steinerd 等） |
| 2026-12-26 | [P60_ART_DENIAL_BROWSER_2026-12-26.md](reports/P60_ART_DENIAL_BROWSER_2026-12-26.md) | 切换 Denial Mobile、Epiphany/WebKitGTK 视频修复 |
| 2026-12-26 | [P60_ART_INSTALLER_2026-12-26.md](reports/P60_ART_INSTALLER_2026-12-26.md) | 完整安装包/一键刷入教程制作记录 |
| 2026-12-25 | [P60_ART_MODEM_IPA_2026-12-25.md](reports/P60_ART_MODEM_IPA_2026-12-25.md) | 基带 MPSS/QMI、IPA v5.1、ModemManager |
| 2026-12-25 | [P60_ART_WAYDROID_POWER_2026-12-25.md](reports/P60_ART_WAYDROID_POWER_2026-12-25.md) | Waydroid Android 13、充电/耗电、震动、扩容 |
| 2026-12-25 | [P60_KERNEL_UPGRADE_20261225.md](reports/P60_KERNEL_UPGRADE_20261225.md) | 6.17 → 7.3.11 内核移植评估 |
| 2026-12-24 | [P60_HARDWARE_NIGHT_2026-12-24.md](reports/P60_HARDWARE_NIGHT_2026-12-24.md) | 通宵硬件补齐（振动/NFC/Type-C/按键/LED/冷启动） |
| 2026-12-24 | [P60_SYSTEM_SOFTWARE_2026-12-24.md](reports/P60_SYSTEM_SOFTWARE_2026-12-24.md) | 系统软件/中文/Plyra 预览 |
| 2026-12-24 | [P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md](reports/P60_UI_AUDIO_WIFI_LOCALE_PLYRA_2026-12-24.md) | UI/音频/WiFi/中文/Plyra UI |
| 2026-12-24 | [P60_GPU_DRM_BRINGUP_2026-12-24.md](reports/P60_GPU_DRM_BRINGUP_2026-12-24.md) | GPU + DRM/KMS 打通与冷启动固化 |
| 2026-12-24 | [P60_FULL_LINUX_PHOSH_2026-12-24.md](reports/P60_FULL_LINUX_PHOSH_2026-12-24.md) | 12GB 内存解锁、512GB 存储、Phosh 桌面、背光息屏 |
| 2026-12-24 | [P60_KEYS_LED_REBOOT_2026-12-24.md](reports/P60_KEYS_LED_REBOOT_2026-12-24.md) | 电源/音量键、RGB/闪光灯、有序重启 |
| 2026-12-23 | [P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md](reports/P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md) | 蓝牙射频发射可见性排查 |
| 2026-12-22 | [P60_TOUCH_FULL_GRID_FIX_2026-12-22.md](reports/P60_TOUCH_FULL_GRID_FIX_2026-12-22.md) | 触控全屏 40×18 网格修复 |
| 2026-12-22 | [P60_DRM_GPU_SPLIT_PLAN_2026-12-22.md](reports/P60_DRM_GPU_SPLIT_PLAN_2026-12-22.md) | DRM/GPU 依赖拆分与 bring-up 计划 |
| 2026-12-22 | [P60_AUDIO_BT_SENSORS_ONE_SHOT_2026-12-22.md](reports/P60_AUDIO_BT_SENSORS_ONE_SHOT_2026-12-22.md) | 音频播放/BlueZ/传感器一次打通 |
| 2026-12-22 | [P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md](reports/P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md) | VA DMIC 采集固化 |
| 2026-12-22 | [P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md](reports/P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md) | 蓝牙 WCN6855 固化 |
| 2026-12-22 | [P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md](reports/P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md) | SLPI/SSC 传感器固化 |
| 2026-12-22 | [P60_USB_ONLY_QMP_PERSIST_2026-12-22.md](reports/P60_USB_ONLY_QMP_PERSIST_2026-12-22.md) | USB-only QMP 固化 |
| 2026-12-22 | [P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md](reports/P60_SLPI_PROXIMITY_TRIGGER_2026-12-22.md) | SLPI 距离遮挡触发 |
| 2026-12-22 | [STATUS_20261222_ubuntu_usb_audio_bt_slpi.md](reports/STATUS_20261222_ubuntu_usb_audio_bt_slpi.md) | 2026-12-22 Ubuntu 阶段状态 |
| 2026-12-21 | [P60_BATTERY_CHARGING_RESTORE_2026-12-21.md](reports/P60_BATTERY_CHARGING_RESTORE_2026-12-21.md) | 电池/充电恢复 |
| 2026-12-20 | [STATUS_20261220_ubuntu_touch_help_wanted.md](reports/STATUS_20261220_ubuntu_touch_help_wanted.md) | 2026-12-20 历史求助/快照 |
| — | [NEXT_TARGETS_20261222.md](reports/NEXT_TARGETS_20261222.md) | 历史下一阶段目标 |

## 历史归档（docs/history/）

- `history/rounds/` — round33 ~ round58 原始轮次目录（源码、模块、构建日志、证据）
- `history/round-notes/` — 早期 round45~58 阶段总结
- `history/research/` — 2026-12-18~20 调研、驱动清单、状态快照、handoff、AGENTS/AUDIO-HANDOFF/tech-debt 等
- `history/README-historical-2026-12-27.md` — 仓库整理前的旧版 README 全文（按时间顺序的完整工作日志）
- `history/ubuntu-era-README.md` — Ubuntu 时期脚本说明

## 相关目录

- [drivers/](../drivers/)：按子系统归档的驱动源码、模块二进制、overlay 和脚本
- [system/](../system/)：系统配置（Arch 当前快照、Denial、Waydroid、legacy Ubuntu）
- [logs/](../logs/)：构建日志、硬件验证证据
- [releases/](../releases/)：安装包脚本/教程
