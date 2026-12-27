# P60 Art（MNA-AL00A / SM8475）ego 并行只读调研 — 2026-12-18

> 来源：只读 SSH（wsl.exe -d p60build -> ssh -F /mnt/c/Users/Administrator/.ssh/config ego）读取 /home/user 下的文本/DTB/镜像。
> 未动手机、未改 ego 文件、未编译。所有 dtc 和 debugfs 命令都只输出到 stdout，没有写盘/挂载。
> 本文件在 Windows 的 C:\Users\Administrator\Documents\deepseek-harness\default-workspace\p60-doc-staging\ 下（用户指定路径）。

## 0. 最大发现（先看这里）

1. **P60 的 120Hz 时序就在 ego 上：** `/home/user/p60-panel-node.dts` 是 vendor 的 `lcd_kit_mna_310_c07_6p67_qcom` 节点片段，
   里面有两个 `qcom,mdss-dsi-display-timings`：**timing@0 = 120Hz（0x78），timing@1 = 90Hz（0x5a）**。
   两个都是 1220x2700、HFP26/HBP36/HSPW2、VFP16/VBP16/VSPW4；DSC 都是 slice 610x12、2 slice、10bpc、8bpp、block_pred。
   有 `qcom,panel-cphy-mode`、`qcom,sublinks-count=2`、`qcom,lanes-per-sublink=2`（4 个 C-PHY lane），vendor 默认帧率 = 120。
2. **之前当作 60Hz 的 `Panel_p60_mna_310_c07_cmd.xml` 其实是脚本拼出来的，不是独立的 60Hz vendor 证据。**
   `/home/user/convert_panel.py` 用 `re.search` 只取 *第一次* 出现的属性（即 timing@0，120Hz），却硬编码
   `DSIRefreshRate = 0x3C0000 (60)`，而且把 sync 宽度读成不存在的 `qcom,mdss-dsi-h-sync-pulse`（结果 0，丢了 hsp=2/vsp=4）。
   所以 XML 里的有效时序数值就是 120Hz 的 timing@0；不要把它的 “60Hz” 当 vendor 真值。v40 从 .ko 解出的
   `clock=210781 kHz` 60Hz drm_display_mode 是另一回事（这个 dtsi 片段里没有 60Hz timing block）。
3. **120Hz 的算数（未上机验证）：** htotal=1284，vtotal=2736 -> 原始 pclk = 1284×2736×120 = **421,562,880 Hz**（mode->clock 421563 kHz）。
   经 mainline `dsi_adjust_pclk_for_compression`（DSC 8bpp/10bpc）后 new_hdisplay=ceil(1220*8/(10*3))=326，
   new_htotal=390 -> **pclk 请求 = 128,044,800 Hz**（90Hz 为 96,033,600 Hz）。120Hz 的 byte_clk = 48,016,800 Hz（60Hz 时的 24,008,344 的 2 倍）。
   vendor `qcom,mdss-dsi-panel-clockrate = 0x32116200 = 840,000,000`（≈ 421.56288M×8bpp/4lane=843.12576M 的 99.63%）。
   当前 `frac_table_pixel` {3/8,2/9,4/9,1/1,2/3} 对 128.0448M 没有匹配：若把 CPHY 的 pclk parent 改到 doubled bit_clk=336.1168M，
   需要的比例正好是 **8/21**（90Hz 是 2/7）；到 by_2_bit=168.0584M 则是 **16/21**（90Hz 4/7）。这些是算术观察，未测试。
4. **触摸：** ~/unixnu 里没有 Huawei THP / S3911 的源码或文档；只有同名但无关的 Novatek THP 文档。
   但 /home/user/ohos/p60_vendor_dlkm.img（ext2，可只读 debugfs）里有 P60 vendor 的 **thp.ko (557,936 B)** 和
   **synaptics_thp.ko (85,744 B)**；strings 能看到 `huawei,thp`、`huawei,thp_input`、`self_control_power`、
   `touch_driver_chip_detect_3909`、`touch_driver_resume` 等。是 binaries，不是源码。
5. **音频/GPU/电池：** 同 SoC 的 `~/unixnu/UniXNU-mondrian/drivers/PongAdreno/README.md` 是 SM8475 Adreno 730 的详细实录
   （0x07030002 / A730v3 / FD725、GMU/RSCC 基址、SID、HFI、ZAP 文件名）；`~/unixnu/UniXNU-sheng` 的
   AudioReach/sheng docs 与 `~/pong-power-ref` 有 ADSP/AudioReach/PMIC GLINK battery 协议；P60 vendor_dlkm.img 也列出
   qti_battery_charger_main.ko / sensors_ssc.ko / camera.ko 等。详见后文。

---

## 1. 只读方法与边界

- SSH（唯一用的形式）：
  `wsl.exe -d p60build -- bash -lc "ssh -F /mnt/c/Users/Administrator/.ssh/config ego '<cmd>'"`
  为了引用安全，远程脚本用 base64 传给 bash，但执行内容全部是只读命令。
- 用到的工具：`cat/grep/sed/wc/stat`、`dtc -I dtb -O dts - < file`（只写 stdout）、
  `debugfs -R 'ls -l ...' img` / `debugfs -R 'cat /path/file' img | strings`（**没有 mount，没有 dump 到文件**）、`strings`。
- 上述 `~/p60-panel-node.dts`、`~/convert_panel.py`、`~/ohos/p60_vendor_dlkm.img`、`~/pong-power-ref` 不在 ~/unixnu 内，
  但它们与该任务直接相关（有的直接是 uefi-pong panel XML 的来源，有的是同 SoC vendor 镜像），一并读取，均只读。
- 我没有修改 ego 上的任何文件；没有 ssh 第二条连接做写操作；没有 reboot / sysfs / rmmod。
- 已读过的本地上下文（只读 Windows 文件）：round47_display_pixel_clock_diagnosis_20261218.md、p60_research_round2_20261218.md 等。

---

## 2. 显示：120Hz 时序、DSC、CPHY

### 2.1 /home/user/p60-panel-node.dts 里的 120Hz 与 90Hz（关键证据）

文件 39,092 B / 347 行，mtime 2026-10-31 10:38；开头节点名 `lcd_kit_mna_310_c07_6p67_qcom`，`compatible = "310_c07_6p67"`（第2行），
`lcd-kit,panel-name = "310_c07_MONA 6'67 CMD 1220 x 2700"`（第3行）。它同时含 `lcd-kit,...` 属性与 `qcom,mdss-dsi-*` 属性/两条 timing。

