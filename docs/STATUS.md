# P60 Art 当前状态与硬件支持矩阵

> 更新时间：2026-12-27。设备：**P60 Art（MNA-AL00A / MNA-AL00，SM8475）**。
> 当前开发系统：**Arch Linux ARM aarch64 + Denial Mobile + DroidLoom Android 17**，内核 **7.3.11 #31**。

## 1. 版本与基础环境

| 项 | 当前值 |
|---|---|
| 内核 | `7.3.11 #31 SMP PREEMPT Sun Dec 27 08:26:00 CST 2026 aarch64` |
| 根文件系统 | Arch Linux ARM rolling aarch64 |
| 桌面 | Denial Mobile 0.7.12（Flutter shell + GPUI Settings） |
| Android 环境 | DroidLoom 0.1.0-74，Android 17 |
| 显示 | DSI-1 1220×2700 @ 120 Hz，scale 2.0 |
| GPU | Adreno 730，Mesa Turnip（Vulkan）/ GLES |
| 分区 | root `/dev/sda43` 32GiB `p60root`，`/data` `/dev/sda44` 423GiB `p60data`，swap 2GiB |
| 启动 | UEFI `EFI/BOOT/BOOTAA64.EFI`（内核 Image 内嵌 DTB），cache FAT 标签 `P60EFI` |

## 2. 硬件状态

| 硬件 / 子系统 | 状态 | 验证与备注 |
|---|---|---|
| 显示面板 / DSI | ✅ | 1220×2700@120Hz、背光、DPMS、旋转/缩放；硬件 GAMMA_LUT 异常可用 `system/arch-2026-12-26/p60-gamma-reset.sh` 重置 |
| GPU / DRM | ✅ | Adreno 730 `gpu-initialized: 1`；X/Denial EGL+GLES、Turnip Vulkan；Settings 锁屏预览与滚动闪烁已修复（Vulkan layer + `TU_DEBUG=sysmem`） |
| 触控 | ✅ | Synaptics S3911，`p60thp_input` **v50**（40×18 网格、10 点多指、质心低通滤波、拒绝低压力幽灵/边缘触点、新触点 3 帧防抖）；冷启动自动加载；GNOME Software 内点击/滚动已正常 |
| 音频输出 | ✅ | 顶部 + 底部双 TFA9874（底部 I2C 0x35 需 GPIO11 脉冲）；48kHz/S32_LE/2ch；Epiphany/视频音频正常 |
| 音频采集 | ✅ | 立体声 DMIC0（DEC1+MUX1），底噪干净，VA_DEC +18dB 已生效；原厂调音 XML 对齐 |
| 相机 | ✅ 基础 | 四摄全部出图：IMX858 超广（逆时针 90° 修正）、IMX789 主摄、OV64B 长焦、IMX688 前摄；`p60-camera` 四摄切换/拍照；Flatpak COSMIC Camera 通过 libcamera/softISP/Debayer 直连四摄 |
| 相机高级功能 | 🟡 | 对焦马达与色彩算法不继续深挖；原厂相机栈（Android CAMX/HAL3 + 私有 DSP/算法库）无法直接移植 |
| Modem / SIM | ✅ 数据 | MPSS/QMI、IPA v5.1、ModemManager、NetworkManager；中国移动 LTE 数据（APN `cmnet`，`qmapmux0.0`）连通 |
| 语音 / 短信 | 🟡 | `gnome-calls` / `chatty` 已安装验证；VoLTE/短信按实际运营商网络复测 |
| Wi-Fi | ✅ | WCN6855 ath11k + NetworkManager；固定绑定 `192.168.3.5`（凭据不入库） |
| USB 网络 / SSH | ✅ | `usb0=192.168.42.1/24`，`root@192.168.42.1` / `root@192.168.3.5` |
| 蓝牙 | 🟡 | WCN6855 UART + QCA 固件，`hci0`，BlueZ 5.72 powered，可扫描发现设备；对外广播/Inquiry 射频可见性未完全解决 |
| GNSS / GPS | 🟡 | libqmi 1.39.1 AFW 补丁 + qmi-proxy + ModemManager + GeoClue 2.8.2；室内无卫星 fix（GeoIP 回退），室外实测待做 |
| SLPI / 传感器 | ✅ | 加速度、陀螺仪、环境光、磁力计；自动旋转与自动亮度正常；距离遮挡触发（raw_adc）可用，`near_far` 标志仍待完善 |
| 电源 / 电池 / 充电 | ✅ | qcom_battmgr 充电状态修复；logind 电源键配置；ADC 19 通道、thermal；插件充电显示正常 |
| 按键 | ✅ | 电源键、音量+（PMIC pwrkey / gpio-keys），电源菜单、DPMS；音量−见历史记录 |
| 震动 | ✅ | AW86907（`p60-hapticd`），非零强度 amp=1，模板时长优化 |
| LED / 闪光灯 | ✅ | PM8350C RGB LED、四通道闪光灯（并联 `led-sources <1 4>` / `<2 3>`）；手电筒可用 |
| NFC / Type-C | 🟡 | SN110 NFC（NCI/NXP-NCI，`nfc0`）与 Type-C UCSI/PD 驱动已打通；实体刷卡/扩展坞/PD 物理验证有限 |
| 存储 / 分区 | ✅ | 512GB UFS 全盘启用；Arch root 32GiB、`/data` 423GiB、swap 2GiB；Settings 显示整盘 511GB（storage shim） |
| Android / DroidLoom | ✅ | Doctor READY；冷启动自动启动；Android 内显示 512GB；F-Droid/Fossify Gallery 等已装；深色模式持久化 |
| 桌面 / 输入法 | ✅ | Denial Mobile、Fcitx5 中文拼音、Denial 虚拟键盘、截屏/图库共享目录修复 |
| 浏览器 / 媒体 | ✅ | Epiphany 视频有声（7.3.11 音频模块加载顺序 + SENARY S32_LE 修复） |

## 3. 已知问题

1. **有序 reboot/poweroff 卡住**：DRM 加载下可能无法完成，调试用 sysrq 强启：
   ```sh
   sync; echo 1 > /proc/sys/kernel/sysrq; echo b > /proc/sysrq-trigger
   ```
2. **Modem/IPA 冷启动偶发崩溃**：历史观察到约 1/4 次 modem 上电固件崩溃，重启恢复。
3. **蓝牙射频发射可见性**：HCI 命令成功但远端设备收不到广播/Inquiry 响应，已排除固件/天线检查项，仍待射频前端/BDF 排查。
4. **GPS 室外 fix**：室内无卫星，需室外实测。
5. **相机对焦/色彩**：四摄可用但未做 AF/颜色算法深度调校；原厂相机不可直接移植。
6. **颜色/夜间模式残留**：大幅调色或开启夜间模式后若屏幕偏橙，运行
   `system/arch-2026-12-26/p60-gamma-reset.sh` 重置 DSI-1 硬件 GAMMA_LUT。
7. **内核禁用项**：**不要开启 `CONFIG_XFRM_USER`**，会改变结构体布局使 P60 原厂外置模块崩溃。
8. **DTB phandle 兼容性**：新增节点使用高位显式 phandle，修改 DTB 时需与 vendor overlay 保持 phandle 编号兼容。

## 4. 相关文档

- 最新工作日志：[docs/reports/](reports/)
- 历史详细过程：[docs/history/](history/)
- 驱动与内核说明：[drivers/README.md](../drivers/README.md)
- 系统配置快照：[system/arch-2026-12-26/](../system/arch-2026-12-26/)
