# evidence238 — round36 只读源审：通用 HDK 拓扑与 DATA_LOGGING mode 0 线索关闭

**记录时间：** 2026-12-18T07:32:19+08:00（本机时钟）。**本轮性质：** 仅网页/GitHub API 内存读取、WSL 既有源码树的 `git show`/只读检查与已有日志复核；**没有 SSH、手机动作、新 PCM 采集、模块加载、构建或任何硬件写，也没有访问 O:。**

**结论先行：** 本轮没有获得非零麦克风 PCM，也没有证明根因。最后实际采集仍是 v49 round51：2026-04-28T03:09:43Z、uptime26449.72 s，hw:0,2 S16_LE 2ch 48000 Hz RUNNING 后 12 s 的 wait/avail0、hw_ptr0、TOTAL_FRAMES0、PEAKS[0,0]、NONZERO[0,0]。最后手机只读基线仍是 goal round34（03:38:28Z、uptime28174.21 s、同 boot/kernel #18/taint4740、ADSP running、PCM2/3 closed、OWN_DIAG_UNLOADED）。**目标 active/incomplete；仍从未捕获任何非零麦克风样本。**

## 1. 通用 HDK 拓扑来源：形状相符，不是已证的本机 binary

本轮复查了公开 fork `jglathe/audioreach-topology`（API 元数据：fork of/source `linux-msm/audioreach-topology`；fork 创建 2025-03-09，最近 push 2026-11-26）。raw main 文件 `sm8450/SM8450-HDK.m4` 当轮可取，4426 bytes，SHA256 `B3293B7B75B2E5FD9B9C733AAF40741749EBA94955FFC3C630221195C98A6609`，文件头部（1–2 行）署 Linaro 2023、BSD-3-Clause。URL: <https://raw.githubusercontent.com/jglathe/audioreach-topology/main/sm8450/SM8450-HDK.m4>。

同一时刻的模板指纹（均为该 fork main 的 raw 响应，SHA256 大写）：

| 模板 | bytes | SHA256 |
|---|---:|---|
| audioreach/module_log.m4 | 1471 | `CDE0348D6442D03896802A11F4EB5BAE2B2FFDA3E0B03540BB9A4B8EE030E450` |
| audioreach/subgraph-stream-capture.m4 | 3517 | `69896C8C9FF99DC8842EF7CB51214D00CCF0F9EBDBFEBB1A81ED3E659ACCC5AD` |
| audioreach/subgraph-device-codec-dma-capture.m4 | 2560 | `B18A5C80A809CE0BA22D06C3AD3A26D095FF1A310C4B95AAEB8F92559CAA77A1` |
| audioreach/subgraph-stream-playback.m4 | 2961 | `27ACA2D1BDAEFEC5505A1B1C5DE241CC8622325F0253A717089915BF4247934A` |
| audioreach/subgraph-stream-vol-playback.m4 | 3532 | `8D5550ED3B05F3624B36380DD16870465BB936FCF70A0CB1D363C34F4764D40A` |

**身份限制必须保留：** 这是公开的通用 SM8450-HDK 拓扑模板；未取得/未比对 P60 安装的 `topology.bin`，故不能称它字节一致、同哈希或已证为手机所用图。其价值仅是解释 IID/模块链的一种公开模板，不是 P60 固件/ADSP 实测。

### 模板所写的图与模块链
- `SM8450-HDK.m4:25–32`：MultiMedia3 用 graph id `0x00004003`、start IID `0x00006020`；MultiMedia4 用 `0x00004004`、IID `0x00006030`。`subgraph-stream-capture.m4:38–42` 定义 IID 顺序为 logger=`MOD_IID_START`、MFC=+1、PCM_CNV=+2、PCM_ENC=+3、RD_SHARED_MEM_EP=+4；按 HDK 数值即 6020 logger →6021 MFC →6022 PCM_CNV →6023 PCM_ENC →6024 RD_SH，MM4 则 6030–6034。
- `subgraph-stream-capture.m4:50–58,67–73` 的连线和模块参数显示该流图确有 logger，并接到 MFC（`logger, , mfc`）；顶部示意图（14–20 行）是 `[RD_SH]<--[PCM ENC]<--[PCM CONV]<--[LOG]`。`subgraph-device-codec-dma-capture.m4:52,61` 则把 device logger 接在 codec DMA TX 旁（logger 模块参数 `...0x000019ab,1,0,...`）。
- `SM8450-HDK.m4:65–74` 定义 VA Capture `VA_CODEC_DMA_TX_0` graph `0x4008`/IID起始 `0x6080` 和 `TX_CODEC_DMA_TX_3` graph `0x4009`/IID起始 `0x6090`。`:85–89` 的 mixer/route 同时允许 MM3/MM4 选择 VA device110.logger1 或 TX_CODEC_DMA_TX_3 device120.logger1。这是通用 HDK 的双路由；安装图的实际 mixer 状态仍以既有 round36/round38 手机读数与“未证同哈希”边界为准。

