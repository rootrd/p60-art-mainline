# P60 Art SLPI Proximity 遮挡触发验证（2026-12-22）

> 设备：Huawei P60 Art (`MNA-AL00` / SM8475 / cape) Ubuntu 24.04
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 条件：SLPI/FastRPC/hexagonrpcd 已固化运行；未加载 DRM。

## 结论

SLPI proximity 遮挡响应已验证：**静止 `raw_adc ≈ 520–578`，遮挡手机屏幕顶部/上半部时升到 `654–810`，移开后回落到 `453–509`，两组遮挡/松开循环均可复现**。ALS 同步随遮挡/光照变化。

同时确认 `near_far` 事件字段仍为 `0`（FAR），阈值/校准判定尚未翻转；原始 proximity ADC 遮挡响应本身已经明确。

## 传感器实例与协议

`p60-ssc-discover.py` 发现两个 proximity 实例（均 `ps_s001_003`，vendor `ps_s001`，`available=True`）：

| 实例 | SUID | 属性/流状态 |
|---|---|---|
| 工作实例 | `0x1c451146e9d70645:0x340e699861080aa2` | count=20；支持速率 `[1,2,5,10,20]`；流 ACK 正常；输出 raw 事件 |
| 重复实例 | `0x874d5180a1b18048:0xa4f9384c2ac734b1` | count=19；流请求返回 `SNS_ERROR 2`，未产出有效样本 |

ALS 同样有两个实例：工作实例 `0xef49dfb91c177728:0x57069a9c48dd76bd`（`als_s001_003`，7 通道）正常出数，重复实例 `0x0f4f43fa1c39c89f:0xc2d1027d4ce4a28d` 流请求报 `SNS_ERROR 2`。

### Proximity 数据实际走 msg 769

proximity 不使用通用传感器 sample 的 msg 1025，而是发送:

- QMI event message ID: **769 (0x301)**
- payload 字段：`[(1, near_far), (2, raw_adc), (3, status)]`
  - 静止示例：`fields=[(1, 0), (2, 540), (3, 3)]`
  - 遮挡示例：`fields=[(1, 0), (2, 751), (3, 3)]`
- 采样率约 10 Hz；即使静止也持续上报，不是“静止 0 样本”的 on-change 传感器。

## 遮挡验证数据

测试文件：`logs/evidence/sensors-2026-12-22/p60-prox-cover-evidence-20261222.txt`（来自完整日志去重后每 2 秒采样）。

- 遮挡前基线：`raw_adc` 中位数 **541**（range 520–578）
- 第一次遮挡：`raw_adc` 674–810（持续约 17.1 s）
- 松开回落：最低 453–509（首段松开后 514/509 等）
- 第二次遮挡：`raw_adc` 654–770（持续约 19.4 s）
- 两次循环均稳定复现；同时 ALS 通道随遮挡/光照变化。

## 配置与脚本

- 验证脚本（设备持久化）：`/opt/p60slpi/tools/p60-prox-als-watch.py`，同时订阅 ALS + proximity，专门解析 msg 769 并记录 `raw_adc`。
- 仓库副本：`ubuntu/p60-prox-als-watch.py`、`ubuntu/p60-prox-watch.py`。
- 试验过程中确认：
  - 修改 `cape_tcs3718_0_config.json` 添加 `MNA_AL00_VD` 到 `board_name` 后，重复实例仍存在（重复实例应来自其它配置/固件内置实例）；
  - 把 `.fac_cal near/far threshold` 改为 150/100 或把 `min_proximity` 改为 650 会导致 raw 事件行为异常（`raw_adc` 0–3），已恢复原始配置：`/opt/p60sensors/sensors/odm_config/cape_tcs3718_0.json` SHA-256 与 ODM 原件一致 `62bc14b86263efdc768aecbbc6237456328f9a96cd9001298eda31127418dad8`。
  - 最终保留的配置变更仅为 `cape_tcs3718_0_config.json` 的 `board_name` 增加 `MNA_AL00_VD`。
- 复现命令（设备上）：

```sh
cp /opt/p60slpi/tools/p60-ssc-probe.py /tmp/p60-ssc-probe.py
python3 -u /opt/p60slpi/tools/p60-prox-als-watch.py 300 5 /root/p60_prox_als.log
```

或直接读取工作实例:

```sh
python3 -u /opt/p60slpi/tools/p60-ssc-read-any.py \
  0x1c451146e9d70645:0x340e699861080aa2 5 10
```

## 备注

- 初始 `p60-ssc-read-any.py proximity 4 20` 显示 0 samples 的原因不是传感器无响应，而是脚本只解析 msg 1025，忽略了 msg 769 事件；修复解析后即可看到持续 raw 数据。
- 直接使用 `p60-ssc-read-any.py` 按类型名 `proximity` 查询时，在部分状态下 SUID lookup 会失败；使用显式 SUID 最稳定。
- 后续若要得到 `near_far=NEAR` 翻转，需要进一步做 TCS3718 proximity 阈值/校准（或确认 P60 实际使用超声/TP proximity 路径）；当前遮挡触发原始数据已经可验收。
