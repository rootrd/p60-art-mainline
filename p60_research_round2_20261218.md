# P60 资料检索第二轮（按 android-mainline-port 的复用调研法）— 2026-12-18 08:33–08:50

重点：找能直接抄的上游/在审补丁、同 SoC 经验、原厂线索。链接为外部资料，不是 P60 固件证据。

## A. 显示（最大新发现）

### A1. 我们 v40 的 MDSS SMMU fault 已有上游修复
- 补丁：`iommu/arm-smmu-qcom: Add SM8450 MDSS compatible`（Esteban Urrutia，2026-06-22 v1 / 2026-07-11 v2）。upstream commit **d149c8b2c0146a01f1be326ddb1e182b55aee638**；已进 6.18.61 stable（ChangeLog-6.18.61 #99，upstream commit 列明）。
- 内容：在 `drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c` 的 `qcom_smmu_client_of_match[]` 加一行 `{ .compatible = "qcom,sm8450-mdss" }`（patch hunk 在 425 行附近）。
- 原因（patch 原文）：MDSS is attached to a translated IOMMU domain while UEFI still owns a physically addressed framebuffer → unhandled context faults, can prevent display stack。这**就是 v40 应用 overlay 后的 `arm-smmu 15000000.iommu: Unhandled context fault` SID 0x2c00/0x2800 风暴**。
- 本地 6.17 树核对：`sm8450.dtsi` 有 `compatible = "qcom,sm8450-mdss"`；`arm-smmu-qcom.c` 的 qcom_smmu_client_of_match **没有** qcom,sm8450-mdss（我们 source-only grep 无匹配；只有 line48 有 sm8550-mdss 特例）。→ **缺这个一行补丁**。
- 网址：https://lore.kernel.org/phone-devel/20260711-sm8450-qol-smmu-v2-1-41a6fba41c3e@proton.me/ ；v1 全文 https://lkml.iu.edu/hypermail/linux/kernel/2606.2/10086.html
- 意义：文档里的 display 步骤 4（加 SMMU identity list）在 SM8450 已有 upstream 一行补丁，正好打我们 v40 的失败根因。18:00 后第一优先：核对该 commit 的最终形式，考虑把这一行加进本地树，再重新走原生显示（仍有其他坑：panel reg、DSC、UEFI handover）。

### A2. SM8450 QoL changes（dispcc / dts / QMP）— Esteban Urrutia 2026-06
- 系列 8 patch：clk: qcom: dispcc-sm8450: Fix mdss clocks；arm64: dts: qcom: sm8450: Remove unneeded reserved memory nodes；Modify GPU operating points；Add missing PCM_OUT port；**iommu/arm-smmu-qcom: Add SM8450 MDSS compatible**；phy: qcom: qmp-combo: Drop qmp_v4_calibrate_dp_phy；Correct pre-emphasis table for QMP v4 DP PHYs；arm64: defconfig: Add SM8450 camcc。
- 2026-07 拆成子系列 (dispcc, dts, qmp, smmu)。dispcc 系列描述：让 SM8475 设备开机无闪烁；`disp_cc_mdss_mdp_clk_src` 从 clk_rcg2_shared_ops 换成 **clk_rcg2_shared_no_init_park_ops**（避免注册时改频闪烁与 RCG WARNING），还有 **alpha-pll: Check Lucid Ole PLL status before configuring**（SM8475 mdss 接管时图形 glitch 修复）。
- 本地检查：`dispcc-sm8450.c:617` 已是 `clk_rcg2_shared_no_init_park_ops`（这部分我们有/已合入）；`clk-alpha-pll.c:2348` 的 `clk_lucid_ole_pll_configure` 只有 `trion_pll_is_enabled()` 判断，**没有**读 PLL status 后的 check —— 这条 SM8475 alpha-pll 修复我们也缺。
- 网址：https://lore.kernel.org/linux-devicetree/20260622-sm8450-qol-v1-0-37e2ee8df9da@proton.me/t.atom ；dispcc v2 https://lore.kernel.org/phone-devel/20260711-sm8450-qol-dispcc-v2-0-fc1a07ac5601@proton.me/

### A3. SM8450 HDK display card / 背光 / DSI 参考
- [PATCH v2 00/10] drm/panel: novatek-nt36672e: Add SM8450 HDK display card（2026-11-26）— 面板模块 NT36672E；DTS overlay 例子：`pwm-backlight` 用 `<&pm8350c_pwm 3 65535>`，`lcd_wled_en` 是 PM8350 GPIO9（`lcd-wled-en-state { output-low; power-source = <0>; }`）；新增 display card overlay/panel DT 的结构。不是 P60 面板数值，只能参考写法。
  链接 https://lore.kernel.org/dri-devel/20261126134508.320700-1-vz@kernel.org/ （v2 00/10）、patchwork.freedesktop.org/patch/773559/（display card overlay。patchwork 的 [v2,08/10] 提到 1080x2400 LCD、Novatek NT36672E、PM8350C PWM + PM8350 GPIO9 LCD_WLED_EN）
- 更早 mainline sm8450-hdk HDMI/DSI DTS：`mdss_dsi0: dsi@ae94000`、`mdss_dsi0_phy: phy@ae94400`（qcom,dsi-phy-5nm-8450 / dsi-phy-7nm）见 2022 dts 系列。

