# Round54 — S3911 触摸有 ID/config 但 poll 永远 a5 00 00 00：最可能缺 enable report / IRQ

## 结论（先试这个顺序）

1. **先不改代码**：现有 v43 有 get_config module param。rmmod 后重载 **get_config=0**，马上触摸试验。
   vendor 的 synaptics 驱动**从来没有发 0x25**（83KB 源中 literally 无 0x25）。0x25 是标准 get-touch-report-config，通常只读，但它不是 vendor 初始化序列的一部分；先去掉它排除副作用。
   （当前模块的 0x25 reply a5 01 80 00，128B config hash d06b8e5c 是合法配置：含 0x08 X、0x09 Y 等；我们已按标准 opcodes 看过，坐标有定义，所以 0x26 set-config 不像是问题。）
2. 如果还 idle：上 **0x05 enable report**。标准 TouchComm 新 driver 在 setup 末会发 `SYNA_CMD_ENABLE_REPORT (0x05)`；Huawei vendor 的等价物是 `touch_driver_disable_frame(tdev, 0)` 的 **`05 01 00 C0`**（disable 是 `06 01 00 C0`），位于 vendor synaptics_thp.c:431-451。这最像“缺的那一步”。我已经写好/编译好带此命令的 v44 变体（见下）。
3. 再不行：加上 IRQ（GPIO56，falling）+ 按顺序试 0x2D、0xC7 等 resume/report-to-AP 命令（都是 vendor 原有 bytes，见下）。

## 1. 1594 一次读 = 正确，别改 head-first

来自 **真实 vendor DTB**（O: v45\vendor_boot_dtbs\vb_00.dts:16068-16069；vendor_dtbo 一样）：
- `support_get_frame_read_once = <0x01>`
- `get_frame_size_max = <0x63a>` = **1594**

对应 vendor synaptics_thp.c:1170-1172：
```
if (tdev->thp_core->support_get_frame_read_once == SUPPORT_GET_FRAME_READ_ONCE)
    return touch_driver_get_frame_read_once(tdev, frame_buf, len);
```
而 read_once 路径就是 **一次 spi_read 1594**，只检查 frame_buf[0]==0xa5 / [1]!=0xff。**你现在的 1594 全帧 poll 正是这份 P60 固件的 vendor 实际路径**；4-byte head → read len+2 是 support_get_frame_read_once==0 的旧路径（1163-1242），P60 不走。所以 DTS 的 get_frame_size_max 只是 vendor 框架解析用；我们最小 driver 硬编码 1594 无问题。不要把 read 改成 head-first。
（vendor “idle” 典型是 a5 00 00 00；有 touch 会是 a5 11 ... 或 a5 10 ...；vendor 只在 frame_buf[1]==0xff 时视错，0xa5 后面 0 就是 empty frame。）

## 2. Vendor 初始化 / 唤醒到底发什么

- vendor 的 **chip_detect_3909**: TCA reset → power_on → SPI 读 32B ID → 0x1f 进 bootloader → 读 boot config → ...（v43 diag 已验）。之后 vendor 能工作的“resume 后”路径是 `touch_driver_resume()`（1347），P60 是 self_control_power=1:
  - `resume_for_self_control_power()`（1261-1305）:
    - NEED_WORK_IN_SUSPEND（上次 suspend 保留低功耗/手势）：发 **`c7 02 00 2e 00`**，若 use_ap_gesture=1 则把它改 byte3 为 **0x4c** → `c7 02 00 4c 00`。
    - power_supply_mode 或 multitouch no_need_power_off：发 **`2d 00 00`**（exit sleep）。
    - else：`touch_driver_power_on()` 仅硬件 reset（无命令）。
  - P60 vendor DTB **没有 power_supply_mode 属性**（默认0）且有 `use_ap_gesture=1`。
