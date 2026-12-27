# P60 Art 触控全屏修复固化（2026-12-22）

> 设备：Huawei P60 Art (`MNA-AL00A` / SM8475)
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 基线：Ubuntu 24.04，simplefb `/dev/fb0` 1220×2700，无 `/dev/dri`
> 结论：**触控已从“只有中央有效区”修复为全屏 40×18 有效网格 + 直接屏幕坐标输出；四角、四边、中心全部可点。**

## 1. 为什么会出现“局部可触控、其他地方异常”

不是触控 IC 一半坏、一半好，而是旧驱动（v45）的解码和映射同时错了：

1. **网格起点错了 4 个 int16**：0xC0 帧共 1594 字节，4 字节头 `a5 c0 36 06` 后是 795 个 int16。前 4 个 int16 `(7,0,32,0)` 是元数据，真正的 40×18 电容网格从 `vals[4]` 开始；旧驱动从 `v[0]` 开始读，整体错位 4 格。
2. **行数截断成 40×15=600**：实际有效网格是 **40×18=720**。旧驱动只取 600 格，丢掉末尾 120 格（raw row 15–17），这些格对应屏幕边缘/角落区域，所以中央能动、底部/右侧边缘异常。
3. **尾部垃圾被当成有效格**：`vals[724:795]` 是 ±32000 交替的无效尾部；旧版本如果把索引扩大到 732 等位置，会把垃圾当成巨大负权/异常权重，把坐标拉飞。
4. **轴向与 CTM 错误**：raw 网格相对屏幕是横竖互换的：
   - raw row（0..17）→ 屏幕 **X**
   - raw col（0..39）→ 屏幕 **Y**
   
   旧驱动按 `x = cx*1220/39, y = cy*2700/14` 输出，再用固定 CTM（`0 0.75410 0.06909 1.01961 0 -0.10131 0 0 1`）硬掰到中央 1:1，结果只有中央区域可用，四角和边缘不可达。
5. **debugfs 快照与 SPI 轮询竞态**：v45 的 debugfs blob 直接指向复用的 `p->rx`，而每次 poll 都先 `memset(rx, 0)` 再 SPI 填充；外部脚本读到“半帧/全零帧”会得到整帧 ~19k 的假权重，之前的 survey 日志因此一度全乱。

## 2. 新采样确认的几何

用修复后的采样脚本（只接受整帧 720 格都在 12000..25000 的完整帧）对 9 个目标点采样：

| 目标 | 屏幕坐标 | raw 质心 (cx, cy) |
|---|---|---|
| TL | (80, 80) | (1.078, 1.015) |
| TC | (610, 80) | (1.097, 8.131) |
| TR | (1140, 80) | (1.178, 16.224) |
| ML | (80, 1350) | (19.465, 0.853) |
| C | (610, 1350) | (19.711, 8.630) |
| MR | (1140, 1350) | (19.481, 15.252) |
| BL | (80, 2620) | (37.900, 0.972) |
| BC | (610, 2620) | (38.353, 8.071) |
| BR | (1140, 2620) | (37.885, 15.970) |

由此得到全屏映射（分辨率 1220×2700）：

```text
screen_x = raw_row * 1220 / 17     (raw_row 0..17)
screen_y = raw_col * 2700 / 39     (raw_col 0..39)
```

数据保存在 `logs/evidence/touch-2026-12-22/survey2.log`。

## 3. 驱动修改（v45 → v46）

源码：`drivers/touch/thp/v46/p60thp_input.c`（差异补丁 `ubuntu/p60thp-v45-to-v46.patch`）

- `P60_GRID_ROWS=18`、`P60_GRID_N=720`，增加 `P60_GRID_OFFSET=4`，只读取 `vals[4:724]`，忽略尾部垃圾。
- 原始值范围保护 `5000..30000`；权重范围 `60 < w < 4000`；起触阈值 240、保持阈值 100。
- 按上述公式直接输出屏幕坐标并 clamp 到 `0..1219 / 0..2699`；`p60-touch-cal.sh` 改为设置 identity CTM。
- `p60thp_dev` 增加独立 `dbg_buf[1594]`，每次成功 poll 复制完整帧后再给 debugfs 读，消除 memset/SPI 竞态。
- 基线日志改为 `touch grid baseline ready (40x18, offset=4)`。

