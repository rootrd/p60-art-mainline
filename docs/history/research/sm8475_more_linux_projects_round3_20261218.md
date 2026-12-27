# SM8475/SM8450 更多 Linux 项目调研（第 3 轮）— 2026-12-18

> GitHub repository search（sm8475，按更新时间分页）、仓库 Atom commit feed、raw 文件读来的新项目。只读：没碰手机、没改 ego；本机 O:\agent-tmp\wiki_nura\ 做了 blobless partial clone/元数据；没有编译。
> 前两份：wiki_nura_sm8450_research_20261218.md、ego_parallel_research_20261218.md；drivers/kernel/upstream-patches/README.md 已追加第 3 轮更正。

## 0. 首要：上一轮 3 条建议的更正

找到 royka1/diting-ubuntu（SM8475，Linux 7.2.10，DSI command mode 1220×2712，60/90/120Hz 都 device-tested）和 fotlim/xiaomi-thor-mainline（SM8475，command-mode DSC 真机成功）后：

1. **P60 是 dsi_cmd_mode，不要用 Marble 0015 的 /24 pclk 公式。**
   - diting 是 1220×2712、10bpc/8bpp、4 lane、command mode、DSC 1.1，文档写 “clean panel output at 60/90/120 Hz ... no DSC artefacts”，仍使用 mainline 的 bits_per_component * 3：1220×8/30=326 列；PCLK = 146,666,667 = 1.1 Gbit/s ×4 lane /30bpp。
   - Thor 的 command-mode 也 bpc10/bpp8 成功。Marble 0015 的 /24 是 video mode 的修法。
   - **P60 保留你加的 8/21 + 128,044,800 Hz 这条路线；drivers/kernel/upstream-patches/0001（0015 rebase）暂不要打。**
2. **不要用 Marble 0022 的 1:1:1 topology。**
   - P60 vendor：qcom,display-topology = <0x02 0x02 0x01>（2 DSC / 2 LM / 1 intf；p60-panel-node.dts 265、313 行）。
   - Thor 成功配方原话：“DSC 拓扑 = 2:2:1（num_dsc=2 / num_lm=2）… 单 DSC 只能压半幅 1440”；1:1:1 只出半屏。
   - 6.18.58 的 dpu_encoder_update_topology() 在 num_intf<2 且 catalog->dsc_count>=2 时本来就会设 num_dsc=2。**不要打 marble-0022。**
3. **0018（initial_lines）暂缓**：diting 的 133 个 patch 里没有它、Thor 成功也没提它；只在已出图但有噪声时再试。
4. 仍推荐 **0002（slice_per_pkt=2）**：diting 0098/0099 也解决 command-mode 2-slice-per-packet，Thor 成功配方也有 slice-per-pkt=2；**0020+0026 battery** 与 diting 0025/0091 同义。
5. 新注意点：6.18.58 的 dsi_host.c:873-875 是 DSI_TRIG_CTRL_MDP_TRIGGER(TRIGGER_NONE) + DMA_TRIGGER(SW)。Thor（6.14）的 command-mode 必须 thor,mdp-trigger=2（TE）才让 DPU→DSI 命令流触发（之前 TRIGGER_NONE 一直蓝屏）；diting 在 7.2.10 不用这个 hack 也可以。**若 pclk 通过、panel attached 后仍无帧，这是第一优先检查项。**
6. x800 讲的 mid-rework bug（dpu_encoder_use_dsc_merge() 写死 num_dsc=1）在 6.18.58 不存在；本树 630-632 行已按 hw_dsc[] 实际计数（我 grep 过）。

---

## 1. 新找到的 SM8475/SM8450 Linux 项目总览

