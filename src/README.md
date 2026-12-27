# src/ — 用户态源码

| 目录 | 说明 |
|---|---|
| `p60-storage-shim/` | aarch64 LD_PRELOAD 库（`p60_storage_shim.c`）：拦截 `/`、`/home/p60` 的 `statvfs`，让 Denial Settings 显示整块 512GB UFS；含构建脚本、Settings 包装脚本和 pacman hook 修复脚本 |

其他用户态源码已随子系统归档：

- 相机用户态（`p60-camera`、`p60-rawgrab`）：`../drivers/camera/userspace/`
- 音频测试/混音脚本：`../drivers/audio/scripts/`
- 触控验证脚本：`../drivers/touch/scripts/`
- 传感器/SSC 脚本：`../drivers/sensors/scripts/`
- Modem/GNSS：`../drivers/modem/`
- Denial 适配脚本：`../system/denial/`
- 旧 Ubuntu 系统软件（pinyin pipe/终端/PIN）：`../system/legacy-ubuntu/system-software/`
