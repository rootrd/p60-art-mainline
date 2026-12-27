# P60 Art 新会话交接（round43，已暂停）

> 写入：2026-12-18 08:09:11（Asia/Shanghai，主机时钟）。新会话看不到旧聊天记录；本文件是自包含入口，先读完再行动。权威细节仍在同目录的 AGENTS_updated.md / status_updated.md / AUDIO-HANDOFF_updated.md / tech-debt_updated.md / evidence_updated.md。

## 0. 当前状态（先看这一节）
- 目标 id goal-e54de0c4-b3cb-4912-bd96-5062abf80c3f，revision **6**，phase **paused**，activation **disarmed**，roundsStarted **43**，maxGoalRounds 60。用户已在新会话继续并要求暂停本会话；不要自动 resume，也不要 complete/blocked。只有用户在当前会话明确要求继续后，才用 get_goal 取最新 revision 再 update_goal action=resume。
- 注意：五个 _updated.md 和最后一轮源审写于暂停前，里面写的 goal active/incomplete 中 **phase=active 已因本轮暂停过时**；当前 phase 以 get_goal 的 paused（rev6）为准，incomplete 仍真。下面的历史摘要保留了当时措辞，不要据此自动续跑。
- **目标远未完成。** 原始目标：在 P60 Art（MNA-AL00/SM8475）的 Debian 12 XFCE 基础上做主线 Linux 硬件适配（显示/输入/音频/无线/电源等）、UI 可用性和稳定性验证并补齐证据/交接。最关键未解项是音频：**记录中从未捕获任何非零麦克风 PCM**。
- 最后实际手机 PCM 动作仍是 **round51**（手机时钟 2026-04-28T03:09:43Z，uptime 26449.72 s）。最后只读手机基线仍是 **round40**（手机时钟 2026-04-28T04:19:04Z，uptime 30610.73 s）；这是暂停前最近一次完整状态快照，不是实时状态。
- round42–43 没有新的手机实测证据。round42 的临时 WSL 命令已取消，后台已清空。round43 在暂停前只做了本地文档读取、主机 TCP 连接 192.168.42.1:22（显示 CONNECTED）和 WSL ls；没有发送 SSH 命令，没有对手机读写。round43 之后仅新增本交接、在 AGENTS_updated.md 顶部加指针并写当前哈希清单。下一未用 evidence 编号为 **243**。

## 1. 阅读顺序与文件位置
- 工作目录：C:\Users\Administrator\Documents\deepseek-harness\default-workspace；全部小文本在既有 p60-doc-staging\。
- 先读 p60-doc-staging\AGENTS_updated.md 顶部（有指向本文件的链接）；再读 status_updated.md 顶部约前 33 行；然后按需要读 AUDIO-HANDOFF_updated.md 顶部、tech-debt_updated.md 顶部和 evidence_updated.md 末尾（evidence242 在第 798–801 行附近）。
- **只信顶部最新段落。** 这些文件保留大量历史状态、标题含“历史/已被取代”；旧内容里仍有“下一步”“未适配”等现在已过期的句子。不要把历史当现状。尤其 AGENTS 较下方旧摘要说“无 sound card、无 input、touch 未适配”，那是早期状态，不是 round40 快照。
- round41_readonly_source_audit\evidence242_round41_readonly_mainline73_qdsp6_delta_audit.md 是最后一轮源审报告（20 行，5157 B，SHA256 327C05664D508A120D28D02E058889E702C98E0DE9067A52E68543609A9A591F）。
- round40_readonly_baseline\round40_phone_readonly.sh、round40_phone_readonly_transcript.txt 和 evidence241 保留最后健康基线；round41_readonly_source_audit\round41_hash_manifest.txt 是 **round43 改 AGENTS 指针之前**的快照，AGENTS 那一行现已不匹配，其余文档未改。本轮新清单在 round43_paused_handoff\round43_hash_manifest.txt，以它为准。
- 绝对不要进入或改动名为 round41、round42…round51 的旧历史目录；它们混有早期实验，名字与本轮审计目录不同。不要改旧 manifest。

