# evidence241 — round40 只读SSH健康基线与已关闭 GSL 线索的状态归位

主机记录时间：2026-12-18T07:51:41.9963794+08:00。范围：一次有界只读 SSH 健康查询、主机侧端口探测、认证用临时文件的清理及交接文档校正。**无新 PCM open/采集、模块加载/卸载、构建、时钟/PM/regulator/DMIC/flush 或硬件写，未读 O:**。

**结论：手机仍是同一次启动，空闲健康状态与此前一致，未见新告警；这只是一次只读连续性检查，不测试采集、不解释零 PCM。没有新的安全可执行手机变量；从未有非零麦克风 PCM，根因未明，目标 active/incomplete。**

## 1. 手机只读基线（2026-04-28T04:19:04Z）
- 手机时钟 `2026-04-28T04:19:04Z`，uptime **30610.73 s**；boot_id `b9e76b46-0a9f-4f82-8698-b1bd463b11e0`、uname `6.17.0-rc1-gc25f056e0c20-dirty`、tainted `4740` 均与 round34 基线相同。较 round34 的 28174.21 s 增加 2436.52 s，较最后实际采集 round51 的 26449.72 s 增加 4161.01 s；同 boot_id 与连续 uptime 表明 round51 后未重启。
- `CARD0_ID=SM8450HDK`，`remoteproc0/state=running`，`RPMSG_DEVICES=8`，`CODEC_RUNTIME_STATUS=suspended`（仅 host runtime-PM 状态，不是 DSP 内部证明）；`PCM_pcm2c_STATUS=closed|`、`PCM_pcm3c_STATUS=closed|`；`P60Q6_MODULE_COUNT=0`，故没有已加载的自建 p60q6… 诊断模块；`Q6APM_MODULES=q6apm_dai,snd_q6apm,`。未打开任何 PCM、未加载或卸载任何模块。
- `DMESG_WARNING_PATTERN_MATCHES=22`（过滤器含 `WARNING:`,`Oops`,`BUG:` 等，包含 OF overlay 警告；不计为 22 个错误）。记录中最后一条匹配仍是已知旧的 20079.974041 idr_get_next WARNING；最后 10 条匹配按时间从 11258.367737 的 overlay 警告到它，其中 12468/13064 为已记录旧 Oops，无 20079 之后的新匹配。`dmesg` 尾仍是 round51 旧日志 uptime26380.464345–26380.467044 的 p60q6s9 与 26449.997923–26450.012234 的 p60q6sa；本轮无新 WARN/Oops 记录。

## 2. 取证与边界
- 原始远端 stdout 已原样保存到 `round40_readonly_baseline/round40_phone_readonly_transcript.txt`（41 行，2764 B，SHA256 `16F8797F015E91F6A6F8242AA5EF10538519B6C344B21FC7E17180682FB3B79F`），含 `READONLY_BASELINE_DONE` 与 `SSH_RC=0`；只读脚本 `round40_readonly_baseline/round40_phone_readonly.sh`（29 行，1574 B，SHA256 `35EF5C9E5F1D3D1CA47C3B330E2307CEF71FE501B85A2C86FB4F143235955927`）只调用 date/cat/tr/ls/grep/cut/sed/sort/uname/dmesg 等读操作。
- 通过文档记录的 root@192.168.42.1 SSH 网关；先做主机 TCP/22 探测，WSL 无 sshpass，故在 `/tmp` 建一次性 askpass，完成唯一一次基线查询后立即删除并确认 `ASKPASS_REMOVED`；`UserKnownHostsFile=/dev/null` 未保存主机指纹。主机接收时间 `2026-12-18T07:51:18.1238476+08:00`。临时 askpass 在 WSL 盘且已清理，未写 O:；新文本仅在 C 盘原允许 `p60-doc-staging/round40_readonly_baseline/`。

## 3. 旧 GSL 未决线索归位（只改文档，不重开试验）
- evidence230 的公开源码核对已说明：普通 SHMEM 的 GSL configure-read/write 只设置 GSL 自己持有的 buffer/索引，随后用 Linux 已发送同类的 DATA_CMD_RD_SH_MEM_EP_DATA_BUFFER_V2，未发、未漏普通 capture 的 SPF/APM 配置；threshold 只在 gsl_intf.h 声明、未找到使用。旧 status 顶部仍把 AGM graph_prepare→GSL_CMD_CONFIGURE_READ/WRITE_PARAMS 写成“尚未硬件试验的下一步”，本轮将其明确标为 **已关闭：未发现缺失，不可猜发命令**；不删除历史记录、不将其当新证据，也未改驱动、拓扑、固件或发任何参数。

## 4. 最新边界
- 这是最新只读手机基线（round40，uptime30610.73），取代 round34 作为“最后一次只读基线”；**最后实际采集仍是 round51**（2026-04-28T03:09:43Z / uptime26449.72）：hw:0,2 S16_LE 2ch 48k RUNNING 12 s → wait/avail0、hw_ptr0、TOTAL_FRAMES0、PEAKS[0,0]、NONZERO[0,0]。仍 **从未有非零麦克风 PCM**，根因未明，目标 active/incomplete。
- 新基线仅验证同 boot 的空闲可读状态及旧告警未增；没有新的来源支持且安全可执行的手机变量。不要重复 PCM/flush/DMIC、时钟/PM/regulator/GFMUX、猜参或模块实验；不重启/重插/sysrq，不动 bt/wifi/adsp 旧目录或固件，不碰 O:。当前没有需要用户操作的手机步骤。
