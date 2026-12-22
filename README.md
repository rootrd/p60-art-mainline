# P60 Art (MNA-AL00A / SM8475) — mainline Linux full-driver bring-up

Private working archive: docs, patches, evidence, driver sources and small module binaries from the P60 Art mainline port (2026-12-15 → 2026-12-22).

## ⚠️ 2026-12-22 最新状态（先看这个）

**当前手机仍跑 Ubuntu 24.04 + d428 (DRM=m) 内核，但用 no-DRM 的 USB-only 路径恢复了 USB，并补齐了音频采集、蓝牙控制器、ADC/电池和 SLPI/SSC 传感器。**

- ✅ 显示：simplefb + Xorg fbdev 1220x2700（`/dev/fb0`，无 `/dev/dri`）；未加载 DRM/AUX
- ✅ USB：USB-only QMP（`typec → qmp-usbc → qmp-combo`，不依赖 DRM）+ RNDIS/ACM gadget；UDC `a600000.usb`，`usb0=192.168.42.1/24`，USB SSH 已验证
- ✅ 音频：ADSP/q6/APR + `SM8450HDK` 声卡；VA DMIC0 录音非零 PCM（4800 帧，peak 3144/21165，nonzero 4598/4769）；播放/耳机路由未测
- ✅ 电池/充电与 ADC/thermal：`p60-power-adc.service` 自动恢复；电池状态/容量/电压/电流/USB online、19 路 IIO、37 个 thermal 节点
- ✅ 蓝牙：WCN6855 UART `serial@894000` @3.2Mbps + QCA 固件下载完成；`hci0`、BD_ADDR `01:00:00:00:60:02`，HCI 命令与 LE scan 成功；真实配对/BlueZ 用户态未测
- ✅ SLPI/SSC 传感器：`remoteproc1` running（`qcom/sm8450/slpi.mdt`）+ FastRPC + `hexagonrpcd`；枚举 `accel`、`gyro`、`ambient_light`、`proximity`、`mag`、`motion_detect(lsm6dso)`；真实加速度约 `(0.09, 0.38, 9.86) m/s²`
- 🟡 触控：当前仍只有中央有效区；边缘问题未解决
- ❌ 相机 CAMSS、Modem、GPU/DRM 显示栈仍未恢复

**下一目标建议见 [NEXT_TARGETS_20261222.md](NEXT_TARGETS_20261222.md)**：首选音频播放输出（耳机/扬声器路由），随后是 SLPI gyro/ALS/proximity/mag 样本验证和蓝牙真实配对；GPU/DRM 列为高价值高风险后续项。

完整当前状态见 **[STATUS_20261222_ubuntu_usb_audio_bt_slpi.md](STATUS_20261222_ubuntu_usb_audio_bt_slpi.md)**；本轮详细记录：
- [P60_USB_ONLY_QMP_PERSIST_2026-12-22.md](P60_USB_ONLY_QMP_PERSIST_2026-12-22.md)
- [P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md](P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md)
- [P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md](P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md)
- [P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md](P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md)
- 设备侧脚本/unit 在 `ubuntu/`

## Status 2026-12-20 (Ubuntu switch snapshot — historical)

**以下为 12-20 切换 Ubuntu 后的历史快照，其中 USB/音频/ADC/蓝牙/SLPI/SSC 已于 12-22 恢复。**

- ✅ 显示：simplefb + Xorg fbdev 1220x2700，XFCE 4.18 中文桌面正常（无 /dev/dri）
- 🟡 触摸：只有屏幕中央 1:1（x 84–1004, y 130–2479）；边缘够不到、原因待查（怀疑 40×19 网格被截断成 600）
- ✅ WiFi ath11k + SSH root
- ❌ USB / 音频 / ADC / SLPI / 蓝牙 / SSC / 相机 当时均未恢复
- 为了不让 drm 自动加载（加载后 simplefb 画面会冻结），`/lib/modules` 已挪到 `/lib/modules.off`，并拉黑 qmp-combo/typec/aux_bridge

