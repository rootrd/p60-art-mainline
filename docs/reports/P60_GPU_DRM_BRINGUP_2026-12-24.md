# P60 Art GPU + DRM/KMS 打通、物理屏显示修复与冷启动固化（2026-12-24）

> 设备：Huawei P60 Art (`MNA-AL00A` / SM8475 / cape) Ubuntu 24.04
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 目标：打通 Adreno 730 GPU + DRM/KMS（DPU/DSI/CPHY/面板），让物理屏正常显示，并固化开机自启；**硬前提：USB、WiFi、触控、音频、SLPI、蓝牙控制器等其它硬件保持可用**。
> 注：设备无 RTC，启动后时钟为假时间 `2026-10-15 15:58 UTC`；日志时间戳只用于同一启动内的相对顺序。

## 结论

**GPU + DRM/KMS + 物理屏显示已全部打通，冷启动后 XFCE 桌面在物理屏上正常显示，无花屏/条纹。**

- 物理屏：最终用户照片确认桌面完整显示、颜色正确、无竖条纹/花屏（`drivers/display/drm-gpu/evidence/final_physical_display_20261224.jpg`）；Xorg root 抓图见 `evidence/screen_20261224_final_xorg.png`。
- DRM/KMS：`/dev/dri/card0` + `/dev/dri/renderD128`；`card0-DSI-1/status=connected`、`enabled=enabled`、`dpms=On`；1220x2700@120Hz。
- GPU：`gpu-initialized: 1`、`revision: 0 (7.3.0.1)`；Mesa/EGL `GL_VENDOR: freedreno`、`GL_RENDERER: FD730`、`OpenGL ES 3.2 Mesa 25.2.8`。
- Xorg/XFCE：modesetting + glamor FD730，XFCE 桌面正常渲染；启用 `SWCursor`（软件光标）。
- 基线服务全部 active：`p60-display-up`、`lightdm`、`p60-wifi`、`p60-bt-up`、`p60-usb-phy`、`p60-usb-gadget`、`p60-slpi-up`、`p60-touch`、`p60-audio-up`、`bluetooth`。
- 双通道 SSH：USB `usb0=192.168.42.1/24` 与 WiFi `wlp1s0=192.168.3.202/24` 可用；`p60-ssh.sh` 支持 USB → 缓存 WiFi → 全扫 `192.168.3.0/24`。
- 设备 rootfs 清理 journal 后约 113M 可用（94%）。

## 修复总览

### A. 早期 DRM/GPU 绑定问题（上午阶段）

1. **overlay phandle 被动态分配段挤掉**：旧 overlay 写死 `remote-endpoint=0x1368`，被音频/SLPI/ADC overlay 占用后 DSI 绑定失败（`failed to bind ae94000.dsi: -19`）。修复：`p60dispfix.dts` 用 `__local_fixups__` 动态重定位 panel endpoint phandle 和 pinctrl phandle。
2. **GPU SMMU `iommu@3da0000` 为 disabled**：GMU probe `-ENODEV`，Adreno 绑定失败。修复：`p60dispfix.dts` `fragment@7` 将该 IOMMU 置 `"okay"`。
3. **GPU/GMU 必须在 msm 绑定 DRM master 之前启用**：`p60gpuovl.ko` 打开 `gpu@3d00000`、`gmu@3d6a000`、`zap-shader` firmware；加载顺序必须先 `p60gpuovl.ko` 再 msm。
4. **fbdev Xorg 占 `/dev/fb0` 时热切 DRM 会冻屏**：脚本先停 lightdm、移走 `20-p60-fbdev.conf`，再加载 DRM/panel，最后启动 lightdm。
5. **模块/固件细节**：全部用绝对路径 `insmod`（不要 modprobe）；保留 `/lib/modules` 无符号链接；加载 msm 前通过 `p60nomodeset.ko` 清 `video_nomodeset`；使用 P60 vendor-signed `a730_zap.mbn`、`a730_sqe.fw`、`gmu_gen70000.bin`。

### B. 物理屏花屏/条纹根因（晚间阶段）

早期 DRM/GPU/Xorg 已经正常（Xorg 抓图能看到完整桌面），但物理屏停在旧帧/随后显示花屏条纹。逐项拆分验证后确认是 **DSI/CPHY 链路与 DSC 配置/参数叠加问题**，最终全部修复：

1. **P60 是 2-lane CPHY，不是 4-lane**（vendor DTS `lane-0-state`/`lane-1-state` only，`lanes-per-sublink=2`）：
   - overlay `data-lanes = <0 1>`；
   - 面板驱动二进制补丁把 `dsi->lanes=4` 改为 `2`（`panel-p60-lanes2.ko`，md5 `dcf036e3e1fe89bd6870b38a8a1ef2a9`）。