以下是 **timing@0**（第 253 行起）与 **timing@1**（第 301 行起）的原始值（hex→dec 为我加的换算）：

| 属性 | timing@0 | timing@1 | 行号 |
|---|---|---|---|
| qcom,mdss-dsi-panel-framerate | `0x78` = **120** | `0x5a` = **90** | 263 / 311 |
| width / height | 0x4c4=1220 / 0xa8c=2700 | 相同 | 254-255 / 302-303 |
| h-front-porch / h-back-porch / h-pulse-width | 0x1a=26 / 0x24=36 / 0x02=2 | 相同 | 256-258 / 304-306 |
| h-sync-skew | 0 | 0 | 259 / 307 |
| v-front-porch / v-back-porch / v-pulse-width | 0x10=16 / 0x10=16 / 0x04=4 | 相同 | 260-262 / 308-310 |
| panel-phy-timings | `[00 00 00 00 24 25 08 19 08 02 04 00 00 00]` | `[00 00 00 00 21 1f 06 19 07 02 04 00 00 00]` | 264 / 312 |
| display-topology / default index | <0x02 0x02 0x01> / 0 | 相同 | 265-266 / 313-314 |
| compression-mode | `"dsc"` | `"dsc"` | 271 / 319 |
| dsc slice-height / slice-width | 0x0c=**12** / 0x262=**610** | 相同 | 272-273 / 320-321 |
| dsc slice-per-pkt / bpc / bpp | 0x02=**2** / 0x0a=**10** / 0x08=**8** | 相同 | 274-276 / 322-324 |
| dsc block-prediction-enable | 有（boolean） | 有 | 277 / 325 |
| mdss-mdp-transfer-time-us | 0x1b58=**7000** | 0x238c=**9100** | 296 / 336 |
| panel-jitter | `<0x0a 0x01>` | 相同 | 297 / 337 |
| mdss-dsi-panel-clockrate | 0x32116200=**840,000,000** | 相同 | 298 / 338 |
| timing-switch command 中的 8a 值 | `8a 12` | `8a 18` | 278 / 326 |

派生值：
- timing@0: htotal = 1220+26+36+2 = **1284**；vtotal = 2700+16+16+4 = **2736**。
- raw pclk = 1284×2736×120 = **421,562,880 Hz** -> drm mode clock = **421563 kHz**（若取整到 kHz）。
- 90Hz raw pclk = 1284×2736×90 = **316,172,160 Hz**。
- mainline `dsi_adjust_pclk_for_compression()`（见 2.3）: new_hdisplay=ceil(1220*8/(10*3))=326，
  new_htotal=1284-1220+326=390 -> 120Hz pclk = 421562880×390/1284 = **128,044,800 Hz**；
  90Hz pclk = **96,033,600 Hz**。按 `dsi_byte_clk_get_rate` 的 CPHY 公式 pclk×bpp/(16×lanes)：
  120Hz byte_clk = 128,044,800×24/(16×4) = **48,016,800 Hz**（60Hz 尝试时为 24,008,344）。
- vendor 的 `qcom,mdss-dsi-panel-clockrate`=840,000,000：120Hz、8bpp、4 lane 的未压缩 DSI bit rate 是
  421,562,880×8/4 = 843,125,760 bps/lane，840,000,000 是它的 99.63%（该字段是 vendor 的 DSI 时钟量，不要当作 pclk 直接用）。

**两条 on-command 的差别只有一条命令**：按 Qualcomm 7-byte 命令头解析，两条都是 105 条命令，字节数 945 dword；
逐条比较只有 index 97 不同：timing@0 的 `8a 12` vs timing@1 的 `8a 18`（其余、含 `… 8a 0c …` 开头都相同）。
两条 off-command 都是 34 dword。也就是说我们 v40 抄的 105 条 on-command 就是 120Hz timing 的 on-command。
（此 105 条里最后的 `… 8a 12 …` 属于 120Hz 的 init；直接改 60Hz 别混。）

### 2.2 “60Hz XML” 是 convert 脚本的伪影（重要纠正）

文件：`/home/user/unixnu/uefi-pong/Binaries/pong/RawFiles/Panel_p60_mna_310_c07_cmd.xml`（159 行；RAW.inc 在
`~/unixnu/uefi-pong/Platforms/Huawei/p60Pkg/Include/RAW.inc:28-29` 引用它）。
生成脚本：`/home/user/convert_panel.py`（它写死的输出路径就是上面的 XML，第 78 行）。

- 第 2 行：`dts = open("/home/user/p60-panel-node.dts").read()`。
- 第 19-21 行：`hsp=u32("qcom,mdss-dsi-h-sync-pulse"); … vsp=u32("qcom,mdss-dsi-h-sync-pulse")` —— 该属性实际叫
  `qcom,mdss-dsi-h-pulse-width` / `…v-pulse-width`，不存在 h-sync-pulse；而 `u32()` 用 `re.search`，取到的是
  这些值在全文中的第一个出现（即 timing@0）。所以 XML 的 HSync/Vsync pulse=0 是 bug 丢的，不是 vendor 说的 0。
- 第 64 行：`<DSIRefreshRate>0x3C0000</DSIRefreshRate>` 是硬编码常量（0x3C0000=60.0 fixed16.16）；并未从 DTS 的
  `qcom,mdss-dsi-panel-framerate` 读。 XML 的第 40 行就是这个常量。
- `extract_hex_array("qcom,mdss-dsi-on-command")`、`u32()` 同样是 `re.search` → 全部来自 **timing@0 (120Hz)**。
- 结论：XML 的 Active Timing/DSIInitSequence 数值 = 120Hz timing@0；它唯一写“60”的地方是人工写进去的 RefreshRate 字段。
  **不能说“vendor XML 只有 60Hz”。** 真正 60Hz mode（如果 .ko 里那个 210781 kHz 的 drm_display_mode 是另一套）不来自这个 DTS 片段。
- 另一依据：DTS 的 `lcd-kit,default-fps = <0x78>`=120，`panel-support-fps-list = <0x1e 0x3c 0x5a 0x78>` = {30,60,90,120}
  （239-240 行）。vendor 默认是 120。
- 小陷阱：lcd-kit 的 `te-interval-time-us = <0x411b>`=16667µs（=60Hz 周期），`left-time-to-te-us=0x6443`、`right-time-to-te-us=0x6637`
  （~25.7/26.2ms）看着不像 120Hz 的数值（120Hz 周期 8333µs）。这些 lcd-kit 字段明显没有随 120 重新刷全，**不要拿它当 120Hz 的 TE 时序**。
