# P60 GPU + DRM/KMS bring-up artifacts (2026-12-24)

设备侧实际安装位置与仓库副本对应：

| 设备路径 | 仓库文件 |
|---|---|
| `/root/p60displaytry/drm_full_up.sh` → `/usr/local/sbin/p60-display-up.sh` | `drm_full_up.sh` |
| `/root/p60displaytry/install_disp_service.sh` | `install_disp_service.sh` |
| `/etc/systemd/system/p60-display-up.service` | `p60-display-up.service` |
| `/root/p60displaytry/p60dispfix.ko` | `modules/p60dispfix.ko`（源码 `p60dispfix.dts` + `p60dispfix.c` + `build_dispfix.sh`） |
| `/root/p60displaytry/p60gpuovl.ko` | `modules/p60gpuovl.ko`（源码 `p60gpuovl.c` + `p60gpu.dts`） |
| `/root/p60displaytry/p60nomodeset.ko` | `modules/p60nomodeset.ko`（清除 `video_nomodeset`） |
| `/root/p60displaytry/p60failsafe.ko` | `modules/p60failsafe.ko`（源码 `p60failsafe.c` + `build_failsafe.sh`） |
| `/lib/modules.off/6.17.0-rc1-gc25f056e0c20-dirty/extra/p60drm/panel-p60-mna-c07.ko` | `modules/panel-p60-mna-c07.ko` |
| `/root/p60displaytry/egl_probe.py` | `egl_probe.py` |
| `/root/p60displaytry/verify_drm_gpu.sh` | `verify_drm_gpu.sh` |
| `/root/p60displaytry/msm.spp2.ko`（31MB，不进仓库） | 设备保留，md5 `e5ea0fc60e144194fcc7ba3a23998fe6` |

模块 md5：

- `p60dispfix.ko`: `510316a19f6897f01ff171452491c8e4`
- `p60gpuovl.ko`: `772aeb3e354be5ecde114c91a88f00c3`
- `p60nomodeset.ko`: `d7577d178371e049eb8194990188d171`
- `p60failsafe.ko`: `317ecc4aa9d9df4415f558c022536d3b`
- `panel-p60-mna-c07.ko`: `4e8bf2eb519b51a3a8312f7eb5b9a9cb`

完整说明、根因、验收证据与回退方法见仓库根目录 `P60_GPU_DRM_BRINGUP_2026-12-24.md`。
