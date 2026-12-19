# Evidence 242 — round41 主机只读 mainline 7.3 qdsp6 差异审计（无手机动作）

主机记录：2026-12-18T07:59:42.4312936+08:00。round41 全程只在主机读文件和源码。未 SSH/操作手机，未 open/捕获/flush/start/reprepare/reopen PCM，未加载/卸载模块、未构建、未写硬件、未访问 O:。本轮与历史 v49 `round41/` 无关，未读取或修改那个旧目录。

**结果边界：** 最后实际采集仍是 round51，最后手机只读基线仍是 round40；仍从未捕获任何非零麦克风 PCM，根因未知，目标 active/incomplete。本轮没有得出新的、有来源支持且可安全上机的变量，不把“diff 里没找到”当作根因证明。

## 快照与覆盖范围
- 只读比较 WSL `/root/linux-7.3/sound/soc/qcom/qdsp6` 与本地 `/root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6`。7.3 快照的 Makefile 是 VERSION=7/PATCHLEVEL=3/SUBLEVEL=0；目录无 `.git`，只能标为 7.3 快照，不冒称取得某个提交或正式 tag。本地仍是 c25f056e0c20 dirty 树。
- 本地目录 45 个 `.c/.h` 中 14 个是生成物 `*.mod.c`，普通源码 31；7.3 目录 31 个，无仅 7.3 有的文件名。两边同名的普通源码 31 个，其中 22 个字节不同、9 个相同。
- 已逐文件查看全部 22 个差异的 hunk 清单，细读 `q6apm.c/.h`、`q6apm-dai.c`、`audioreach.c/.h`、`q6apm-lpass-dais.c` 的关键差异，并核对 `q6afe*`、`q6asm*`、`q6adm.c`、`q6core.c`、`q6dsp-lpass-*`、`q6prm*`、`q6routing.c`、`q6usb.c`、`topology.c`。差异文件名：`audioreach.c/.h q6adm.c q6afe-dai.c q6afe.c/.h q6apm-dai.c q6apm-lpass-dais.c q6apm.c/.h q6asm-dai.c q6asm.c/.h q6core.c q6dsp-lpass-clocks.c q6dsp-lpass-ports.c q6prm-clocks.c q6prm.c/.h q6routing.c q6usb.c topology.c`。
- 核对过的关键 SHA256（左本地、右7.3）：`q6apm-dai.c` E0235CBB7EB2ED06DB28FE504653CEEEE240ABB38AA6D71549BA8A0A45D7A357 / 0B33B392C02EC5A8849D502590A07F84DD87FCBFA5B44B86884DCF5E91A7ABC8；`q6apm.c` EB129D56937D0F5EE3D389F8C39A94293D65308E9B83B4DDCC5D47F2AE9A2B9B / 7B6F0EFD136F19DECB6E2A3075DAF2487D895FD12E28460FE589A5606A79DF4F；`audioreach.c` 5EE9422BC78340D3C7FA686DE7B101EC1E6C1D1FC9D96771DD4E6209A7D4857F / F19EFB1ABD2A5EDEC2278FA9DE4B6B2F82F0339FB2513404004EC06BE85F05FE；`audioreach.h` F9B61C5235DFF5DD95B3E16DF3A9E2A1266DA9EC356B6B9930424539D4409914 / 864A1500142ECD67F8408A90985879832893353CBEA0337408CBE4B608A12BF9。

## 审计结论
1. **新快照/全量差异中没有识别到可安全执行的普通 capture 修复。** 7.3 的 q6apm 是较大的 graph/生命周期/缓冲区所有权与 push-pull、watermark、token/counter 重构：主线的映射句柄/`shm_iid` 迁到共享 graph info，新增 push/pull 和配置路径，并调整 prepare/trigger 的启动排队时序。它不同于本机 legacy RD_SHARED_MEM_EP 路径；这些差异本身不证明本地有缺陷，也不足以要求移植核心驱动或做硬件试验。
2. **本地 read 的 IID/句柄自洽，没有观察到错用句柄。** 本地 `q6apm.c:487–522` 通过 `q6apm_graph_get_tx_shmem_module_iid()` 找 RD_SHARED_MEM_EP，并在 `:509` 用 `graph->tx_data.mem_map_handle`；映射响应按 capture 方向写入该 tx 句柄。7.3 `q6apm.c:509–530` 改为 `graph->shm_iid` + `graph->info->mem_map_handle` 是其新设计，不是本地已发生的错配修复。
3. **零初始化 cfg 是已知低优先线索的再确认，不是新发现。** 7.3 `q6apm-dai.c:219,817` 将 `audioreach_module_config cfg` 设为 `= {}`；本地 `:215` 的自动局部结构未初始化该结构全部字段（`audioreach.h:834–851`）。但 evidence217 已审计上游提交 `9c9fb79f9769`，而 evidence200 的实际 topology 定义是 DATA_LOGGING→MFC→PCM_CNV→PCM_ENC→RD_SHARED_MEM_EP，没有消费这些 TDM/AUDIO_IF slot 字段的模块；未观察到它们影响当前 S16_LE/2ch/48k capture 的证据。不能重报为根因或据此上机。
4. **其余差异不构成新的可执行变量。** q6apm-lpass-dais 的新 trigger/后端启动迁移属于同一生命周期重构；q6afe-dai、q6dsp-lpass-ports、q6routing、q6prm-clocks 等有新的 DAI/clock 支持及一般修正；q6asm 系列主要走 legacy APR/压缩路径；q6afe/q6adm/topology/q6usb 的清理或新功能没有给出与已保存零样本状态相连的普通 capture 修复。此处是有边界的源码审计，不是全内核或固件证明。
5. **与已有观察一致而非重试依据。** 最后实际 round51 为 hw:0,2 S16_LE 2ch 48 kHz RUNNING 12 s、`TOTAL_FRAMES=0`、`PEAKS=[0,0]`、`NONZERO=[0,0]`、hw_ptr0；round40 只读基线同 boot/kernel/taint，ADSP running/rpmsg8/PCM closed、无自建 p60q6 诊断。公开参考及主线快照不能替代 P60 厂商固件/拓扑；没有新证据，不重复旧 PCM/时钟/PM/DMIC 实验，不改核心或发送猜测参数。

范围限于 7.3 快照的 qdsp6 目录及已保存证据/源码；未编译、未加载、未测手机。本报告是主机侧小文本，只在 C 盘既有 `p60-doc-staging/round41_readonly_source_audit/` 落盘；无大产物，未触碰 `round40_readonly_baseline/` 或旧 `round41/`。
