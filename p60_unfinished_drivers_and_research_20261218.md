# P60 Art（MNA-AL00A / SM8475）未完善驱动清单 + 网上资料（2026-12-18 08:20 整理，暂停前）

> **08:45–08:53 最新：round45 原生显示 live 尝试（evidence244）已把 v40 的 SMMU fault 绕开（mdss 加 qcom,sc7180-mdss 兼容 → identity），当前停在 msm_dsi refgen supply / msm_dpu adev bind -19 / panel attach -ENODEV，尚无 /dev/dri。详见 round45_display_try_20261218.md。overlay 18/19 和 DRM 模块仍留在机上。**

依据：p60-doc-staging 的 HANDOFF_FOR_NEW_SESSION_round43_paused.md §4、status_updated.md 顶部、evidence243。当前手机仍是同一 boot（b9e76b46…，2026-04-28T04:43:27Z uptime 32073.37），最后实际 PCM 采集是 round51。

## 1. 未完善/未适配的驱动清单（按优先级）

| # | 子系统 / 驱动 | 现状 | 缺什么 / 下一步 |
|---|---|---|---|
| 1 | 音频 VA DMIC 采集（lpass-va-macro + q6apm + lpass-lpi pinctrl） | 卡能注册，hw:0,2 可 open/start，DAPM 全 On，曾拿到 4800 帧但全零；round32 后连 DSP completion 都没了（TOTAL_FRAMES=0）。从未有非零 PCM。 | 根因未知；安全读源已很多，只剩重置 audio_pd/ADSP 或重启才能清状态（红线待用户批准）。先不改参数、不重跑旧实验。 |
| 2 | 显示 DRM/DSI/MDSS + 背光 | 只见 UEFI simplefb 1220×2700（fbdev），无 /dev/dri、无原生 DRM、无亮度控制。 | 要新 DTB 完整 MDSS/IOMMU/DSI 交接、P60 panel driver、背光（PM8350C LPG / WLED 可能）；主线 sm8450 mdss 支持自 v6.3，HDK display card / Novatek NT36672E patch 可参考，P60 panel 型号待查。 |
| 3 | 触摸（Huawei THP / Synaptics S3911，SPI6） | p60thp_input 曾 probe、0x25 config 成功，但只有 idle 无真实帧；按用户要求已 rmmod，当前无 /dev/input、无触摸。 | THP SPI 协议/上报还需对；网上 Huawei THP 框架（kernel THP）可看；勿未经用户同意重载。 |
| 4 | 电源 / 充电 / 电池（power_supply） | 未适配：没有 power_supply。 | SM8450 用 pmic_glink + qcom_battmgr（固件在 SOCCP），需确认 P60 固件与 GLINK 通道；参考 r0q 用 max77705 的 DTS；2026-10 有 qcom_battmgr USB type 补丁。 |
| 5 | 温度/ADC（iio） | 19 个 channel 已注册，SID5 ghost 已修；但 pm8350b_wl_chg_therm 恒 130048，部分读数物理准确度没校验。 | 小项，非优先。 |
| 6 | Wi-Fi（wlp1s0 / WCN6855） | 运行时可连网（wpa_state COMPLETED），p60-wifi.service active enabled；靠 11 个模块重载，冷启动持久化从未验证。 | 冷启动/自启动与固件加载顺序；WCN6855 mainline 电源序列 patch 可参考。 |
| 7 | 蓝牙（hci0） | 曾 UP RUNNING，BLE scan 有结果；地址是临时 LAA 02:60:00:00:00:01，无 boot service、无持久化、无配对/音频。 | 找厂 MAC 来源（NVM/efivar 未找到）；不要碰 BT 固件/rfkill；持久化与 mainline WCN6855 BT 配置。 |
| 8 | 摄像头 CAMSS | 未开始。 | 2026-10 有 [PATCH 0/7] media: qcom: camss: Add Waipio (SM8450) CAMSS support；需 P60 摄像头模组与 DTS。 |
| 9 | GPU（Adreno 730 / freedreno） | 未适配，无加速，只有 simplefb。 | linux-firmware 已有 sm8450 GPU 固件；mainside A730 支持已有，需 IOMMU/显示通路先打通。 |
| 10 | 传感器 | 未开始。 | 低优先。 |
| 11 | 冷启动持久化（整体） | runtime overlay/insmod 链全部是运行时；冷启动从未验证。 | 重启会清掉 runtime 状态（当前不能主动重启，红线）。 |

说明：已可用的包括 USB gadget（RNDIS+ACM）、SSH、WSL 构建；Debian 12 XFCE 已运行在 /dev/sda42。

## 2. 手机 UI 的问题（用户问“不是有专用的 Linux 桌面么？”）
- 有，但都是带手机 shell 的发行版或用 GNOME/KDE 的移动版：Phosh（Purism/Librem，GNOME 系）、Plasma Mobile（KDE）、Lomiri（UBports/Ubuntu Touch）、Sxmo、GNOME Mobile（GNOME 46+ 的 mobile shell）。它们是 shell/桌面，不是驱动。
- 当前 Debian 12 rootfs 里装的是 XFCE（为在 simplefb 上先跑起来），没有装这些手机桌面。
- 现在的真正阻塞不是桌面而是底层：1) 没有原生 DRM/DSI/panel 驱动，只是 UEFI simplefb，无法旋转/调背光/正常缩放；2) 触摸驱动 p60thp_input 已被卸载，无 /dev/input；3) 没有 GPU 加速。装了 Phosh/Plasma Mobile 也只能看到一个不适合手机的大屏 framebuffer，且不能触摸。
- 建议顺序：先显示（DRM/DSI/背光）与触摸可用，再装 Phosh 或 Plasma Mobile（Debian 12 仓库可用）替换 XFCE；可选 GNOME Mobile。如果只是想让现有 XFCE 看起来像手机，也可以先强制大字号/缩放+虚拟键盘试试，但触摸问题仍在。