| 项目 / 仓库 | SoC | kernel | 状态（README/文档） | 价值 |
|---|---|---|---|---|
| **royka1/diting-ubuntu** + **royka1/linux-diting** | SM8475 Xiaomi 12T Pro / Redmi K50 Ultra (diting) | Linux 7.2.10 stable + 133 本地 patch；Ubuntu 26.04 + Phosh | display/touch/GPU device-tested；60/90/120Hz clean；扬声器/双麦/通话/电池/充电/LTE/5G/IPA/suspend 等大量 device-tested | 与 P60 最像的 command-mode DSC 1220 宽屏成功样本 |
| **fotlim/xiaomi-thor-mainline** | SM8475 Xiaomi 12S Ultra (thor) | 6.14 era | display (DSI cmd-mode + DSC) ✅、Touch FTS5 ✅、Audio CS35L41 TDM ✅、A730 GPU ✅、battery/charge ✅、WiFi/BT ✅、ADSP ✅ | command-mode DSC 成功配方 + 反证 1:1:1；大量实地日志 |
| **aaronsb/sm-x800-linux** | SM8450 Galaxy Tab S8+ WiFi (gts8pwifi) | 7.2 mainline | 原生 KMS 120Hz display、touch、键盘、WiFi/BT、GPU；有 panel driver | 2800×1752 120Hz DSC 1.1 cmd-mode 的完整经验（DPU 拓扑/TCON ready） |
| **yzddmr6/linux-sm8450-liuqin** + **yzddmr6/xiaomipad-6pro-mainline** | SM8475 Xiaomi Pad 6 Pro (liuqin) | 6.17-based fork（sm8450-mainline），Ubuntu 26.04 GNOME | 120Hz 2880×1800 (NT36532 dual-DSI DSC) ✅、touch、GPU、4 CS35L41 speakers、WCD938x mic、battery、fast charging、fingerprint 等 | 成熟 SM8475 Ubuntu；有 AudioReach/TDM 与 display 适配 |
| **Shuaige77791/oneplus-acepro-linux-6.18-bringup** | SM8475 OnePlus Ace Pro (PLK110/cape) | 6.18.39 ACK/Android out-of-tree；不是 mainline | DTS overlay、vendor .ko、panel RM692E5、GPU/音频等 bring-up | 6.18 时代 Android 的 DSI/DSC、panel、AudioReach 实现 |
| **Xlie-Electronic-Customs/linux** | SM8450 OnePlus 10 Pro (negroni) mainline fork | 7.0 / 7.2 / 7.3 / 7.4-rc6-oplus-negroni-release 等 | wiki 说 120/90Hz 工作、60 artifacts；branch commits 有 s6e3hc3 120Hz 重点/多 DSC slice/A730 IFPC 等 | 另一个 SM8450 mainline 源，更新到 7.4-rc |
| **sm8450-mainline/fdt** | SM8450/SM8475 全 | - | “Downstream kernel devicetrees extracted from MIUI, HyperOS and LineageOS” (43 文件) | vendor DTS 数据来源 |
| **iLtanaka/linux-marble / pmaports** | SM7475（同族） | 7.2.8 | 见上一轮 wiki 报告 | Marble 的 DSC/audio/battery patch |
| **sm8450-mainline/linux** | SM8450/SM8475 | next-new / next（2025） | Pong、cupid、diting、yudi、sony 等 DTS | 上一轮已讲 |

---

## 2. diting-ubuntu / linux-diting（royka1）— SM8475 Linux 7.2.10，最贴近 P60

- https://github.com/royka1/diting-ubuntu （main；README 指 https://github.com/royka1/linux-diting 是 7.2.10 + patches-as-commits）
- 文档：docs/BRINGUP_STATUS.md（35KB）、docs/KERNEL_PORTING.md、docs/HARDWARE.md、docs/DECISIONS.md
- 补丁：kernel/patches/ 133 个，按编号 0001...；kernel/config/diting.config
- 设备：Xiaomi 12T Pro / Redmi K50 Ultra (diting)，SM8475。Ubuntu 26.04 LTS arm64 + Phosh。文档说 patch 未提交 upstream；base v7.2.10。

