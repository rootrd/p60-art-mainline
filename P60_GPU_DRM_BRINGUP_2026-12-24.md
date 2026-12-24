# P60 Art GPU + DRM/KMS 打通与冷启动固化（2026-12-24）

> 设备：Huawei P60 Art (`MNA-AL00A` / SM8475 / cape) Ubuntu 24.04
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 目标：打通 Adreno 730 GPU + DRM/KMS（DPU/DSI/面板），并固化开机自启；**硬前提：USB、WiFi、触控、音频、SLPI、蓝牙控制器等其它硬件保持可用**。
> 注：设备无 RTC，启动后时钟为假时间 `2026-10-15 15:58 UTC`；下文设备日志时间戳只用于同一启动内的相对顺序，uptime 为真实运行秒数。

## 结论

**GPU + DRM/KMS 已打通，并完成 sysrq 冷重启后的开机自启验收**：

- DRM/KMS：`/dev/dri/card0` + `/dev/dri/renderD128`；`card0-DSI-1/status=connected`、`enabled=enabled`、`dpms=On`；`xrandr` 显示 `DSI-1 connected 1220x2700+0+0`、`1220x2700 120.00*+`。
- GPU：`/sys/kernel/debug/dri/0/gpu` 显示 `gpu-initialized: 1`、`revision: 0 (7.3.0.1)`；dmesg 显示 `bound 3d00000.gpu (ops a3xx_ops [msm])`、GMU 固件 `v4.0.7`、`Initialized msm 1.13.0 for ae01000.display-controller on minor 0`。
- Xorg：使用 `modesetting` 驱动 `/dev/dri/card0`，`glamor X acceleration enabled on FD730`、`glamor initialized`；XFCE 会话（`xfce4-session`/`xfwm4`/`xfdesktop`）正常运行。
- Mesa/EGL 直接探针：EGL 1.5 surfaceless 初始化成功，`GL_VENDOR: freedreno`、`GL_RENDERER: FD730`、`GL_VERSION: OpenGL ES 3.2 Mesa 25.2.8-0ubuntu0.24.04.5`、`GL_MAX_TEXTURE_SIZE: 16384`、`EGL_PROBE_OK`。
- 持久化：`p60-display-up.service` 已 enabled；冷启动（`sync; echo b > /proc/sysrq-trigger`）后服务在 boot 约 18s 自动运行、约 42s 前完成（PID1 15:58:11 → 服务 15:58:29–15:58:43 → 验证时 uptime 296s）。
- 基线服务全部保持 active：`p60-display-up`、`lightdm`、`p60-wifi`、`p60-bt-up`、`p60-usb-phy`、`p60-usb-gadget`、`p60-slpi-up`、`p60-touch`、`p60-audio-up`、`bluetooth`。
- 双通道 SSH：USB `usb0=192.168.42.1/24` 与 WiFi `wlp1s0=192.168.3.202/24` 均实测可用。
- rootfs：清理旧 journal 后 `2.0G` 中 `144M` 可用（93%），未新增镜像/刷写。

## 根因与修复

之前“DRM 一加载就冻屏/掉 USB”“GPU 不初始化/绑定 -19”不是单点硬件问题，而是 4 个独立问题叠加：

### 1. overlay phandle 被动态分配段挤掉（DSI 找不到 panel）

启动时音频/SLPI/ADC overlay 已占用 `0x5000xxxx` 段 phandle（如 panel endpoint 实际为 `0x50003239`），旧 `p60ovl_try3.ko` 把 `ports/port@1/endpoint/remote-endpoint` 写死为 `0x1368`，导致：

```
msm_dpu ... failed to bind ae94000.dsi: -19
panel-p60-mna-c07 ... attach failed: -ENODEV
```

修复：新建 `p60dispfix.dts`（源码 `ubuntu/drm-gpu/p60dispfix.dts`，构建 `build_dispfix.sh`，产物 `ubuntu/drm-gpu/modules/p60dispfix.ko`，md5 `510316a19f6897f01ff171452491c8e4`）：

