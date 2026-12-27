# Nura wiki 同 SoC（SM8450/SM8475/SM7475）调研 — 2026-12-18 第二轮

> **第3轮更正（重要）：本文 §0 的 Marble 0015(/24) 与 0022(1:1:1) 两条对 P60 command-mode 不适用；见文末 §9。**

> 只读调研：web_fetch 读 Nura Wiki（MediaWiki raw 接口）、GitHub API/raw、并在本地 O:\agent-tmp\wiki_nura\ 做了 blobless 的 git 元数据 clone；对 ego 只做了只读 ssh 检查和 git apply --check（stdin，无文件写入）。没有碰手机，没有改 ego 文件，没有编译。
> 所有对 ego 的 ~/p60-mainline/linux 的 apply --check 结果与 6.18.58 源码为准；不代表真机通过。

## 0. 最值得马上看的结论

1. **Marble（POCO F5 / Redmi Note 12 Turbo，SM7475）有一个 Linux 7.2.8 的完整社区 port，60 个 pmaports 内核补丁**。它和 P60 的显示配置同类：10bpc、8bpp、2 个 slice/line、qcom,mdss-dsc-slice-per-pkt = 2、120Hz。它踩过/修过的 DSC 坑，P60 很可能马上遇到：
   - **0015：10bpc 的 pclk 公式**。mainline 用 bits_per_component * 3 (30) 算；Marble 说 DPU→DSI 固定 24 bits per pclk，改为 /24。对 P60：旧 128,044,800 Hz → 新 **154,638,720 Hz**。**8/21 比例仍成立**（byte/PLL 也同比变大：bit_clk 336.1168→405.9266M，byte 48.0168→57.98952M，8/21→154.63872M）。所以现在加的 {8,21} 如果让 pclk -EINVAL 消失但画面不对/underflow，先看 0015。
   - **0016：mainline 6.18.58 只支持 slice_per_pkt=1**。P60 vendor DTS 行 274 是 **1 个 packet 装 2 slice**（slice_width 610 ×2）；Marble 加 dsi->dsc_slice_per_pkt 字段/逻辑。需在自己 panel driver 设 2。
   - **0018（DSC initial_lines 的 Hardent 模型）** 和 **0022（DPU 1:1:1 DSC topology）** 在 ego 6.18.58 上 **git apply --check 直接 RC=0**。
   - 0017（Novatek 专用 RC）、0019（video-mode 只编一次 DSC）等见 §3.2。
2. **Marble 的电池补丁 0020/0026 在 6.18.58 上 git apply --check 直接 RC=0**，且 Marble 作者有同 SM8475 实测：
   - SM8475 firmware 在 battery property id 12 插了 BATT_CONSTANT_CURRENT，后面全 +1（0020）；
   - SM8475 充电时 CURRENT_NOW 为负，要取反（0026）。
   P60 的 p60.dtb pmic-glink 确有 qcom,sm8475-pmic-glink compatible，会命中 0020 的自动检测。
3. **Marble 7.2 还有一条听起来正好治“DSP 不回 completion”的 commit：bc5e52db13 “audioreach: align shared memory read done v2 descriptor with hardware”**。SM8475 的 ADSP 对 DATA_CMD_RSP_RD_SH_MEM_EP_DATA_BUFFER_V2 回 **56-byte**，但 audioreach.h 结构多一个 md_size 使 sizeof=60；该分支 graph_callback() 有 payload-size 校验 → **每个 capture completion 都被丢弃，PCM 从未 reported，capture -EIO**。补丁把结构改回 56 字节，在 6.18.58 上文本也能 apply。
   **但是**：我在 ego 的 6.18.58 sound/soc/qcom/qdsp6/q6apm.c 的 graph_callback 里 **没有** 找到 sizeof(*rd_done) / payload_size 检查（grep 无）。所以它对 6.18.58 未必是当前根因；**请先 grep 你手机在跑的 6.17 源码的 q6apm.c 是否有这个尺寸检查**，有则这条非常像；没有则只是结构对齐。
4. **同 SoC Pong（Nothing Phone 2）的 120Hz NT37705 panel driver 在 sm8450-mainline fork 上已经写好**（1080×2412@120，10bpc/8bpp，slice 540×12、2 slices，DSC 1.1，4 lane，DPHY 路径——不是 C-PHY）。P60 是 C-PHY；能借的是 **10bpc+2 slice+DSC 的配置方式、reset/PPS/compression 顺序**，不是 PHY 参数。Pong 的 120Hz 能过原有 frac 表靠的应是 DPHY 路径的整数 PIX CLK divider（1/1 表项），不是 frac 表多一项。
5. **VA DMIC**：wiki 的设备页没有 P60 专用新资料。真正能做对照的是 **上游 sm8450-hdk.dts 的 VA DMIC audio-routing + va-dai-link（TX_CODEC_DMA_TX_3 / vamacro）**（我们 6.18.58 已有，见 §2.3）。sm8450-mainline 的 Xiaomi 12 (cupid) DTS 也带 VA link，但 audio-routing 被注释且 vamacro 的 pinctrl 被注释，不要照抄。
6. **摄像头只有 Marble-7.2-unstable / marble-7.3 有**（SM8475 CAMSS C-PHY + camcc shared RCG + OV64B40 + DTS）；主 marble-7.2 patch 栈里没有。传感器只需 &remoteproc_slpi 五行 ok 的 0047。GPU 只有一个“3D 加速 P、偶发花屏/崩溃”的 wiki 结论（用 msm DRM/Freedreno/Turnip，A725 属 A730 家族），没有给 A730 新驱动。

---