- 因此若当前 v40 的 `p60_default_mode` 是 `clock=210781, htotal1284, vtotal2736`（=60Hz），它应与 p60-panel-node.dts 的
  120Hz timing 分开看：优先把默认 mode 改成 timing@0（clock ~421563, framerate 120, hsp 2, vsp 4, hfp/hbp/vfp/vbp 如上）。

### 2.3 像素时钟/分数表（和 round47 的 64.01M 失败对应）

我们在 `/home/user/p60-mainline/linux/drivers/gpu/drm/msm/dsi/dsi_host.c` 读到的计算（未改）：
- `dsi_adjust_pclk_for_compression()` 在 603-628 行：`new_hdisplay = DIV_ROUND_UP(hdisplay * drm_dsc_get_bpp_int(dsc), dsc->bits_per_component * 3)`，
  `new_htotal = mode->htotal - mode->hdisplay + new_hdisplay`，
  `return mult_frac(mode->clock * 1000u, new_htotal, mode->htotal)`。
- `dsi_get_pclk_rate()` 630-650 => `mode->clock*1000` 再 DSC 调整；`dsi_byte_clk_get_rate()` 652-673：CPHY 用
  `mult_frac(pclk_rate, bpp, 16 * lanes)`，DPHY 是 `8 * lanes`。
- 所以 **mainline 的 mode->clock 是压缩前 120Hz 的 421562.88 kHz**；进入 `dev_pm_opp_set_rate(byte_clk)` 的 byte = 48,016,800。
- `drivers/clk/qcom/clk-rcg2.c:1114-1151` `frac_table_pixel = {3/8, 2/9, 4/9, 1/1, 2/3}`；
  `clk_pixel_determine_rate`（1123 行）按每个 frac 计算 `request = req->rate*den/num`，向 parent 求 `round_rate`，
  再要求 ±100000 Hz 内。旧 60Hz（mode clock 210781）DSC 调整得 64.010M，和这些比值对不上 -> -22。

120Hz 的候选（仅算术，尚未在真机试）：
| pclk parent | 60Hz round47 实测 | 120Hz 预期（VCO 加倍） | pclk 128,044,800 需要 |
|---|---|---|---|
| post_out_div（当前 CPHY parent） | 48,016,688 | ~96,033,376 | 2.6667 ≈ **8/3**（不在表；>1 的 frac 通常也不是这个 RCG 的用法） |
| bit_clk（= out_div，60Hz 时 168.058） | 168,058,411 | ~336,116,822 | **8/21** = 0.380952 -> 128,044,504（差 296Hz；在 tolerance 内） |
| by_2_bit_clk（bit_clk / 2） | 84,029,205 | ~168,058,411 | **16/21** -> 同上 |

注：60Hz 时 `dsi0_pll_out_div_clk=168,058,411`、`dsi0_pll_by_2_bit_clk=84,029,205`、`post_out_div=48,016,688`、`VCO=672,233,642`
（round47 实测）。当 120Hz 的 byte_clk 请求翻倍到 48,016,800，按 CPHY 的 byte=pll_bit/7 倒推，`pll_bit`（即 `dsi0_pll_bit_clk`）
会 ~336,116,800，VCO ~1,344,467,200（理论倒推，未验证；正是它的 1/4=336.1168M 或 2×by2=336.1168M）。
- 90Hz：DSC 调整后 96,033,600；若 parent 为 120Hz 的 bit_clk=336,116,822 则需 **2/7**，若为 by_2_bit=168,058,411 则需 **4/7**。
- 当前表 + 上游 7.3 新增的 {16/35, 4/15} 都不能给出 128.0448M（我按公式算过）：16/35×336.1168=153.6M，
  4/15×336.1168=89.6M；对 168.058 也不对（前者 76.8M、后者 44.8M）。所以上轮记录里那两行条目对我们这个 120Hz 模式不够。
- **可尝试的 driver 侧最小改法（未验证）**：保持读到的 120Hz 模式，若已让 CPHY 的 pclk 走 bit_clk（DSICLK_SEL=0 / pclk_mux），
  在 `frac_table_pixel` 增加 `{ 8, 21 }`（120Hz）和 `{ 2, 7 }`（90Hz）；需要重建 msm.ko（不用长编译）。
  或者把 pclk parent 接到 by_2_bit 并加 `{16,21}`/`{4,7}`。若仍留在 post_out_div，则需要 `8/3` 这种 >1 比例，现有 RCG 表未必能表达。
  以上纯数学习算术，不代表硬件已跑通。

### 2.4 CPHY、DSC 与其他 vendor 标志（p60-panel-node.dts 行号）

- `qcom,panel-cphy-mode;` 145；`qcom,sublinks-count = <0x02>;` 161；`qcom,lanes-per-sublink = <0x02>;` 162
  —— **vendor 明说 C-PHY、2 sublinks × 2 lanes**。mainline 的 `dsi_phy_7nm.c` 在 cphy_mode 下把 DSICLK_SEL=3、
    pclk parent 固定为 post_out_div（~813-820 行）——这就是当前 `clk_pixel_determine_rate` 无解的来源。
- `qcom,mdss-dsi-bpp = <0x18>` 125（24bpp，像素输入格式 RGB888）；`qcom,mdss-dsi-lane-map = "lane_map_0123"` 130。
- `qcom,mdss-dsi-te-pin-select=<1>` 135、`te-check-enable` 139、`te-using-te-pin` 140：**TE pin 0x56**（`qcom,dsi-panel-gpio-pins` 142 里列 0x0c,0x59,0x56；
  名字 `qcom,dsi-panel-gpio-names = "reg-gpio","reset-gpio","platform-te-gpio"` 143）。
- `qcom,dsi-select-clocks = "pll_byte_clk0","pll_dsi_clk0"` 144。
- `qcom,dynamic-mode-switch-enabled;` 166；`qcom,dynamic-mode-switch-type = "dynamic-resolution-switch-immediate"` 167。
- 背光：`bl-pmic-control-type = "bl_ctrl_dcs"` 168，`bl-min-level = 1` 169，`bl-max-level = 0xfff` 170（12-bit DCS 0x51）。
- `qcom,mdss-dsi-panel-type = "dsi_cmd_mode"` 114；物理尺寸 `0x46 x 0x9b` 115-116（70×155 mm）；
  `dsi-ctrl-num=0` `dsi-phy-num=0` 117-118（只有 DSI0）；`qcom,mdss-dsi-traffic-mode = "no_burst_sync_event"` 129。