- 合并 mdss/dpu/dsi/phy/panel/data-lanes/gpio86 TE pinctrl；
- 用 `__local_fixups__` 动态重定位 panel endpoint phandle 和 pinctrl phandle；
- 注意 fragment@3 给 panel 的 `phandle = <0x1234>` 只是 overlay 本地占位，由 `__local_fixups__` 和 fragment@4 的 `remote-endpoint` 一起重定位；实际运行时 `panel_ep_phandle == dsi_remote == 0x50003239`。

### 2. live FDT 里 GPU SMMU `iommu@3da0000` 是 disabled（GMU probe -ENODEV）

启动 FDT 的 `/soc@0/iommu@3da0000` 为 `status = "disabled"`，导致 Adreno GMU 内存探测时 `msm_iommu_new()` 返回 NULL：

```
adreno 3d00000.gpu ... failed to load adreno gpu
msm_dpu ... failed to bind 3d00000.gpu: -19
```

修复：`p60dispfix.dts` 增加 `fragment@7` 将 `/soc@0/iommu@3da0000` 置为 `"okay"`。修复后 dmesg：

```
platform 3d6a000.gmu: Adding to iommu group 17
msm_dpu ae01000.display-controller: bound 3d00000.gpu (ops a3xx_ops [msm])
```

### 3. GPU/GMU 必须在 msm 绑定 DRM master 之前启用

`p60gpuovl.ko`（源码 `ubuntu/drm-gpu/p60gpuovl.c` / `p60gpu.dts`，md5 `772aeb3e354be5ecde114c91a88f00c3`）启用：

- `/soc@0/gpu@3d00000` status okay
- `/soc@0/gmu@3d6a000` status okay
- `/soc@0/gpu@3d00000/zap-shader` `firmware-name = "qcom/sm8450/a730_zap.mbn"`

若在 `msm` 之后才加载，DRM master 已经绑定完成，dmesg 会报 `no GPU device was found` 且没有 `/sys/kernel/debug/dri/0/gpu`。正确顺序是 **先 `p60gpuovl.ko`，再 `msm.spp2.ko`**。

### 4. fbdev Xorg 占用 `/dev/fb0` 时热切 DRM 会冻屏

必须先 `systemctl stop lightdm`，把 `/etc/X11/xorg.conf.d/20-p60-fbdev.conf` 移到 `/root/p60displaytry/xorgbak/`，再加载 DRM/panel，最后 `systemctl start lightdm`；不能在 fbdev Xorg 还占着 `/dev/fb0` 时 `systemctl restart lightdm`（会触发 `fb0: sys_imageblit: framebuffer is not in virtual address space` / Xorg FBIOPUT_VSCREENINFO 失败/卡死）。

### 5. 模块版本与加载细节