## 1. 读过的 wiki 页

- 主页面（Nura Wiki）：https://wiki.nura.eco/wiki/Qualcomm_Snapdragon_8_Gen_1/8%2B_Gen_1/7%2B_Gen_2_(SM8450/SM8475/SM7475)#Snapdragon_8+_Gen_1
  raw wikitext（9,938 字符，revision 111334）：https://wiki.nura.eco/index.php?title=Qualcomm_Snapdragon_8_Gen_1/8%2B_Gen_1/7%2B_Gen_2_(SM8450/SM8475/SM7475)&action=raw
- 页首给出 community_page = https://github.com/sm8450-mainline 。
- 原话：“Even though SM8475 and SM7475 are almost the same as SM8450, the mainline kernel fork currently only includes very basic support for them!”
- 大表要点：DPU 8_1 (1195) Y，**DPU 8_1 with DSC 1.2 Y**；GPU **P**；Audio wcd9380/wcd9385 Y；Camera **WIP**；Fuel gauge Y（works when adsp run）；Charger smb139x 全 N；Wled N/A；Sensors SSC Y。SM8450 的 status_display=Y status_gpu=Y status_audio=Y status_camera=Y；SM8475 页首 status_audio/camera 为空；SM7475 audio Y camera P。
- 列出的 device wiki pages 共 16 个：Black Shark 5 Pro katyusha；OnePlus 10 Pro negroni；Samsung Galaxy S22 r0q；Samsung Galaxy Tab S8 WiFi gts8wifi；Sony Xperia 1 IV pdx223；Xiaomi 12 cupid；Xiaomi 12 Pro zeus；Lenovo Motorola Edge 30 Ultra；Motorola ThinkPhone bronco；Nothing Phone 2 pong；Realme GT Neo5 150W senna-b；Xiaomi 12S Pro unicorn；Xiaomi 12S Ultra thor；Xiaomi 12T Pro / Redmi K50 Ultra diting；Xiaomi POCO F5 Pro / Redmi K60 mondrian；Xiaomi POCO F5 / Redmi Note 12 Turbo marble。
- 各设备 wiki 的 raw 用 https://wiki.nura.eco/index.php?title=<页面名>&action=raw 取，能直接用。

### 1.1 设备页有实质内容的

| 设备 (wiki 页) | SoC | wiki 上值得一提 |
|---|---|---|
| OnePlus 10 Pro (oneplus-negroni) | SM8450 | 显示 “亮度开关正常；FHD 1080x2412 ↔ WQHD 1440x3216 分辨率切换正常；Frequency switching between 60Hz, 90Hz and 120Hz works, but on 60hz it calls some artifacts on both resolutions. 120 and 90 Hz modes work well”。Battery “Shows percentage and charges when the ADSP remote processor is up; PD 30W and SuperVOOC work well”。status_touch Y，status_audio N，status_camera N。→ 同 SoC 的 60/90/120 频率切换有成功先例（无代码链接）；相关仓库：https://github.com/Xlie-Electronic-Customs/linux (XEC mainline fork) |
| Xiaomi 12 (xiaomi-cupid) | SM8450 | “mainline heavy WIP”；sm8450-mainline/linux 里有 DTS + 面板 panel-l3-42-02-0a-dsc；有 VA Capture link（TX_CODEC_DMA_TX_3 / vamacro）但 routing 被注释；panel 是 1080x2400 60Hz L3 DSC（bpc8、1 slice 1080x12） |
| Nothing Phone 2 (nothing-pong) | SM8475 | display 2412x1080 120Hz AMOLED；status_touch Y、battery Y、audio N、camera N；sm8450-mainline fork 有 sm8475-nothing-pong.dts，120Hz visionox,nt37705 驱动，Goodix GT9916 touch 等。 |
| Xiaomi 12T Pro / K50 Ultra (diting) | SM8475 | 只在 sm8450-mainline 有 dts，没有面板/display 节点，state 未 mainline。 |
| POCO F5 Pro / Redmi K60 (mondrian) | SM8475 | “not mainlined yet”；只有 mainline U-Boot fork https://github.com/archeYR/u-boot/tree/sm8475 |
| POCO F5 / Note 12 Turbo (marble) | SM7475 | 信息最多：**Linux 7.2.8、完整 7.2 port、60 个补丁**，见 §3。 |
| Motorola ThinkPhone (bronco) | SM8475 | 144Hz panel；status_screen Y、touch Y（Goodix GT9916P）、battery Y（ADSP takes care of it）、audio P、3D P（“Glitches ... crashes”）、camera blank；audio 列了 Top/Bottom speaker、Top/Bottom mic、headphone L/R、DP 左右声道 work；说 everything is being upstreamed。 |
| Samsung Galaxy S22 (r0q) / Tab S8 WiFi (gts8wifi) | SM8450 | battery Y、touch Y；S22 audio P/camera N，Tab S8 audio Y/camera P。 |
| Sony Xperia 1 IV (pdx223) | SM8450 | “Mainline is not running on this device yet”；dts 已在 mainline torvalds 树：https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/arch/arm64/boot/dts/qcom/sm8450-sony-xperia-nagara-pdx223.dts |
| 其它（katyusha/zeus/unicorn/thor 等） | - | 多为 to be mainlined / not mainlined yet；没有代码可借。 |
| Realme GT Neo5 150W senna-b | SM8450 | 状态全 N，只能通过 UEFI port boot Linux。 |

备注：wiki 的 status 是社区维护的粗略状态；如 ThinkPhone “某部分 work” 但没有链接到具体 kernel 仓，不能据此拿到代码。

---

