# P60 GPU + DRM/KMS 打通与物理屏点亮 artifacts (2026-12-24)

设备侧实际安装位置与仓库副本对应：

| 设备路径 | 仓库文件 |
|---|---|
| `/root/p60displaytry/drm_full_up.sh` → `/usr/local/sbin/p60-display-up.sh` | `drm_full_up.sh` |
| `/root/p60displaytry/install_disp_service.sh` | `install_disp_service.sh` |
| `/etc/systemd/system/p60-display-up.service` | `p60-display-up.service` |
| `/root/p60displaytry/p60dispfix.ko`（含 panel reset-gpios GPIO89） | `modules/p60dispfix.ko`（源码 `p60dispfix.dts` + `p60dispfix.c` + `build_dispfix.sh`，md5 `4dffe991d72e318d04b88b6e9332a890`） |
| `/root/p60displaytry/p60gpuovl.ko` | `modules/p60gpuovl.ko`（源码 `p60gpuovl.c` + `p60gpu.dts`） |
| `/root/p60displaytry/p60nomodeset.ko` | `modules/p60nomodeset.ko`（清除 `video_nomodeset`） |
| `/root/p60displaytry/p60failsafe.ko` | `modules/p60failsafe.ko`（源码 `p60failsafe.c` + `build_failsafe.sh`） |
| `/root/p60displaytry/panel-p60-lanes2.ko`（实际加载，2-lane 二进制补丁） | `modules/panel-p60-mna-c07-lanes2.ko`，md5 `dcf036e3e1fe89bd6870b38a8a1ef2a9` |
| `/lib/modules.off/6.17.0-rc1-gc25f056e0c20-dirty/extra/p60drm/panel-p60-mna-c07.ko`（原始备份） | `modules/panel-p60-mna-c07.ko`，md5 `4e8bf2eb519b51a3a8312f7eb5b9a9cb` |
| `/etc/X11/xorg.conf.d/30-p60-swcursor.conf` | `30-p60-swcursor.conf`（Xorg SWCursor） |
| `/root/p60displaytry/msm.fixed.ko`（31MB，不进仓库） | 最终 msm.ko，md5 `d9b9b1335a9359af3a345a465eaf4b9a` |
| `/root/p60displaytry/msm.spp2.ko`（31MB 历史备份，不进仓库） | 旧备份，md5 `e5ea0fc60e144194fcc7ba3a23998fe6` |
| `/root/p60displaytry/egl_probe.py` | `egl_probe.py` |
| `/root/p60displaytry/verify_drm_gpu.sh` | `verify_drm_gpu.sh` |

最终修改过的 msm 源码保存在 `msm-final-source/`，相对 liuqin 基线的补丁见 `p60-display-fixes.patch`（只包含当前树内可对照的文件；`include/drm/drm_mipi_dsi.h` 以完整文件形式归档）。

模块 md5：

- `p60dispfix.ko`: `4dffe991d72e318d04b88b6e9332a890`
- `p60gpuovl.ko`: `772aeb3e354be5ecde114c91a88f00c3`
- `p60nomodeset.ko`: `d7577d178371e049eb8194990188d171`
- `p60failsafe.ko`: `317ecc4aa9d9df4415f558c022536d3b`
- `panel-p60-mna-c07-lanes2.ko`: `dcf036e3e1fe89bd6870b38a8a1ef2a9`
- `panel-p60-mna-c07.ko`（原始备份）: `4e8bf2eb519b51a3a8312f7eb5b9a9cb`
- `msm.fixed.ko`（设备上，未入库）: `d9b9b1335a9359af3a345a465eaf4b9a`

最终验收证据：

- `evidence/final_physical_display_20261224.jpg`：物理屏最终照片（桌面干净、无花屏/条纹）
- `evidence/screen_20261224_final_xorg.png`：Xorg root 抓图
- `evidence/gpu_drm_verify_20261224.log`：DRM/GPU/EGL/双通道网络验证日志

完整说明、根因、验收证据与回退方法见仓库根目录 `P60_GPU_DRM_BRINGUP_2026-12-24.md`。