## 2. 最后已证手机状态（round40 只读基线，非实时）
- PHONE_UTC=2026-04-28T04:19:04Z；UPTIME_S=30610.73；boot id b9e76b46-0a9f-4f82-8698-b1bd463b11e0（round51 同一 boot）；uname 6.17.0-rc1-gc25f056e0c20-dirty；tainted=4740。
- CARD0_ID=SM8450HDK；remoteproc0=state running；rpmsg devices=8；PCM pcm2c、pcm3c 均 closed；CODEC_RUNTIME_STATUS=suspended 只是 host runtime-PM 读数，不能作硬件/时钟状态证明，round40 未读时钟。
- 29 个既有 p60 模块仍在（含多个 pin 的 runtime overlay 加载器和历史补丁）；自建 p60q6 诊断模块计数为 **0**。Q6APM 系已加载为 q6apm_dai,snd_q6apm，别误说音频栈没加载。
- dmesg 的 WARNING/Oops 模式共 22 条（包含旧记录）：旧 overlay 内存泄漏 WARNING、两次旧 Oops #1/#2、最后一条是 uptime 20079.974041 的 idr_get_next WARNING；round40 未发现之后更新匹配，tail 仍是 round51 p60q6s9/sa 的旧输出。taint 仍 4740，不能称 clean。
- round40 未读取 WLAN/蓝牙/触摸/电源新状态；也不能把 round43 的 TCP22 CONNECTED 说成整机健康证明。需要新快照时先做只读、有限时限采集。

## 3. 音频：结论与否定的老路（防止新会话重复烧轮次）
- **当前根因仍未知。** 最后 capture（round51）为 hw:0,2、S16_LE、2ch、48 kHz，RUNNING 约 12 s，但 TOTAL_FRAMES=0、PEAKS=[0,0]、NONZERO=[0,0]、hw_ptr/avail=0。之前曾有“能取到 5×960=4800 帧但全零”，也不是成功。APM status0 / GPR rc0 / DAPM On / start_count1 只说明接受或路由状态，**不等于有 PCM**。
- 最近线索：normal capture 的 audioreach_set_media_format() switch 对 RD_SHARED_MEM 没有 case，所以从未给该模块发媒体格式；但 round48 在 PREPARED、round50/51 在 OPEN 发 PARAM_ID_RD_SH_MEM_CFG（0x08001007）都获 APM rc0/status0 接受，随后仍零帧。round46 OPEN 发 {12000,0}、round50 flags2、round51 flags0、round48 metadata0 都是 accepted 但无数据。round49 发 PARAM_ID_MODULE_ENABLE=1 得 DSP status3、rc-22；失败自动卸载、未 start。不要把这些只“accepted”写成生效。
- round42/43 的 SHMEM media format 新长度变体（inner18/param32 与 param30/inner18）均 DSP status3、rc-22；round44 想用 hw_params 停 SETUP 但 ALSA 已 PREPARED，OPEN gate 报 -EBUSY，模块未加载也未发；round45 在 OPEN 发 inner18/param32 同样 status3、rc-22；round47 先发 RD_CFG 被接受，再发 media format 依旧 status3、rc-22。**均不能重试。** 公开 AGM 的 flags2/frames0 只适用 INBAND_SRCM/compress gate，不是普通 capture 的要求（evidence229）。GSL configure-read/write 线索已由证据230/241关闭，别猜发。DATA_LOGGING mode0 线索已由证据238关闭。
- 更早的直接读探针：trigger 两次 q6apm_read 返回被 GPR 接受（56），但无 RD 完成、无 DMA canary 写入、hw_ptr/TOTAL 仍 0；FE graph2 与 BE110 都曾 start_count1。round39 DMA canary 96KB 一字节未变。不要把旧完成说成已证 DSP 生效，也不要把“send accepted”说成“数据到达”。
- 只读源审：round41 比较本地 c25f056e0c20-dirty 的 qdsp6 与 /root/linux-7.3（7.3.0，无 .git）全部普通 c/h，22 个有差；未见可直接搬的普通 capture 修复。7.3 的 graph info/shm_iid/共享句柄、push-pull/watermark 是重构，本地 legacy RD_SHARED_MEM_EP 的 RD IID 与 tx_data.mem_map_handle 自洽，不能盲移植。cfg = {} 是已知 evidence217 的零初始化低优先点；当前 topology 是 DATA_LOGGING→MFC→PCM_CNV→PCM_ENC→RD，无 TDM/AUDIO_IF 消费者，不能称根因或重跑。
- 已关闭或证伪：换 vdd-micb supply 到 S10B（仍零）、写 VA/TX 时钟或 GFMUX、DMIC 全扫、flush/stop/start/reprepare/reopen、早先 q6irq完成 status 的 RFC、AGM/GSL/VA 源代码线索等。**没有新来源证据前，不重复任何旧 PCM/时钟/PM/regulator/DMIC/flush/reopen 实验，不猜 APM 参数/opcode。** 详细证据号见 AUDIO-HANDOFF_updated.md 与 evidence_updated.md。