## 2. sm8450-mainline/linux（社区 close-to-mainline fork）

- https://github.com/sm8450-mainline/linux ；默认分支 **next-new**，HEAD **bf1d29fced6e156dd6090a9b6600a8c44259c114**（2025-01-11）；branch **next** = **a19585977c11fa662435b607cb9ff4ac7133092e**（2025-08-16，“compile fix”）；其它 branches：master（2023-09）、tyalie（2025-02）。
- next-new 相关 commits：9c990e10c drm/panel: Add Tianma NT37705 panel driver；e3607d57e / f7d5d102b drm: panel: Generate / fixup panel-visionox-nt37705-amoled-120hz；ca65dc525 Nothing Phone 2 device tree；d01ee4288 Add SM8475 device tree；f113b61c0 Xiaomi 12 device tree；a947bd384 Xiaomi 12T Pro device tree；92cce2441 input: touchscreen: Add modified fts_spi driver from downstream；354f67e5b configs enable fts_spi；6a2395a44 drivers: drm/msm/dsi: Remove protection parameters dsc with bpc != 8；34eecc9dd drm/msm/dpu: Hack in 1:1:1 DSC topology；bc6f272d1 include: drm_mipi_dsi.h: add support for 10bit panels；pinctrl-sm8475 系列（78a53466d + 554a5d447 + 8be011812）；021cff892 sm8475 GPU opp-table；8b94a1f16 pd_mapper SM8475；aecaaaa98 cpufreq blocklist；074d31ba9 tfa9872→tfa9873 codec。
- next 分支比 next-new 多了 **sm8475-xiaomi-yudi.dts**（20,899 B，dual-DSI qcom,dual-dsi-mode + sync-dual-dsi）。

### 2.1 Pong DTS 里可抄的显示段（SM8475, 120Hz NT37705）

arch/arm64/boot/dts/qcom/sm8475-nothing-pong.dts（next 分支 21,198 B）：
- panel@0：compatible = "visionox,nt37705"；reset-gpios = <&tlmm 0 GPIO_ACTIVE_LOW>；vdd-supply=<&vreg_l13c_3p0>；vddio-supply=<&vreg_l12c_1p8>；pinctrl-0 = <&lcd_reset_n_active>, <&mdp_vsync_p_active>；pinctrl-1 = <...suspend>；mdss_dsi0 vdda-supply=<&vreg_l6b_1p2>；mdss_dsi0_out data-lanes=<0 1 2 3>；mdss_dsi0_phy vdds-supply=<&vreg_l5b_0p88>。
- P60 的 vreg 名与 Pong 相同（l13c_3p0/l12c_1p8）；**reset 的 ACTIVE_LOW 与我们 p60.dtb 的 ACTIVE_HIGH 不同——但那只是 team 的 dtb，不要当 vendor 的 reset 极性**。
- goodix gt9916 touch on spi4、i2c13 tfa9873 codecs 等；Pong 的 “Audio N” 说明这些 codec 节点≠已验证发声。

### 2.2 panel-visionox-nt37705.c（Pong 120Hz，10bpc DSC）—重点参考

路径：drivers/gpu/drm/panel/panel-visionox-nt37705.c（25,598 B，next）；raw: https://raw.githubusercontent.com/sm8450-mainline/linux/a19585977c11fa662435b607cb9ff4ac7133092e/drivers/gpu/drm/panel/panel-visionox-nt37705.c

关键值：
- static const struct drm_display_mode visionox_nt37705_mode = { .clock = (1080+100+8+92)*(2412+14+2+22)*120/1000, ... } → htotal 1280、vtotal 2450、clock 376,320 kHz；120 Hz；panel 1080×2412。
- 在 probe：dsi->lanes=4; dsi->format = MIPI_DSI_FMT_RGB888; dsi->mode_flags = MIPI_DSI_CLOCK_NON_CONTINUOUS; dsi->dsc=&ctx->dsc; dsc_version 1.1; slice_height=12; slice_width=540; slice_count=2; bits_per_component=10; bits_per_pixel=8<<4; block_pred_enable=true;（**不是 C-PHY**；DTS 无 qcom,panel-cphy-mode。不要抄 PHY 模式。）
- prepare：enable vdd/vddio → reset：set 0 → 10-11ms → set1 → 1-2ms → set0 → msleep20；on-command；drm_dsc_pps_payload_pack; mipi_dsi_picture_parameter_set(); mipi_dsi_compression_mode(true); msleep(28)。 “This panel only supports DSC; unconditionally enable it”。
- 这说明主线 DPHY + frac 表 1/1 加整数 PIX CLK divider 即可把 120Hz DSC 跑起来 — 与我们的 CPHY 无 pclk_mux 结构不同。
- DCS large brightness max 2048（逻辑）；驱动声明 brightness=4095/max=2048（别照）。