- 使用历史验证过的 `msm.spp2.ko`（`/root/p60displaytry/msm.spp2.ko`，md5 `e5ea0fc60e144194fcc7ba3a23998fe6`，含 P60 DSC 2-slice / DSI C-PHY / `dsc_slice_per_pkt=2` 修复与 `P60DSC2` 日志）。
- 面板驱动 `/lib/modules.off/6.17.0-rc1-gc25f056e0c20-dirty/extra/p60drm/panel-p60-mna-c07.ko`，md5 `4e8bf2eb519b51a3a8312f7eb5b9a9cb`（含 0x51 背光最大亮度补丁），仓库备份在 `ubuntu/drm-gpu/modules/panel-p60-mna-c07.ko`。
- 依赖模块从 `/lib/modules.off/.../extra/p60drm/` 显式 `insmod`：`backlight drm_mipi_dsi drm drm_exec drm_gpuvm gpu-sched drm_kms_helper drm_client_lib mdt_loader ocmem ubwc_config llcc-qcom cec drm_display_helper drm_dp_aux_bus dispcc-sm8450 gpucc-sm8450`。注意连字符文件名 `gpu-sched.ko` / `llcc-qcom.ko`。
- **保持 `/lib/modules` 无符号链接**，不要用 `modprobe msm`（会依赖缺失/走错路径）；脚本全部绝对路径 `insmod`。
- 加载 msm 前从 `/proc/kallsyms` 读出 `video_nomodeset` 地址并 `insmod /root/p60displaytry/p60nomodeset.ko addr=0x...`，清除 cmdline `nomodeset` 对模块模式设置的限制。
- 启动 cmdline 保持原样（含 `nomodeset`），不需要改 bootloader/启动分区。
- 固件 `/lib/firmware/qcom/sm8450/a730_zap.{mbn,mdt,b00,b01,b02,elf}` + `/lib/firmware/qcom/a730_sqe.fw` + `/lib/firmware/qcom/gmu_gen70000.bin` 已是 P60 vendor-signed；dmesg 显示 `loaded qcom/a730_sqe.fw`、`loaded qcom/gmu_gen70000.bin`、`Loaded GMU firmware v4.0.7`。

## 设备固化方案

设备端路径：

| 路径 | 作用 |
|---|---|
| `/root/p60displaytry/drm_full_up.sh` | 完整拉起脚本（源文件；内容与 `ubuntu/drm-gpu/drm_full_up.sh` 一致） |
| `/usr/local/sbin/p60-display-up.sh` | 由 `install_disp_service.sh` 复制上述脚本；旧脚本备份 `/opt/p60display-up.sh.pre_drmfix.bak` |
| `/etc/systemd/system/p60-display-up.service` | oneshot + `RemainAfterExit=yes`，`After=multi-user.target network.target systemd-udev-settle.service`，`WantedBy=multi-user.target`，已 enabled |
| `/root/p60displaytry/p60failsafe.ko` | `seconds=90` 看门狗：拉起期间若内核卡死则 `emergency_restart()`，成功结束时 `rmmod` 解除 |
| `/root/p60displaytry/msm.spp2.ko` | 历史验证 msm（md5 e5ea…） |
| `/root/p60displaytry/p60gpuovl.ko` / `p60dispfix.ko` / `p60nomodeset.ko` | GPU/display/SMMU overlay 与 nomodeset 清除模块 |
| `/root/p60displaytry/xorgbak/20-p60-fbdev.conf` | 原 fbdev Xorg 配置备份（当前已从 `/etc/X11/xorg.conf.d/` 挪走） |
| `/root/p60displaytry/verify_drm_gpu.sh` | 冷启动验收脚本 |
| `/root/p60displaytry/egl_probe.py` | Mesa EGL/GLES freedreno 探针 |

`p60-display-up.sh` 启动流程：

1. 若 `/dev/dri/card0` 已存在且 `msm` 已加载则直接退出；
2. 把剩余 `20-p60-fbdev.conf` 移入 `xorgbak/`；
3. `systemctl stop lightdm`，睡 2s；
4. 挂 `p60failsafe.ko seconds=90`；
5. 按依赖顺序 `insmod` DRM/时钟/辅助模块；
6. `insmod p60gpuovl.ko`（启用 GPU/GMU，必须在 msm 前）；
7. 从 `/proc/kallsyms` 取 `video_nomodeset` 地址 → `insmod p60nomodeset.ko addr=...` → `insmod p60dispfix.ko`（含 SMMU `iommu@3da0000` 启用）；
8. `insmod msm.spp2.ko`；
9. `insmod panel-p60-mna-c07.ko` 触发 DSI component attach 和 DRM master bind；
10. `systemctl start lightdm`，记录 DSI/dri/gpu 状态，`rmmod p60failsafe` 解除看门狗。

安装服务（已在本机执行过一次）：`sh /root/p60displaytry/install_disp_service.sh`。

### 回退方法（保留可用）