- `qcom,display-topology = <0x02 0x02 0x01>` 265 / 313（2 DSI? 这个三元素是 vendor 的 topology 编码，仅列原文，别按 mainline 含义解读）。
- 该节点的 `panel-supply-entries = <0x41>` 119 是一个 phandle（本片段没展开；不能直接知道 rail 名）。
  参考 `~/unixnu/uefi-pong/Resources/DTBs/p60.dtb`（team 的 P60 DTB，Pong 派生）里的 panel@0：`vdd-supply=vreg_l13c_3p0 (phandle 0xeb)`、`vddio-supply=vreg_l12c_1p8 (0x7a)`、`reset-gpios=<&tlmm 0 GPIO_ACTIVE_HIGH>`；**那是 team 编辑的 DT，不是 vendor 值**，只作提示。
- `qcom,dsi-panel-gpio-address = <0xf100000 0x1000>` 141、`gpio-pins <0x0c 0x59 0x56>` 142：reset pin 0x59=89, reg-gpio 0x0c=12, TE 0x56=86（十进制）。

### 2.5 刷新切换/动态 FPS 的 vendor 命令（p60-panel-node.dts）

- `lcd-kit,fps-support = <1>`（236）；`lcd-kit,default-fps = <0x78>`=120（239）；
  `lcd-kit,panel-support-fps-list = <0x1e 0x3c 0x5a 0x78>`={30,60,90,120}（240）。
- lcd-kit fps-to 命令（204-217 行；每条都是 `15 01 00 00 00 00 02 fe 00` + `15 … 02 8a XX`）：
  1→`8a 13`；10→`8a 12`；24→`8a 1a`；30→`8a 11`；60→`8a 10`；90→`8a 18`；120→`8a 17`。
  `lcd-kit,fps-120-cmd = "service call AGPService 102 i32 120 i32 3"` 这类是上层触发（241-247）。
- qcom timing@0 下的 per-fps 命令（284-295）：fps-1=`8a 13`，fps-30=`8a 11`，fps-60=`8a 10`，fps-120=`8a 17`；
  AOD fps-1=`8a 19`，AOD fps-10=`8a 1d`。timing@1（90Hz）下没有 fps-XX 命令；它自己的 timing-switch 用 `8a 18`。
- timing@0 的 `qcom,mdss-dsi-timing-switch-command` = [.. fe 00 .. 8a 12 .. fe 00]（278）；
  timing@1 的 = [.. fe 00 .. 8a 18 .. fe 00]（326）；lp1 都用 `8a 17`；nolp timing@0 用 `8a 12`、timing@1 用 `8a 18`（282/330）。
  注意：切换表里的 120 用 8a17，但 timing@0 的 init 最后和 timing-switch 用的是 8a12 —— 厂家的 8a 码并非“一个数一个 fps”这么简单；
  不要把 8a17 当作唯一 120 的初始化值。若需要，可查 vendor 的 `msm_drm.ko`（见下）里的寄存器/函数语义。
- 上条第 2 点（`qcom,mdss-dsi-display-timings` 只有 2 个 timing block，没有 60Hz block）已经核对：grep 全文只有 2 个
  `qcom,mdss-dsi-panel-framerate`（0x78 和 0x5a）。

### 2.6 其它 UniXNU-* 文档里可借鉴的显示经验（及无 CPHY 经验的结论）

- 全 `~/unixnu/UniXNU-k60/docs`（及 UniXNU 的副本）用 `grep -ri 'CPHY|C-PHY'` 无命中 → **UniXNU 文档没有 C-PHY 成功经验**。
- `~/unixnu/UniXNU-k60/docs/porting/display.md:53-64`：
  “sheng's `sheng-dpu=1` samples the SM8550 DPU and dual-DSI counters … Set refresh policy from the observed panel mode.
  `sheng-vsync=120` is sheng's requested timing value.” / “Record requested refresh and measured frame timing separately.”
  —— 强调 120 只是请求值，要另测 frame count/TE。
- 同文件 76-78 行：sheng 两个 VIG pipe 各 fetch 一个 32-bit 物理地址；“the panel refreshes by itself”/“display context bank
  starts with translation off”。可当 DPU 读法（sheng 的寄存器偏移不是 SM8450 的，不能照抄）。
- `~/unixnu/UniXNU-k60/docs/devices/sheng.md:260-278`：sheng-dpu=2/3 读 DPU、TE、flush latch（5.4ms，不 start 也可）。
  例如 “the idle desktop submits 6 command buffers per 250 ms at 120 Hz” 仅说明 sheng 的 120Hz 面板。
- `~/unixnu/UniXNU-k60/docs/devices/oneplus13t.md:252,264,273`：DSI0 @0xae94000 的 command panel、DCS 0x51/0x28/0x29 低字节优先；
  “controller setup, DSC and panel timing stay as handed off by firmware”；并且明确 “No new hardware verification, physical refresh
  measurement, TE/vblank synchronization, high-refresh switching … remain unverified”。→ 没有高刷切换成功案例。
- `.../docs/devices/elden.md:315-317,343`：1904x3040 bonded dual-DSI + DSC，但 “No DPU, DSI, DSC or panel node is present
  in the hardware DTS”。只说明有 dual-DSI/DSC 的 board。
- `.../docs/devices/pandora.md:13`：“…about 110 frames/s on a 120 Hz panel”（GPU 合成下的观察，不是 panel 驱动细节）。
- 相关文件还有 `docs/drivers/community-unixnu-nativemobiledisplay.md`（SM-T733 的 CPU display，无 TE）等，与 P60 的 120Hz 关系弱。
- 另：`~/unixnu/UniXNU-k60/docs/porting/display.md` 的 sheng-vsync=120 是 XNU 的 display timer 值，不代表 SM8475 的 DSI PLL 可配出 120Hz。

### 2.7 P60 DTB 的注意事项

- `~/unixnu/uefi-pong/Resources/DTBs/p60.dtb`（114,989 B，md5 3b4f2db74ebe65b70ffde4e6d61a5fb2；与 p60win.dtb 和两个
  `Platforms/Huawei/*/FdtBlob/sm8475-huawei-p60.dtb` 都同 MD5）。解出后含 `display-subsystem@ae00000/qcom,sm8450-mdss`、
  `dsi@ae94000`（status okay）和 `dsi@ae96000`（disabled）、`panel@0` `compatible="P60_MNA_310_C07"`、`data-lanes=<0 1 2 3>`。