### 2.3 cupid 的 Sound / VA DMIC 与 mainline HDK
- sm8450-xiaomi-cupid.dts 的 &sound 有 va-dai-link：link-name "VA Capture"; cpu <&q6apmbedai TX_CODEC_DMA_TX_3>; codec <&vamacro 0>; platform <&q6apm>。但它的整个 audio-routing 在 /* ... */ 注释里，&vamacro 的 pinctrl-0 = <&dmic01_default>,<&dmic02_default> 也被 // 注释，只有 vdd-micb-supply=<&pm8350_s10>; qcom,dmic-sample-rate=<600000>; status=okay;。所以 cupid 只是拓扑布局参考，**不是已验证的 DMIC 配置**。
- **上游 6.18.58 的 ~/p60-mainline/linux/arch/arm64/boot/dts/qcom/sm8450-hdk.dts** 有完整 VA DMIC 配置：&sound 的 audio-routing 含 "VA DMIC0","MIC BIAS3" ... "VA DMIC3","MIC BIAS1"；va-dai-link（cpu <&q6apmbedai TX_CODEC_DMA_TX_3>；codec <&vamacro 0>；platform <&q6apm>）；&vamacro { pinctrl-0=<&dmic01_default>,<&dmic23_default>; pinctrl-names="default"; vdd-micb-supply=<&vreg_s10b_1p8>; qcom,dmic-sample-rate=<600000>; status="okay"; }。这几项我们 round47 记的 live DT 已有。**wiki 没有提供超出这的 VA DMIC success 代码**。
- 注意 HDK 的 wcd-capture-dai-link 和 va-dai-link **共用同一个 q6apmbedai TX_CODEC_DMA_TX_3** 这个 CPU DAI id；我们的 P60 config 也是 0x78=120 这个。可核对此是否是“无 completion”的线索。

---

## 3. Marble（SM7475）— Linux 7.2.8 社区 port（最有用的来源）

### 3.1 仓库 / 版本 / 页面
- wiki：https://wiki.nura.eco/wiki/Xiaomi_POCO_F5_/_Redmi_Note_12_Turbo_(xiaomi-marble) （raw 19,781 字符）
- 内核：https://github.com/iLtanaka/linux-marble —— **main / marble-7.2 = ed120558cd2c5f970edc44e1273a8d7b6caed825**，pushed 2026-12-14；其它 branches：marble-7.2-unstable 1f2f6e92…（2026-11-08 摄像头的 4 个 commit）、marble-7.3 2b91dafc…。
  **APKBUILD 原话**：Base: Linux v7.2.8 + SM8475 bits from github.com/sm8450-mainline/linux (next-new), + marble patches. Patch stack source: kernel-rebase/linux branch marble-7.2。
- 补丁源：https://github.com/iLtanaka/pmaports/tree/marble/device/testing/linux-xiaomi-marble （**60 个 .patch**，APKBUILD 逐条列了）；
  raw 模板：https://raw.githubusercontent.com/iLtanaka/pmaports/marble/device/testing/linux-xiaomi-marble/<文件名>。
- 设备包：https://github.com/iLtanaka/pmaports/tree/marble/device/testing/device-xiaomi-marble （UCM HiFi.conf、module 加载、config 等）
- 设备 U-Boot repo：iLtanaka/u-boot-marble；安装脚本等。
- wiki 的 hardware support 表：Display Works（“Command-mode DSC AMOLED panel, 120 Hz”）；Touch Works（Goodix Berlin）；GPU Works（Adreno 725, msm DRM + Freedreno + Turnip）；Audio Works（AW88263S stereo、WCD9385 主麦）；Battery Works（pmic-glink）；Charging Works（**needs a patched qcom_battmgr**）；Sensors Works through SLPI/hexagonrpcd；Camera Partial（OV64B40 4624×3472@30 C-PHY，IMX355 1640×1232@120 D-PHY）；Haptics 通过 out-of-tree PM8350B HV；Suspend works；NFC no；Fingerprint no。

### 3.2 显示/DSC 补丁（按编号）

- **0014** 0005-drm-panel-add-xiaomi-marble-m16t-36-02-0a.patch（413 行新 driver）：M16T “36 02 0a”，1080x2400 120Hz，**VIDEO mode**（MIPI_DSI_MODE_VIDEO|VIDEO_BURST|CLOCK_NON_CONTINUOUS|LPM），DSC 1.2：slice_height=20、slice_width=540、slice_count=2、bpc=10、bpp=8<<4、block_pred；4 lane RGB888；mode .clock=(1080+48+4+64)*(2400+20+2+10)*120/1000；含 reset gpio、vddio/vddd/vci、DCS 亮度等。它用 dsi->dsc_slice_per_pkt = 2（需 0016 字段）。
- **0015** 0006-drm-msm-dsc-video-mode-24bit-pclk-for-10bpc.patch（**关键**）：
  改 drivers/gpu/drm/msm/disp/dpu1/dpu_encoder_phys_vid.c 的 timing->width = … / (dsc->bits_per_component * 3) → / 24；改 drivers/gpu/drm/msm/dsi/dsi_host.c 的 dsi_adjust_pclk_for_compression() 的 …/(bits_per_component *3) → …/24；改 dsi_timing_setup() 里 wide_bus video branch 的 bits_per_pclk = dsc->bits_per_component * 3 → 24。
  注释原话：“The DPU→DSI interface carries 24 bits per pclk regardless of the panel's bpc, so the compressed line is bpp*width/24 pclks. (bpc*3 only equals 24 for 8bpc; 10bpc panels underflow.)”
  **原 patch 在 6.18.58 上 RC=1**（context 不同），我做了 6.18.58 的 rebase，见 drivers/kernel/upstream-patches/0001…（git apply --check=0）。数值：1220×8/24→407，new_htotal=471，pclk=154,638,720（旧 128,044,800）。 P60 是 CMD mode：dsi_adjust_pclk_for_compression 这一处是公共的；dpu_encoder_phys_vid 和 dsi_timing_setup 的 VIDEO wide_bus 分支对 CMD 不直接生效（6.18.58 的 CMD wide_bus 分支仍是 bits_per_pclk=48），CMD 下是否另有修正未被 Marble 证明。