## 3. 今天早上分批网上找的资料（检索于 2026-12-18 08:2x，主机 web_search；链接为外部资料，不是 P60 固件证据）

### 批次 1 — 显示/DRM/DSI/panel/背光
- sm8450 mdss/dsi 节点示例: android.googlesource.com/common … arch/arm64/boot/dts/qcom/sm8450.dtsi（mdss_dsi0: dsi@ae94000, qcom,sm8450-dsi-ctrl）；主线 sm8450 MDSS 支持自 v6.3。
- [v2,08/10] arm64: dts: qcom: sm8450-hdk: Add display card overlay — patchwork.freedesktop.org/patch/773559/：backlight 用 PM8350C LPG PWM（PM8350C GPIO8 LCD_PWM）+ PM8350 GPIO9（LCD_WLED_EN）pwm-backlight。
- drm/panel: novatek-nt36672e: Add SM8450 HDK display card — patchwork.freedesktop.org/series/177012/（来源 CLO display-devicetree，DSI panel dtsi）。
- [PATCH v3 0/3] SM8450 QoL changes (dispcc) — lore.kernel.org/linux-clk/…（dispcc 更新）。
- [PATCH v2 5/5] arm64: dts: qcom: Add pixel 1 stream for displayport — dri-devel 2025-May/508367。

### 批次 2 — 触摸 + 电源/充电
- Huawei THP (Touch Panel Host Processing) 框架：DeepWiki “USB, Audio, and Peripheral Drivers” hongmengkernel 条目 (deepwiki.com/5-Super-Rookie-5/hongmengkernel/3.9-usb-audio-and-peripheral-drivers)；HiSilicon/Huawei THP 相关驱动可检索 huawei_thp / touchscreen host processing。
- [PATCH v5 0/5] soc: qcom: pmic_glink: Add support for battery management running on SOCCP — lore.kernel.org/linux-devicetree/…（qcom_battmgr_of_variants…）。
- [PATCH 0/5] arm64: dts: qcom: r0q: enable more peripherals — Samsung Galaxy S22：max77705 charger + fuel-gauge（属三星板，不是 P60 硬件证据，只作 DTS 写法参考）。
- LKML: power: supply: qcom_battmgr: report the USB type from USB_ADAP_TYPE — lkml.org/lkml/2026/10/7/874（SM8350/8450/8550 固件家族）。

### 批次 3 — Wi‑Fi / 蓝牙 / 摄像头 / GPU
- [PATCH v6 0/6] arm64: dts: qcom: enable Bluetooth and WLAN on sc8280xp and sm8450 boards — lore.kernel.org/…（WCN6855/qca6490 电源序列、wcn6855 power sequencing 与 BT 板级 dts）。
- Bluetooth 默认地址 00:00:00:00:5A:AD 问题与 HCI_QUIRK_USE_BDADDR_PROPERTY 的 upstream patch 讨论（puma-linux 引用）；我们已用临时 local-bd-address，厂商 MAC 未找到。
- [PATCH 0/7] media: qcom: camss: Add Waipio CAMSS support — lore.kernel.org/linux-media/…（2026-10，SM8450 摄像头子系统，CSIPHY 参考 X1E80100）。
- Adreno 700/A7xx 支持（A730/A740）upstream 讨论；linux-firmware qcom/sm8450 已有 GPU 固件和 SM8450-HDK-tplg.bin。

### 批次 4 — 音频（今早已做，见 evidence243）
- sm8450-hdk.dts / cupid 的 VA Capture 用 TX_CODEC_DMA_TX_3(=120)，是从 WCD capture 链复制的，不是已验证 VA 例子。
- 已验证的 VA-DMIC 例子用 VA_CODEC_DMA_TX_0(=110)：qrb4210-rb2 patch 13/14（Alexey Klimov，2024-12-12）的 amixer 序列；X1E80100 Yoga Slim 7x 的 DMIC 报告。我们的 p60card110 选 110 与之一致。
- Acer x1p42100 的零采集报告：缺 pinctrl / vdd-micb / qcom,dmic-sample-rate；我们的 live DT 三者都有。
- 没有新的安全上机变量；根因仍是 round32 之后 DSP 不再回 DATA completion。

## 4. 18:00 之后的建议顺序
1. 先评估能否取得用户批准做一次受控重启 / audio_pd 重置（否则音频状态解不开）。
2. 显示：找 SM8450 MDSS/DSI 的现成驱动和 HDK display card / panel 补丁，确认 P60 panel 型号与背光，这是手机 UI 的根。
3. 触摸：Huawei THP 协议，需要用户同意才能重载 p60thp_input。
4. Wi‑Fi/BT 冷启动持久化、电量计/充电（battmgr）排后面。
**补充（08:33–08:50）：** 按手册的复用调研法做了第二轮检索，最关键的新发现是 SM8450 MDSS 的 SMMU identity 兼容补丁（upstream d149c8b2c0146a…，未在我们 6.17 树内）——正是 v40 原生显示 attempt 的 context fault 根因。详见 p60_research_round2_20261218.md。

5. 不要动旧红线：不重启/sysrq、不写 clock/PM/regulator/GFMUX、不 rmmod pinned、不碰 BT/WiFi/ADSP 旧目录固件、不访问 O:。