- 但该 DTB 的 GPU ZAP 是 `qcom/sm8475/nothing/pong/a730_zap.mbn`，SLPI 是 `…/nothing/pong/slpi.mbn` → **它是 Pong DTB 改编/编辑的，
  不是从 P60 vendor 取出的 DTB**。里面 panel@0/supplies 可能是团队加的，不能证明 vendor 的引脚/rail；也不会包含 vendor timing
  （主线的 panel driver timing 在 .c 而不是 DTS）。vendor 的 timing 只在 `p60-panel-node.dts` 这份。
- mainline P60 DTS `/home/user/p60-mainline/linux/arch/arm64/boot/dts/qcom/sm8450-huawei-p60.dts` 的显示部分接到 `lt9611uxc` HDMI
  （`i2c9`，`mdss_dsi0_out remote-endpoint=lt9611_a`），这是 HDK 风格模板，也不是 P60 面板接线。GPU 节点 `&gpu { status = "okay"; zap-shader { firmware-name = "qcom/sm8450/a730_zap.mbn"; }; }`（644-648 行）
  只是 mainline 值。

---

## 3. 触摸：Huawei THP / Synaptics S3911

- 在 `~/unixnu`（所有 repo，排除 out）里 grep `S3911 / huawei_thp / p60thp / huawei,thp`：**无源码、无文档**。
  唯一命中是 `UniXNU-k60/docs/drivers/sheng-novatek-touch.md`（和 zh 副本）的 “THP”，那是 Novatek 的
  **Touch Host Processor**，协议完全不是 Huawei THP。不要混。
- `~/unixnu/UniXNU-mondrian/patches/xnu` 里的 touch 系列（`zzzz…pong-touch-*`、`0277-p60-touch-iovdd-stub.patch`、
  `0401-k60-touch-off` …）是 K60 的 **Goodix Berlin-D**（`pong_goodix.c`）touch，不是 S3911。`0277` 只是 `pong_touch_iovdd_enable()`
  stub（“rail already up (brought by XBL), report success”）并说 console 驱动会调用它。
- 真正的 P60 vendor touch 二进制在 **/home/user/ohos/p60_vendor_dlkm.img** 的 `/lib/modules/`（ext2，只读 debugfs）里：
  `thp.ko 557,936 B`、`synaptics_thp.ko 85,744 B`，同目录还有 `focaltech_thp.ko`、`goodix_thp.ko`、`novatek_thp.ko`（IC 可插拔）。
  可用命令（只读）：`debugfs -R 'cat /lib/modules/synaptics_thp.ko' ~/ohos/p60_vendor_dlkm.img | strings -n 5 | head`
  或 `debugfs -R 'ls -l /lib/modules' … | grep -i thp`。
- `thp.ko` 的 strings 里（只读）：
  `huawei,thp`、`huawei,thp_input`、`huawei,lcd_panel_type`、`huawei,thp_input_sub_screen`、`huawei,thp_sub_screen`、
  `huawei,thp_pen_input`、`huawei,ts_pen`、`huawei,ts_extra_key`、`huawei,pen_clk`、`huawei,thp_input_09`、`huawei,thp_input_13`、
  `self_control_power`、`spi-max-frequency`、`thp_projectid_to_ic_name`、`thp_mt_wrapper_poll`、`thp_mt_wrapper_wakeup_poll`，
  `6[I/THP] %s:spi-max-frequency configed %d`、`6[I/THP] %s: poll call in`、`3[E/THP] %s: incorrect marker: 0x%02x`。→ 这些就是 DT 查表
  与协议名（0xa5 marker 你已确认）、poll 入口的线索。
- `synaptics_thp.ko` strings：`touch_driver_chip_detect_3909`、`touch_driver_chip_detect_for_tddi`、`touch_driver_resume`、
  `touch_driver_power_off_for_3909`、`touch_driver_reflash_read_boot_config`、`touch_driver_send_cmd`、
  `touch_driver_parse_ic_feature_config`、`touch_driver_chip_detect_3909`、`support_deepsleep_mode`、
  `touch_driver_suspend_self_control_power`、`support_reset_low_pinctrl_for_mtk`、`parse_normalized_event_info`
  （另有 `parse_normalized_key_event`、`support_get_frame_read_once`）。**没有看到字面量 "S3911"**（可能在 thp.ko 的
  `thp_projectid_to_ic_name` 表或二进制数据里）。若需要厂商的初始化/恢复顺序，可直接用这些符号名 locate。
- 这些 vendor 模块是二进制（无调试源），但不能写/不能 mount；可以用 `debugfs cat | objdump -D -b binary -m aarch64 …` 继续反汇编（只读 stdout）。
- 前轮笔记曾提到 `O:/.../v41/thp_src/drivers/devkit/tpkit/hostprocessing/synaptics_thp.c` 的 vendor 源（不在 ego，仅本地 O:）。
  ego 上未找到 `synaptics_thp.c` / `tpkit` 源码目录（`find /home/user -maxdepth 6 -iname '*thp*'` 只命中 THP 旧目录和 license 名）。

---

## 4. 音频 / AudioReach / ADSP

没有在 ~/unixnu 里找到 Linux mainline 的 P60 AudioReach 成功记录；但有**同一套 Qualcomm APM/GPR 协议层的完整 XNU 实现文档**，值得直接当协议参考。

### 4.1 ~/unixnu/UniXNU-sheng 的 AudioReach 资料

- `~/unixnu/UniXNU-sheng/package/ShengAudioReach.h`（109 行，SPDX BSD-2-Clause-Patent）。开头注释 (lines 2-5)：
  “The audio DSP's graph manager (APM) commands … as GPR packets. Two graphs per direction: a device graph that owns the
  hardware endpoint and a stream graph that owns the shared memory endpoint; the stream graph's open carries the connection
  into the device graph.” 并给出 opcode：
  `AR_OP_GRAPH_OPEN 0x01001000`、`GRAPH_PREPARE 0x01001001`、`GRAPH_START 0x01001002`、`GRAPH_STOP 0x01001003`、
  `GRAPH_CLOSE 0x01001004`、`SET_CFG 0x01001006`、`MEM_MAP 0x0100100C` / `MEM_MAP_DONE 0x02001001`、
  `WRITE 0x0400100A` / `WRITE_DONE 0x05001004`、`READ 0x0400100B` / `READ_DONE 0x05001005`、
  `EOS_RENDERED 0x05001001`；PRM `PRM_REQUEST 0x0100100F` / `PRM_REQUEST_DONE 0x02001002`、
  PRM clock ids：`AR_CLK_TX_CORE_MCLK` 0x30c / `AR_CLK_VA_CORE_MCLK` 0x307。
  `ArAnswer` 有 `data_bytes, offset` 字段（读完成答）。