```sh
systemctl disable --now p60-display-up.service
cp /root/p60displaytry/xorgbak/20-p60-fbdev.conf /etc/X11/xorg.conf.d/
# 然后立即重启（sysrq b）或长按电源；服务禁用后不会自动加载 DRM，恢复 simplefb + Xorg fbdev 基线
```

## 冷启动验收证据（2026-12-24）

完整快照：`ubuntu/drm-gpu/evidence/gpu_drm_verify_20261224.log`（设备端 `verify_drm_gpu.sh` 于 uptime 296s 采集）。

关键输出：

```
=== services ===
p60-display-up         active
lightdm                active
p60-wifi               active
p60-bt-up              active
p60-usb-phy            active
p60-usb-gadget         active
p60-slpi-up            active
p60-touch              active
p60-audio-up           active
bluetooth              active
=== p60-display-up unit ===
ExecMainStartTimestamp=Thu 2026-10-15 15:58:29 UTC
ActiveState=active
SubState=exited
ActiveEnterTimestamp=Thu 2026-10-15 15:58:43 UTC
=== /dev/dri ===
crw-rw---- 1 root video  226,   0 ... card0
crw-rw---- 1 root render 226, 128 ... renderD128
=== DSI-1 ===
card0-DSI-1/status=connected
card0-DSI-1/enabled=enabled
card0-DSI-1/dpms=On
=== xrandr ===
Screen 0: minimum 320 x 200, current 1220 x 2700, maximum 16383 x 16383
DSI-1 connected 1220x2700+0+0 (normal left inverted right x axis y axis) 0mm x 0mm
   1220x2700    120.00*+
=== Xorg glamor ===
[    28.434] (II) modeset(0): using drv /dev/dri/card0
[    28.530] (II) modeset(0): glamor X acceleration enabled on FD730
[    28.530] (II) modeset(0): glamor initialized
[    28.530] (II) modeset(0): Modeline "1220x2700"x120.0  421.56  1220 1246 1248 1284  2700 2716 2720 2736 (328.3 kHz eP)
[    28.530] (II) modeset(0): Output DSI-1 connected
=== GPU debugfs ===
gpu-initialized: 1
revision: 0 (7.3.0.1)
Xorg          1188 ... master y ...
xfce4-session 1205 ...
=== GPU IRQs ===
226: 500 ... msm_mdss 0 Edge msm
227: 167 ... msm_mdss 4 Edge dsi_isr
228: 107 ... GICv3 332 Level gpu-irq
230:   0 ... GICv3 337 Level gmu
=== dmesg GPU/DRM ===
platform 3d6a000.gmu: Adding to iommu group 17
msm_dpu ae01000.display-controller: bound ae94000.dsi (ops dsi_ops [msm])
adreno 3d00000.gpu: supply vdd not found, using dummy regulator
adreno 3d00000.gpu: supply vddcx not found, using dummy regulator
msm_dpu ae01000.display-controller: bound 3d00000.gpu (ops a3xx_ops [msm])
dpu hardware revision:0x80050000
[drm] Initialized msm 1.13.0 for ae01000.display-controller on minor 0
loaded qcom/a730_sqe.fw ...
loaded qcom/gmu_gen70000.bin ...
[drm] Loaded GMU firmware v4.0.7
msm_dpu ae01000.display-controller: [drm] fb0: msmdrmfb frame buffer device
=== EGL/freedreno ===
EGL version: 1.5
EGL vendor: Mesa Project
GL_VENDOR: freedreno
GL_RENDERER: FD730
GL_VERSION: OpenGL ES 3.2 Mesa 25.2.8-0ubuntu0.24.04.5
GL_SHADING_LANGUAGE_VERSION: OpenGL ES GLSL ES 3.20
GL_MAX_TEXTURE_SIZE: 16384
EGL_PROBE_OK
=== network ===
usb0             UP             192.168.42.1/24
wlp1s0           UP             192.168.3.202/24
```

