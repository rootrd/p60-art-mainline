# evidence239 — round37 只读源审：RD_V2 协议史与剩余 post-v6.17 修复适用性

主机记录时间：2026-12-18T07:39:46+08:00。范围：仅主机侧读取既有 WSL 源码和公开 GitHub；**无 SSH/手机动作，无 PCM 采集、模块加载/构建或硬件写，未读 O:**。本轮未重测手机，最后真实手机记录仍为 round34 只读基线与 round51 采集。

**结论：没有新的、来源支持且安全可执行的手机变量。从未有非零麦克风 PCM，根因未明；目标 active/incomplete。**

## 1. “V2 opcode 是否只属于更新内核”与公开协议史
- 本机 `/root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/q6apm.c:496` 的普通 PCM read 发 `DATA_CMD_RD_SH_MEM_EP_DATA_BUFFER_V2`，`audioreach.h:294` 定义 `0x0400100B`。
- 主机侧只读取 torvalds/linux 的 `v5.17:sound/soc/qcom/qdsp6/q6apm.c`（HTTP 200），已见同一 V2 调用。v5.17 是 2022-03 的正式内核版本，远早于本地 6.17-rc1；故不能说 V2 是 2026 年后才加入的、时间上不可能用于本机的请求。v5.15/v5.16 对照未取到该路径，这只说明更早 merge 边界未核实，不否定 v5.17 的直接证据。
- 这不证明 P60 厂商 DSP 固件或 topology 支持 V2，也不解释零帧。它只削弱“主机发了厂商时代不可能的 opcode”这一假说；**不据此盲切 opcode/改写 read 请求**。公共 GSL 的 V2 交叉参照见 evidence230；其公开 tag 都来自 2026 年、不是厂商时代固件证据。

## 2. 剩余 post-v6.17 修复逐项核对
- **`3075ae5abbc370d2a9a01bd6d554a412d406f5bd`（2026-05-28，media-format 错误返回）本机语义已在。** 本地 `q6apm.c:221–236` 将 `audioreach_set_media_format` 的返回值直接返回；`q6apm.c:392–417` 遍历非 SHARED_MEM 模块，收到非零 ret 就 `return ret`。所以上游所指“忽略 media-format 错误”在本机普通 PCM 路径不存在，不是隐藏的失败点。本地 `q6apm.c` SHA256 `EB129D56937D0F5EE3D389F8C39A94293D65308E9B83B4DDCC5D47F2AE9A2B9B`，`audioreach.c` SHA256 `5EE9422BC78340D3C7FA686DE7B101EC1E6C1D1FC9D96771DD4E6209A7D4857F`。
- **`525fa5f30c8358d467584c9d3991a7eb3aaa3c65`（2026-05-28，缓存 shm_iid）只改 `audioreach_compr_set_param()` 与 `audioreach_shared_memory_send_eos()` 两个压缩/写-EOS 调用点。** 不改普通 PCM capture 的 RD_SHARED_MEM read/data-done 路径，不能解释四轮普通 hw:0,2 捕获全零，也不是可试参数。
- **`2e9261761b35f0b67b7487688cd1365f535be0b3`（2026-06-16，graph_callback 空指针）只是给 RX/TX data buffer 的迟到完成加 `buf` 守卫。** 本地 `q6apm.c:539` 起的 `graph_callback` 确实未见这种守卫；但这场竞争要“完成包晚到且 buffer 已释放”才触发，症状是 addr 0x10 附近的 Oops。现有记录没有这类迟到完成/Oops，且该修正只防崩溃，不能让 DSP 产生数据；不是已观测零帧的根因，不据此改模块。
- **`ef7062864c0511bba52775d0eb3aa72d886b5f3a`（2026-10-22，probe 私有数据前回调）只把 `dev_set_drvdata` 与全局 `g_apm` 的发布后移，并为未就绪 APM/PRM 提前返回。** 它针对驱动 probe 尚未完成的窗口；本机驱动早已 probe 完成，后续 graph/create/read 与这一启动竞争无关，无对应故障证据。
- 同批读到的 `697782…/43c696…/a51c5…` 是依赖本机不存在的 early-map/push-pull 映射字段与路径的 unmap 修正，`be2172…` 只在驱动移除时清 `g_apm`；不适用于当前 legacy capture。它们及此前 4 个候选的边界仍以 evidence235/237 为准，不重试旧路线/时钟/PM/参数。

## 3. 本轮边界与下一步
- 无新的来源支持且安全可上机的变量：本轮无 SSH、无新 PCM/模块加载/构建/硬件写，未动 O:；仅在 C 盘原允许的 `p60-doc-staging` 写本轮少量文本与哈希清单。
- 最后实际采集仍 round51（2026-04-28T03:09:43Z，uptime 26449.72，同 boot `b9e76b46-0a9f-4f82-8698-b1bd463b11e0`、kernel #18、taint4740）：hw:0,2 S16_LE 2ch 48kHz RUNNING 12s 后立即消耗数为 0，TOTAL_FRAMES=0，PEAKS=[0,0]，NONZERO=[0,0]。最后只读手机基线仍 round34（2026-04-28T03:38:28Z，uptime 28174.21，ADSP running/rpmsg8，PCM2/3 closed，无自建诊断）；本轮未刷新。
- **仍从未捕获任何非零麦克风 PCM，根因未明，目标 active/incomplete。当前没有需要用户操作的手机步骤；不要重启、重插、盲改模式/固件/参数或反复采集。后续仅在新证据出现时只读核对。**
