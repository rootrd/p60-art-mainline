# evidence237 — round35 上游 post-v6.17 修复适用性只读审计

- 审计时间：2026-12-18T07:19+08:00（Windows 时钟）。
- 手机动作：**无**。本轮没有 SSH、PCM open/start、模块加载、构建、硬件写或重启；没有新音频样本。
- 最后实际 PCM 动作仍是 round51：2026-04-28T03:09:43Z、uptime 26449.72 s、同 boot `b9e76b46-0a9f-4f82-8698-b1bd463b11e0`、kernel #18、taint4740；POST ADSP running/rpmsg8、PCM2/3 closed、OWN_DIAG_UNLOADED。**仍从未有任何非零麦克风 PCM，目标 active/incomplete。**
- 阅读对象是公共 `torvalds/linux` 的提交与 patch，不是 P60 手机固件；本地代码来自 WSL 的只读 `/root/linux-sm8450-liuqin`（HEAD `c25f056e0c20e7a9fd0632598909568005fdfc56`，报告版本 `v0.8.0-0-gc25f056e0-dirty`）。本轮没有修改本地源码。

## 复查范围

通过 `api.github.com/repos/torvalds/linux/commits?path=sound/soc/qcom/qdsp6&since=2026-06-01T00:00:00Z` 的分页标题盘点，逐项看与普通 `q6apm` capture / PCM 媒体格式相关的四个新提交；对每个取 `https://github.com/torvalds/linux/commit/<sha>.patch` 正文并与本地代码和既有实测对照。其余标题涉及压缩环上限、q6asm 播放位置、早期 buffer map/hw-pointer 簿记等；已在此前源审中归为不在本机 legacy capture 路径或非 PCM，本轮不凭标题重开硬件试验。

| 提交（完整 SHA） | 日期 / 标题 | 对本机当前证据的结论 |
|---|---|---|
| `562b2cc2aa88e039790248b5f1014c4850a7e528` | 2026-11-16, ASoC: qcom: audioreach: only disconnect the route a mixer control owns | 本地旧无条件 clear 确实存在；但观测的 MM3/MM4 控制写不同 graph_info，不是该缺陷描述的共享 BE 冲突，不能解释停流。 |
| `e21fb64a8c4aecae31ec63f994423ac944705c3e` | 2026-10-23, ASoC: qcom: audioreach: fix module cfg blob size handling | 本机快照没有 static calibration 的 `audioreach_get_module_priv_data()` 路径或 `audioreach_module.data` 字段；无此可达缺陷。 |
| `bd6e011c8121c909daf51c78b56bb3bf7f467889` | 2026-11-15, ASoC: qcom: q6dsp-lpass-clocks: Set driver data before registering clocks | 本机 `q6dsp_clock_dev_probe()` 已经在注册第一个 clock 前设置 drvdata；已含相同修复。 |
| `feb416ba626e95b12fc238587f8fee93cae66c9c` | 2026-11-16, ASoC: qcom: audioreach: use a 32-bit container for S24_LE PCM | 本机两个媒体格式分支已用 `bit_width == 24 ? 32 : bit_width`；且当前零帧已在 S16_LE 严格控制测试中发生。 |

## 1. route ownership / 无条件清除（唯一仍需认真对照实测的候选）

上游 patch 说每个 AudioReach virtual mixer route control 把 FE source module 写进 **device (backend) graph 的** `audioreach_graph_info`，而旧 `else` 在任意控制写 0 时都清四个 DPCM 字段，即使那个 info 属于另一个 FE/route。修复改为仅在 `info->src_mod_inst_id == m1->module_instance_id && info->dst_mod_inst_id == m2->module_instance_id` 时清；getter 原本就用同一等式。patch 的 QCS6490 病例是另一控制写 0 清掉共享后端，再启动时 hw_ptr 0。

本地旧代码与修改前一致：`sound/soc/qcom/qdsp6/topology.c:1182–1205` 的 `audioreach_connect_sub_graphs()` 从 `m2->graph_id` 找 info（1190），connect 赋 `src=m1->module_instance_id(6081 一类), op=1, dst=m2->module_instance_id, ip=2`，旧 `else` 无条件清四字段（1199–1204）。getter `1207–1222` 查**同一个** `m2->graph_id` 并同时比较 src/dst；put `1245–1263` 调它。故“旧 clear 是本地代码事实”成立，但不能停在补丁标题。

### 实机元数据如何否定了它作为本病例的解释