## 4. 其他硬件：已到哪一步
- **基础系统**：Debian 12 + XFCE 已运行在 /dev/sda42 ext4；UEFI simplefb 1220×2700，fbdev，尚未原生 DRM/DSI/背光/GPU。systemctl reboot 曾不可靠、已明确禁止主动重启。
- **远程/冷启动**：RNDIS USB gadget（host .2 / phone 192.168.42.1）、ACM、TCP23、SSH 和 p60-usb-gadget.service 已有多轮成功记录；这是已完成基础，不要再拆。RNDIS/WiFi 同时可用。
- **Wi‑Fi**：wlp1s0，wpa_state COMPLETED，曾得 192.168.3.254/24，p60-wifi.service active+enabled 且 NRestarts=0；11 模块重载验证成功。**冷启动从未验证**；不要主动重启。/opt/p60wifi 及 WPA 配置不要乱动/打印密码。
- **Bluetooth**：hci0 曾 UP RUNNING，BLE scan 见 D8:E2:3F:24:01:BB U-RFR01BA；厂商固件下载和 QCA setup 成功。但地址是临时 LAA 02:60:00:00:00:01，不是厂 MAC；仅 runtime，无 boot service/持久化，只做 BLE scan，未配对/未连接/未音频。改/重载 BT/rfkill/固件是禁区。
- **触控/输入**：确认器件为 Huawei THP / Synaptics S3911，SPI6，驱动曾探到、发 0x25 config，v43 注册过 /dev/input/event0，但只读到空/空闲，没有第一帧真实触摸；后来按用户要求 rmmod p60thp_input，**当前 /dev/input 未保有，不要未经用户同意重载触摸**。引脚/动态 regulator 和 runtime overlay 是 pin 的，不 rmmod。
- **ADC/温感**：iio:device0 曾有 19 个通道；幽灵 SID5 通道已用 id=5 delta overlay 改映射到有效 pmr735a die 并经六轮 sweep 验证稳定。但 pm8350b_wl_chg_therm 一直 130048、不可用/未校准，其他温度准确度未证。p60adcovl/id3、p60adcovl2/id4、p60adcfix/id5 都是 pinned runtime overlay，绝不 rmmod。
- **未完成的大项**：原生显示；可用触摸输入；音频从无到有；power_supply/充电/电池遥测；冷启动持久化验证（不能靠主动重启）。历史里还有事故：live overlay 改 pinctrl 后重挂可引起 segfault；高内存回收实验导致 paging external abort；绝对不能重试。

## 5. 硬红线（照做）
- **绝不访问 O: 盘**（先前已报 Windows 设备 Health Warning，只列目录也报错）；不修复、不写入。C 盘只允许在现有 p60-doc-staging 写很小的 UTF-8 文本；大产物不落 C。
- 不重启、不重插、不 sysrq；不 rmmod pinned 的 p60…ovl、pdr、qrtr/q6apm、protection-domain、apr、rpmsg。最多只卸载自建诊断模块，并须在 PCM drop/close 前处理。不要 unbind apr/rpmsg。
- 不写 clocks、PM、regulators、DMICPIN、GFMUX；kprobes/ftrace 禁用；不猜 APM 参数；不重复旧 PCM/flush/DMIC/start/reprepare/reopen 实验（除非出现全新来源证据）。
- 不碰 /opt/p60bt、/opt/p60wifi、/opt/p60adsp、/opt/p60audio，不改固件、不动 rfkill、不重载触摸。永不 reload p60micbias，永不重跑 p60repop2，pinctrl 改后不用 p60varebind。
- 全程只在 run_code 里用工具；不要 CUA、subagent 或后台 job。tools.pwsh 必须同时给 description 和 command；WSL/SSH 调用要短时限，不要无 timeout。先前一次超时作业已取消，不是继续使用的理由。

