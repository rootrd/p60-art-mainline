# 对照《android-mainline-port》看 P60 的驱动适配方法（2026-12-18 08:30，暂停期间只读）

来源：`C:\Users\Administrator\Downloads\android-mainline-port\android-mainline-port\`（SKILL.md + references/ + experience/）。它记录的是一个高通平板移植到 Ubuntu 26.04 + GNOME（Wayland）、主线 6.17→7.4（2026）的实践。

## 他们适配驱动的做法（要点）
1. **先证据后 DTS**：从原厂系统取运行时设备树、固件、PMIC 电压、显示参数、原厂命令序列；建“原厂能力清单”和黄金快照。板级数值只来自本机原厂；SoC 公共参数才来自上游。
2. **复用有优先级**：上游 → 在审补丁 → 同 SoC 社区 → 自己已有成果 → 才写本机适配。按“接口词”（芯片名、驱动名、节点名、协议）搜，不按项目名搜。整组导入要保留来源；导入的数值仍要回本机原厂核对。
3. **按子系统逐层推进、每层有真实验收**：不是“驱动 loaded / 服务 active / 节点存在”，而是用户能得到的结果（显示目视、触摸真手指、麦克风有外部声源且无声源对照、播放有电气回环或人耳）。
4. **一次只改一个变量；根因所在层修**；不用延时/重试/自动复位掩盖时序错误；同一状态型子系统出现第二个症状就停下来建模型（references/control-models.md）。
5. **显示**：simple-framebuffer 只用于首次点亮和打通安装链路，“原生接管（DPU+DSI+panel）尽早并行开始”。步骤：原厂显示 debugfs 黄金快照 → 复用现成 panel driver（原厂 dtsi 机械提取上电命令）→ msm 做成 =m 手动加载 → 把显示子系统加进 SMMU identity 列表保证固件画面撑到驱动复位 → 先在固件当前刷新率完成接管 → 最后才做熄屏/背光/DPMS。
6. **触控**：先判断形态。THP（原始数据+主机算法）型：**内核只写传输层（固件下载、数据帧）；触点/手势算法复用开源用户态实现**，标定数据来自原厂。驱动从同系列 mainline 驱动为底，逐函数对照厂商帧格式，跟随面板电源序列（TDDI 要 drm_panel_follower 并在每次亮屏重新下载固件）。
7. **音频**：确认原厂拓扑（TDM/I2S、功放数、模拟/数字麦克风）；复用同 SoC 后端和功放驱动；拓扑用固定版本 audioreach-topology 编译。逐层：open→hw_params→prepare→DSP 接受图→功放启动→不可闻全零播放→电气回环→人耳；麦克风要有外部声源出现/消失 + 无声源对照。

## 和 P60 现状对照（诚实版）
- 已完成/不算白费：启动链、USB gadget、SSH、Debian 12 XFCE rootfs、Wi‑Fi/BT 运行时、ADC/iio、音频卡注册和 VA 宏 DAPM 等。按 SKILL 的流程表，相当于走过了 1–3 步和一部分第 4 步，用户能进系统就是实证。
- 偏离文档的地方：
  1. **显示**：一直停在 simplefb，没并行做原生 DRM/DSI/panel 接管。文档明确说 simplefb 只用于首次点亮，长时间停在那里会卡住亮度/熄屏/缩放，也直接卡住手机 UI。
  2. **触控**：我们自写了 p60thp_input（还注册了 input 设备，等 raw REPORT 再写 parser）。参考文档说 THP 是“原始数据+主机算法”，内核只做传输层，算法应在用户态复用开源实现——这可能是层放错了，18:00 后要先查有没有开源 THP 用户态算法。
  3. **音频**：文档里描述的“只做 prepare 的录音探测让 DSP 整体停止响应”正是我们 round28 之后遇到的问题类型（我们的 capture prepare 已改成 PREPARED、trigger START 才 graph_start/READ）。但后面我们做了很多低层时钟/GFMUX/参数实验，违背“同 SoC 已验证配置逐项对照”“一次只改一个变量”；round32 之后 DSP 不再 completion，之后确认没有安全可上机变量。文档还提醒：所有麦克风通道都失败时，首先怀疑一个共同的固定参数（例如主线 DSP 只读取由声道数决定的固定 DMA 通道掩码，厂商抽取器编号不能照抄）。这一点仍值得在 18:00 后重新核对（之前 evidence 把 channel-map 列为已关闭，但值得按这条具体说法复核一次）。
  4. **进度口径**：文档说按“离日常能用还差几步”衡量，不按做了多少实验/证据。我们过去用很多一轮轮 evidence 编号，用户感受是“没半点进展”——这点要改。
- 下一步（18:00 后按文档）：① 显示原生接管（先拿原厂 DSI/panel 参数与黄金快照，找 SM8450 HDK display card / NT36672E 补丁，msm=module、SMMU identity）；② 触控先确认 THP 用户态算法路线，再碰 p60thp_input（且要用户同意）；③ 音频重新对照已验证 VA-DMIC 例子及文档的“固定通道掩码”提示；任何重启/audio_pd 重置仍需用户批准。

## 文件索引
- SKILL.md / references/decisions.md:253（THP 用户态算法）
- experience/display.md、experience/touch-and-input.md、experience/audio.md
- experience/README.md（经验来自 Ubuntu 26.04 GNOME + 6.17–7.4）