### 2.1 显示：device-tested 的 60/90/120 Hz command-mode DSC
- docs/BRINGUP_STATUS.md：Display ✅ “DEVICE-TESTED: Novatek RC parameters (6-bit BPG masking fixed), PPS byte-identical to the vendor calculation, link 1.1 Gbit/s/lane, 60/90/120 Hz switchable (patched phoc)”；“clean panel output at 60/90/120 Hz (owner-confirmed, no DSC artefacts)”。
- 面板 1220×2712，Novatek based AMOLED，DSC 1.1（10 bpc, 8 bpp），4-lane DSI command mode（0009 subject）——和 P60 的 1220×2700、10bpc/8bpp、2 slice、command mode 非常接近。
- 显示补丁：
  - 0009 drm/panel: Add Xiaomi 12T Pro 36 02 0b DSC command mode panel driver（508 行 driver + yaml；上电 vddio/vddd/vci、reset timing、big-endian brightness 0..2047）
  - 0011 drm/msm/dsi: Let panels supply DSC rate control parameters — 若 panel attach 前已填 rc_range_params 就保留；否则 mainline 总是 DSC 1.1 pre-SCR 表。引：“Some panel DDICs (Novatek ones set up by a vendor command) decode with fixed vendor-tuned parameters, and the encoder has to match them or every non-flat area is corrupted.”
  - 0012 drm/panel xiaomi l12 36-02-0b: Provide the vendor DSC rate control parameters（具体表）
  - 0015 “Run the link at the vendor rate” + adds 90/120 Hz：command mode 的 horizontal porches 只决定 DSI link rate；要让 link 落在 vendor 1.1 Gbit/s/lane，以 DSC 8bpp 4 lane 得 PCLK = 146,666,667 Hz。于是按 fps 调 hfront-porch（HFP(fps)=PCLK/(VTOTAL*fps)-326-16-86）。→ 值得 P60 对照：只要 pclk/fraction 不能任意取，可以反算 porch 让 mainline 的 pclk 对齐 vendor rate。
  - 0098 drm/msm/dsi: Support sending all DSC slices of a line（新增 MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT，modelled on linux-next next-20260729）；0099 drm/panel xiaomi l12: Send both DSC slices per packet（vendor qcom,mdss-dsc-slice-per-pkt=2）。→ 与 Marble 0016 同一需求、不同实现；P60 vendor 也是 slice-per-pkt=2。
  - 0105 clk: dispcc-sm8450: Fix disp_cc_mdss_mdp_clk_src ops；0106 clk: alpha-pll: Check Lucid Ole PLL status before configuring；0112 drm/msm/dsi: propagate clock failures and balance ...；0113 drm/msm/dpu: restore the core clock OPP vote before enabling ...。→ QoL/时钟失败处理，pclk 成功后看。
  - 与 Marble 0015 的 /24 不同（见 §0）；diting 是 mainline 7.2.10 的 bits_per_component*3。
- 刷新切换：0015 有 60/90/120 三套 timing + 按当前 mode 的 timing-switch；文档说 phoc 打 patch 才能切。P60 vendor 有 120@timing0、90@timing1、还有 fps 命令（8a codes），可参考 diting 怎么 build 3 modes 和选择 switch command。

### 2.2 diting 其他关键成果（对 P60 以后子系统）
- **电池/充电**：0025 qcom_battmgr: Handle firmware with BATT_CONSTANT_CURRENT（同 Marble 0020 意义）；0091 qcom_battmgr: Report charging current as positive（同 Marble 0026）；0093 Ignore the Xiaomi status messages（unsolicited opcode 0x50 每 480s，会在请求中途 ack → 提前返回）；0109 correct battery telemetry units；0110 don't wake the system on charger；0103/0104/0107 等 GPU fixes。
  - status：battery/charging device-tested，battery status/capacity/voltage/temp/model (L12_5000mah)/cycles via ADSP battmgr；UCSI typec port0 works。还有 “power_now/charge_counter units look off” 后来由 0109 改。
  - docs/HARDWARE.md 有完整 PMIC/charger/rail 说明可对照（pin 数值当然是 diting 的）。
- **AudioReach**：0022–0024、0047–0048、topology+UCM；两 CS35L41、TERTIARY TDM（“framed like I2S, inverted bit clock as on stock；a non-inverted TDM bit clock gives loud hiss”）；WCD938x 双麦 capture 经 TX codec DMA 3，channel map 验证；0045–0051 通话（AudioReach voice: VCPM, mailboxes, Fluence endfire ECNS）等。**都是 WCD938x/TDM，不是 VA DMIC**；可借的是 hostless voice graph / 拓扑 / UCM 做法。
- **GPU**：A730v3（FD730 GL ES3.2、Turnip Vulkan 1.4），runtime suspend workaround；patch 0027、0092、0103、0104、0107 等（7.2.10 的 a6xx，不能直接 apply 6.18）。
- **Touch**：0007/0008 新 st-ftm5 driver + 0100 Goodix GT9916 second source。P60 是 Huawei THP/S3911，不能抄。
- **Camera**：diting 的 status 说 camera 未开始（待确认；有若干 camera patches）。
- **Modem**：0029–0043 IPA v5.1 from XEC。