- `~/unixnu/UniXNU-sheng/package/AudioProbe.cpp:220-223` 的关键观察（引用）：
  “Buffer answers that arrive while a command waits for its result belong to the running streams: once the service runs
  they go to handle() … Dropping them (until i537) left inFlight / capInFlight counting buffers the DSP had returned, so every
  graph command during playback or capture shrank the DSP's queue until the stream starved: the stutter of playback and recordings.”
  → 如果 P60 的 “DSP 不回 completion” 是自己在等 graph 命令结果时丢掉/错计了 READ_DONE，这条是值得核对的模式。
- 同文件 `AudioProbe.cpp:662-668`：capture 完成答可能“少于请求的字节数、带一个 offset”：
  “The DSP fills a buffer with whole frames of its own and may return fewer bytes than asked, from an offset into the buffer
  (i514: 956.6 bytes on average for 960); only those samples are taken…” → 不要要求 READ_DONE 的 data_bytes 恒等 period bytes。
- 同文件 15-16 行：DSP thread 的回调只把 answer 复制进 ring，等服务线程处理；等待只发生在这个线程。
- `~/unixnu/UniXNU-k60/docs/porting/power.md:56-130` 有 Linux q6apm/audioreach/q6apm-dai (v6.12 链接) 的参考表和
  一步步的 graph / buffer / capture 流程。可引用的经验是 `:58-90`、`:105-123`（以及 "Each answer carries a byte count and
  an offset; take only those bytes, a short period is normal."）。
- `~/unixnu/UniXNU-k60/docs/devices/sheng.md:453-460` 的 SM8550 具体值（**SM8550，不是 SM8475**；只作检查项）：
  “The DSP offers 24 intents of 128 bytes on adsp_apps and grants a 4 KiB one on request; the GLINK remote intent table keeps it”；
  “The DSP takes buffers as a 32-bit address with the stream index (0x1001 & 0xf) in the upper word. Place the period buffer below 4 GiB”；
  “Programming a translating SMMU context for the audio streams resets the board; the hypervisor keeps those context banks”；
  “PRM commands go from the PRM port (2) and use PRM clock ids: the TX core clock is 0x30c … The VA macro gates the TX
  SoundWire master's clock on SM8550”；:459 的 “The DSP answers a playback buffer once it has copied it… Capture answers carry
  a byte count and an offset” 等。
- `~/unixnu/UniXNU-k60/docs/devices/sheng.md:433-471` 还记录了 sheng 的 audio 实测（155/151 periods、200/200 capture 等）和 bits
  （sheng-audio/ sheng-adsp）的用法，仅作同协议层参考。
- `~/unixnu/UniXNU-sheng/package/ShengAudioReach.c`（375行）是 pure encoding：build graph packets，无 I/O；`tests/audioreach_host.c` +
  `scripts/check-audioreach-host.py` 有 host 检查，可学习 packet 编码/校验（非 P60 Linux 代码）。

### 4.2 ~/pong-power-ref（SM8475，Pong 的电源/ADSP/音频）

- `~/pong-power-ref/README.md`（~90 行）：同 SoC SM8475 的 `PongAdsp.cpp`/`PongAudio.cpp`/`PongAudioService.cpp`
  以及 “SM8475 APSS：SMEM 80900000/200000、TCSR mutex3 1f43000、IPCC ed18000 / INTID261、AOSS c300000”，
  “LPASS ADSP：PAS1、40 MiB 预留内存、SMP2P 与 GLINK”，还有 WCD938x + TFA9873（**这是 Pong 的 codec/amp，不是 P60 的**）。
- `~/pong-power-ref/PongAudio.cpp` 用 `ShengAudioReach.h`、`ShengAdsp.h`、`ShengAudioAbi.h`（shared-ring ABI）；
  `PongLowDma.h` 的 low DMA；`PongPlatformResources.cpp` 的 RPMh/APPSS SMMU lease。与 P60 可共用的只有 SoC 协议/时钟/SMMU 结构。
- `~/pong-power-ref/ShengAudioReach.h` 同 UniXNU-sheng 那份。

### 4.3 与“DSP 不回 completion”直接有关的核对点（建议，不是结论）

1. READ_DONE 的 opcode/state 是否正确（APM GPR 0x05001005）；数据可能短、带 offset（sheng `captured` 的 i514 经验）。
2. 等待 basic result（GRAPH_START 等）时，READ_DONE/WRITE_DONE 是否被丢掉或 in-flight 计数错误（AudioProbe.cpp:220 的教训）。
3. GLINK intent 是否被 128B 小 intent 耗尽；有 4 KiB large intent 的请求/保留机制（sheng docs）；我们与 Linux q6apm 的
   intent 大小及 GPR packing 是否与 P60 的 ADSP 固件匹配（P60 ADSP 是 SM8475 这一代）。
4. 缓冲地址里 stream index 的 placement（0x1001 & 0xf 放高 word）→ 若 P60 固件同样要求，Q6APM 用 64-bit IOVA 时要看是否一致。
5. PRM 请求是否用了 PRM 自己的 port 与 PRM clock id（不是 Linux 的 DTS index），以及 VA macro gate 是否同时 gate TX SoundWire master。
6. SMMU：on sheng, programming a translating SMMU context resets the board → audio streams must stay in a pass-through/non-translating context.
7. （可选）在 vendor_dlkm.img 里有 `lpass_cdc_va_macro_dlkm.ko`、`lpass_cdc_tx_macro_dlkm.ko`、`lpass_cdc_rx_macro_dlkm.ko`、`q6_dlkm.ko`、
   `spf_core_dlkm.ko`、`gpr_dlkm.ko`、`audio_pkt_dlkm.ko`、`smartpa.ko`、`awhaptic.ko` 等，这些是 P60 vendor 真的带在 vendor_dlkm 的音频模块。

---

## 5. 充电/电池、传感器、摄像头、GPU

### 5.1 电池/充电

