# ego_wiki_patches — Nura wiki SM8450/SM8475 调研里可直接试的补丁（2026-12-18）

本地 staging，未改 ego/手机，未编译。当前 ego 的 `/home/user/p60-mainline/linux` 是 **Linux 6.18.58**。
下面所有 `git apply --check` 都是把补丁 base64 送进 SSH、在 ego 上用 `git -C ~/p60-mainline/linux apply --check -` 只读验证的。
**通过 --check 只说明文本能打上，不代表运行时正确/已上机。**

## 文件与来源

| 文件 | 来源 | 6.18.58 apply --check |
|---|---|---|
| 0001-drm-msm-dsi-10bpc-24bit-pclk-rebased-6.18.58.patch | 我把 Marble pmaports 0015 rebase 到 6.18.58（见下） | RC=0 |
| 0002-drm-msm-dsi-dsc-slice-per-pkt-rebased-6.18.58.patch | 我把 Marble 0016 rebase 到 6.18.58（见下） | RC=0 |
| marble-0018-dpu-dsc-initial-lines.patch | pmaports marble 0018 原文 | RC=0 |
| marble-0019-dpu-program-dsc-once-video.patch | pmaports marble 0019 原文 | RC=0 |
| marble-0020-battmgr-sm8475-shifted-bat-prop-ids.patch | pmaports marble 0020 原文 | RC=0 |
| marble-0022-dpu-1-1-1-dsc-topology.patch | pmaports marble 0022 原文 | RC=0 |
| marble-0026-battmgr-fix-current-sign-sm8475.patch | pmaports marble 0026 原文 | RC=0 |
| optional-bc5e52db13-audioreach-rddone-56byte.patch | linux-marble 主分支 commit bc5e52db13 的 .patch | RC=0（见条件） |

原文根：`https://raw.githubusercontent.com/iLtanaka/pmaports/marble/device/testing/linux-xiaomi-marble/<上面文件名>`。
同目录原 0015/0016 直接 apply 到 6.18.58 是 RC=1（上下文对不上），所以 0001/0002 是手改的 rebase。
其余原 0017、0052、0058、0059 在 6.18.58 上 RC=1（上下文/缺少 marble dts）；没放进本目录，需要时看 wiki 报告链接。

## 建议顺序 / 注意事项

1. **先 0001（10bpc pclk）**。P60 vendor 是 10bpc、8bpp DSC。mainline 6.18.58 的 `dsi_adjust_pclk_for_compression()` 用
   `bits_per_component * 3`（30）算：1220×8/30→326，new_htotal=390，pclk=**128,044,800**（你刚按这个加了 8/21）。
   Marble 在 SM7475 10bpc 面板实测后说 DPU→DSI 是固定 **24 bits/pclk**：1220×8/24→407，new_htotal=471，pclk=**154,638,720**。
   `0001` 同时改 `drivers/gpu/drm/msm/disp/dpu1/dpu_encoder_phys_vid.c`（DPU timing->width）和 `dsi_host.c`。
   8/21 的比例仍然成立，但两条时钟都要按新公式：bit_clk≈**405,926,640**（byte_clk≈57,989,520）时 8/21→154,638,720。
   如果只加 8/21 不改 0001，pclk 数字可以对上（128.04M），但 Marble 的经验说 DPU/DSI 的 10bpc 线宽会算错；症状可能是图像被切/underflow，不是 EINVAL。
   0001 改完若还报 EINVAL，要按新 pclk 和 parent 再算 fraction（不要再用 128.04M 的旧数）。
2. **0002（slice_per_pkt）**。P60 vendor dtsi: `qcom,mdss-dsc-slice-per-pkt = <2>`（行 274）/ `slice_width=610`,`slice_count=2`。
   mainline 目前只支持 slice_per_pkt=1。0002 新增 `dsi->dsc_slice_per_pkt`；**还要在 P60 的 panel probe 里加** `dsi->dsc_slice_per_pkt = 2;`（否则默认 1=没有变化）。
   Marble 对应值是 2（540×20 两个 slice）。P60 是不是 2，vendor DTS 行 274 已经写明=2。
3. **0018 + 0022** 是 Marble 的 DPU 10bpc/2slice 修复对：0018 用 Hardent 模型算 `initial_lines`（旧近似 1080px/2×540/10bpc/8bpp 给 3 行，硬件要 4；P60 是 1220/2×610，要自己按模型算），
   0022 把 DSC topology 改成 1:1:1（现在 6.18.58 的 `dpu_encoder_update_topology` 在本机 dsc_count≥2 时会 num_dsc=2）。
   注意 0022 注释说“replaces the sm8450-mainline old Hack”；它按 7.x 的 `dpu_encoder_update_topology` 写，而我们的 6.18.58 也有这个函数且 --check 过了。