2. **PHY 逻辑→物理 lane 映射不能写死 4-lane identity**：`dsi_phy_7nm.c` 根据 DT `data-lanes` 生成 `LANE_CFG0/1`；P60 得到 `LANE_CFG0=0x21`、`LANE_CFG1=0x0`、`LANE_CTRL0=0x13`（BIT4 clock + lane0/1）。
3. **SM8475 PHY v4.3.2（rev 0x25）CPHY LDO/rescode quirk**：V4_3 分支的 CPHY 默认值不工作；对 `REVISION_ID0 & 0xf0 == 0x20` 采用 `VREG_CTRL_0=0x45`、`VREG_CTRL_1=0x41`、rescode top/bot=0。修复后物理屏首次出现真实 DPU 输出内容。
4. **10bpc DSC command-mode RGB888 链路时钟纠正**：`dsi_get_pclk_rate()` command mode 用 DSI format bpp（RGB888=24），不能用心 bpc*3=30（会欠频）。修复后 P60 链路时钟：
   - `pclk=154,638,764 Hz`，`byteclk=115,979,073 Hz`，`bitclk=811,853,511 Hz`（CPHY bitclk=byteclk×7），与 vendor 目标 840MHz 同量级且带宽充足。
5. **清除 DSI compression 残留上位 16 bit**：`DSI_CMD_COMPRESSION_MODE_CTRL` 全写而非 read-modify-write 保留 bootloader 残留；`CTRL2` 写 `slice_chunk_size`。P60 最终：`CTRL=0x00003921`（spp=2, eol=2, pkt_per_line=1）、`CTRL2=0x00000262`（610）。
6. **★ 花屏/条纹最终根因：DSC RC 表 vendor 差异 `range_max_qp[0]=8`**：
   - mainline `drm_dsc_setup_rc_params(dsc, DRM_DSC_1_1_PRE_SCR)` 的 10bpc/8bpp 表使用 VESA E-5 值 `range_max_qp[0]=4`；
   - P60 面板 DDIC 使用 Qualcomm/Huawei vendor pre-SCR 表（DSC model 值 `range_max_qp[0]=8`，Huawei LCDKit 10bpc/8bpp 表同值）。该值不匹配会导致整体花屏：平色仍可识别但每个 slice 末尾出现竖条带，文字/图标等细节全糊。
   - 最终在 `dsi_populate_dsc_params()` 中把 `dsc->rc_range_params[0].range_max_qp` 设为 `8`（编码器寄存器与发送给面板的 PPS 同步修改）。单改这一项后物理屏完全正常（用户确认“正常了”，最终照片见证据）。
7. **排除项（A/B 实测无改善，最终不采用）**：
   - `slices_per_pkt` 1 vs 2（vendor XML 为 2，最终保持 2）；
   - `widebus` on vs off（最终保持默认 on）；
   - 2:2:1（2 LM / 2 DSC） vs 1:1:1（1 LM / 1 DSC，单 DSC 编码 2 slice）：同样花屏，排除双 DSC 合并；
   - `initial_lines` 3（Hardent 模型）vs 2（上游近似）：最终恢复上游公式（`ilines=2`）；
   - 推测性写 DSI `STREAM1` 寄存器：已移除；
   - 面板 reset/no-reset、skip-init：最终启用 reset 并正常初始化。
   - `RGB101010` 格式：P60 vendor `mdss-dsi-bpp=24`（RGB888）；且 dispcc pclk0 分频表无 128.04MHz 对应档位，`clk_set_rate` 返回 -22，不作为最终方案。
8. **面板 reset GPIO**：overlay 恢复 `reset-gpios = <0x94 0x59 0x01>`（TLMM phandle 0x94，GPIO89，active-low）；`p60dispfix.ko` 最终 md5 `4dffe991d72e318d04b88b6e9332a890`。正常执行硬复位 + 105 条 vendor init + PPS + compression mode。
9. **Xorg 光标**：最终启用 `/etc/X11/xorg.conf.d/30-p60-swcursor.conf`（`Option "SWCursor" "true"`）；硬件 cursor plane 未单独复测（最终照片里软件光标箭头正常显示）。

### C. 最终 DSC/DSI 参数状态