1. **不同 graph_info，不是一份共享记录。** round36 的 `q6mi v2` 在 PCM close 后只读遍历 `graph_info_idr`：graph2 的 info 指针 `ffff000028c43f80`（同 round36 `q6gr v2` RUNNING 时的 graph2 info）且 `dpcm=00006081:1->00006020:2`；graph3 的 info 指针 `ffff000028c43c00`，`dpcm=00000000:0->00000000:0`。见 `round36/v49_round36_q6mi_v2_info_inventory.txt:40–54`，graph110 info 为 `ffff000027ad88c0` 且 DPCM 全 0（82–88）。MM3 VA 路线当时确实保留在 graph2 定义中；graph3 当时尚未接 VA。
2. **MM4 连接后两条控制同时 getter 为真，任一 getter 都要求该 info 的 src/dst 同时等于自己的 m1/m2。** round38 在 MM4 从 [0,0] 写 [1,1] 后 fresh probe：CTRL34 `MultiMedia3 Mixer VA_CODEC_DMA_TX_0` 为 [1,0]，CTRL36 `MultiMedia4 Mixer VA_CODEC_DMA_TX_0` 也 [1,0]（`round38/v49_round38_graph3_capture.txt:52–67`）。若读的是同一 info 且执行同一条 src==6081、dst==各自 FE 模块的比较，一个 dst 值不可能同时满足两个 FE；这与不同 `graph_info_idr` 项一致。
3. **只清 MM4，不清到 MM3。** round38 收尾唯一写入是 MM4 VA→[0,0]；fresh read MM4 [0,0]，随后 fresh probe MM3 仍 [1,0]（`round38/v49_round38_restore_mm4_mixer.txt:1–13`）。如果该写走共享 info 的旧无条件 clear，MM3 的 getter 应随之变 0；实际不是。该次未写 MM3、未改时钟/PM/regulator。

**结论：** 补丁修复的是一控制清除**同一 info** 的另一条路线。本机实际测试的 MM3→graph2 与 MM4→graph3 是分开的 `graph_info`；round38 的 MM4=0 只清 graph3 定义，不会移除 MM3/graph2 的 6081→6020。而且两次 RUNNING 快照各自看到 FE graph2+BE110、FE graph3+BE110 `start_count=1`（不同时间点，从未两者同时活跃）。故该提交不解释已经观察到的 S16_LE 单 FE 停流，不应该为它重跑 PCM、改路由或重编/重载核心。**边界：** 这是针对已观测的这对控件/图；没有声称所有其他虚拟 mixer 控件在任何历史时刻都绝无共享 info 写 0，也没有把旧无条件 clear 说成不存在；它是本地通用代码里值得以后单独修补的缺陷，但本轮未改源码。

## 2. 静态校准 MODULE_CFG blob（不适用）

`e21fb64a8c4a` 的 `audioreach_get_module_priv_data()` 把字节 `mod_array->size` 当 `__le32 data[]` 元素数，导致分配/拷贝 4 倍、越读 topology firmware，零值循环，且 ERR_PTR 被存进 `mod->data`，开图时解引用。它属于 static-calibration 功能（patch `Fixes: c7ed4c2debfd`）。

本地只读 `rg`/grep 在整个 `sound/soc/qcom/qdsp6` 未找到 `audioreach_get_module_priv_data`、`SND_SOC_AR_TPLG_MODULE_CFG_TYPE` 或 `audioreach_module_priv_data`；`audioreach.h:770–832` 的 `struct audioreach_module` 到末尾只有 module/port/format/log/节点等字段，没有 `data` blob 指针。本地 topology private 解析及 graph 创建走的是更早的结构，不含这个读取器。故该错误路径在本机不存在；不能用该补丁解释零帧，也不需要为它动 topology/固件。

## 3. q6dsp clock provider 的 drvdata 顺序（本地已有修复）

`bd6e011c8121` 修 `q6dsp_clock_dev_probe()` 在注册 clocks / OF provider 后才 `dev_set_drvdata`，短窗口内消费者 prepare clock 可在 `clk_vote_q6dsp_block` 对 NULL cc 解引用，典型是 SM8750 LPI pinctrl 的 deferred probe；其报告系统甚至没完成 boot。该缺陷是 **probe 顺序竞态**，不是数据到达逻辑。