---

## 3. fotlim/xiaomi-thor-mainline — SM8475 Xiaomi 12S Ultra，command-mode DSC 真机成功

- https://github.com/fotlim/xiaomi-thor-mainline （main；1168 files）
- DOCUMENTATION.md（38KB，§5.1 显示）；out/PLAN-taskA-display.md（24KB）；out/research/audio-bringup.md（66KB）；out/STATUS-2026-11-30…12-09 系列；out/patches/ 与 patches/。
- README 状态：Display ✅（“DSI cmd-mode + DSC 全屏，整屏纯色轮播无噪点”）、Touch FTS5 ✅、Audio CS35L41 双扬声器 TERTIARY TDM ✅、GPU A730 ✅、ADSP/电池 ✅、WiFi/BT ✅。

### 3.1 DOCUMENTATION §5.1 的成功配方（原话，缺一不可）
1. **MDP 流触发源 = TE**（本地属性 thor,mdp-trigger=2）：以前设 TRIGGER_NONE，嵌入式 DPU→DSI 流根本不触发（“一直蓝屏”的主因）。其实 TE 是以 DSI TE 包回来的、能收到。
2. **DSC 拓扑 = 2:2:1**（num_dsc=2, num_lm=2）：单 DSC 只能压半幅 1440；**1:1:1 只出半屏**。
3. **slice_height = 50**（不是 25）：最后一块拼图；25 只出半屏/2 屏。vendor qcom,mdss-dsc-slice-height=0x32(50) 才对。
4. **slice-per-pkt=2、bpc=10/bpp=8、DSC_MODE=0x13、thor,no-from-fb（嵌入式通路）**。
5. 用户态最小 DRM 客户端 scripts/drmtest.c（dumb buffer + SETCRTC + page-flip）提交帧；只 fbdev 可能不触发。
- 面板：xiaomi,l1-38-0c-0a，1440×3200，10bit，DSC slice 720×50、2 slice；纯 cmd-mode。
- 另：dsi_bind -19 根因是 DTB 的 OF-graph 端口没连（panel_in endpoint）；修法是在 panel@0 的 port 与 mdss_dsi0_out 互指。
- 自定义 DT knob 只在 6.14 本地：thor,mdp-trigger、thor,no-from-fb、thor,slice-per-pkt、thor,bpc、thor,slice-height、thor,dsc-mode 等；不能直接当 mainline 属性用，但概念可借。
- patch 文件为整文件（patches/dsi_host.c 77KB、dpu_encoder_phys_cmd.c 24KB、dpu_encoder.c 83KB、dpu_hw_dsc_1_2.c 12KB、panel-xiaomi-l138-0c-0a.c、msm-dsi_host.c 等），不是 diff。

### 3.2 对 P60 的直接意义
- P60 vendor **display-topology = <2 2 1>** 与 Thor 成功一致 → 不要学 Marble 的 1:1:1。
- P60 vendor 有 TE pin：te-pin-select=1、te-check-enable、te-using-te-pin、te-dcs-command=1、GPIO 86 → 可尝试 qcom,te-source / MDP trigger TE。**6.18.58 mainline dsi_host.c 默认 MDP_TRIGGER(NONE)/DMA_TRIGGER(SW)；Thor 6.14 需要改成 TE 才 work**。若 8/21 成功后屏幕仍停在固件画面或纯色不刷新，先查这里。
- slice_height 不必采用 50（Thor 1440/720 的 vendor 值）；P60 vendor 的 12 是要的。Thor 的教训是“以 vendor 的 slice_height 为准”。
- Thor 的 DSI command mode 没采用 video mode（videomode underflow 不通）。

---

## 4. aaronsb/sm-x800-linux — SM8450 Galaxy Tab S8+ 的 120Hz DSC 1.1 现代经验