**仍然欢迎帮助的问题**：触控边缘有效区、drm 加载导致 simplefb 冻结、a6d8 Xorg OOM、GPU/DRM 显示栈恢复。
→ 详细见 **[STATUS_20261220_ubuntu_touch_help_wanted.md](STATUS_20261220_ubuntu_touch_help_wanted.md)**（复现/证据/猜想都在里面，欢迎 issue / PR）


> No OS/disk images are included. Kernel Image / rootfs / firmware images are intentionally not committed; see round docs for their reproduction steps.

## Status 2026-12-19 morning (Debian + DRM=y kernel — historical)
- ✅ Display: 1220x2700 @120Hz (DPU+DSI CPHY+DSC 2 slices), XFCE on top, DPMS 120s auto-sleep
- ✅ GPU: Adreno 730 initialized (`gpu-initialized: 1`) with the P60 vendor-signed a730_zap.mbn extracted from vendor erofs
- ✅ Audio: ADSP/q6APM + VA DMIC0 non-zero PCM capture
- ✅ Battery/charging via pmic-glink + qcom_battmgr (current sign patched for huawei,p60-art)
- ✅ ADC/thermal: 19 IIO channels (pm8350/pm8350b/pmk8350/pmr735a)
- ✅ WiFi WCN6855 ath11k (wlp1s0, DHCP)
- ✅ SLPI remoteproc running
- ✅ Touch: Synaptics S3911 0xc0 1590B frame → 40x19 capacitance grid → centroid → evdev ABS_MT; `/dev/input/event1`; X input device id=7
- 🟡 Bluetooth WCN6855: hci0 created, UART 0xfc00 (QCA version) still times out — in progress
- 🟡 Phone UI: XFCE 2x scaling, top bar 36px, dock 64px icons, desktop icons hidden; launcher/full-screen polish pending
- ❌ SSC sensor userspace, Camera CAMSS — pending/limited by mainline support

## Key docs
- `STATUS_20261222_ubuntu_usb_audio_bt_slpi.md` — 2026-12-22 当前状态（USB/音频/蓝牙/SLPI 固化）
- `NEXT_TARGETS_20261222.md` — 下一阶段硬件目标与推荐顺序
- `P60_USB_ONLY_QMP_PERSIST_2026-12-22.md` — USB-only QMP 固化
- `P60_AUDIO_VA_DMIC_PERSIST_2026-12-22.md` — VA DMIC 音频固化
- `P60_BLUETOOTH_WCN6855_PERSIST_2026-12-22.md` — 蓝牙 WCN6855 固化
- `P60_SLPI_SSC_SENSOR_PERSIST_2026-12-22.md` — SLPI/SSC 传感器固化
- `p60_master_driver_checklist_20261218.md` — 全设备调查 + 驱动适配总清单
- `round49_display_120hz_lit_20261218.md` — 120Hz display
- `round50_audio_nonzero_pcm_20261218.md` — VA DMIC capture
- `round52_battery_charger_telemetry_20261218.md` — battery/charger
- `round53_touch_thp_autoload_20261218.md` — touch autoload
- `round55_night_gpu_adc_slpi_ui_20261218.md` — GPU solved / ADC / SLPI / UI
- `round56_bluetooth_hci0_timeout_20261218.md` — BT progress
- `round58_touch_working_20261219.md` — touch decode & evdev verified
- `round54_touch_report_enable_20261218.md` — touch enable-report experiments
- `openharmony7_port_feasibility_20261219.md` — OpenHarmony 7 port research
- `src/` — latest WSL driver source trees (p60thp_v45 = working touch, p60bttry, p60gputry, p60slpitry, p60powertry, p60aliascan, p60thp_v44dbg)

## Device tree overlays / boot model
P60 boots the kernel as EFI BOOTAA64.EFI from the `cache` vfat partition. Runtime DT overlays are applied by small modules built in `src/`: display/gpu (p60gputry), power (p60powertry: pmic-glink), SLPI (p60slpitry), BT UART18 (p60bttry), touch (p60thpovl in docs), ADC v44, etc.

## Notes
- Docs include long evidence logs and test commands used during bring-up.
- Module `.ko` binaries and small firmware pieces appear where needed for reproduction; kernel images, rootfs tarballs, full firmware images are excluded.
