# P60 Art 内核升级可行性评估与 7.3.11 移植记录（2026-12-25 早）

> 现场状态：设备仍运行稳定内核 `6.17.0-rc1-gc25f056e0c20-dirty #33`，未动 `/dev/sda8` 启动镜像；本次只在主机/WSL 做新内核移植与编译，不刷机、不重启、不改设备模块。
> 用户要求 09:00 停止工作；本文件记录截至停止前的实际进度与后续步骤。

## 1. 版本结论

| 项目 | 版本/来源 | 说明 |
|---|---|---|
| 当前手机内核 | `6.17.0-rc1-gc25f056e0c20-dirty #33` | `yzddmr6/linux-sm8450-liuqin` `release/v0.8.0`（本地 commit `c25f056e0`），上游分支目前没有更新版本（最新 push 2026-11-16） |
| 内核官网（2026-12-25 查询） | mainline **7.4**；stable **7.3.11**；longterm **6.18.71** | `https://www.kernel.org/releases.json` |
| 本次移植基线 | **Linux 7.3.11 stable** | 下载 tarball（155 MiB）到 WSL GitHub/kernel.org：`/root/linux-7.3.11.tar.xz` / 源码树 `/root/linux-7.3.11-p60` |
| 7.4 | 尚未移植 | 7.3.11 跑通后再评估；当前选择稳定版而非 mainline 7.4 |

## 2. 本次实际完成的移植工作

源码树：WSL `p60build` `/root/linux-7.3.11-p60`（基于 kernel.org `linux-7.3.11.tar.xz`，不是旧 `/root/linux-7.3` 对照树）。
脚本/日志/补丁归档：`O:\agent-tmp\p60_workspace\kernel-upgrade\` 与仓库 `drivers/kernel/linux-7.3.11/`。

### 2.1 P60 DTS / DTB

- 从当前 6.17 P60 树复制：
  - `arch/arm64/boot/dts/qcom/sm8475.dtsi`
  - `sm8475-huawei-p60.dts`
  - `p60-memory.dtsi`
  - `p60-reg.dtsi`
- 7.3.11 的 USB DWC3 DT 结构改成 `qcom,snps-dwc3` 单节点（不再有 `usb_1_dwc3` 子节点），已把 P60 DTS 的 `&usb_1_dwc3 { dr_mode = "peripheral"; }` 合并为 `&usb_1 { dr_mode = "peripheral"; status = "okay"; }`。
- `arch/arm64/boot/dts/qcom/Makefile` 增加 `sm8475-huawei-p60.dtb`。
- **DTB 编译通过**：`arch/arm64/boot/dts/qcom/sm8475-huawei-p60.dtb` = 111,425 B。
- 复制为 `drivers/firmware/efi/libstub/p60.dtb`，由 EFI stub 的 `p60-dtb.S` `.incbin` 内嵌进 Image。

### 2.2 功能补丁移植（相对 6.17 工作树 diff）

7.3.11 已原生包含：`MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`、`MIPI_DSI_FMT_RGB101010`（含 30bpp 映射）、`qcom_scm_gunyah_wdt_init()` + `GUNYAH_WATCHDOG`、`dispcc-sm8450` sm8475 PLL 框架、diting 等上游改动；因此跳过对应旧补丁（否则会重复定义/重复 case）。

已移植/手工适配到 7.3.11：

| 文件 | 内容 |
|---|---|
| `drivers/firmware/efi/libstub/fdt.c`、`Makefile`、`p60-dtb.S` | EFI stub 优先使用内嵌 P60 DTB（`Using built-in P60 DTB`），不释放 .rodata；新增 `AFLAGS_p60-dtb.o` 与 p60.dtb 依赖 |
| `drivers/firmware/efi/efi-init.c` + `drivers/of/fdt.c` + `include/linux/of_fdt.h` | P60 高 DRAM 恢复：`p60: restoring high DRAM ranges from DT /memory`、`early_init_dt_add_memory_above()` |
| `drivers/firmware/efi/libstub/efi-stub-helper.c`、`efistub.h` | handoff 前 `SetWatchdogTimer(0)` 关闭固件看门狗 |
| `drivers/clk/qcom/clk-rcg2.c` | `frac_table_pixel` 增加 `{ 8, 21 }` |
| `drivers/clk/qcom/dispcc-sm8450.c` | 跳过 sm8475 PLL0/Lucid Ole 覆盖（与 6.17 行为一致） |
| `drivers/gpu/drm/Makefile` | `drm_mipi_dsi.o` 跟随 `CONFIG_DRM` 内建 |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_encoder.c` | 下游 Hardent DSC initial_line 延迟模型（`dpu_encoder_dsc_initial_line_calc`） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_hw_dsc.c` | P60 DSC_ENC bpc-shift (`2 << (bpc-8) << 10`) |
| `drivers/gpu/drm/msm/dsi/dsi_host.c` | 7.3 已有 RGB101010/ALL_SLICES；保留 P60 STREAM1 CTRL/TOTAL 写入，并在 attach 强制 `dsc_slice_per_pkt=2`、10bpc 强制 `MIPI_DSI_FMT_RGB101010` |
| `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c` | CPHY 也注册 pclk_mux 并允许 bit_clk 分支（6.17 同款） |
| `drivers/pinctrl/qcom/pinctrl-msm.c` | `qcom,gpios-reserved` 解析 + valid_mask（含 6.17 调试打印；7.3 上下文适配） |
| `drivers/power/supply/qcom_battmgr.c` | `huawei,p60-art` 电池 `BATT_CURR_NOW` 取反 |
| `drivers/tty/serial/qcom_geni_serial.c` | `max_alias_num < 0` 处理 |
| `drivers/bluetooth/hci_qca.c` | power_on 后 `msleep(200)` |
| 未移植 | `traps.c`/`dd.c`/MHI/`msm_gpu`/`msm_iommu`/`arm-smmu-qcom` 调试打印未带入；`focaltech_touch_ft3658u` 当前 P60 触控实际用 `p60thp_input.ko`，新 config 禁用该未用选项 |

补丁文件：`drivers/kernel/linux-7.3.11/p60-7.3.11-port.patch`（含 DTS/DTB 源文件 diff，注入的二进制 p60.dtb 不入 patch，构建脚本会由 DTB 重新复制）。
配置：`config_7.3.11_p60.txt`（以 #33 `config_memfix2.txt` 为底经 `olddefconfig` 生成，`CONFIG_TOUCHSCREEN_FOCALTECH_FT3658U` 禁用）。

### 2.3 Image 构建结果

- WSL `p60build`，`PATH=/usr/lib/llvm-18/bin:$PATH`，`make ARCH=arm64 LLVM=1 -j8 Image`，**BUILD_RC=0**。
- 产物：`/root/linux-7.3.11-p60/arch/arm64/boot/Image`
  - 大小 52,046,336 B
  - md5 `5440d79945acc4ff81166332e4964ac7`
  - sha256 `60da644e45119aefd4011f812e8ba768031769f21cc0a40a5adf0e41acd6efde`
  - 版本串：`Linux version 7.3.11 (root@DESKTOP-HO2HU19) (Ubuntu clang version 18.1.3 (1ubuntu1), Ubuntu LLD 18.1.3) #1 SMP PREEMPT Fri Dec 25 07:55:23 CST 2026`
  - 内嵌 DTB 1 处（111,425 B，与 `sm8475-huawei-p60.dtb` 逐字节一致）；`Using built-in P60 DTB` 1 处；`p60: restoring high DRAM` 1 处。