- 拓扑：`2:2:1`（2 LM each 610x2700，2 DSC encoders DCE_0 subblock 0/1，1 INTF1）
- `slice=610x12`、`slice_count=2`、`bpc=10`、`bpp=8`、`slice_chunk=610`、`spp=2`、`pkt_per_line=1`
- `pic=1220x2700`、`initial_lines=2`、`mode=DSC_MODE_SPLIT_PANEL|DSC_MODE_MULTIPLEX (0x3)`
- `DSI`：lanes=2、CPHY=1、format=RGB888、widebus=1、wide=1
- 时钟：`pclk=154,638,764`、`byteclk=115,979,073`、`bitclk=811,853,511`
- `DSC_CMN_MAIN_CNF=0x83`、`DSC_MAIN_CONF=0x101202da`、`DSC_CFG=0x00023001`、`DSC_MISC_SIZE=0x262`
- PPS/RC：标准 pre-SCR 10bpc/8bpp，唯一 vendor 修正 `range_max_qp[0]=8`

## 设备固化方案

设备端路径（最终）：

| 路径 | 作用 |
|---|---|
| `/root/p60displaytry/drm_full_up.sh` → `/usr/local/sbin/p60-display-up.sh` | 完整拉起脚本（md5 `fdd1e543a9e64f4883666d68bc84c4f5`，支持可选 `msm.params` 但当前文件不存在） |
| `/etc/systemd/system/p60-display-up.service` | oneshot + `RemainAfterExit=yes`，开机自动运行 |
| `/root/p60displaytry/p60failsafe.ko` | `seconds=90` 看门狗，拉起成功解除 |
| `/root/p60displaytry/msm.fixed.ko` | 最终 msm.ko（31MB，md5 `d9b9b1335a9359af3a345a465eaf4b9a`，含全部 P60 显示修复） |
| `/root/p60displaytry/msm.spp2.ko` | 历史备份（md5 `e5ea0fc60e144194fcc7ba3a23998fe6`） |
| `/root/p60displaytry/p60dispfix.ko` | overlay：DSI/PHY/panel/reset GPIO89/TE/IOMMU（md5 `4dffe991d72e318d04b88b6e9332a890`） |
| `/root/p60displaytry/p60gpuovl.ko` | GPU/GMU overlay（md5 `772aeb3e354be5ecde114c91a88f00c3`） |
| `/root/p60displaytry/p60nomodeset.ko` | 清 `video_nomodeset`（md5 `d7577d178371e049eb8194990188d171`） |
| `/root/p60displaytry/panel-p60-lanes2.ko` | 2-lane 面板驱动（md5 `dcf036e3e1fe89bd6870b38a8a1ef2a9`，脚本优先加载） |
| `/lib/modules.off/.../extra/p60drm/panel-p60-mna-c07.ko` | 原始 4-lane 面板模块备份（md5 `4e8bf2eb519b51a3a8312f7eb5b9a9cb`） |
| `/etc/X11/xorg.conf.d/30-p60-swcursor.conf` | Xorg SWCursor |
| `/root/p60displaytry/xorgbak/20-p60-fbdev.conf` | 原 fbdev Xorg 配置备份 |

`p60-display-up.sh` 流程：停 lightdm → 挂 failsafe(90s) → 按序 insmod DRM/时钟依赖 → 启用 GPU/GMU overlay → 清 nomodeset → 加载 p60dispfix overlay → 加载 msm.fixed.ko → 加载 panel-p60-lanes2.ko → 启动 lightdm → 检查 DSI/dri/gpu → 解除 failsafe。

### 回退方法（保留可用）

```sh
systemctl disable --now p60-display-up.service
cp /root/p60displaytry/xorgbak/20-p60-fbdev.conf /etc/X11/xorg.conf.d/
# 删除 /etc/X11/xorg.conf.d/30-p60-swcursor.conf（可选）
# 然后 sysrq b 或长按电源；服务禁用后不会自动加载 DRM，恢复 simplefb + Xorg fbdev 基线
```

## 最终验收证据（2026-12-24 晚）

设备最终冷启动后：

- `/root/drm_full_up.log`：`msm` 从 `/root/p60displaytry/msm.fixed.ko` 加载、`panel` 从 `panel-p60-lanes2.ko` 加载、`DSI enabled=enabled dpms=On`、`dri: by-path card0 renderD128`、`gpu: gpu-initialized: 1 revision: 0 (7.3.0.1)`、`failsafe disarmed`、`done`。
- 服务：`p60-display-up`、`lightdm`、`p60-usb-gadget`、`p60-wifi`、`p60-slpi-up`、`p60-touch`、`p60-audio-up` 全部 active。
- CRTC：`crtc:89 width:1220 height:2700`，`mixer:0/1 width:610 height:2700`；primary plane XR24 1220x2700 pitch 5120。
- dmesg：无 `P60*` 调试日志，无 DSI/underflow 错误。
- 物理屏照片：`drivers/display/drm-gpu/evidence/final_physical_display_20261224.jpg`（桌面完整、顶部面板文字和底部 dock 清晰、无竖条/白线花屏）。
- Xorg root 抓图：`drivers/display/drm-gpu/evidence/screen_20261224_final_xorg.png`（1220x2700 桌面）。