- https://github.com/aaronsb/sm-x800-linux （7.2 vanilla + local patches；README: mainline runs usably on Tab S8+：native KMS、2800×1752 OLED、120Hz、touch、Book Cover keyboard、WiFi/BT）
- 文档：docs/08-native-display.md（10.7KB）、device-facts/display-s6tuum1.md；panel driver pmaports-overlay/device/testing/linux-postmarketos-qcom-sm8450/panel-samsung-s6tuum1.c；很多 max77705 charger patches。
- 面板：S6TUUM1，2800×1752，DSI command mode，DSC 1.1，两个 1400px slice/line，120Hz；PPS 通过 vendor DCS register 0x9E 而不是标准 PPS 包；by hand vendor on-command。
- 三个 bug/经验（详见 08-native-display.md）：
  1. “2×2 console / 96 ms kickoff” 根因都是 dpu_encoder_use_dsc_merge() 在中途重构里**硬编码 num_dsc=1**：2 个 DSC encoder 被保留但没设 DSC_MODE_MULTIPLEX → 4 宫格。修复是 backport upstream **b6090ffb30f3**（按真实 hw_dsc[] 块数计数）。我们的 6.18.58 已经修（622-632 行按 hw_dsc 计数）。
  2. “takeover mode”：直接用 ABL 留给的 panel 状态（不 reset/init）验证 DPU/DSI/DSC 路径；把 “pipeline 坏” 与 “reset+init 路径坏” 分开。
  3. **Anapass TCON ready GPIO（tlmm 1）**：reset 后 TCON boot ~330ms，必须 wait ready（flat 200ms+poll up to 300ms）才能发 HS 命令；不然命令静默无效。Samsung 硬件，P60 不需要；但 “先确认 vendor-specific ready 信号” 的教训有用。
- 这个项目也用过 hardcode 1:1:1 的 snapshot；作者说 2800px needs 2 LM，打了 width-aware 的 “dpu-dsc-topology-wide-mode.patch”。→ 2:2:1 对宽屏很重要。
- 也是 120Hz DSC cmd-mode 在 SM8450 能工作的外部证据（SM8450 与 SM8475 同 DPU 8_1）。

---

## 5. yzddmr6 的 liuqin（Xiaomi Pad 6 Pro, SM8475）— 成熟 Ubuntu 移植

- 内核：https://github.com/yzddmr6/linux-sm8450-liuqin branch liuqin-6.17；基于 sm8450-mainline/linux。
- 用户空间/文档：https://github.com/yzddmr6/xiaomipad-6pro-mainline （Ubuntu 26.04 GNOME，README.en.md）。
- README 功能：✅ 120 Hz（2880×1800，Novatek NT36532，dual DSI，DSC）；✅ touch；✅ manual brightness（KTZ8866）；✅ 4×CS35L41 AudioReach 扬声器；✅ WCD938x SoundWire/LPASS ADSP 单麦 48kHz；✅ GPU（A730/Freedreno/Turnip）；✅ battery+charging（MiPPS/PD PPS）；✅ SLPI sensors、指纹、WiFi/BT 等。
- 最近 commits（liuqin-6.17 Atom 20 条 2026-11-16 前）：qcom_battmgr: report QC chargers as a DCP on liuqin、draw 500 mA from a computer port、test the SM8475 protocol with KUnit、clk: alpha-pll: Check Lucid Ole PLL status、clk: dispcc-sm8450: Fix disp_cc_mdss_mdp_clk_src ops、power: qcom_battmgr: keep liuqin awake on wired chargers、correct SM8475 battery telemetry units、Input: nt36523: calibrate the panel follower after scanout starts、drm/panel: Allow powering on panel follower after panel is enabled、drm/msm: vmalloc fall back for msm_gem_submits 等。
- 与 P60：SM8475 的 battery 代码与 diting/Marble 相互印证；display 是 dual DSI + DSC，不是 P60 的单 DSI；touch 是 NT36532；mic 是 WCD938x，不是 VA DMIC。
- history 有全部 kernel commits；6.17 近似版本与当前 P60 更近，适于对照 QoL clk/battmgr 补丁。

---

## 6. 其他新发现（可后续挖）