## 6. SSH/联络方式（当前需要重建 askpass）
- 手机 root@192.168.42.1，既有口令交接为 root/p60。round43 主机到 192.168.42.1:22 TCP CONNECTED；但 **没有完成认证，也没跑任何手机命令**。
- 当前 Windows PATH 没有 ssh/sshpass/plink，C:\Windows\System32\OpenSSH\ssh.exe 也不存在。WSL distro p60build 有 /usr/bin/ssh；wsl.exe -d p60build -e ... 可用，但会打印 wsl: Failed to translate 'E:ddxz_porttoolsdotnet_home\.dotnet\tools' 的路径翻译警告（不是目标命令失败原因）。
- 关键：旧 helper 脚本引用的 WSL /tmp/p60_askpass.sh **现已不存在**（round43 ls 确认）；需要建立临时 askpass（权限 0600，用完删），或使用其他安全密码认证办法。不要将口令写日志。原 round36 的 v49_round36_q6_ssh_stdin_wsl.sh 只是历史只读参考，当前路径/askpass 不能直接复用。不要猜旧 known_hosts 状态。
- 恢复只读检查时使用 timeout 20–30、SSH ConnectTimeout、单次 password、StrictHostKeyChecking=no 临时 known_hosts；输出重定向到本轮新目录并标 SSH_RC。实际未做这些前，不更新“实时基线”结论。

## 7. 用户再次说“继续”后建议的第一步（尚未执行）
1. get_goal 确认 paused/rev6；用户明确要求继续则 resume。先读 AGENTS_updated.md 顶部和本文件。
2. 停住的地方是：计划做一次跨子系统只读健康快照，但 round42/43 被暂停，**没有开始采集**。重建 askpass 后，可做有界只读 SSH：date -u、/proc/uptime、boot_id、uname、tainted；systemd failed/所需服务和 p60-wifi 状态；/sys/class/net/wlp1s0/operstate、地址/route（不写）、/sys/class/bluetooth/hci0 存在/地址；input、sound、drm、power_supply、thermal 的只读存在性；再看 /proc/modules 的 p60 和 p60q6 计数、/proc/asound/card0/... 状态、dmesg warning/tail。不要打开 PCM、不写 sysfs、不加载/卸载模块、不改服务。
3. 把新快照与 round40/round51 逐项比，写 evidence243 + 新 round43_*（或下一轮号）小目录与哈希清单；缺少新异常就如实说只是健康基线。音频只有出现新的、来源支持、可安全上机变量才继续；否则不要再循环旧实验。
4. 最后：不要标 complete，不要把“无安全候选”说成 blocked（目标仍有未完成硬件项），保持 active 或按用户要求 paused。

## 8. 哈希/完整性备忘
- 写入本文件前，五个 _updated.md 与 evidence242 的态是 round41 清单；本轮只改 AGENTS_updated.md（顶部加指针；现在 51704 B，SHA256 5A8AC1431FF82E59CD2821C1D721A38470B9138DB0CB8D3DEFAF8981ABCA87ED）并新增本文件和 round43_paused_handoff\round43_hash_manifest.txt。其他四个 _updated.md 不变：AUDIO-HANDOFF A9ADA45D70D43A150EFA5DD7F24AAD576D06E4619405AD7F9D78516000DFCAB7，status 74F55D4950CF9E1AAC643A4ACA7039F1D05C43F037B42144BD4156AA8FBD47A3，tech-debt 65C34D6A9DCAF65E6418E76E808240FDD5B3F979C5CF686C08D4F78CE7A68F9C，evidence A7B55AB48506D5361A14928037D53BB61ACA894F3418DF317911C02B45BFE6DD。
- 新清单是本轮最终文档状态；它排除自身。旧 round41 清单不删除、不再称它匹配新的 AGENTS。