`/root/drm_full_up.log` 冷启动记录：

```
2026-10-15T15:58:29+00:00 begin
2026-10-15T15:58:31+00:00 failsafe armed 90s
2026-10-15T15:58:43+00:00 DSI enabled=enabled dpms=On
2026-10-15T15:58:43+00:00 dri: by-path card0 renderD128
2026-10-15T15:58:43+00:00 modules: panel_p60_mna_c07 msm
2026-10-15T15:58:43+00:00 gpu: gpu-initialized: 1 revision: 0 (7.3.0.1)
2026-10-15T15:58:43+00:00 failsafe disarmed
2026-10-15T15:58:43+00:00 done
```

（设备端 `/root/drm_full_up.log` 行首日期是设备假时钟；PID1 起于 15:58:11，服务 15:58:29 开始，42s 内完成拉起。）

## 复现 / 验收命令

设备上：

```sh
# 安装服务（设备上已有 /root/p60displaytry/drm_full_up.sh 时）
sh /root/p60displaytry/install_disp_service.sh

# 立即重启（当前已知不会卡住的重启方式）
sync; echo b > /proc/sysrq-trigger

# 开机后验收
sh /root/p60displaytry/verify_drm_gpu.sh
python3 /root/p60displaytry/egl_probe.py
```

电脑端（WSL）：

```sh
# USB 优先，随后缓存 WiFi IP，再全扫 192.168.3.0/24:22
/mnt/o/agent-tmp/p60-touch-work/p60-ssh.sh "sh /root/p60displaytry/verify_drm_gpu.sh"
```

Xorg 会话下 SSH 里跑 `xrandr` 需要指定 Xauthority（root 默认无权限）：

```sh
XAUTHORITY=/home/p60/.Xauthority DISPLAY=:0 xrandr
# 或 XAUTHORITY=/var/run/lightdm/root/:0 DISPLAY=:0 xrandr
```

## 关于“屏幕只显示开机日志”的核查（2026-12-24）

用户拍照时屏幕停在 systemd/内核启动日志（最后一条为 `p60-x11vnc.service` failed）。核查结果：

- 开机日志阶段屏幕在 `tty1`；`p60-display-up.service` 约 boot+18s 启动，DRM/GPU/DSI 约 boot+25–32s 完成初始化，Xorg 约 boot+28s 完成 modeset，之后切到 tty7 的 XFCE 桌面；从冷启动到桌面可见约 30–40s（设备无 RTC，日志时间戳为假时钟）。
- 通过 `XGetImage` 直接抓取 X root 窗口得到完整 1220x2700 画面（顶部 XFCE 面板、底部 dock、XFCE“选择首选邮件阅读器”弹窗），截图存 `O:\agent-tmp\p60-touch-work\screen_20261224.png`；证明 Xorg/XFCE 正常渲染，不是桌面未加载。
- 用 DRM `GETRESOURCES`/`GETCRTC` ioctl 查询（脚本 `drm_crtc_get.py`）：`crtc 89: fb_id=93 mode=1220x2700@120 clock=421563`，`crtc 90: fb_id=0 mode_valid=0`；`/sys/kernel/debug/dri/0/framebuffer` 中 fb 93 为 Xorg 分配的 1220x2700 fb（fb 91 为 `[fbcon]` msmdrmfb，fb 95 为 Xorg 512x512 cursor fb）。当前 CRTC 硬件扫描输出是 Xorg 的 fb 93，不是 fbcon。
- 照片里的 `p60-x11vnc.service` 重复失败原因：`ExecStart=/usr/bin/x11vnc ...` 但设备上没有 `/usr/bin/x11vnc`（status 203/EXEC）；与桌面/GPU/DRM 无关。已执行 `systemctl disable p60-x11vnc.service`（unit 文件保留，需要 VNC 时安装 x11vnc 后重新 enable 即可），避免开机日志重复刷 FAILED。
- 如果物理屏幕在桌面阶段仍停在旧日志，优先检查是否拍照时仍在启动窗口，或面板是否保持上一帧；可用 `verify_drm_gpu.sh` 与 `drm_crtc_get.py` 复核，必要时重新触发 Xorg 模式设置/重绘。