- **Xlie-Electronic-Customs/linux**（OnePlus 10 Pro negroni, SM8450）branches 7.0/7.2/7.3/7.4-rc6-oplus-negroni-release 等。Atom 看到 7.4 branch commits：drm/panel: panel-samsung-s6e3hc3: set FHD 120Hz mode as prefered、add multiple DSC slices、drm/msm: add multiple DSC slice_height and slice_width、drm/msm/adreno: Add IFPC for a740 and a730、q6apm-dai: Accept S32_LE playback、oplus_battmgr 等。与 wiki “60/90/120 switch works (60 artifacts)” 对得上。
- **Shuaige77791/oneplus-acepro-linux-6.18-bringup**：Android ACK 6.18.39 + out-of-tree modules/DTS overlays，非 mainline；OnePlus Ace Pro (PLK110/cape, SM8475)。适合看 6.18 时代 Android Display/AudioReach 具体实现。
- **sm8450-mainline/fdt**：43 个 downstream MIUI/HyperOS/LineageOS DTS；可找其它 SM8450 机型 panel 节点的参数。
- GitHub repo search 还看到 lolipuru/kernel_lenovo_sm8475-modules（Lenovo SM8475 厂商模块）、Phone-2-Development/kernel_nothing_sm8475*、LineageOS/android_kernel_motorola_sm8475、NothingOSS/android_kernel_msm-5.10_nothing_sm8475 —— 都是 downstream Android vendor kernels/modules，非 mainline；可查 vendor 行为。
- **UniXNU/XNU 一类**（qiumochen/UniXNU-zizhan、UniXNU-liuqin 等）不是 Linux；本轮不取。
- aaronsb/sm-x800-linux 文档 device-facts/display-s6tuum1.md 有更精确的 DSC/DPU/DSI 故障细节。

---

## 7. 给 lead 的下一步（按当前显示状态）

1. 8/21 后若 pclk -EINVAL 消失：不要打 0001（/24）也不要打 0022（1:1:1）。按 vendor 2:2:1；dpu_encoder_update_topology 仍 num_dsc=2 就保持。
2. 打 0002 slice_per_pkt=2 并设 dsi->dsc_slice_per_pkt=2（或抄 diting 0098 的 MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT 思路）。
3. 若显示仍不刷新 → 对照 Thor 的 TE trigger 路线：6.18.58 的 DSI_TRIG_CTRL_MDP_TRIGGER(NONE)；尝试改成 TE（或 qcom,te-source、TE pin configure）。也看 diting 7.2.10 是否有相关后续修复。
4. 出图异常：再依次试 0018（initial_lines）→ 看 0105/0106/0112/0113 等 diting QoL 修复 → Thor 的 slice_height 教训。
5. 电池可并行：0020+0026 或抄 diting 0025/0091；然后按 diting 0109/0093 处理单位和 0x50 干扰。
6. Audio：看 diting 的 hostless voice / HFP rate；P60 VA DMIC 没找到新的成功；仍按上一轮 hdk DTS + bc5e52db13 猜。
7. 长期看 diting 的 7.2.10 display patch stack（0009–0015/0098/0099/0105/0106/0112/0113）比 6.18.58 晚很多。

---

## 8. 新用到的确切路径/链接

- diting docs：https://github.com/royka1/diting-ubuntu/blob/main/docs/BRINGUP_STATUS.md、.../docs/KERNEL_PORTING.md、.../docs/HARDWARE.md
- diting patches：https://github.com/royka1/diting-ubuntu/tree/main/kernel/patches
- diting kernel：https://github.com/royka1/linux-diting
- Thor：https://github.com/fotlim/xiaomi-thor-mainline ；DOCUMENTATION.md；out/PLAN-taskA-display.md；out/research/audio-bringup.md；out/STATUS-2026-12-09.md；patches/*
- x800：https://github.com/aaronsb/sm-x800-linux ；docs/08-native-display.md；device-facts/display-s6tuum1.md；pmaports-overlay/.../panel-samsung-s6tuum1.c
- liuqin：https://github.com/yzddmr6/linux-sm8450-liuqin (branch liuqin-6.17)；https://github.com/yzddmr6/xiaomipad-6pro-mainline
- AcePro：https://github.com/Shuaige77791/oneplus-acepro-linux-6.18-bringup
- XEC：https://github.com/Xlie-Electronic-Customs/linux
- fdt：https://github.com/sm8450-mainline/fdt
- 本地 clone 全部在 O:\agent-tmp\wiki_nura\：diting-ubuntu、linux-diting、xiaomi-thor-mainline、sm-x800-linux、oneplus-acepro-linux-6.18-bringup、linux-sm8450-liuqin、xiaomipad-6pro-mainline、fdt 等。