### 本轮尚未支持的其他观察（不是修复）
- 旧的“normal prepare 没给 RD_SHARED_MEM 发 media format”仍可定位到本机 qdsp6 快照：`q6apm.c:221–237` 对 shmem graph 查 RD endpoint 后调 `audioreach_set_media_format()`；`q6apm.c:392–416` 的循环跳过 WR/RD；`audioreach.c:1446–1504` 无 RD_SH_MEM 专用 case。故调用可以返回 0 而并未发包。这是本地源码事实，尚非零帧根因。
- 2026-05 的 q6apm push/pull/watermark v2 Patchew 系列已读、未确认合入：其中 patch 2 的媒体格式错误传播本机已有；patch 4 新增的是 `MODULE_ID_SH_MEM_PULL_MODE 0x07001006` / `PUSH_MODE 0x07001007` 的另一个模块，也没有给旧 RD_SHARED_MEM_EP 增加 media-format case。这削弱了“缺一个 RD media-format case 就能解释”的旧猜测，不能据此新增猜发参数。
- 公开 Qualcomm Dragonwing RD_SH_MEM_EP API 只见 header/data buffer 等操作，不见 RD media format；公开 AudioReach engine 的 RD_SHARED_MEM_EP 不支持 `PARAM_ID_MODULE_ENABLE`，与 round49 DSP status3 相符（已在 evidence232 记录；仍非手机固件证明）。

## 2. 为何 DATA_LOGGING mode 0 曾是本轮线索

本机安装内核 UAPI `include/uapi/sound/snd_ar_tokens.h:159–161` 明写 `LOG_WAIT = 0, LOG_IMMEDIATELY = 1`，`:287` 是 `AR_TKN_U32_MODULE_LOG_MODE 261`。Qualcomm Dragonwing“Data Logging API”的 `data_logging_config_t` 说明 mode 为“whether to log immediately (1) or wait until log buffer is completely filled (0)”；PARAM_ID 为 `0x08001031`。

公开 `module_log.m4:20–22` 把 AR_MODULE_LOG 的第 9/10/11 参数写进 LOG_CODE/LOG_TAP_POINT_ID/LOG_MODE。`subgraph-stream-capture.m4:67–69` 的 stream logger 传 `0x000019af,1,0`；`subgraph-device-codec-dma-capture.m4:61` 的 device logger 传 `0x000019ab,1,0`。同时，不能只挑 capture：`subgraph-stream-playback.m4:67` 与 `subgraph-stream-vol-playback.m4:75` 的 playback logger 也传 mode 0。这本身提示 mode0 不是“capture 永远不出数据”的唯一开关，但当时还不能判定。

## 3. 只读实现检验：mode 0 只延迟诊断日志提交，不阻挡 PCM 转发

查阅既有 WSL checkout `/root/ar-engine-ref`（原仓库 `https://github.com/AudioReach/audioreach-engine`；`git show HEAD` 读取，未改工作树）。HEAD `d416046c2acc858400adcc605b86954c63c34cae`，提交日期 2026-11-17，题名 “Merge pull request #119 from ffrancis123/bump-version-1.0.3”。**它是公开参考实现，不是 P60 上运行的固件镜像。**

1. `fwk/spf/modules/data_logging/capi/src/capi_data_logging.c:28` 定义 `DATA_LOGGING_MODE_BUFFERING 0`。`:140–166` 的 `check_alloc_log_buf()` 用 `posal_data_log_get_max_buf_size()` 与 PCM 10 ms frame size 的较小值作为内部日志缓冲，按样本字节数对齐；不是无限缓存或 12 秒（约 2.3 MB）缓冲。`:2014–2024,2076–2081` 的 `data_logging(...)` 调用条件由“日志缓冲已满 / EOS / LOG_IMMEDIATE”触发；所以 mode0 的确只是改变诊断日志包何时提交。
2. `.../capi_data_logging_island.c:18–49` 的公开 `capi_data_logging_process()` 只在 `is_process_state` 且非 island 时调用 `capi_data_logging_process_nlpi()`；**之后 :51–141 的 PCM 转发不依赖 logging_mode。** 关键原文注释 :51–52：“if output buffer is provided. even if logging is not done, input data needs to be copied to output & output actual len be set.” 若存在 output buffer，:53–141 拷贝 input 到 output（in-place 也能写长度）并把 output[0] actual_data_len 设为 min(input, output max)，无任何 `logging_mode` 条件。
3. `capi_data_logging.c:1874–1889,2039–2047` 仅在复制到日志缓冲时用 output max_data_len 限幅，不写 output 实际长度；真正的转发由上述 wrapper 完成。`:2328–2343` 在 `log_code_status` 为假时只是不调记录函数，仍返回成功；wrapper 仍照常转发。`:719–720` 报告 min output port=0、“can act as sink”，说明拓扑端末 logger 不提供输出缓冲也是允许的用法。

**对线索的处置：** 对这份公开 engine 实现，mode0 不使 PCM 在 logger 停流，不影响下游前向的 actual_data_len，也不存在 ≥12 s 的日志填充门。它不能解释 round48–51 在正常 start/RUNNING 后 12 秒零帧；本轮不采取任何改 log_mode/拓扑/固件的上机实验。**仍保留唯一限制：** 公开 engine HEAD 非手机固件，无法形式化证明 P60 私有 DSP 二进制内部完全相同；但没有正面源码证据支持 mode0 根因假说，不能把它升级成结论，也不据此设下一个盲试。

## 4. 边界

- 本轮只读，无手机/SSH、无 PCM/clock/PM/regulator/DMIC/mixer 动作；无新诊断模块加载/构建；无硬件写；未访问 O:，未改既有 v49 round36…round51 文件。
- grep.app 的若干查询当时返回 429/无数据，未据“搜索无结果”作否定结论；否定结论来自可直接读取的源码控制流。
- 最后真实手机状态未刷新（保持 goal round34 只读基线与 v49 round51 采集）；从未有非零麦克风 PCM。**目标 active/incomplete；没有新的来源支持且可安全执行的手机变量。**
