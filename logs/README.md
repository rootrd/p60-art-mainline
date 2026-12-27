# logs/ — 构建日志与硬件验证证据

| 目录 | 内容 |
|---|---|
| `build/linux-7.3.11/` | 7.3.11 内核/模块构建日志与构建证据（原 `ubuntu/kernel-upgrade-20261225/*.log`） |
| `evidence/history/` | 早期调研证据快照（`evidence_updated.md`、`evidence_round30_35.md`） |
| `evidence/display-drm-gpu-2026-12-24/` | GPU/DRM 冷启动与显示验证日志/截图 |
| `evidence/sensors-2026-12-22/` | SLPI/SSC 传感器验证证据 |
| `evidence/touch-2026-12-22/` | 触控全屏网格验证日志 |
| `evidence/ubuntu-2026-12-24/` | Ubuntu Phosh 时期各次冷启动/系统软件验证记录 |
| `system/arch-2026-12-26-evidence-final.txt` | Arch 重建后的最终系统核对证据 |

各子系统目录内也保留了与其报告对应的原始日志（例如 `drivers/kernel/linux-7.3.11/` 内仍有部分历史记录、`docs/history/rounds/` 内含早期 round 的构建/测试日志）。这些原始日志按原路径保留，便于对照报告复现。