- **0016** 0007-drm-msm-dsi-support-dsc-slice-per-pkt.patch（**关键**）：
  struct msm_dsi_host + unsigned int dsc_slice_per_pkt；dsi_host_attach() 赋 dsi->dsc_slice_per_pkt ?: 1；dsi_update_dsc_timing(): bytes_per_pkt = slice_chunk_size * dsc_slice_per_pkt；pkt_per_line = slice_intf / dsc_slice_per_pkt（原来写死 1）；include/drm/drm_mipi_dsi.h struct mipi_dsi_device 加字段；panel 端 set 2。
  原 patch 需要在 panel driver xiaomi-m16t 文件上打，6.18.58 上 RC=1；我已 rebase 到 6.18.58，见 drivers/kernel/upstream-patches/0002…；**还要在你的 panel driver 设 dsi->dsc_slice_per_pkt=2**。
- **0017** 0008-marble-panel-use-stock-novatek-dsc-rc-params.patch：**Novatek DDIC 专用** stock RC 参数表（DSC 1.2, first_line_bpg_offset=13, initial_offset=6144…）；改 dsi_populate_dsc_params 为“dsc 已自带 rc_range_params 就不覆盖”。P60 的 DDIC 不是 Marble 的 Novatek（也没有 vendor RC 数据），不要抄表。
- **0018** 0009-drm-msm-dpu-dsc-initial-lines-hardent-model.patch：把 dpu_encoder_dsc_initial_line_calc 换成 downstream Hardent 模型；改 initial_lines（“old approximation returned 3 lines for 1080px/2x540/x10bpc/8bpp where hardware needs 4, starving encoder output on busy content (noise on changing UI elements)”）。在 6.18.58 **RC=0**；新函数签名（多 dsc_common_mode 参数）。这是画质/underflow 候选。
- **0019** 0010-drm-msm-dpu-program-dsc-once-in-video-mode.patch：**video mode** 下 DSC 只在 enable 编程一次（dsc_programmed flag），否则每次 commit 重编/flush 破坏正在编码的 slice 行（条纹/噪声）。**P60 是 command mode**，预计不适用（6.18.58 可 apply，但预计无效）。
- **0022** drm-msm-dpu-use-1-1-1-DSC-topology-marble.patch：重写 dpu_encoder_update_topology() 的 DSC 分支：topology->num_dsc = topology->num_intf（1 个 interface 用 1 个 DSC 块）。代替旧的 sm8450-mainline “Hack in 1:1:1 DSC topology”（commit 34eecc9dd）。
  6.18.58 dpu_encoder.c:689 原逻辑是 if (topology->num_intf >=2 || dpu_kms->catalog->dsc_count >=2) topology->num_dsc=2，SM8450 catalog 的 dsc_count 2 → 单 DSI 也设 2；这个 patch 在 6.18.58 **RC=0**。**若你的 command-mode 的 1 个 DSI 被设成 num_dsc=2，很可能要 0022**。Marble 是 video-mode 实测的。

**我们刚加的 frac 8/21 与该系列的关系**：8/21=128,044,800/336,116,822（旧公式、当前 bit_clk）与 154,638,720/405,926,640（0015 后、bit_clk 也双倍）等价。所以 0015 改变绝对请求但不改变比例；如果 lead 加 8/21 后 pclk 过了但面板花/花屏/underflow，考虑 0015；若还 -EINVAL，检查新 parent/VCO 是否真到 405.9M（OPP 可能会把 VCO 限在别处）。

### 3.3 Marble 其他与 P60 可能有关的补丁

- **0020**：qcom_battmgr SM8475 property shift（BATT_CONSTANT_CURRENT at 12）→ 用 of_device_is_compatible(dev->parent->of_node,"qcom,sm8475-pmic-glink") 自动启用；sm8350 变体 prop>=BATT_TEMP +1，callback property>=BATT_TEMP 减 1；对 BATT_TEMP 返回 -ENODATA。
- **0026**：同一函数里 BATT_CURR_NOW 对 SM8475 取反（充电时负得 -800mA）。
- **0052**：unit 设成 mAh、把 <100000 的 value ×1000 到 uAh + qcom_q6v5 handover IRQ 的 SMP2P wake loop 修复。**未在 6.18.58 直接 apply**（上下文失败）。
- **0058**：给 marble 加 simple-battery (5000mAh, 3.87V) 挂 pmic-glink monitored-battery（ADSP 不报 design voltage，UPower 默认 10V）。**数值不可抄**，但 monitored-battery 的思路可借用。6.18.58 缺 marble dts → RC=1。
- **0059**：Xiaomi fast-charge auth（ADSP opcodes 0x50/0x51、AUTHENTIC/PD_VERIFIED）；只对 xiaomi,marble 启用；忽略 unsolicited 0x50 charger log；power_now 由 V×I 计算；0xffff time 返回 ENODATA；voltage_min_design from monitored-battery。P60 是华为，**不要套 Xiaomi auth**；power_now/time=0xffff 的修正可能通用。原 patch RC=1。
- **0047**：&remoteproc_slpi { firmware-name="qcom/sm8475/xiaomi/marble/slpi2.mdt"; status="okay"; } 五行 → SLPI/SSC sensors。P60 需用自己的 SLPI 固件文件名（不能照抄）；方法一致。
- **0054**：PM8350B SPMI haptics 驱动 + dts。无直接关系。
- 0043-0046,0048,0051,0055 等：AW88261 的 debug knobs、TDM 调整等，大多 Marble amplifier/寄存器专用，不适用于 P60。

### 3.4 Marble 音频：与 VA DMIC / completion 的线索

Marble 用 **WCD9385 模拟麦（SWR/TX macro）**，不用 VA DMIC。它的 &vamacro 注释：“No DMICs on marble; VA macro only provides the fsgen clock to RX/TX macros”。所以 P60 的 VA DMIC 不能从 Marble 抄 pin/route；只能抄协议层/completion 修复/时钟。

