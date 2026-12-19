# evidence240 — round39 只读源审：VA DMIC 分频/静音源路径与主线差异

主机记录时间：2026-12-18T07:46:37.9242815+08:00。范围：仅主机侧读取既有 WSL 源码/记录，并用 kernel.org plain 取公开 Linux 源码；**无 SSH/手机动作，无 PCM 采集、模块加载/构建或硬件写，未读 O:**。本轮未重测手机，最后真实手机记录仍为 round34 只读基线与 round51 采集。

**结论：没有新的、来源支持且安全可执行的手机变量。DMIC 观测值与本地分频配置相符，prepare 源路径也有 capture unmute；主线对照没有给出可知的零 PCM 修复。从未有非零麦克风 PCM，根因未明；目标 active/incomplete。**

## 1. 与公开 Linux VA macro 的差异核对
- 只读取得 kernel.org plain 的 `v6.17-rc1:sound/soc/codecs/lpass-va-macro.c`（52777 B）与 2026-12-18 当时的 mainline snapshot（53492 B，HTTP 200；未取得其 commit id，不冒充具名 tag）。分别存到 WSL 已有审计目录的 `/root/p60-source-audit/upstream-lpass-va-macro-v6.17-rc1.c`、`/root/p60-source-audit/upstream-lpass-va-macro-master-20261218.c`。SHA256：tag `c06137aa011f86518215d8bca94267cb87c634c6c8b32d7bd7e1bd162813bf59`；snapshot `bb1aa1fa555f84dd4e72131e60df553923517ca5ef3897608e9307ce6337c2a5`。本地 `/root/linux-sm8450-liuqin/sound/soc/codecs/lpass-va-macro.c`：`d4dc6de47d11463f2b9b60aa05dbe594033c0931fddb2635a5c51fa564e78ae6`；`lpass-macro-common.c`：`6d3aa5ea580af1ff3546ad5fc1cf51cd5e68a72a978cf6ee52515e283918db9f`。
- 本地不在 tag 原状：tag→snapshot 的较大变化里包含 runtime-PM/时钟托管重构，而本地已有同类实现；本地改用 `lpass_macro_pm_clk_create()`，辅助函数枚举 `macro,dcodec,mclk,npl,fsgen` 并于 `lpass-macro-common.c:20–48` 添加 PM 时钟。故不能从主线差异声称本机没有 runtime-PM 时钟投票或漏管关键时钟。
- snapshot 相对本地的剩余变化主要是 codec-version 解码重构、`REGCACHE_FLAT→MAPLE`、sc7280/sm6115 数据与 devm/清理写法；对照没有显示 `va_dmic_clk_enable`、`va_macro_validate_dmic_sample_rate` 或 `va_macro_digital_mute` 的 DMIC 静音修复。版本重构只把新的版本值/校验用于全局记录；本地 VA 文件的 getter 只见 `lpass-va-macro.c:1505` 的 `dev_dbg`，不进入本地 DEC 分频、使能（`:606–733`）、hw_params 或静音判断（全局版本供 WSA/RX 的其余行为本轮未穷举）。master 补上 `clk_set_rate()` 失败检查也只是通用错误处理；既有 round37 钟表 `round37/v49_round37_clk_audit.txt:7–8,21` 的 mclk/npl/fsgen 读回均为 19200000、由 `33f0000.codec` 持有，未记录 set-rate 失败。上述差异不构成新的全零原因或试参依据。

## 2. 分频与 capture mute 的源路径（不是新实测）
- **观测的 0x0b 与源码分频一致，但不是零 PCM 的反证。** 旧读回是 DMIC 控制 `0x084/0x088/0x08C/0x090=0x0b`。本地 `lpass-va-macro.c:35–48,187–194,659–664`：bit0=EN，bits3:1 为 CLK_SEL 索引；enum 索引依次是 DIV2/3/4/6/8/16。`0x0b=1+(5<<1)` 即 EN=1、DIV16。旧实测 overlay 的 `qcom,dmic-sample-rate=600000`（evidence160；vendor 名 `qcom,va-dmic-sample-rate`）在 `VA_MACRO_MCLK_FREQ=9.6 MHz` 下恰为 16，`:1430–1459` 接受并选 index5；`hw_params`（`:847–895`）对活动 decimator 写 48 kHz 档。这里只有寄存器读数与源码相符，没有示波器/实际位流证明，故既非新增缺陷，也不能据“数值相符”称底层已经出声。
- **prepare 有明确的 capture unmute 源路径，未找到“上次停止永久把 PGA 锁在 mute”的确定缺陷。** 本地 `va_macro_digital_mute()`（`:919–939`）遍历 active_ch_mask，mute 置位 / unmute 清 `CDC_VA_TX_PATH_PGA_MUTE_EN`；`va_macro_dai_ops`（`:942–946`）提供 `.mute_stream`，且没有 `.no_capture_mute`。本地 ASoC `soc-dai.c:385–401` 在有 mute_stream 且未声明 no_capture_mute 时允许 capture mute 回调，`soc-pcm.c:951–954` 在 stream start 后的 prepare 调 `snd_soc_dai_digital_mute(dai, 0, CAPTURE)`。active_ch_mask 由 mixer put 的 `set_bit`（`:594`）建立，所以 unmute 循环不是遍历空集。**没有保存到 TX_PATH_CTL 的实际硬件读回值，不能证明硬件 bit 最终为 0；这只是排除了“本来就缺 prepare unmute 调用”的源级假说，不是根因结论。**

## 3. 边界与下一步
- 本轮无手机/SSH，无新 PCM、加载、构建、硬件寄存器或时钟写入，未动 O:；只在 C 盘原允许的 `p60-doc-staging` 写本轮少量文本/哈希清单，并把两份公开源码参考文本保存到 WSL 既有审计目录。没有新的来源支持且安全可上机的变量，不据此盲改音量/mute、分频、opcode、时钟、PM 或固件，也不重复旧采集。
- 最后实际采集仍 round51（2026-04-28T03:09:43Z，uptime 26449.72，同 boot `b9e76b46-0a9f-4f82-8698-b1bd463b11e0`、kernel #18、taint4740）：hw:0,2 S16_LE 2ch 48kHz RUNNING 12s 后消耗数 0，TOTAL_FRAMES=0，PEAKS=[0,0]，NONZERO=[0,0]。最后只读手机基线仍 round34（2026-04-28T03:38:28Z，uptime 28174.21，ADSP running/rpmsg8，PCM2/3 closed，无自建诊断）；本轮未刷新。
- **仍从未捕获任何非零麦克风 PCM，根因未明，目标 active/incomplete。当前没有需要用户操作的手机步骤；不要重启、重插、盲改参数/固件或反复采集。后续仅在新证据出现时只读核对。**