## 复现 / 验收命令

设备上：

```sh
sh /root/p60displaytry/verify_drm_gpu.sh
python3 /root/p60displaytry/egl_probe.py
sync; echo b > /proc/sysrq-trigger   # 冷重启
```

电脑端（Git Bash/WSL，优先 USB，再缓存 WiFi，再全扫网段）：

```sh
bash /o/agent-tmp/p60-touch-work/p60-ssh.sh "sh /root/p60displaytry/verify_drm_gpu.sh"
```

Xorg 会话下跑 `xrandr`：

```sh
XAUTHORITY=/var/run/lightdm/root/:0 DISPLAY=:0 xrandr
```

## 已知限制与后续

- **有序关机/重启仍未验证**：DRM/GPU 已加载时 `systemctl reboot` 曾卡住；继续用 `echo b > /proc/sysrq-trigger` 或长按电源。后续单独排查 msm/DSI 关机路径。
- **硬件 cursor plane 未单独复测**：最终使用 Xorg `SWCursor`；后续可去掉 `30-p60-swcursor.conf` 验证硬件光标。
- **GMU IRQ 计数为 0**（`gpu-irq` 有计数、GPU 正常）；`sync_state() pending due to 3d6a000.gmu` 仍存在，低功耗/调频前需再看。
- **EGL 探针**：设备无 `libGLESv2.so.2`，`egl_probe.py` 用 `eglGetProcAddress` 回退，surfaceless 验证；Xorg glamor 已验证窗口渲染。
- **WiFi IP 每次重启变化**：`p60-ssh.sh` 自动扫 `192.168.3.0/24` 并缓存；缓存值 `192.168.3.202`。
- **设备假时钟**：无 RTC，启动后从 `2026-10-15 15:58` 开始。
- **蓝牙**：仍停在对外可见性 RF TX 侧，本次未改动。
- **rootfs**：清理后 113M 可用（94%）；不要往设备塞大文件。
- **UI 下一步**：GPU+DRM+触控+显示已具备条件，可开始移动桌面/UI（如 Phosh/Phoc 或其它 Wayland 手机 shell）；先以当前 XFCE 为稳定回退。

## 归档清单（仓库）

- `P60_GPU_DRM_BRINGUP_2026-12-24.md`（本文件）
- `drivers/display/drm-gpu/README.md`
- `drivers/display/drm-gpu/drm_full_up.sh`
- `drivers/display/drm-gpu/install_disp_service.sh`, `p60-display-up.service`
- `drivers/display/drm-gpu/p60dispfix.dts` / `p60dispfix.c` / `build_dispfix.sh`
- `drivers/display/drm-gpu/p60gpuovl.c` / `p60gpu.dts`
- `drivers/display/drm-gpu/p60failsafe.c` / `build_failsafe.sh`
- `drivers/display/drm-gpu/30-p60-swcursor.conf`
- `drivers/display/drm-gpu/egl_probe.py` / `verify_drm_gpu.sh` / `capture_x.py` / `drm_crtc_get.py` / `p60-ssh.sh`
- `drivers/display/drm-gpu/modules/`：`p60dispfix.ko`、`p60gpuovl.ko`、`p60nomodeset.ko`、`p60failsafe.ko`、`panel-p60-mna-c07.ko`、`panel-p60-mna-c07-lanes2.ko`
- `drivers/display/drm-gpu/msm-final-source/`：最终修改源码
- `drivers/display/drm-gpu/p60-display-fixes.patch`：相对 liuqin 基线的显示修复补丁
- `drivers/display/drm-gpu/evidence/gpu_drm_verify_20261224.log`
- `drivers/display/drm-gpu/evidence/final_physical_display_20261224.jpg`
- `drivers/display/drm-gpu/evidence/screen_20261224_final_xorg.png`

相关历史报告：`P60_DRM_GPU_SPLIT_PLAN_2026-12-22.md`、`round49_display_120hz_lit_20261218.md`、`round55_night_gpu_adc_slpi_ui_20261218.md`。