### A4. SM8475 专用 pinctrl / 时钟 patch
- [PATCH v2 0/4] Pinctrl support for SM8475（Esteban，2026-07-31/08-02）：新增 `pinctrl-sm8475.c`、compatible `qcom,sm8475-tlmm`、commonize sm8450 headers；原因：下游 sm8450 vs cape(sm8475) pinctrl 的 **PLL clock groups** 有差异。属 SM8475 支持，需评估我们是否用着 sm8450 pinctrl 的假设。https://lore.kernel.org/linux-devicetree/20260731-sm8475-tlmm-v1-0-3007a8e4aa62@proton.me/t.atom
- 另有 [PATCH v2 0/3] SM8450 QoL changes (dispcc) v3 with alpha-pll check（2026-07-13）。

### A5. P60 面板线索
- v40 记录里 vendor 面板名 `lcd_kit_mna_310_c07_6p67_qcom`，vendor 命令表和 DSC 参数已提取到 v40/panel-p60-mna-c07.c（105 条 on-command；DSC 610x12、2 slice、10bpc、8bpp、block_pred；4 lanes）。
- 网络只查到小红书讨论“310 是不是维信诺屏”（无驱动源码）。没找到公开 P60 panel driver；继续从原厂 dtsi 源码取。

## B. 触摸 (Huawei THP / S3911)
- 参考文档：THP 属“原始数据+主机算法”型；kernel 只写传输层（固件下载、数据帧），触点算法复用开源用户态实现，标定来自原厂（references/decisions.md:253）。
- hongmengkernel GitHub（5-Super-Rookie-5/hongmengkernel）被 DeepWiki 描述有 THP framework（huawei_thp_core.c 等，路径可能在 kernel/hongmeng 以外，未定位）；DeepWiki 页被 Vercel checkpoint 挡住，没取到正文。
- “Ouchscreen”文章（labs.taszk.io/articles/post/ouchscreen/）：Huawei 发布的 kernel source 有 `drivers/devkit/tpkit/`，P30/P40 的 touch 在 `hostprocessing/huawei_thp...`。→ 可拿华为公开 kernel 源码中的 THP 驱动/协议作参考。
- 未找到开源的 THP 用户态算法项目（18:00 后继续：搜 Huawei THP userspace algorithm / thpkit / touch 算法）。

## C. 音频（本轮补充）
- 本地 6.17 `audioreach.c:772`：`intf_cfg->cfg.active_channels_mask = (1 << cfg->num_channels) - 1;` —— 仍是老算法（由 channel count 直接得 mask）。2026-06-24 起 upstream 改成从 channel_map 计算、2026-10 又出 stale channel_map 补丁——这两个不适用于我们的 6.17 代码。
- 因此文档说的“主线 DSP 只读取固定的 DMA 通道（掩码由声道数决定），照抄厂商抽取器编号会失败”仍是一个待核对的点：我们 2ch → mask=0x3（ch0,1）。是否该用别的 channel count/mask 或 channel map 路线，18:00 后可查。
- 新见 [PATCH v5] ASoC: qcom: audioreach: support multichannel PCM formats（2026-11-18），以及 [PATCH] q6apm-lpass-dais: Reset the codec DMA channel map in hw_params（2026-10）—— 属于新版本改动，非本树当前问题。

## D. 其他子系统速记
- GPU：Adreno 730（A730）在 2023 上游补丁；linux-firmware qcom/sm8450 已有 GPU firmware；2026-12 有 MSM_PARAM_GMEM_BASE_V2 (A7xx) 补丁。
- 充电/电池：qcom_battmgr 走 pmic_glink/SOCCP；2026-10 LKML 有 qcom_battmgr report USB type from USB_ADAP_TYPE（适用 SM8450 系）。r0q(SM8450) 的 max77705 charger/fuel gauge 只是 DTS 写法参考。
- 摄像头：2026-10 [PATCH 0/7] media: qcom: camss: Add Waipio (SM8450) CAMSS support（CSIPHY 与 X1E80100 类似）— 未进主线评估中。
- 传感器：Huawei P60 有重力/陀螺/霍尔/光/距/色温等；未开始，低优先。
- 社区：postmarketOS 无 Huawei P60 设备页（Huawei 解锁政策也不支持）。所以没有同机型现成主线项目可抄；同 SoC 社区（SM8450/SM8475 的 HDK、Xiaomi、Nothing 等）是主要来源。

## 已核对本地树（只读，WSL，no phone action）
- 缺：arm-smmu-qcom.c 的 qcom,sm8450-mdss 匹配（A1）
- 已有：dispcc mdp_clk_src 的 no_init_park_ops（`:617`）
- audioreach active_channels_mask=(1<<channels)-1（`:772`）

## E. 追加（同一轮检索）
- SM8450 DPU/DSI 主线支持已有年头：`[PATCH v6 10/11] drm/msm/dpu: add support for SM8450`（2022-12）、`drm/msm/dsi` 的 5nm-8450 PHY；2024 有 `drm/msm/dsi: correct programming sequence for SM8350 / SM8450`（pll_clock_inverters 边界）。
- PM8350C PWM 支持：`arm64: dts: qcom: pm8350c: Add pwm support`（2022）。HDK 的 DSI 供电写法（不是 P60 数值）：`vdda-supply = <&vreg_l6b_1p2>`、PHY `vdds-supply = <&vreg_l5b_0p88>`。
- P60 屏幕 OCR 线索：`lcd_name is 190_C07_LNA 667 CMD 1220 x 2700`（小红书跑分图截图），与 `lcd_kit_mna_310_c07_6p67_qcom` 里的 c07 对应。网上只说“310/190 可能维信诺”，不是驱动证据。