- 已备份到 O 盘：`O:\agent-tmp\p60_imgs_out\Image_7.3.11_p60_test_20261225` 与 `sm8475-huawei-p60_7.3.11_test_20261225.dtb`。
- 说明：`P60RGB101010` 字符串在 Image 中计数为 0 属正常，因为 `CONFIG_DRM_MSM=m`，该代码在 `msm.ko` 中（尚未刷机/加载）。

### 2.4 7.3.11 模块编译验证（已完成）

- `make ARCH=arm64 LLVM=1 -j8 modules` 最终 **BUILD_MODULES_RC=0**（日志 `build_modules_7311.log`，3145 行）：
  - 共生成 **1305 个 `.ko`**，vermagic 全部为 `7.3.11 SMP preempt mod_unload aarch64`。
  - 关键 patched 模块链接/编译成功：
    - `drivers/gpu/drm/msm/msm.ko` 33,868,744 B（含 `dpu_encoder`/`dpu_hw_dsc`/`dsi_host`/`dsi_phy_7nm` 补丁）
    - `drivers/gpu/drm/drm.ko` 10,496,248 B
    - `drivers/power/supply/qcom_battmgr.ko` 327,720 B
    - `drivers/clk/qcom/dispcc-sm8450.ko` 337,296 B
    - `sound/soc/qcom/qdsp6/snd-q6apm.ko` 870,344 B、`q6apm-dai.ko` 380,000 B（仅编译通过，自定义 audio overlay 兼容性未测）
    - `net/qrtr/qrtr.ko` 896,824 B
  - 7.3 编译修复：`drivers/power/supply/qcom_battmgr.c` 补 `#include <linux/of.h>`（`of_machine_is_compatible()` 在 7.3 不再由旧头文件间接引入）。
  - `drivers/gpu/drm/panel/panel-p60-mna-c07.ko` 不在 7.3.11 树内（当前是外部构建的 P60 面板驱动），因此 `make modules` 不包含它；自定义外置模块仍需后续逐个重建。