- **0xC7 的完整 set_ap_state**（1589-1624）是 suspend gesture 用：`c7 02 00 4c 01` + `c7 05 00 2a 00 00 00 00`；普通 awake/resume 不走它。`touch_driver_switch_int_ap()` 的 `c7 02 00 2e 00` 只在 TUI exit 调用。所以 **0xC7 不是正常首启必经**，但可当诊断试。
- vendor 根本没有在 init/read 帧时用 0x2C；0x2C 是 enter low-power/deep sleep（suspend）；0x2D 是 exit sleep。你说的 “active/0x2C”若被误发给刚 reset 的芯片只会更糟（会睡）。
- **enable frame**: `touch_driver_disable_frame(tdev, value)` 的 cmd_enable = {05 01 00 c0}，cmd_disable = {06 01 00 c0}。vendor 只在进入 gesture 时禁用；新通用 Linux TouchComm driver在 setup 后明确发命令 0x05 *enable report*（1B payload 0x11），因此 0x05 很值得试。
- 顺序建议（不必全发；用 module param 分试）：先 0x2D（exit sleep）、再 C7 2E（report to AP）、再 0x05 01 00 C0（enable report）。
  不要发 0x2C；不要发 0x26 set config（现有 config 有效）。

## 3. IRQ / ATTN

- vendor DT: `interrupt-parent=<&tlmm>; interrupts=<56 0>; irq_gpio=<&tlmm 56>`（`<0x38 0x00>`）; 顶层 `irq_flag=<2>`（= IRQF_TRIGGER_FALLING；subnode synaptics 的 irq_flag=8 在本源里没被读）。
- pinctrl：vendor `pmx_ts_int_active`: `pins="gpio56"; function="gpio"; drive-strength=8; bias-disable;`
- vendor 是 `request_threaded_irq(... IRQF_ONESHOT | IRQF_TRIGGER_FALLING ...)`，thread 里 `ops->get_frame()`；之后把 frame 放队列。
- **没有 IRQ，纯 poll 理论上仍能读**；但不能排除固件只在 IRQ 边沿“上报”/或引脚没 mux 到 gpio。请**两件事**：
  1) 在 driver 里注册 GPIO56 IRQ，仅作为计数器+触发立即 poll；
  2) 触摸时看 `irqs=` 是否涨（新 summary 已加）。
  如果 irq 涨但 poll 仍 idle → 读时序/协议问题；irq 永远 0 → 芯片不在扫描/没配 pinmux。

最小 DTS 追加到现有 overlay 的 p60thp@0（mainline tlmm label 是 &tlmm）:
```
&tlmm {
    p60thp_int_default: p60thp-int-default {
        pins = "gpio56";
        function = "gpio";
        drive-strength = <8>;
        bias-disable;
    };
};
&{/soc@0/geniqup@9c0000/spi@998000} {
    p60thp@0 {
        pinctrl-names = "default";
        pinctrl-0 = <&p60thp_int_default>;
        interrupt-parent = <&tlmm>;
        interrupts = <56 IRQ_TYPE_EDGE_FALLING>;
    };
};
```
（如果你当前 root 节点路径不同，用 overlay 里已有 fragment target 的 label/路径同样加即可。）
`get_frame_size_max`/`support_get_frame_read_once` **不用加到 DTS**（我们的最小 driver 不读它们；数值已确认 1594/1）。如果以后用 vendor core，才需要；把它们加在 thp 节点里也没坏处。
```
get_frame_size_max = <1594>;
support_get_frame_read_once = <1>;
```

## 4. 已准备并编译通过的 v44 实验 driver

- 源: `C:\Users\Administrator\Documents\deepseek-harness\default-workspace\p60-doc-staging\ego_wiki_patches\night\touch\p60thp_input_report_enable.c`
- ko: 同目录 `p60thp_input_report_enable.ko`（文件内部 module 名仍是 p60thp_input，与旧 ko 同名；rmmod p60thp_input 后 insmod 新文件即可）。
  - size 371352 B，sha256 `43FE6DE68F7306A8719F53AEA8D6D9F9792994EE24D49F4D820827CC5FF77995`
  - 用 /root/linux-sm8450-liuqin + LLVM=1 ARCH=arm64 M=... modules 编译成功（只 WSL 编译，未上手机）。