## 已知限制与后续

- **有序关机/重启仍未验证**：此前 DRM/GPU 已加载状态下 `systemctl reboot` 曾卡在关机阶段（sshd 已停、USB RNDIS 仍可 ping、SSH 拒绝），需长按电源。今晚未再拿设备冒锁死风险复测；请继续使用 `echo b > /proc/sysrq-trigger` 或强启。后续可单独排查 msm/DSI 关机路径或加 shutdown quirk。
- **GMU IRQ 计数为 0**：同一快照 `gpu-irq` 已 107 次、`gpu-initialized: 1` 且 freedreno 上下文正常；dmesg 有 `gcc-sm8450 ... sync_state() pending due to 3d6a000.gmu` 与 `sm8450-gpucc ... sync_state() pending due to 3d6a000.gmu`。目前不影响显示/GL，但后续低功耗/动态调频前需要再看。
- **EGL 探针**：设备未安装 `libGLESv2.so.2`；`egl_probe.py` 已改为 `eglGetProcAddress` 回退，无需额外装包。探针使用 surfaceless EGL，没有做窗口系统渲染；Xorg glamor 与 freedreno ES 上下文已分别证明 2D/GL 路径。
- **WiFi IP 每次重启变化**：`p60-ssh.sh` 已实现 USB `192.168.42.1` → 缓存 `wifi-ip.txt` → 全扫 `192.168.3.0/24` 回退，并写回新 IP；当前缓存 `192.168.3.202`。USB SSH 固定地址不受影响。
- **设备假时钟**：无 RTC，boot 后时钟固定从 `2026-10-15 15:58` 附近开始，不要把日志时间当真实墙钟。
- **蓝牙**：仍停在对外可见性 RF TX 侧，未在本次 GPU/DRM 工作中改动。
- **rootfs 空间**：清理 journal 后 144M 可用（93%）；`/root/p60displaytry` 内仍有历史 `Image_00945.bin`/`BOOTAA64.v35.old` 等约 92MB，不要随意删；不要往设备塞大文件。

## 归档清单（仓库）

- `P60_GPU_DRM_BRINGUP_2026-12-24.md`（本文件）
- `ubuntu/drm-gpu/README.md`
- `ubuntu/drm-gpu/drm_full_up.sh`
- `ubuntu/drm-gpu/install_disp_service.sh`
- `ubuntu/drm-gpu/p60-display-up.service`
- `ubuntu/drm-gpu/p60dispfix.dts` / `p60dispfix.c` / `build_dispfix.sh`
- `ubuntu/drm-gpu/p60gpuovl.c` / `p60gpu.dts`
- `ubuntu/drm-gpu/p60failsafe.c` / `build_failsafe.sh`
- `ubuntu/drm-gpu/egl_probe.py` / `verify_drm_gpu.sh` / `capture_x.py` / `drm_crtc_get.py`
- `ubuntu/drm-gpu/p60-ssh.sh` / `wait_device.sh`
- `ubuntu/drm-gpu/modules/`：`p60dispfix.ko`、`p60gpuovl.ko`、`p60nomodeset.ko`、`p60failsafe.ko`、`panel-p60-mna-c07.ko`（小模块备份；`msm.spp2.ko` 31MB 留在设备 `/root/p60displaytry/`，md5 `e5ea0fc60e144194fcc7ba3a23998fe6`）
- `ubuntu/drm-gpu/evidence/gpu_drm_verify_20261224.log`

相关历史报告：`P60_DRM_GPU_SPLIT_PLAN_2026-12-22.md`、`round49_display_120hz_lit_20261218.md`、`round55_night_gpu_adc_slpi_ui_20261218.md`。