编译：

```text
make -C /mnt/o/agent-tmp/p60-usb-split-build \
  M=/mnt/o/agent-tmp/p60-touch-work/p60thp_v46 \
  ARCH=arm64 LLVM=1 \
  LD=/root/Android/Sdk/ndk/27.3.13750724/toolchains/llvm/prebuilt/linux-x86_64/bin/ld.lld \
  KBUILD_MODPOST_WARN=1 modules
```

模块 SHA-256：`4761d2ae54adf482eed4fef250454dcb924ad85eba40bcdc695152f82bf9c3a7`

## 4. 部署与实机验证

设备部署位置：

- `/opt/p60touch/p60thp_input.ko`（v46，替换 v45；备份 `/opt/p60touch/p60thp_input.ko.v45.20261222`）
- `/usr/local/sbin/p60-touch-cal.sh`（identity CTM，SHA-256 `cffc94516b5b8aab0f9e17f6fae2d07d72867da5e05f5d6ed967b54f928b93c2`；备份 `/opt/p60touch/p60-touch-cal.sh.bak_v45`）
- 复用已有 `p60-touch.service`，仍按 `poll_ms=20 get_config=0` 加载

**热加载 9 点验证**（`logs/evidence/touch-2026-12-22/verify1.log`，X 点击事件坐标）：

| 目标 | 目标坐标 | X 实际点击坐标 | 偏差 |
|---|---|---|---|
| 1 TL | (80, 80) | (69, 71) | (-11, -9) |
| 2 TC | (610, 80) | (621, 73) | (+11, -7) |
| 3 TR | (1140, 80) | (1167, 86) | (+27, +6) |
| 4 ML | (80, 1350) | (59, 1325) | (-21, -25) |
| 5 C | (610, 1350) | (632, 1354) | (+22, +4) |
| 6 MR | (1140, 1350) | (1182, 1354) | (+42, +4) |
| 7 BL | (80, 2620) | (67, 2626) | (-13, +6) |
| 8 BC | (610, 2620) | (613, 2611) | (+3, -9) |
| 9 BR | (1140, 2620) | (1169, 2628) | (+29, +8) |

9/9 点全部命中，四角和边缘可用；最大偏差 42 px（约 0.6 个原始网格单元，单格约 70 px），平均偏差约 (+10, -2) px。

**冷启动验证**：`sync; reboot` 后 boot_id `9f51b3f6-9f57-4061-985f-374af465d030`：

- `p60-touch.service` enabled/active；`p60thp_input` 已加载；
- dmesg：`touch grid baseline ready (40x18, offset=4)`；
- `p60-touch-cal.service` 执行并设置 identity CTM；
- `/dev/fb0` 存在、`/dev/dri` 不存在；USB/音频/蓝牙/SLPI 等原有服务均 active；
- 冷启动后用户已经点击了 5 点确认（四角 + 中心）；手机随后没电并换到充电器，`/root/p60_touch_verify5.log` 尚未在下次 USB 连接时取回，取回后补录即可。

## 5. 相关文件

- 驱动源码：`drivers/touch/thp/v46/p60thp_input.c`
- 补丁：`ubuntu/p60thp-v45-to-v46.patch`
- 模块：`drivers/touch/modules/p60thp_input.ko`
- 校准：`ubuntu/p60-touch-cal.sh`
- 采样/验证脚本：`ubuntu/p60-touch-survey.py`、`ubuntu/p60-touch-verify.py`、`ubuntu/p60-touch-verify5.py`
- 构建记录：`ubuntu/touch-build.txt`
- 证据日志：`logs/evidence/touch-2026-12-22/survey2.log`、`logs/evidence/touch-2026-12-22/verify1.log`