- 首次中途停止后的单模块链接报错（modpost 未解析符号）在完整 `make modules` 完成时消失，`msm.ko`/`qcom_battmgr.ko` 均正常链接。

## 3. 升级的真正难点（尚未完成，不可直接刷机）

1. **外置模块数量大**，全部是 6.17 vermagic，7.3.11 无法加载：
   - `/lib/modules.off/6.17.../extra/p60drm/` 26 个（含 `msm.ko`、面板驱动、Type-C/aux bridge 等）；
   - `/data/p60-opt/` 约 70+ 个（WiFi MHI/ath11k/qrtr/pwrseq、BT、SLPI、AudioReach/q6apm/VA/TFA9872、触控 `p60thp_input`、ADC、电源等）；
   - `/data/tools/p60-modules/` 11 个（AW86907 振动、SN110 NFC、UCSI/PD、PCA6416、I2C overlay）；
   - 另有多份运行时 DT overlay（p60gpuovl/p60dispfix/p60wcnovl/p60audioout/p60vaovl...）。
   这些模块/Sources 多数在 `O:\agent-tmp\p60_workspace\v4x/` 与仓库 `ubuntu/` 有源码，但需要逐个按 7.3.11 头文件/API 重编译；7.3 的 `sound/soc/qcom/qdsp6`（q6apm/q6prm）与 6.17 相比有较大重构，自定义音频模块/overlay 风险最高。
2. **启动验证与回退**：当前稳定方案是 `/dev/sda8` FAT 中的 `BOOTAA64.EFI`。7.3.11 至少需要把新 Image 写入 cache 或在 kexec 下验证；kexec 更安全（失败后硬重启仍回 #33），但设备暂无 `kexec-tools`（候选 1:2.0.28-0ubuntu3），且需验证 P60 上 arm64 kexec load 是否可用。未做任何实际启动测试，**不能声称 7.3.11 可启动**。
3. **服务脚本/固件路径**：`p60-display-up.sh` 等从 `/lib/modules.off/$(uname -r)` 取模块；升级需准备 `7.3.11` 目录与全部模块，overlay phandle/firmware 路径保持兼容。
4. 旧 `/root/linux-7.3` 是早期 7.3.0 对照树（无 sm8475.dtsi，旧 P60 DTS，曾因缺 SM8475 基础弃用）；本次用全新 7.3.11 + 当前 6.17 的 sm8475 DTS/补丁，不使用旧树。

## 4. 建议的下一步（09:00 后继续）

1. 等 `modules` 编译结果：确认 patched `msm.ko`、DRM/DSI/DPU 编译通过，记录错误并修复。
2. 按优先级重建自定义模块：先基础启动链（p60gpuovl/p60dispfix/msm/panel/touch/p60thp_input/USB/存储），再 WiFi/BT/SLPI/audio/NFC/typec/haptics。
3. 安装 `kexec-tools`，先做控制实验（kexec 加载当前 #33 Image 是否成功）；成功后再考虑 kexec 7.3.11 测试，避免直接改 boot 分区。
4. 7.3.11 能启动并基本可用后，再 bump 到 7.4 mainline 并复用补丁。

## 5. 停止前设备状态（2026-12-25 08:18 本地 / 00:18 UTC 查询）

- 设备仍运行 `6.17.0-rc1-gc25f056e0c20-dirty #33`，`boot_id 8ebfc142-ab60-43bb-9f82-c76064fed027`，uptime 53 分钟；`phosh`/`p60-phosh-activate`/`p60-display-up`/`p60-wifi-mods`/`p60-bt-up`/`NetworkManager` 全部 active；用户级 `p60-screen-idle`、IBus active；Phoc PID 2269。
- WiFi SSH `192.168.3.251/24`；电池 **94% Charging**；rootfs 剩余 113MB。
- 用户正在实机操作 Plyra（Godot PID 4016，Plyra 设置界面截图 `system/legacy-ubuntu/full-linux/check_screen_20261225.png`，中文 UI 正常）；屏幕 60 秒自动息屏后背光处于 40，触摸可唤醒。
- `/dev/sda8` boot 分区未改动；O 盘保留 #33 备份 `Image_memfix2_20261224` 等；主机与设备均未往 C 盘写入构建产物；7.3.11 仅存在于 WSL `/root/linux-7.3.11-p60` 与 O 盘备份，未接触手机启动链。
- 截至 08:18，主机侧已完成：7.3.11 DTB 编译、Image 编译（sha256 `60da644e…`）、全部 1305 个 in-tree 模块编译（BUILD_MODULES_RC=0）；未做启动/kexec 测试。
