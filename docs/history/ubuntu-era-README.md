# Ubuntu 24.04 (noble) 侧脚本与持久化服务（2026-12-22 更新）

这些脚本/unit 当前部署在设备上（主要在 `/usr/local/sbin`、`/etc/systemd/system`、`/opt`）：

## 原有 / 触控与显示基线

- `p60-touch-cal.sh` — X 启动后等待 `p60thp` 并设置 identity CTM（v46 驱动已直接输出全屏屏幕坐标）。
- `p60-dpi96.sh` — X 启动后 `xrdb -merge Xft.dpi:96`，关闭屏保/DPMS。
- `p60-nodrm.conf` — `/etc/modprobe.d/` 黑名单，阻止 udev 自动加载 `qmp-combo → aux_bridge → drm`。
- `p60-usb-late.sh` — 旧的 `modprobe phy-qcom-qmp-combo` 路径（会拉入 DRM），现在仍保持禁用，仅作历史参考。

## 2026-12-22 新增固化（均无 DRM 依赖）

- `p60-qmp-usb-only.patch` — 内核 QMP Combo Kconfig/Makefile USB-only 变体补丁。
- `p60-usb-phy.sh` + `10-usb-phy.conf` — 从 `/opt/p60usb/modules` 解压并 `insmod` `typec → qmp-usbc → qmp-combo`，启用 `p60-usb-phy.service` 并让 `p60-usb-gadget.service` 等待它。
- `p60-audio-up.sh` + `p60-audio-up.service` + `p60-audio-mix-ioctl.py` — ADSP/q6/APR/VA macro + `SM8450HDK` 声卡；先加载 `snd-soc-tfa9872.ko`，再加载 `p60audioout.ko`（TFA9874 + Senary MI2S link + i2c node + `dai@93` bclk clock child）；设置 DMIC 及 LPI GPIO10/11/15/16 `i2s2_*` pinmux；直接 ALSA ioctl mixer。
- `p60-senary-mi2s-tfa9874.patch` — 内核补丁：Senary MI2S DAI（147/148）、APM_PORT_MAX=149、`audioreach_i2s_set_media_format` 的 `lpaif_type`、MI2S BCLK/MCLK 时钟控制、S32_LE BE 格式、TFA9872/TFA9874 S32_LE + P60 vendor init 表。
- `p60audioout.dts` — 音频覆盖层 DT 源（TFA9874 i2c、p60-snd card、bedais `dai@93` clocks）。
- `p60-topology-senary.patch` + `audio-topology/SM8450-HDK-tplg.bin` — Senary MI2S/MFC S32_LE 拓扑图（WSA/PRIMARY, SD1）。
- `audio-modules/` — 编译好的 6 个音频模块（`p60audioout.ko`、`snd-soc-tfa9872.ko`、`q6apm-lpass-dais.ko`、`snd-q6apm.ko`、`snd-q6dsp-common.ko`、`snd-soc-sc8280xp.ko`）。
- `audio-build.txt` — 模块与拓扑的构建命令和校验值。
- `p60-audio-play-test.py`、`p60-audio-spectrum-test.py`、`p60-audio-capture-test.py` — 播放/回采/录音验收脚本（设备上在 `/opt/p60audio/tools/`）。
- `p60-bt-up.sh` + `p60-bt-up.service` + `p60-hci-up.py` — WCN6855 `serial@894000`（3.2Mbps）+ QCA 固件 + `hci0` + raw HCI 上电。
- `p60-bt-bluez-install.txt` — BlueZ 5.72 + 依赖的离线安装记录（设备已 `bluetooth.service` enabled/active）。
- `p60-slpi-up.sh` + `p60-slpi-up.service` — SLPI overlay + `fastrpc.ko` + `hexagonrpcd`，root 为 `/opt/p60sensors`（P60 vendor + ODM 配置，排除 `cape_dynamic_sensors.json`）。
- `p60-ssc-probe.py`、`p60-ssc-discover.py`、`p60-ssc-read.py`、`p60-ssc-read-any.py`、`p60-ssc-attrs.py` — QRTR SSC 枚举/任意传感器采样/属性脚本（设备上在 `/opt/p60slpi/tools/`）。
- `p60thp-v45-to-v46.patch` + `touch-modules/p60thp_input.ko` — 触控驱动 v46：40×18 全网格、offset=4、raw row→screen X / col→screen Y、独立 debugfs 快照缓冲；替换设备 `/opt/p60touch/p60thp_input.ko`。
- `p60-touch-survey.py`、`p60-touch-verify.py`、`p60-touch-verify5.py` — 全屏采点/9 点验证/冷启动 5 点验证脚本。
- `touch-build.txt` — 触控模块构建命令、SHA-256 与帧/映射说明；`touch-evidence/` 保存 survey2.log 与 verify1.log。

## 当前启用的 systemd 服务

```text
p60-usb-phy.service       enabled/active
p60-usb-gadget.service    enabled/active
p60-wifi.service          enabled/active
p60-audio-up.service      enabled/active
p60-bt-up.service         enabled/active
p60-power-adc.service     enabled/active
p60-slpi-up.service       enabled/active
p60-touch.service         enabled/active
p60-touch-cal.service     enabled (oneshot, 设置 identity CTM)
bluetooth.service         enabled/active
```

说明：设备根分区为接近满的 2GB ext4；当前约 62–64MB 空闲（已 vacuum journal）。传感器配置/模块放在 `/opt`，SLPI 配置根实际位于 `/opt/p60sensors`。SLPI 冷启动后需等待约 1 分钟再查询传感器。参考根目录报告 `../P60_AUDIO_BT_SENSORS_ONE_SHOT_2026-12-22.md`、`../P60_TOUCH_FULL_GRID_FIX_2026-12-22.md`。