- vendor_dlkm.img lib/modules 有 `qti_battery_charger_main.ko`（84,728 B）、`qti_battery_debug.ko`、`rBattery.ko`、
  `charger-ulog-glink.ko`、`pmic_glink.ko`、`power_glink_module.ko`、`altmode-glink.ko`、`ucsi_glink.ko`、
  `qpnp-amoled-regulator.ko`、`qti_amoled_ecm.ko`、`battery 相关` 等 → P60 vendor 的电池管理确实是 pmic_glink/ADSP 一族，而不是仅 I2C 电量计。
- 用 `dtc ... < ~/unixnu/uefi-pong/Resources/DTBs/p60.dtb | sed -n '6674,6735p'` 可看到 pmic-glink 节点：`compatible = "qcom,sm8475-pmic-glink", "qcom,sm8450-pmic-glink", "qcom,pmic-glink"`；`orientation-gpios = <&tlmm 91 0>`；`connector@0 { compatible="usb-c-connector"; ... }`（注意此 DTB 是 Pong 派生的）。
  该 DTB 里没有看到静态的 `qcom,sm8475-battmgr` child（battery manager 是 GLINK 动态服务）。P60 的 DTS 片段 `p60-panel-node.dts` 不涉及 battery。
- 协议头 `~/pong-power-ref/ShengBattmgr.h:1-26` 的 quote：`SHENG_BATTMGR_OWNER 32778`（“the battery manager; 32779 is the USB-C port manager on the same channel”），
  channel “PMIC_RTR_ADSP_APPS”，消息 12B header(owner,type,opcode)，opcodes: 0x04 REQUEST_NOTIFICATION / 0x07 NOTIFICATION /
  `BATTERY_GET 0x30` / `USB_GET 0x32` / `USB_SET 0x33` / `BOARD_GET 0x50`；`BmFields` 枚举包括 two gauges（Gauge1Remaining/Full,
  Gauge2Remaining/Full）等。
- `~/unixnu/UniXNU-k60/docs/devices/sheng.md:500-520` 的 SM8550 实测经验（不是 SM8475，但协议家族相同）：
  “ADSP battery manager: PMIC GLINK owner 32778 on PMIC_RTR_ADSP_APPS; board properties use opcode 0x50; fuel gauges 0x8a/0x8b and 0xa6/0xa7.”
  “Battery properties after 11 are shifted by one: charge current 12, temperature 13, charge counter 15, cycles 16, design 17, full 18,
  time to full 20, time to empty 21.”； “Charge is the sum of both fuel gauges' remaining over full capacity. Battery current is reported
  discharge-positive.”； “USB property 6 reads SDP on every port. Property 7 carries the adapter type (6 PD, 8 PD PPS).”
  → 在实现 qcom_battmgr/解码 P60 电池时，这些是值得对照的已知坑。
- `~/unixnu/UniXNU-k60/docs/porting/power.md:145-190` `4 Implement battery reporting` 与 `ShengBattmgr.h` 源码也是同协议参考。

### 5.2 传感器

- vendor_dlkm.img 有 `sensors_ssc.ko`（29,528 B）、`sensors_class.ko`、`sensors_sysfs_als.ko`、`sensors_sysfs_ps.ko`、
  `sensors_sysfs_hinge.ko`、`rgb_sensor.ko`、`qti_qmi_sensor_v2.ko`、`qcom-spmi-adc5.ko`、`qcom-vadc-common.ko`、
  `qti-adc-tm.ko` 等。结合 p60.dtb 的 `slpi-pas`/`fastrpc` 节点（`…/nothing/pong/slpi.mbn`）→ 传感器走 SLPI/SSC，
  而不是直接 Linux IIO。我们已做的 ADC5 是 PMIC 的 soc-thermal/adc 支线，不覆盖 sensors。
- 在 ~/unixnu 的 docs 没找到 P60/K60 传感器实现文本（pong.md 明说 sensors "not implemented"）。vendor DTB 的 `adc@3100`
  (`compatible="qcom,spmi-adc7"`) 与 `adc-tm@3400`(disabled) 是 PMK8350 PMIC ADC；温度通道列在 thermal-zones。可继续用已有的 ADC 工作。
- 没有发现 sensor 的 P60 vendor 源 / 文档（只有二进制模块名）。

### 5.3 摄像头

- vendor_dlkm.img 有 `camera.ko` 7,555,992 B、`camcc-waipio.ko`、`camcc-diwali.ko`、`msm_video.ko`、`msm-cvp.ko` 等。
  `strings camera.ko` 有 MNA 品牌调参符号：`vendor_csiphy_reg_config_mna`、
  `data_rate_delta_table_mna_phy2`、`data_rate_delta_table_mna_phy4`（MNA 即 P60 的机型代号；只拿到符号，不清楚对应哪颗 sensor）。
- p60.dtb（Pong 派生）里有 `cci@ac15000`、`cci@ac16000`（都是 status="disabled"）、`camcc@ade0000`（disabled），
  没有看到 `csiphy` 节点 → 只是模板，不是 P60 摄像头接线。mainline P60 DTS 也没有 camss/csiphy 节点。
- 本机 `~/p60-mainline/linux/drivers/media/platform/qcom/camss` 的源码（6.18.58）对 `sm8450|waipio` grep 无命中 →
  来料树里还没有 Waipio CAMSS 支持（前轮网上资料说的 2026-10 [PATCH 0/7] 要用上的话需要先去取/合）。

### 5.4 GPU（同 SoC 最硬的资料：PongAdreno）

- **`~/unixnu/UniXNU-mondrian/drivers/PongAdreno/README.md`（237 行）** —— Pong = Nothing Phone (2)，SM8475，同 P60。关键内容：
  - “Pong's captured live.dts: GPU chip id `0x07030002`, model Adreno730v3, Cape GPUCC, GMU `0x03d68000/0x37000`,
    RSCC `0x03d50000/0x10000`, GPU SMMU `0x03da0000/0x40000`, GMU SID 5.”
  - “Mesa's freedreno device table names this exact `0x07030002` revision Adreno730v3 / FD725 (A7XX Gen1) … Do not change the
    ID to FD730/0x07030001 or A740 to pass a profile check.”
  - “The GMU timer's offset relative to Pong's mapping is `0x16220/0x16224`, not Sheng's 0x14220/0x14224.”
  - “GPU SID0/0x400/1/0x401 and GMU SID5/0x405 … SID0/0x400/1/0x401”, “ACTLR 0x32b”, “2MiB GMEM”, firmware 名字 “a730_sqe.fw / a730_zap”,
    “GMU chip-id … 0x07030200”, “Pong's Cape GPUCC … PLL0 L/alpha 0x1d/0xb000, PLL1 0x34/0x1555”.
  - `README` 还有 `PongAdrenoPlatform/Gmu/Hfi/Smmu/Cp/Zap/Clocks/Power` 各文件一句说明；`UPSTREAM-PORT.md` 记录 “v108真实fence完成，
    之后的 IRQ mask 回读失败是本次直接停点”。
  - 这些是 XNU 实现，不是 Linux msm/kgsl 代码；同一 SM8475 的寄存器/固件/SID/GMU 事实可直接借用做 Linux 侧核对。