4. **0019 是 video mode 专属**（`intf_mode != INTF_MODE_VIDEO` 时仍每次重编 DSC）；P60 是 command-mode (`dsi_cmd_mode`)，预计对它没影响，可以不打。
5. **0020 + 0026（battery，顺序打）**：0020 == SM8475 firmware 的 BATT_CONSTANT_CURRENT 插到 property id 12，后面全部 +1；它也按 `qcom,sm8475-pmic-glink` compatible 自动启用。
   0026 == SM8475 充电 CURRENT_NOW 报负，取反。P60 的 p60.dtb pmic-glink 的 compatible 确实是 `qcom,sm8475-pmic-glink`。
   这两个是我们当前 6.18.58 上能直接打的少数已有实测来源的修法（Marble 作者实测）。**0020 要再配 0052（unit mAh→uAh）才显示正确单位**，但 0052 不能直接打，暂未包括。
6. **optional-bc5e52db13（audio，conditional）**：Marble 7.2 的 `audioreach.h` 的 `data_cmd_rsp_rd_sh_mem_ep_data_buffer_done_v2` 多了 `md_size`，
   使 sizeof=60，但 SM8475 ADSP 回 56 字节；7.2 的 `graph_callback()` 有 payload-size 检查，导致 **每个 READ_DONE 都被丢掉**（症状=no completion / -EIO）。
   本补丁把结构改成 56 字节（drop md_size、md_status 挪到最后）。它对 6.18.58 **文本可打**。
   **但是：在 ego 的 6.18.58 `sound/soc/qcom/qdsp6/q6apm.c` 的 graph_callback 里我没找到任何 `sizeof(*rd_done)` / payload_size 的检查，所以 6.18.58 上这个结构 bug 未必会丢包；**
   请先 `grep -n 'rd_done\|payload_size' sound/soc/qcom/qdsp6/q6apm.c`（以及手机当前 6.17 树）确认有那个 size check 再打，否则它只是顺手一致化、不一定治“无 completion”。
   同分支后续还有 q6apm-dai 的 retain DMA、voice graph 等大改，未放进本目录。

## reference：P60 120Hz 的数值（用作改 mode）

- from `/home/user/p60-panel-node.dts` timing@0: 1220x2700, hfp=26, hbp=36, hspw=2, vfp=16, vbp=16, vspw=4.
- htotal=1284, vtotal=2736, framerate=120 → raw pixel clock 421,562,880 Hz (mode->clock=421563 kHz).
- DSC: slice_height=12, slice_width=610, slice_per_pkt=2, bpc=10, bpp=8, block_pred=1.
- pclk after old bpc*3 formula = 128,044,800; after Marble 24bpp fix = 154,638,720 (see above).
- mode/dsc snippet: 见 `p60_120hz_mode_and_dsc_snippet.c`。

## 不包含 / 未验证
- 没写手机、没改 ego、没编译、没真机试。
- 0017（Novatek 专用 RC params）、0058（battery capacity）、0059（Xiaomi fast charge 认证）等原来 patch 不直接适用于 P60；值不要照抄。

---

## 第3轮更正（2026-12-18，重要，必须先读）

后找到 **royka1/diting-ubuntu**（SM8475，Linux 7.2.10，DSI command-mode 1220×2712，60/90/120Hz device-tested）和 **fotlim/xiaomi-thor-mainline**（SM8475 command-mode DSC device-tested）。它们对上表的建议有三处修正：

- **0001（10bpc /24 pclk）先不要打到 P60**。diting 的 command-mode 1220×2712 10bpc/8bpp 成功仍用 mainline 的 bits_per_component*3（1220×8/30=326，PCLK=146,666,667），Thor 的 command-mode bpc10 也成功。Marble 的 /24 是 video-mode 的修法；P60 是 dsi_cmd_mode，**保留你现在的 128,044,800 + 8/21 路线**。
- **marble-0022（1:1:1 topology）不要打**。P60 vendor 是 qcom,display-topology=<2 2 1>（2 DSC/2 LM/1 intf）；Thor command-mode 成功配方是 2:2:1，1:1:1 只出半屏。6.18.58 在 dsc_count>=2 时本来就会 num_dsc=2。
- **marble-0018（initial_lines）暂缓**：diting/Thor 成功流程都没用到/没提；只在出图后还有噪声时再试。

仍然推荐：**0002（slice_per_pkt=2）**（diting 0098/0099、Thor 成功配方都用了）；**0020+0026**（diting 也有 0025/0091 同义）。
另：6.18.58 dsi_host.c 默认 DSI_TRIG_CTRL_MDP_TRIGGER(TRIGGER_NONE)+DMA_TRIGGER(SW)；Thor 的 6.14 需自定义 thor,mdp-trigger=2(TE) 才能让 cmd-mode 出帧，diting 7.2.10 不用它也行。若 pclk 过了、panel attached 后仍无帧，请看这条。
详情：../sm8475_more_linux_projects_round3_20261218.md
