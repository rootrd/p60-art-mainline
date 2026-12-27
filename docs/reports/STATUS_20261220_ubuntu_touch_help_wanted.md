# 2026-12-20 状态：Ubuntu 24.04 切换、触控校准、d428 下 DRM/simplefb 冲突 —— 求帮助

> 这是当前最需要外部帮助的状态快照。之前的 round 文档（2026-12-15 ~ 12-19）记录的是 **Debian + DRM=y (a6d8) 内核** 时期的成果；
> 12-20 切到 **Ubuntu 24.04 + d428 (DRM=m) 内核**，很多之前能用的外设现在暂时没了。
> 如果你有 SM8475 / Synaptics S3911 / mainline DRM 经验，请到 Issues 指教。

## 1. 现在手机上实际是什么状态（2026-12-20 晚）

- rootfs：Ubuntu 24.04 (noble) arm64（debootstrap 出来的，从 Debian payload 导入过 /opt/p60*、/root、/etc 配置）
- 内核：6.17.0-rc1-gc25f056e0c20-dirty #27（**d428 config：DRM=m / TYPEC=m / PHY_QCOM_QMP_COMBO=m**）
- 显示：**simplefb + Xorg fbdev = 1220x2700，XFCE 4.18 中文桌面**，能显示、能刷新（现在这版是正常的）
- 触摸：**只有中间区 1:1** — x∈[84,1004], y∈[130,2479]，边缘（顶栏 Applications、底部 dock、右侧）够不到
- WiFi：ath11k WCN6855 (wlp1s0) DHCP + SSH root 正常（192.168.3.x，IP 每次重启可能变）
- /dev/dri：**没有**（无 DRM/GPU）
- USB：**没有**（为了不让 drm 被加载，把 /lib/modules 挪走了，见下）
- 音频 ADSP、ADC/电池温度、SLPI、蓝牙、SSC 传感器、Camera：**当前都未启用**
  （它们在 12-19 的 Debian+DRM=y 状态是工作/部分工作的，见 round 文档；切换 Ubuntu 后还没恢复）
- 没有屏幕键盘，没有手机 Shell（Phosh/Plasma Mobile 需要 Wayland+DRM/GLES，现在跑不了）

### 当前刻意做的回退（不要再踩）
- `/lib/modules` → `/lib/modules.off`（所以所有 `/lib/modules` 里的模块都不存在，drm 不会被 udev 自动加载）
- `/etc/modprobe.d/p60-nodrm.conf`：blacklist `phy-qcom-qmp-combo`, `typec`, `aux_bridge`
- `p60-a6d8-up.service`、`p60-usb-late.service` 已 disable
- `p60-touch-cal.service` 启用：每次 X 起来后给 p60thp 设 CTM
- `p60-dpi96.service` 启用：等 X 起来 → `xrdb -merge Xft.dpi:96` + `xset s off; xset -dpms`
- `WindowScalingFactor=1`（xfconf），`Xft/DPI=98304(96)`

## 2. 12-20 这一轮做了什么 / 学到什么

### 2.1 从 Debian 换到 Ubuntu 24.04
- 旧 Debian 下 d428 simplefb 的「显示冻结」想试着换个用户态解决 → Ubuntu + Xorg fbdev 之后，屏幕能刷新了（至少当时是）。
- 踩坑：`systemd-sysv`（没 /usr/sbin/init 会 kernel panic exit 0x100）、`kmod`（Ubuntu minbase 没有 insmod）、`/lib/firmware`（拷 Debian 的 51M）。
- 中文：装 `fonts-wqy-zenhei` + `language-pack-zh-hans`，`locale-gen zh_CN.UTF-8`，`/etc/default/locale` = LANG=zh_CN.UTF-8。
- UI 大小：原来 xrdb `Xft.dpi: 500` + `Gdk/WindowScalingFactor=2` → 字巨大；改成 96 + 1 后正常（1220 宽下的 1x 中文）。

### 2.2 触摸（Synaptics S3911, THP 0xC0 frame）
- 驱动源码 `drivers/touch/thp/v45/p60thp_input.c`（工作副本），改动：
  1. 网格常量：`P60_GRID_N=600`, W=40, ROWS=15（原来写 ROWS=19）；`x = cx*1220/(W-1)`, `y = cy*2700/(ROWS-1)`
  2. 阈值：新触摸 sumw>1000 → **>300**，持续 >400 → **>150**（不然边缘 sumw 300~600 直接不报点）
- CTM（XInput Coordinate Transformation Matrix，设备名 p60thp）：
  ```
  0.000000, 0.754100, 0.069090
  1.019610, 0.000000, -0.101310
  0.000000, 0.000000, 1.000000
  ```
  即 `pointer_x = 65.714*cy + 84.3`，`pointer_y = 70.588*cx - 273.5`（cy=cx raw 0..39/0..14 交换后）
- 实测：中心区（1/2/4/5）。**完全 1:1**（用户反馈「其他位置丝毫不差，手指和指针 1:1」），但：
  - 1 号（左上 150,150）略偏；3/6/7/8/9 边缘够不到
  - 能到达的最大指针 = (1004, 2479)（raw cy=14, cx=39），而屏幕是 1220x2700
  - 有效矩形 ≈ x∈[84,1004], y∈[130,2479]；顶部 <130、底部 >2479、左边 <84、右边 >1004 都不可达