- 也可看 `~/unixnu/UniXNU-mondrian/drivers/PongAdreno/submit/README.md` 和 `UPSTREAM-PORT.md`。
- vendor DTB（p60.dtb）的 gpu 节点 `gpu@3d00000 compatible="qcom,adreno-730.1"`、OPP 818MHz~350MHz 级别、
  `reference = qcom,adreno-gmu-730.1` — 但它 zap 文件名仍 `…/nothing/pong/a730_zap.mbn`，因此这些值可能也是 Pong 的。
- `~/unixnu/UniXNU-k60/docs/porting/gpu.md`、`drivers/adreno740.md` 是 A740/SM8550（Sheng）为主，**不是 SM8475**；
  通用流程可看，具体数不要抄。`~/unixnu/UniXNU-k60/docs/devices/pong.md` 说 Pong 的 “Adreno 730 and Metal: driver and Metal sources
  are included; hardware acceleration is not confirmed”。
- mainline P60 DTS（~/p60-mainline/.../sm8450-huawei-p60.dts:644-648）已经 `&gpu status=okay` + zap-shader a730_zap.mbn。

---

## 6. 没有找到（negative results，避免重复劳动）

- ~/unixnu 里 **没有** Huawei THP/S3911 源码或文档；只有 Novatek THP 文档（名字混淆）。
- ~/unixnu 所有 docs 里 **没有** CPHY / C-PHY 成功经验；也没有 120Hz **切换** 的成功记录（oneplus13t 明说 unverified）。
- ~/unixnu 里 **没有** P60 的 120Hz 文档（本轮用 `p60-panel-node.dts` 的发现是新的；本地 staging 之前没有 `32116200` 等记录）。
- ~/unixnu 里 **没有** P60 摄像头/传感器文档；也没有 `camss` 的 SM8450/waipio 支持（本机 mainline 源码 grep 无）。
- `p60-panel-node.dts` 中 **没有** 60Hz 的 timing block（只有 120 / 90 两套）；所以 round47 的 60Hz mode 来源不在这份 DTS。
- `p60-panel-node.dts` 中 **没有** DSC 的 rc 参数（rc_model_size/rc_range_parameters 等）——只有 slice/bpp/bpc/block_pred。
  mainline 的 `msm_dsc_get_config` 会用默认参数，若需要 exact vendor rc 参数可能还要看 vendor `msm_drm.ko` 的反汇编/其它 vendor DTS。
- vendor 的 `p60-panel-node.dts` 里未见 `qcom,mdss-dsi-pano...v1` 等 120Hz-override 字段；只有上述两条 timing。

## 7. 关键文件索引（都在 ego /home/user）

- /home/user/p60-panel-node.dts                          ← **120/90Hz vendor timing、DSC、CPHY、fps 命令（新核心）**
- /home/user/convert_panel.py                             ← uefi-pong Panel XML 的生成脚本（60Hz 硬编码/ sync 属性名 bug）
- /home/user/unixnu/uefi-pong/Binaries/pong/RawFiles/Panel_p60_mna_310_c07_cmd.xml
- /home/user/unixnu/uefi-pong/Platforms/Huawei/p60Pkg/Include/RAW.inc:28-29
- /home/user/unixnu/uefi-pong/Resources/DTBs/p60.dtb       ← team 的 P60 DTB（Pong 派生！）
- /home/user/unixnu/UniXNU-mondrian/drivers/PongAdreno/README.md、UPSTREAM-PORT.md   ← SM8475 A730 细节
- /home/user/unixnu/UniXNU-sheng/package/ShengAudioReach.h/.c、AudioProbe.cpp
- /home/user/unixnu/UniXNU-k60/docs/porting/display.md、porting/power.md、devices/sheng.md、devices/oneplus13t.md
- /home/user/unixnu/UniXNU-k60/docs/drivers/sheng-novatek-touch.md   ← Novatek THP（与 Huawei THP 无关）
- /home/user/pong-power-ref/README.md、ShengBattmgr.h、PongAudio.cpp、PongAdsp.cpp ← SM8475 电源/音频/GLINK 参考
- /home/user/ohos/p60_vendor_dlkm.img                    ← P60 vendor DLKM ext2（只读 debugfs）：thp.ko、synaptics_thp.ko、camera.ko、msm_drm.ko、msm_kgsl.ko、qti_battery_charger_main.ko… 
- /home/user/p60-mainline/linux/drivers/gpu/drm/msm/dsi/dsi_host.c、.../drivers/clk/qcom/clk-rcg2.c、.../arch/arm64/boot/dts/qcom/sm8450-huawei-p60.dts

## 8. 最值得lead马上做的两个只读下一步

1. 用 `p60-panel-node.dts` 的 timing@0 改造 `p60_default_mode`：1220x2700, htotal 1284, vtotal 2736, clock **421563**kHz,
   hfp26/hbp36/hspw2, vfp16/vbp16/vspw4；把 mode 的 framerate 设为 120；确认 `dsc` 使用 610x12、2 slices、10bpc、8bpp、block pred；
   再用 128.0448M 的 pclk 请求看它落在哪一个 frac 上（目前表里没有）。把 `p60-panel-node.dts` 的 120Hz 原生 timing 当基准，不要再用
   `convert_panel.py` 生成的那份 “60Hz XML”。
2. 若要走 `bit_clk` pclk parent（DSICLK_SEL=0 / cphy 分支）：120Hz 需要 `8/21`、90Hz 需要 `2/7` 这两个 frac（基于 336,116,822 的 bit_clk）；
   或 16/21、4/7（基于 168,058,411）。8/21 是全新的数值，前轮上游 7.3 的 {16/35,4/15} 不覆盖。此三条都还未在真机测试。