Marble 音频补丁：0027-0035（AW88263S/TDM）、0031 q6prm 加 tertiary TDM bit clocks、0032 audioreach TDM sink/source、0033 q6apm-lpass-dais TDM ops、0034 sc8280xp TDM backends、0043-0046/0051/0055 调试、0053 WCD9385 mic。**都是 speaker/WCD 捕获，不是 VA DMIC**。

- **bc5e52db13**（2026-10-22；7.2 main；只改 audioreach.h）：“The SM8475 ADSP returns a 56-byte payload for DATA_CMD_RSP_RD_SH_MEM_EP_DATA_BUFFER_V2: ten words of read done header followed by four metadata words (md_buf_addr_lsw, md_buf_addr_msw, md_mem_map_handle and md_status). The structure carried a fifth metadata field, md_size, which made the expected size 60 bytes. graph_callback() rejects payloads smaller than sizeof(*rd_done), so every capture buffer completion packet was dropped. No period was ever reported to the PCM core and capture failed with -EIO. Drop md_size so the structure is 56 bytes.”
  → **SM8475 ADSP + mainline q6apm 捕获**的最强线索。补丁：drivers/kernel/upstream-patches/optional-bc5e…patch。注意我 grep 我们的 6.18.58 q6apm.c **没有**那个 sizeof 检查；请查手机在跑的 6.17 源码（或你刚改的树）是否有。若有，这可能就是 TOTAL_FRAMES=0 的根因。
- 7.2 后期相关 commits（GET /repos/iLtanaka/linux-marble/commits?sha=marble-7.2）：
  - 617d1e3234 q6apm: stop latching topology_uncertain on transient failures（一次 timeout 后所有 graph/map/unmap 请求 -EUCLEAN，直到重启；改成继续返回实际错误）
  - c68ca032d7 q6apm: preserve graph and mapping ownership on errors（graph_open/stop/close 错误处理、回调 drain）
  - b066128de9 soc:qcom:apr: validate GPR frames and drain released ports（GPR header 校验/同步 free port）
  - 5f4b6e08fa q6apm-dai: retain DMA until DSP teardown completes（STOP/UNMAP/CLOSE 失败时保留 DMA；“No reset acknowledgment exists yet: retain ambiguous DMA until reboot”）
  - e073165466 q6apm: add hostless graph transport（758 行新文件）；775597bc00 voice graph descriptors；620d0b3816 hostless voice session；e21870ba92 connect Marble handset voice routes — 主要是通话/voice graph，不是 VA capture。
  - 2c0bbc6ec3 sc8280xp: preserve DT DAPM routes when adding voice routes；9a66fdc0d7 Linux 7.2.8 base。
  这些大多无法直接 apply 到 6.18.58（7.2 vs 6.18 差异大）；按需取 hunk，不建议整包 cherry-pick。

---

## 4. 摄像头 / 传感器 / GPU / 其它

### 4.1 Marble 摄像头（仅在 marble-7.2-unstable / marble-7.3）
分支 HEAD：marble-7.2-unstable = 1f2f6e92b70aff9ef27a5f3e446345762ad2b155（2026-11-08）。4 个 commit：
- 386f517fe1 clk: qcom: camcc-sm8450: add RETAIN_FF_ENABLE to GDSCs and use shared RCG ops（camcc-sm8450.c +62/-44）：RCG 换 clk_rcg2_shared_ops，GDSC 加 RETAIN_FF_ENABLE 等（wiki 说 “all root clock generators must use clk_rcg2_shared_ops. With plain ops, IFE power domains stay stuck off”）。
- 89deb38a01 media: platform: qcom: camss: add SM8475 platform support and C-PHY mode（camss.c +218/-5 等）：新增 **CAMSS_8475**（CSIPHY v2.1.3 / VFE 680），lane_regs_sm8475_cphy[] 3-trio C-PHY 表（~3.8 Gsps，OV64B40）；csid: phy->cphy → BIT(CSI2_RX_CFG0_PHY_TYPE_SEL)；csiphy_lanes_cfg 加 cphy bool；“sequence bus and CPAS clocks before enabling IFE GDSC to avoid SoC lockup”；camss_dbg_skip 参数。
  wiki 还提：IOMMU stream ID mask 用 0x800 0x460（upstream-style mask 会第一次 IFE DMA reset）；SM8475 CSID/VFE lite 地址与 SM8550 不同（用 8550 地址立即 reset）；DT rotation OV64B40 270、IMX355 90。
- f573e9b59e media: i2c: ov64b40: add ...（664 行 driver + 1017 行 regs）：4624x3472 RAW10、2x2 binned、3-trio C-PHY、CCI/I2C；MCLK 19.2MHz。
- 1f2f6e92b7 arm64: dts: qcom: sm8475-xiaomi-marble: describe camera supplies, CAMSS and OV64B40（+340 行）：cam_w_dvdd/cam_w_avdd fixed regs TLMM2/64、CCI0 i2c1 OV64B40、CSIPHY0=IMX355、CSIPHY2=OV64B40。
- wiki 的 camera 失败点：front S5K3P9SP04 / macro GC02M1 未启用，AF/flash 无；libcamera simple pipeline 要 OV64B40 tuning yaml BlackLevel 4096；deferred_probe_timeout=30 等 CCI 等 camcc。
- 这些是 Marble 的传感器，P60 模组完全不同；可借的是 **SM8475 CAMSS C-PHY 支持、camcc 的 shared RCG/GDSC 处理、IOMMU mask/地址差异的教训**。P60 主线树 6.18.58 也没有 Waipio CAMSS 支持（grep 无）。