- 查到的线索（**待验证，最重要**）：
  - 旧笔记里 grid 是 **40×19 = 760 cells**，后来因为 j≈732 出现巨大反号权重(~65k)才把 `N` 砍到 600；即 `cy=j/40` 最大 14 是**截断造成的**，不是硬件边界。
  - 如果真是 19 列：列间距 1220/18=67.8（现在斜率 65.7，差 -3%），40 行间距 2700/39=69.2（现斜率 70.6，+2%）→ 很吻合。
  - 建议下一步：把 N 扩到 760（先 600..719 试 3 列），权重做 clamp（min(base-v,2000) / 中位数 / 屏蔽坏 index）；看 cy 能不能到 15..18 → 指针 x 能到 1070..1267 覆盖右边。
  - 另一个边缘误差来源：边沿 blob sumw 只有 300–600，per-cell floor w>80 会把外侧 cell 丢掉 → 质心往内偏。可试 w>20 或 bounding-box 中心。
- 相关文件：`drivers/touch/thp/v45/p60thp_input.c`、`ubuntu/p60-touch-cal.sh`（见本仓库）

### 2.3 d428 下「一加载 drm，simplefb 显示就冻结」
- 现象：`/dev/fb0` 里明明是新画的桌面（dd 读出来是桌面图），但物理屏幕停在**启动日志 / 旧画面**。用户描述「开机一小会能操作，然后没反应」。
- 触发条件：加载 `drm` / `drm_kms_helper` / `drm_mipi_dsi` / msm / p60ovl_* 之后（d428 是 DRM=m：一个是 afterboot2/display-up 弄的，另一个是 udev 自动加载）。
- 回退：把 `/lib/modules` 挪走（drm 完全不加载）后屏幕恢复正常（用户确认「正常了」）。
- 用到的临时方案：`echo 0 > /sys/class/vtconsole/vtcon1/bind`（解绑 fbcon）、`xrefresh`、`dmesg -n 1`、`xset -dpms` 都试过，不确定哪个是关键。
- 需要帮助：**为什么 drm 模块加载会夺走/冻结 simplefb 的扫描输出？** 能否让 drm 加载但不影响 fbdev / 或干脆让 msm DRM 正常起来？

### 2.4 a6d8 (DRM=y) 内核
- 换 a6d8 后第一次启动成功，但 Ubuntu rootfs 当时没有 `/lib/modules`（我的失误）→ afterboot2 失败；后来从 Debian 备份拷来 85MB /lib/modules（后面 tar 已删）。
- 试过 afterboot2（display-up）后 msm 加载：DRM 设备/GPU 部分起来过，但 Ubuntu 下 **drm 加载依旧导致显示异常**；而且跑了 1 小时左右 **OOM 杀了 Xorg**（`Out of memory: Killed process Xorg`，光 lightdm 单元）。
- a6d8 下 `p60-usb-gadget.service` 也 freqently failed “no UDC after 60s”。
- 结论：这条路没走通，暂时回 d428 no-drm。

### 2.5 USB（在 d428 下可以拿到 UDC 的唯一发现）
- d428 config 下 `TYPEC=m`、`PHY_QCOM_QMP_COMBO=m`，而 a6d8 时这些是 =y。
- 手动 `insmod typec.ko → aux-bridge.ko → phy-qcom-qmp-combo.ko`（或 depmod 后 `modprobe phy-qcom-qmp-combo`）→ `/sys/class/udc` 出现 `a600000.usb` → p60-usb-gadget 成功 → **COM21 + RNDIS (192.168.42.1) / ping OK / SSH over USB OK**。
- 但 `modprobe phy-qcom-qmp-combo` 的依赖链会拉起 `aux_bridge → drm_kms_helper → drm → drm_mipi_dsi`，然后（在 d428）显示就冻结（见 2.3）。
- 而且 depmod 之后，udev 会按 OF modalias **自动**加载 qmp-combo（即使禁用了所有服务）→ 还是 drm → 又冻结；所以最后用黑名单 + 把 /lib/modules 挪走。
- 需要帮助：能否让 UDC 出来但**不加载 drm**？比如只加载 typec 的部分、或把 aux_bridge 的 drm 依赖解耦？

## 3. 12-19 之前（Debian + DRM=y）的记录里，什么是「曾经工作」的
见 round33..round58 文档（`round49` 显示 120Hz、`round50` 音频、`round52` 电池、`round55` GPU/ADC/SLPI/UI、`round58` touch）。
那些是 Debian 时期的状态，和当前 Ubuntu 状态不是同一套；如果你要参考，请留意版本差异。

## 4. 现在需要帮助的具体问题（欢迎开 Issue）
1. **Touch 有效区只有中央 82%×91%**：40×19 网格是不是被 600 截断了？还是边缘质心问题？
2. **drm 模块加载 → simplefb 屏幕冻结**：根因？如何共存？/ 如何让 msim DRM 在 Ubuntu 下工作
3. **d428 下 USB UDC 与 DRM 二选一**：有没有办法只要 UDC 不要 drm？
4. **a6d8 下 Xorg OOM kill**（1 小时左右）
5. **Ubuntu 下音频/传感器/相机/蓝牙的恢复**（之前 Debian 有 regressions）

## 5. 文件/复现线索（本仓库）
- 触摸驱动: `drivers/touch/thp/v45/p60thp_input.c`（以及 .ko 可能没提交，见 src）
- Ubuntu 侧脚本: `ubuntu/p60-touch-cal.sh`, `ubuntu/p60-dpi96.sh` 等（如果存在）
- 之前各 round 的详细日志/证据在仓库根目录的 round*.md 与 evidence*.md
- 内核树不在仓库里（WSL 的 /root/linux-sm8450-liuqin，SM8475 6.17 树 + P60 补丁）

（本文档由 lead 2026-12-20 整理；有错/补充请直接开 issue 或 PR）
