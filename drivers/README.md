# drivers/ — 驱动、内核补丁与模块

按子系统归档的 P60 Art 驱动源码、内核模块（`.ko`）、overlay/DT 和配套脚本。内核模块构建中间产物（`.o`、`.cmd`、`.mod*` 等）已清理，保留源码、Makefile、`.ko` 和 `.dtbo`/`.dts`。

| 目录 | 内容 |
|---|---|
| `kernel/linux-7.3.11/` | 7.3.11 P60 移植补丁、`config_7.3.11_p60.txt`、构建/打包脚本、`fuse` 相关配置 |
| `kernel/upstream-patches/` | 参考上游补丁（原 `ego_wiki_patches`：DSI 10bpc/24bit pclk、DSC、DPU、battmgr 修正等） |
| `display/` | `drm-gpu/`（GPU/DRM/panel/overlay/failsafe 模块与脚本）、`gputry/`（GPU overlay 源码）、`scripts/`（DPI/黑名单等） |
| `audio/` | `linux-7.3.11/`（7.3.11 音频模块与构建）、`modules/`（运行模块）、`topology/`、`scripts/`（旧版音频脚本/补丁/拓扑） |
| `camera/` | `kernel/`（CAMSS/CSID/VFE/CSIPHY、camcc、IMX858、p60cam、DTS）、`userspace/`（`p60-camera`、`p60-rawgrab`、udev 规则、启动脚本） |
| `modem/` | `modem-ipa/`（MPSS/IPA/ModemManager 脚本）、`libqmi-gnss/`（AFW 补丁）、`tqftpserv/`（TFTP seek/rsize 修复源码与二进制） |
| `touch/` | `thp/v44dbg..v49/`（触控驱动源码/模块）、`modules/`、`scripts/`（校准/验证/补丁） |
| `power/` | `power-20261226/`（qcom_battmgr/battery 修复）、`powertry/`（电源 overlay） |
| `input/keys-led/` | PMIC 按键、`qcom-pon`、PM8350C RGB LED 驱动与 overlay |
| `haptics/` | `awhaptic/`（AW86907 驱动源码）、`vibrator/`（震动配置/参数） |
| `nfc/` | SN110 NCI 内核模块构建与测试工具 |
| `usb-typec/` | Type-C UCSI/PD 模块脚本、USB-only QMP 补丁/配置、旧版 USB 脚本 |
| `i2c/` | `p60i2covl/`、`p60pcaovl/`（I2C/GPIO 扩展 overlay 与模块） |
| `sensors/` | `slpitry/`（SLPI overlay）、`scripts/`（QRTR/SSC/距离传感器/hexagonrpcd 脚本与补丁） |
| `bluetooth-wifi/` | `bttry/`（BT UART overlay 源码）、`scripts/`（BlueZ 安装/上电/GPIO 脚本） |
| `misc/` | `aliascan/`（DT alias 扫描模块）、`p60regctl.c` |

## 说明

- 触控当前版本：`touch/thp/v49/`（40×18 网格、10 点多指；v49 增加质心低通滤波和低压力幽灵触点拒绝，解决 GTK4 应用内点击无效/滑动异常）；旧版本 v44dbg~v48 保留用于回溯。
- 当前系统使用 7.3.11 内核，历史 6.17 的模块/配置主要保留在 `system/legacy-ubuntu/` 与 `docs/history/`。
- 常用一键修复工具在系统配置快照中：
  - Settings 包装脚本：`../system/arch-2026-12-26/denial-settings-p60.sh`
  - 硬件 GAMMA_LUT 重置：`../system/arch-2026-12-26/p60-gamma-reset.sh`
  - Vulkan layer：`../system/arch-2026-12-26/p60vklimit.c` / `libp60vklimit.so`
- 构建与验证日志：`../logs/`；历史开发报告：`../docs/reports/`。