### 4.2 传感器
- wiki：Marble 传感器通过 **SLPI sensor core / hexagonrpcd**，需要 &remoteproc_slpi；0047 的 5 行改法与 P60 同思路（P60 的 SLPI 固件名要看 p60 vendor_dlkm / p60.dtb）。
- 6.18.58 的 p60.dtb（team）里 SLPI firmware-name 是 nothing/pong 的（Pong 派生），不要照抄；P60 自己 vendor firmware 路径在 vendor DTB/vendor_dlkm。已有 ADC5 可用。

### 4.3 GPU
- wiki 的 GPU 行只给 Marble “Works（Adreno 725, msm DRM with Freedreno and Turnip）”；ThinkPhone A730 “3D P，glitches ... crashes”。GPU 驱动没新出处；上一轮已整理 PongAdreno（SM8475 A730）。
- Marble DTS 的 GPU OPP note：sm8475: Add correct GPU opp-table；marble 实际 A725 只到 580MHz，删掉了继承 sm8475 的 OPP，因为 “merged sm8450+sm8475 table had 18 OPPs, more than the GMU's 16 slots”。P60 是 A730@900；若 6.18.58 的 sm8475 opp 表套在 P60 上遇到 16-slot 问题，可参考。
- Marble 用 msm DRM/Freedreno/Turnip 工作，说明 SM8475 GPU 的主线路线（msm/adreno）可行。

### 4.4 其它
- OnePlus 10 Pro 的 Xlie-Electronic-Customs/linux 是可查 mainline fork；wiki 说 120/90Hz 好、60 有 artifacts。值得后续拿它的 panel/timing 实现。
- Samsung S22/Tab S8 的音频 status 不同（S22 P, Tab S8 Y）— 需要时可看其 mainline DTS。
- Xiaomi 12T Pro diting 的 sm8475-xiaomi-diting.dts 没有 panel 节点，不是显示参考。

---

## 5. 对 P60 的直接建议（按优先级）

1. 你的 {8,21} 实验先照常做。**若 pclk -EINVAL 消但仍不出图/有 underflow**：打 drivers/kernel/upstream-patches/0001（10bpc pclk=/24）再算：120Hz pclk 154,638,720，bit_clk≈405.9266M；8/21 仍成立。注意 0001 是手工 rebase，不是 Marble 原文；已验证 git apply --check。
2. 再打 0002（slice_per_pkt=2）+ 在 v40 panel probe 加 dsi->dsc_slice_per_pkt = 2;；不打的话 pkt_per_line 仍按 1，可能与 vendor 的 2-slice-per-pkt 不符。然后试 0018/0022（两 patch 在 6.18.58 clean）。P60 是 command-mode，所以 0019 不用。
3. 电池：0020 + 0026 在 6.18.58 上 clean；要 p60 电量数字可打，但还需 rebase 0052（mAh 单位）或自己修单位。**没有 P60 的 battery capacity/design voltage 数值，别抄 Marble 的 5000mAh 3.87V**。
4. 音频：先用 grep 确认 graph_callback 有没有 payload size 检查；若有打 optional bc5e52db13（56-byte RD_DONE）。同时可参考 q6apm topology_uncertain/DMA retain 三组 commits 描述（不建议整包 cherry-pick）。VA DMIC 的 routing 对照 6.18.58 sm8450-hdk.dts。
5. 摄像头/传感器低优先；要做时到 marble-7.2-unstable 拿 C-PHY/CAMSS/OV patch 当模板（不是 P60 sensor）。

---

## 6. 链接速查

Wiki:
- 主 wiki：https://wiki.nura.eco/wiki/Qualcomm_Snapdragon_8_Gen_1/8%2B_Gen_1/7%2B_Gen_2_(SM8450/SM8475/SM7475)
- Marble：https://wiki.nura.eco/wiki/Xiaomi_POCO_F5_/_Redmi_Note_12_Turbo_(xiaomi-marble)
- OnePlus 10 Pro：https://wiki.nura.eco/wiki/OnePlus_10_Pro_(oneplus-negroni)
- ThinkPhone：https://wiki.nura.eco/wiki/Motorola_ThinkPhone_by_motorola_(motorola-bronco)
- Nothing Phone 2：https://wiki.nura.eco/wiki/Nothing_Phone_2_(nothing-pong)
- Xiaomi 12：https://wiki.nura.eco/wiki/Xiaomi_12_(xiaomi-cupid)
GitHub:
- sm8450-mainline org https://github.com/sm8450-mainline ；linux https://github.com/sm8450-mainline/linux
- next: https://github.com/sm8450-mainline/linux/tree/a19585977c11fa662435b607cb9ff4ac7133092e
- Pong DTS https://github.com/sm8450-mainline/linux/blob/a19585977c11fa662435b607cb9ff4ac7133092e/arch/arm64/boot/dts/qcom/sm8475-nothing-pong.dts
- NT37705 panel https://github.com/sm8450-mainline/linux/blob/a19585977c11fa662435b607cb9ff4ac7133092e/drivers/gpu/drm/panel/panel-visionox-nt37705.c
- Sm8450 cupid DTS https://github.com/sm8450-mainline/linux/blob/a19585977c11fa662435b607cb9ff4ac7133092e/arch/arm64/boot/dts/qcom/sm8450-xiaomi-cupid.dts
- panel L3 https://github.com/sm8450-mainline/linux/blob/a19585977c11fa662435b607cb9ff4ac7133092e/drivers/gpu/drm/panel/panel-l3-42-02-0a-dsc.c
- Marble: https://github.com/iLtanaka/linux-marble ； https://github.com/iLtanaka/pmaports/tree/marble/device/testing/linux-xiaomi-marble
- XEC mainline（OnePlus 10 Pro）：https://github.com/Xlie-Electronic-Customs/linux
- marble U-Boot fork: https://github.com/iLtanaka/u-boot-marble ; mondrian U-Boot: https://github.com/archeYR/u-boot/tree/sm8475
本地：drivers/kernel/upstream-patches/（本报告旁的目录）含 patch 与 README。