- 新 module params（默认值）：`enable_report=1`（发 0x05 01 00 c0）; `exit_sleep=1`（先发 0x2d 00 00）; `report_mode=1`（1→c7 02 00 2e 00；2→c7 02 00 4c 00；0关）; `set_ap_state=0`（1→c7 02 00 4c 01 + c7 05 00 2a 0 0 0 0）; `use_irq=1`（尝试 of_irq 或 spi->irq，否则 gpio_to_irq(56)；IRQF_ONESHOT|FALLING）; 原有 get_config/poll_ms 等保留。
- 命令顺序：get_config(0x25)完成之后 → exit_sleep(0x2D) → report_mode(C7) → set_ap_state(可选) → enable_report(0x05)。每个命令都 50ms 等 response 最多 5 次并在 dmesg 打印 `p60thp: cmd XX reply ...`；若 STATUS_OK=0x01 则成功。
- **单个命令失败不会中止 probe**（继续注册并 poll）。
- summary 现在包含 `irqs=`。IRQ 每 500 次打印 `p60thp: irq_count=...`。
- 直接测试建议：
  1) 旧 v43 重载 `get_config=0`，触摸；
  2) 新 ko 默认参数（enable_report=1/exit_sleep=1/report_mode=1/use_irq=1），触摸；
  3) 新 ko `enable_report=1 exit_sleep=0 report_mode=0 use_irq=0`，只 enable report；
  4) 新 ko `report_mode=2`（use_ap_gesture 的 C7 4C 00）；`set_ap_state=1`；等等。
- 如果新 ko 的 0x05 reply 返回 0xa5 01 00 00，但轮询仍 idle，请把本次 dmesg 的 cmd reply 行 + summary 发我；这决定下一步是 IRQ 还是 report 解析。

## 5. 代码关键片段（如果想手工改）

在 p60thp_input.c 顶部/结构加 `irqs` & 参数；核心：

```c
static int p60thp_send_simple_cmd(struct p60thp_dev *p, const u8 *cmd, unsigned int n)
{
    u8 rsp[16]; int ret, i;
    memset(p->tx, 0xff, P60THP_FRAME_MAX);
    memset(p->rx, 0, P60THP_FRAME_MAX);
    memcpy(p->tx, cmd, n);
    ret = p60thp_xfer(p->spi, p->tx, p->rx, n);
    if (ret) return ret;
    for (i = 0; i < 5; i++) {
        msleep(50);
        memset(p->tx, 0xff, sizeof(rsp)); memset(rsp, 0, sizeof(rsp));
        ret = p60thp_xfer(p->spi, p->tx, rsp, sizeof(rsp));
        if (!ret) { dev_info(..., "cmd %02x reply %*phN", cmd[0], 16, rsp);
                    if (rsp[0] == 0xa5 && rsp[1] == 0x01) return 0; }
    }
    return -EIO;
}
/* call after get_cfg: */
static const u8 en[] = {0x05,0x01,0x00,0xc0}; /* enable frame/report */
static const u8 ex[] = {0x2d,0x00,0x00};    /* exit sleep (vendor) */
static const u8 ap[] = {0xc7,0x02,0x00,0x2e,0x00}; /* report to AP */
static const u8 apg[]= {0xc7,0x02,0x00,0x4c,0x00}; /* use_ap_gesture version */
p60thp_send_simple_cmd(p, ex, 3);
p60thp_send_simple_cmd(p, ap, 5); // or apg
p60thp_send_simple_cmd(p, en, 4);
```
IRQ（在 input_register 与 INIT_DELAYED_WORK/schedule 之后）：
```c
static irqreturn_t p60thp_irq_thread(int irq, void *data)
{
    struct p60thp_dev *p = data;
    p->irqs++;
    if (!READ_ONCE(p->stopped)) mod_delayed_work(system_wq, &p->work, 0);
    return IRQ_HANDLED;
}
int irq = of_irq_get(spi->dev.of_node, 0); if (irq <= 0) irq = spi->irq; if (irq <= 0) irq = gpio_to_irq(56);
if (irq > 0) devm_request_threaded_irq(&spi->dev, irq, NULL, p60thp_irq_thread,
                                      IRQF_ONESHOT | IRQF_TRIGGER_FALLING, "p60thp", p);
```
（include linux/interrupt.h、linux/of_irq.h、linux/gpio.h）

## 6. 备注

- 以上是 **vendor 0x05 / 0xC7 / 0x2D / IRQ 全部从 synaptics_thp.c 与 v45 vendor DTB 里核对的 bytes**；没有生造。
- 没有碰手机；没有远程写入 ego；只在本地 C staging 写新源/ko，并在 WSL 做过一次模块编译。 O: 仍只读。