实际本地 `sound/soc/qcom/qdsp6/q6dsp-lpass-clocks.c:129–184` 已经在循环注册任何时钟之前 `dev_set_drvdata(dev, cc);`（149–153），并在最后直接 `return devm_of_clk_add_hw_provider(...)`（183）。这与 patch 的最终顺序相同，不是旧 buggy 顺序。旧手机已 boot、VA/TX clocks registered/active、既有捕获 RUNNING 且未观察到这一 NULL Oops，也与“已不是待补缺口”一致。没有依据再写 clock 或重编。

## 4. S24_LE 32-bit container（本地已有，且非当前 S16_LE 病例）

`feb416ba626e` 说明 `SNDRV_PCM_FORMAT_S24_LE` 是 32-bit container 的 24 valid bits；旧媒体格式却把 `bits_per_sample=bit_width=24` 告诉 DSP 成 3-byte packed。patch 仅将两个媒体格式函数的 `bits_per_sample` 在 `bit_width==24` 时改成 32。

本地 `sound/soc/qcom/qdsp6/audioreach.c:1302–1310`（PCM_OUTPUT_FORMAT_CFG）已是 `bits_per_sample = bit_width == 24 ? 32 : bit_width`；同一函数还用本机 vendor 规则的 `q_factor = bit_width == 24 ? 27 : bit_width - 1`，与上游的 q_factor 23 不同，但不改变 32-bit container。`1320` 起的 `audioreach_shmem_set_media_format()` 在 `1354–1366` 同样已有 1365 的 24→32 表达式及 S24_LE 注释。也就是说本机快照已经包含该修复的实质（不是等待此 patch）。

此外，最近受控的 graph2/graph3 零帧试验都用普通 `SNDRV_PCM_FORMAT_S16_LE`、2ch、48000Hz、500ms 的 `snd_pcm_set_params`；S16_LE 的 `bits_per_sample` 在 patch 前后均 16，24-bit 条件不触发。因此即使本地还没有那行，也不能解释已在 S16_LE 复现的零帧。没有理由为它试 S24_LE 或改核心。

## 净结果与边界

- 最新四项中：两项（route、module cfg）有代码层可谈之处，但 **route 的共享-info 缺陷不匹配本机已测的 graph2/graph3 分离 info**，module cfg 读取器在本机不存在；两项（clock probe、S24 container）本机快照已含对应修复。
- **没有新的、来源支持的手机可执行变量/硬件试验。** 本轮不是新根因、没有改源码/重编/加载、没有调用 PCM，也没有宣称停流已解决。不能把上游某个补丁标题等同于本病例根因。
- 最后有效手机状态仍是 round51（uptime26449.72 s、同 boot/kernel/taint、ADSP running/rpmsg8/PCM2/3 closed），从无任何非零麦克风样本；目标 active 且 incomplete。旧的红线（不写 VA/TX 时钟/GFMUX/PM/regulator/DMIC、不猜发 APM 参数、不重跑旧 PCM/flush，不访问 O:，只读源审）继续有效。

## 引用的输入文件/位置

- `round36/v49_round36_q6mi_v2_info_inventory.txt:40–54,82–105`：九份持久 graph_info，graph2 的 6081→6020，graph3 的 DPCM 全零，指针/模块实例。
- `round36/v49_round36_q6gr_capture_v2.txt:24–25`：RUNNING 时 graph2 info `ffff000028c43f80`、graph110 info `ffff000027ad88c0`，各自 start_count1。
- `round38/v49_round38_graph3_capture.txt:52–67`：MM4 写后 MM3 [1,0] 与 MM4 [1,0] 并存。
- `round38/v49_round38_restore_mm4_mixer.txt:1–13`：只把 MM4 恢复 [0,0]，MM3 fresh probe 仍 [1,0]。
- 本地只读 `/root/linux-sm8450-liuqin/sound/soc/qcom/qdsp6/topology.c:1182–1222,1245–1263`；`audioreach.h:770–832`；`q6dsp-lpass-clocks.c:129–184`；`audioreach.c:1302–1310,1354–1369`。
- 公共 patch：[route 562b2cc2](https://github.com/torvalds/linux/commit/562b2cc2aa88e039790248b5f1014c4850a7e528)、[module cfg e21fb64a](https://github.com/torvalds/linux/commit/e21fb64a8c4aecae31ec63f994423ac944705c3e)、[clock bd6e011c](https://github.com/torvalds/linux/commit/bd6e011c8121c909daf51c78b56bb3bf7f467889)、[S24_LE feb416ba](https://github.com/torvalds/linux/commit/feb416ba626e95b12fc238587f8fee93cae66c9c)。