## 7. 本轮只读操作与验证记录

- Nura wiki：web_fetch 主页面 HTML + raw 主页面（9,938 字符）+ 16 个设备 raw 页（共 ~70KB）。
- GitHub API：sm8450-mainline/linux 4 branches（master c775a524…、next a195859…、next-new bf1d29f…、tyalie a95d273…）；next-new 近 60 commits；iLtanaka/linux-marble 分支 head 与 commits（main ed120558…、7.2-unstable 1f2f6e92…、7.3 2b91dafc…）；iLtanaka/pmaports branch marble 60 patch file list；raw files。
- 本地 O: 临时 partial clone（blob:none）：sm8450-mainline-linux（next-new + next）和 ilthanaka-pmaports（marble）；只做 git ls-tree/git log（不 checkout）。**在 O:\agent-tmp\wiki_nura\，未写 C: 大文件**。
- 对 ego：全部只读 ssh（cat/grep/sed/wc）+ git apply --check（stdin base64，只检查）。验证结果：
  - Marble 原 0018/0019/0020/0022/0026 **RC=0**；0015/0016/0017/0052/0058/0059 **RC=1**。
  - 本目录 rebase 的 0001/0002 **RC=0**；optional bc5e52db13 **RC=0**。
  - 没有改动任何 ego 文件，也没有上传/构造新 Image；没有碰手机。

## 8. 发现的不一致/需要 lead 确认的小点

- 我上一轮（ego_parallel_research）写 120Hz pclk 用 128,044,800；本轮 Marble 的证据显示按 **/24** 公式应是 154,638,720。两种都能用 8/21（因为 byte clk 也按同一比例变），但 pclk 绝对值/hardware timing 会不同。若你要用 0015 来对，请以 154.63872M 为准；否则以 128.0448M 为准先验证。
- P60 的 p60.dtb 是 Pong 派生（上一轮已列）：其 GPU ZAP 文件路径 nothing/pong、reset polarity 等都不是 vendor 的；用 0015/0016 等以 6.18.58 主树源码为 base，而非该 dtb 里的数值。
- Marble 的 wiki 写面板为 “Command-mode DSC AMOLED”，但 0014 的 driver 是 MIPI_DSI_MODE_VIDEO + VIDEO_BURST；wiki 文案和 driver 有出入。以 driver 标志看是 video mode。P60 vendor DTS 是 dsi_cmd_mode；不要把 Marble 的 video-mode 专属 patch 0019 当必需。
- 上一轮见到的 Panel_p60...xml/convert_panel.py 错误（XML 混用 120Hz timing 与 60 refresh）仍然有效。


---

## 9. 【2026-12-18 第3轮更正 — 必读】diting / Thor 的实测反证

后续又找到 **royka1/diting-ubuntu（SM8475，Linux 7.2.10，DSI command-mode 120Hz 工作）** 和 **fotlim/xiaomi-thor-mainline（SM8475，command-mode DSC 工作）**。它们使上文的 3 条建议需要更正（详见 sm8475_more_linux_projects_round3_20261218.md）：

1. **别对 P60 用 Marble 0015 的 /24 pclk 公式。** diting 的 1220×2712 10bpc/8bpp 4-lane command-mode 面板在 60/90/120Hz device-tested clean，仍用 mainline 的 bits_per_component*3（1220×8/30=326，PCLK 146,666,667）。Thor 的 command-mode 也 bpc10 成功。**/24 是 Marble video-mode 的修法；P60 是 dsi_cmd_mode，保留 128,044,800 + 8/21 这条路线。**（drivers/kernel/upstream-patches/0001 暂不要打。）
2. **别对 P60 用 Marble 0022 的 1:1:1 topology。** P60 vendor 写 qcom,display-topology = <0x02 0x02 0x01>（2 DSC / 2 LM / 1 intf）；Thor 的 command-mode 成功配方也明确是 2:2:1，1:1:1 只会出半屏。**不要打 drivers/kernel/upstream-patches/marble-0022。** 6.18.58 dpu_encoder_update_topology 在 num_intf<2 且 dsc_count>=2 时本来就会设 num_dsc=2。
3. **0018 initial_lines 先别打**：diting 和 Thor 的成功流程都没提到它（也未见在 diting 的 133 patch 中）；它只在你已经能出图但出现 noise 时再试。
4. 仍推荐：**slice_per_pkt=2（0002）**——diting 也在 command-mode 上用了（0098/0099，两种 DSC slices per packet），Thor 成功配方也有 slice-per-pkt=2；**0020+0026 battery** 与 diting 的 0025/0091 同义。
5. 新的观察：6.18.58 dsi_host.c 默认 DSI_TRIG_CTRL_MDP_TRIGGER(TRIGGER_NONE)/DMA_TRIGGER(SW)。Thor（6.14）的 command-mode 关键之一是 thor,mdp-trigger=2（TE）才让 DPU→DSI 命令流触发；diting 在 7.2.10 不用这个 hack 也 work。**如果 pclk 通过、panel attached 后仍无帧，检查这条。**
