# P60 Art 完整安装教程（一键刷入版，2026-12-26）

适用设备：**华为 P60 Art（MNA-AL00A / MNA-AL00，SM8475 / 骁龙 8+ Gen 1 4G）**
系统内容：主线 Linux 7.3.11 #11 + Ubuntu 24.04 Phosh 桌面 + Waydroid（Android 13 LineageOS 20）+ 基带/IPA/rmnet 驱动 + 全套 P60 Art 原厂调教配置。

---

## ⚠️ 重要声明与免责条款（操作前必须阅读）

1. **必须自行解锁 Bootloader / 具备可用 UEFI MassStorage 环境**
   - 本安装包**只提供系统镜像与刷写脚本**，**不包含任何 Bootloader 解锁工具、解锁码或破解方法**。
   - 你的 P60 Art 必须已经由你自行完成解锁，并具备可用的 **Mu UEFI / MassStorage** 启动环境（连电脑后能看到容量为 **510,799,118,336 字节**的 USB 磁盘）。
   - 如果设备尚未解锁/无法进入 Mu MassStorage，请先自行完成解锁与环境搭建；解锁和使用 UEFI 环境产生的一切后果由你自行承担。
2. **必须自行完整备份，刷机会清空系统和数据**
   - 一键刷入会**完整覆盖并清空**以下三个分区：
     - `cache`（GPT #8）
     - `p60root`（GPT #42，2 GiB，原系统/Ubuntu rootfs 所在）
     - `p60data`（GPT #43，约 462 GiB，原 `/data`、用户数据、Waydroid/Android 数据等所在）
   - 设备上的**原系统、应用、照片、聊天记录、账号、Waydroid 应用、个人文件**等都会**永久丢失且不可恢复**。
   - **刷机前请自行完整备份你的所有重要数据、原厂系统/分区镜像、EFS/modemst/persist 等无线与身份相关分区**。
   - 本脚本**只会自动备份当前 GPT 头和 cache 分区（约 105 MiB）**，**不会自动备份 rootfs、data、modemst、EFS 或你的个人数据**。
3. **风险自担 / 免责**
   - 解锁 Bootloader、修改分区、刷写固件和系统镜像存在**设备变砖、无法开机、数据丢失、硬件损坏、保修失效、法律/合规风险**。
   - 本安装包按“**现状（AS IS）**”提供，不附带任何明示或暗示担保。
   - **作者/维护者不对任何直接或间接的数据丢失、设备损坏、无法开机、硬件故障、经济损失、法律或合规问题承担任何责任。**
   - 继续操作即表示你已阅读、理解并同意以上全部条款，并自行承担全部风险。
4. **仅限自有设备**
   - 包内包含的原厂固件/驱动（modem.mdt、modem_pr、ipa_fws 等）仅用于你自有的 P60 Art 设备；请勿用于他人设备、商业转卖或非法用途。
5. **刷机过程中**
   - 请使用可靠的 USB-C 数据线，保持供电稳定，电池电量建议 >50%。
   - 刷机过程中**绝对不要拔线、断电、休眠电脑或操作磁盘管理工具**。
   - 如果 Windows 弹出“需要格式化磁盘/初始化磁盘”的提示，**点取消，不要格式化**。

---

## 一、安装包内容

解压后目录结构：

```
P60Art-Install-20261226/
├─ 一键刷入P60Art.bat              ← 双击运行（会自动请求管理员权限）
├─ 验证安装包.bat                  ← 只校验安装包完整性，不连接/不写入设备
├─ README_安装教程.md              ← 本文件
├─ 免责声明.txt                    ← 免责声明单独副本
├─ SHA256SUMS.txt                  ← 压缩镜像校验值
├─ images/
│  ├─ manifest.json                ← 镜像清单/分区偏移/校验值
│  ├─ cache_p60art.img.gz          ← cache 启动分区镜像（44 MiB 压缩 / 104 MiB 解压）
│  ├─ rootfs_p60root.img.gz        ← rootfs 系统镜像（606 MiB 压缩 / 2 GiB 解压）
│  └─ data_p60data.img.gz          ← /data 初始镜像（1.9 GiB 压缩 / 8 GiB 解压）
└─ tools/
   └─ oneclick_flash_p60art.ps1    ← 一键刷入/备份/恢复 PowerShell 脚本
```

> 镜像体积：整个安装包约 **2.7 GiB**。请预留至少 **4 GiB** 空闲空间用于存放/解压日志和自动备份；建议放在 D:/E:/O: 等非系统盘。
> 第一阶段 `/data` 镜像为 8 GiB（含完整预装内容约 4.4 GiB）。首次开机时系统会自动在线扩展为整块约 462 GiB 分区，无需手动分区或 resize。

### 镜像校验值（SHA256）

| 文件 | 压缩大小 | SHA256 |
|---|---:|---|
| `images/cache_p60art.img.gz` | 46,090,737 B | `eee877d557db685f935dcea65e4726b9f8472418f6883a296c966d28f49ad785` |
| `images/rootfs_p60root.img.gz` | 635,018,089 B | `560ff4db5749633506e76869775f9eefcb5cf95d3f7f080395ca181495c7c4f6` |
| `images/data_p60data.img.gz` | 2,048,910,200 B | `fa6dc5ac1254250fd095f43631b57a23847691e59bfea235307100c4e625857f` |

解压后的原始镜像 SHA256（脚本会在写入时同步校验）：
- cache raw：`0fc29300ac40a16b8a9a676a9f34b9d4a1d48acdf2213f68bb9143ecb4ae3d34`
- rootfs raw：`b307f0a0b839fb043642ce9f968aaf96b29a22c90f0d79486bbfc22eef01d26c`
- data raw：`a335c72997a2e1fc8afa46db492ac33f4fbf35f262597a60d3f696808cf2c400`

---

## 二、刷机前准备

1. **设备要求**
   - 华为 P60 Art（MNA-AL00A / MNA-AL00）。
   - 已自行解锁 Bootloader，并且能够进入 **Mu UEFI MassStorage 模式**（进入方式沿用你现有的解锁/UEFI 操作流程；本包不提供解锁步骤）。
   - 进入 MassStorage 模式并连接 Windows 后，磁盘管理中应能看到一块 USB 磁盘，总容量必须精确为 **`510,799,118,336` 字节**（名称可能显示为 `Qualcomm MMC Storage` / `Mu MassStorage` 等）。
2. **电脑要求**
   - Windows 10 / 11 x64，自带 PowerShell 5.1 或更高版本。
   - 使用管理员账户；一键脚本会通过 UAC 自动请求管理员权限。
   - 安装包已完整解压到本地硬盘（不要直接在压缩包里运行）。
3. **自行备份**
   - 把手机内重要数据（照片、文档、聊天记录、Waydroid/Android 数据、原厂系统备份、EFS/modemst/persist 等）提前备份到电脑/移动硬盘。
   - 确认你拥有原厂或第三方恢复手段。
4. **供电与连接**
   - 手机电量建议 50% 以上；最好连接稳定供电/USB 口，避免刷机中掉电。
   - 先关闭 Windows 上其他手机会员软件、磁盘工具、手机助手、ADB/fastboot 工具，避免占用磁盘。
   - 使用质量可靠、支持数据传输的 USB-C 线。

---

## 三、一键刷入步骤

### 步骤 1：进入 Mu UEFI MassStorage 模式
按照你现有的解锁/UEFI 流程，把 P60 Art 进入 **Mu UEFI MassStorage** 模式，然后用 USB-C 线连接到 Windows 电脑。

- 打开 Windows“磁盘管理”确认出现一块 USB 磁盘，容量约 510,799,118,336 字节。
- **不要**在 Windows 里初始化磁盘、格式化分区或分配盘符。
- 如果 Windows 弹出“需要格式化”或“是否初始化磁盘”，一律点 **取消**。

### 步骤 2：双击一键刷入
双击运行：

```
一键刷入P60Art.bat
```

脚本会：
1. 请求管理员权限（UAC 点“是”）；
2. 显示免责声明并要求输入确认文字：
   - 第一次：输入 **`我已知晓`**
   - 第二次：输入 **`开始刷入`**
3. 自动校验三个 `.img.gz` 镜像的 SHA256；
4. 等待并检测手机 USB 磁盘（最多等待 15 分钟）；
5. 校验磁盘容量和 GPT 分区偏移/大小（cache / rootfs / data 必须完全匹配，否则自动中止且不写入）；
6. **自动备份当前 GPT 头和 cache 分区**到：
   ```
   backup_YYYYMMDD_HHMMSS/
     gpt_first_1MiB.bin
     cache_p60art_backup.img
     backup_info.txt
   ```
7. 依次写入：
   - `/data`（`p60data`，解压后 8 GiB，写入流 SHA256 校验）
   - `rootfs`（`p60root`，解压后 2 GiB，写入流 SHA256 校验）
   - `cache`（启动分区，104 MiB，解压后 SHA256 校验）
8. 写入前会尝试卸载 Windows 已挂载的手机卷，写入时使用 `FlushFileBuffers` + `IOCTL_DISK_FLUSH_CACHE` 强制刷盘，尽量防止 Windows 缓存把旧分区内容写回覆盖；
9. 写入后回读校验：cache 完整回读；rootfs/data 回读首尾各 4 MiB（如需全量回读，可用 `-FullVerify` 参数，耗时更长）；
10. 显示“刷入完成”。

> 刷写耗时取决于 USB 连接速度和电脑性能，通常约 **5～20 分钟**（需向 USB 写入约 10 GiB 数据），请耐心等待，不要关窗口、不要拔线。
> 如果中途报错退出：不要重启/拔线前先看屏幕报错；如果是分区校验失败/SHA 校验失败，设备尚未被写入或只写入部分，请先不要断电，拍照记录错误后联系维护者；若必须退出，重新进入 MassStorage 再重试。

### 步骤 3：刷完重启
看到“刷入完成！”后：
1. **拔掉 USB 数据线**；
2. 长按电源键强制关机/重启（不要使用系统内 `reboot`）；
3. 首次开机需要 **1～3 分钟**（系统会自动把 `/data` 从 8 GiB 扩展到整块约 462 GiB，首次启动略慢）；
4. 屏幕出现 Phosh 桌面即安装完成。

---

## 四、首次开机与使用

### 4.1 桌面与登录
- 开机自动进入 **Phosh 移动桌面**（默认 `phosh --unlocked` 直接进桌面）。
- 默认账号（与当前镜像保持一致）：
  - 桌面用户：`p60` / 密码：`p60`
  - root：密码：`p60`
- **首次登录后请立即修改密码**（`passwd` / `passwd p60`）。
- 本安装包**不包含任何 WiFi 密码或 NetworkManager 连接配置**（原 WiFi 凭据已从镜像中移除）。首次进入桌面后请到“设置 → Wi-Fi”连接你自己的 WiFi。

### 4.2 SSH 连接
- **USB 网络 SSH**（首次无需 WiFi，开机后 `p60-usb-gadget` 会自动配置 RNDIS+ACM）：
  - 手机端 IP：`192.168.42.1`；Windows RNDIS 网卡通常为 `192.168.42.2`
  - `ssh root@192.168.42.1`，密码 `p60`
- **WiFi SSH**：连接你的 WiFi 后，用手机 WiFi IP `ssh root@<手机IP>`，密码 `p60`。
- 串口兜底：USB CDC ACM 调试串口（COM 口）仍可用。

### 4.3 首次开机检查命令（可选）
```bash
# 系统与内核
uname -a                                   # 7.3.11 #11 ... aarch64
df -h / /data                              # / 约 2G；/data 首次启动后应约 454G
cat /var/log/p60-data-grow.log             # 查看 /data 在线扩容结果
# 核心服务
systemctl --failed                         # 应为 0 failed
systemctl is-active p60-display-up p60-audio-up p60-bt-up p60-modem p60-ipa p60-waydroid-modules
# 基带 / IPA
cat /sys/class/remoteproc/remoteproc*/name
cat /sys/class/remoteproc/remoteproc*/state # modem 应为 running
qmicli -d qrtr://0 --dms-get-revision      # 查看 modem 固件版本（插 SIM 前也可读）
ls /sys/class/net/rmnet_ipa0               # IPA/rmnet 数据端口
# 蓝牙
bluetoothctl show | head -8                # Controller 02:60:00:00:00:01 / Name P60 Art
# 音频
cat /proc/asound/cards                     # SM8450-HDK / Huawei P60
```

### 4.4 Waydroid / Android 13
- 镜像已预装在 `/data/waydroid` 和 `/data/waydroid-extra/images`，Waydroid 1.6.3 + LineageOS 20（Android 13，VANILLA 系统 + MAINLINE vendor）。
- 启动方式：
  ```bash
  systemctl start waydroid-container.service
  waydroid show-full-ui
  ```
  或者在桌面应用列表点击 **Android (Waydroid)**。
- 首次启动 Android 可能稍慢；F-Droid APK 已放在 `/data/waydroid/F-Droid.apk`。
- 没有内置 GAPPS，需要 Google 服务请自行安装（未提供）。

### 4.5 SIM 卡与基带
- 镜像已激活基带固件（MPSS/QMI）、IPA v5.1/rmnet 和 ModemManager，但**不包含 SIM 卡**。
- 插入 SIM 卡后等待约 20～30 秒，`mmcli -m 0` 应能看到 modem（端口 `qrtr0` + `rmnet_ipa0`）。
- 本次制作镜像时设备两个卡槽均未插 SIM，因此**驻网、通话、短信、移动数据尚未实测**；插卡后若遇到 `sim-missing` 或无法注册，请反馈进一步排查 SIM 检测/UIM。
- 没有 SIM 时 ModemManager 显示 `failed (sim-missing)` 属于正常现象。

### 4.6 已知功能状态
- ✅ 正常：显示/背光/触摸/GPU、WiFi、蓝牙控制器、音频（ADSP/q6APM/VA DMIC/TFA9874）、SLPI 传感器、NFC 驱动、振动（原厂调校/最大增益）、RGB/闪光灯驱动、USB RNDIS+ACM、电池/充电（qcom_battmgr 电源补丁）、Waydroid Android 13、基带 QMI + IPA/rmnet。
- 🟡 需物理实测/部分：蓝牙配对与音频、NFC 贴卡、闪光灯物理亮度、Type-C PD/DP/USB3、GNSS（modem LOC 服务部分可用，但位置/SV 事件注册报 `InvalidArgument (48)`，无 `/dev/gnss`）、SIM 驻网/通话/数据。
- ❌ 未支持：相机 CAMSS（无 `/dev/video*`）、指纹、霍尔传感器（主线无驱动/未适配）。
- 充电提示：PC USB 500mA 边玩边充可能仍缓慢掉电（已把输入限流从 100mA 提到 500mA），重度使用/边玩边充建议使用 PD 充电器。

---

## 五、分区与镜像技术参数（高级/手动刷写用）

| 分区 | GPT 编号 | 起始偏移（字节） | 起始偏移（MiB） | 分区大小（字节） | 大小（MiB） | 文件系统标签 | 镜像解压后大小 |
|---|---:|---:|---:|---:|---:|---|---:|
| cache | 8 | 150,994,944 | 144 | 109,051,904 | 104 | 无（FAT） | 109,051,904 B |
| rootfs | 42 | 12,238,979,072 | 11,672 | 2,147,483,648 | 2,048 | `p60root` | 2,147,483,648 B |
| data | 43 | 14,386,462,720 | 13,720 | 496,412,635,136 | 473,415.98（约 462.3 GiB） | `p60data` | 8,589,934,592 B（8 GiB 初始，首次启动在线扩展到整分区） |

- 手机 UFS 在 Mu MassStorage 下整盘大小：**510,799,118,336 字节**（逻辑扇区 512/4096 视模式而定；Windows 上脚本按字节偏移写入）。
- 启动流程：UEFI 读取 cache 分区 `EFI/BOOT/BOOTAA64.EFI`（7.3.11 #11 内核）+ `P60.DTB`；内核内嵌 initramfs 通过 `LABEL=p60root` 挂载根系统，再通过 `/etc/fstab` `LABEL=p60data` 挂载 `/data`。

### 手动刷写（Linux 主机/高级用户）
> **危险操作**：请先 `lsblk` / `blockdev --getsize64 /dev/sdX` 确认 `sdX` 是手机整盘（大小必须 510,799,118,336），且没有挂载任何分区。写错盘会毁掉你的电脑数据！
```bash
# 解压后得到原始 .img（也可直接流式解压写）
# 1) 写 data（8 GiB 到 /dev/sdX 的第 13720 MiB 处）
gzip -dc images/data_p60data.img.gz   | sudo dd of=/dev/sdX bs=1M seek=13720 conv=notrunc status=progress
# 2) 写 rootfs（2 GiB 到第 11672 MiB 处）
gzip -dc images/rootfs_p60root.img.gz | sudo dd of=/dev/sdX bs=1M seek=11672 conv=notrunc status=progress
# 3) 最后写 cache（104 MiB 到第 144 MiB 处）
gzip -dc images/cache_p60art.img.gz   | sudo dd of=/dev/sdX bs=1M seek=144   conv=notrunc status=progress
sync
```
校验：`sha256sum` 对比上面表格；Linux 下写之前建议先备份原 cache：
```bash
sudo dd if=/dev/sdX of=cache_p60art_backup.img bs=1M skip=144 count=104 status=progress
```

---

## 六、验证、备份恢复与故障处理

### 6.1 只验证安装包（不刷机）
双击 `验证安装包.bat`，或命令行：
```powershell
powershell -ExecutionPolicy Bypass -File .\tools\oneclick_flash_p60art.ps1 -ValidateOnly
```
会校验三个压缩镜像的 SHA256，不会连接或修改手机。

### 6.2 回读全量校验（可选，较慢）
```powershell
powershell -ExecutionPolicy Bypass -File .\tools\oneclick_flash_p60art.ps1 -FullVerify
```

### 6.3 恢复 cache 启动备份（救砖用）
如果刷机后无法开机，可重新进入 Mu MassStorage，执行：
```powershell
powershell -ExecutionPolicy Bypass -File .\tools\oneclick_flash_p60art.ps1 -RestoreCache "backup_YYYYMMDD_HHMMSS\cache_p60art_backup.img"
```
注意：
- **只恢复 cache 启动镜像**，不会恢复被覆盖的 rootfs/data；
- rootfs/data 需要你事先自行备份的完整镜像/数据；
- 若设备连 Mu MassStorage 都进不去，需要按你解锁/UEFI 时的硬件恢复方式处理（本包不包含解锁/底层救砖工具）。

### 6.4 常见问题
- **脚本一直等不到手机磁盘**：确认手机已进入 Mu UEFI MassStorage 模式；换 USB-C 数据线/USB 口；确认没有其他 510,799,118,336 字节 USB 磁盘干扰；Windows 磁盘管理应看到该盘。
- **提示“分区校验失败”**：设备分区布局不是 P60 Art 原厂布局，或磁盘大小/分区被改动；脚本会中止不写入，请勿强制继续。
- **提示“镜像 SHA256 不匹配”**：安装包传输/解压损坏，请重新完整解压并验证。
- **首次开机黑屏/很久不亮**：等待 3 分钟；用 USB SSH `root@192.168.42.1`（密码 `p60`）检查 `dmesg`、`systemctl --failed`；也可接 USB 串口查看启动日志。若仍失败，恢复 cache 备份并检查是否使用了正确的镜像包。
- **`/data` 仍显示 8GB**：手动执行 `sudo resize2fs /dev/sda43`，或查看 `/var/log/p60-data-grow.log` 与 `systemctl status p60-data-grow.service`。
- **没有 WiFi 信号/连不上**：本包不含 WiFi 凭据，属于正常；请在桌面设置中重新连接 WiFi（或 USB SSH 后用 `nmcli`）。
- **ModemManager 显示 `sim-missing`**：未插 SIM 卡或卡槽接触不良；插卡后重启或等待 20-30 秒再看 `mmcli -m 0`。
- **Windows 提示格式化磁盘**：点取消，绝对不要格式化。
- **刷完重启后仍进入旧系统**：说明 Windows/USB 写缓存未落盘（早期 Windows 裸写 cache 遇到过回读正常但重启回旧镜像的问题）。本脚本已加入卷卸载 + FlushFileBuffers + IOCTL_DISK_FLUSH_CACHE；若仍遇到，请重新进入 MassStorage 再刷一次，或改为在旧系统中通过 vfat loop 更新 cache。优先确认脚本是否以管理员身份运行且没有报 flush 警告。

---

## 七、本安装包来源与版本
- 构建日期：2026-12-26
- 内核：`7.3.11 #11 SMP PREEMPT Fri Dec 25 23:06:23 CST 2026`，`EFI/BOOT/BOOTAA64.EFI` md5 `be3d31b2cc12955938c8d56e41fbb5f4`（52,390,400 B）
- 设备树：`P60.DTB` md5 `93e825f40a20544e99ba6fa384e61a97`（112,367 B）
- 项目文档与脚本仓库：`https://github.com/rootrd/p60-art-mainline`
  - `P60_ART_WAYDROID_POWER_2026-12-25.md`
  - `P60_ART_MODEM_IPA_2026-12-25.md`
  - `ubuntu/waydroid-20261225/`、`ubuntu/modem-ipa-20261225/`
- 已从镜像中移除：原 WiFi 连接配置/PSK、bash history、core dump、个人调试截图、缓存日志等；安装后请自行重新配置 WiFi 并修改默认密码。
- 说明：本包镜像已完成构建、逐文件解压与 SHA256 校验，刷入脚本已做 PowerShell 语法与清单校验；**由于会覆盖现有手机，未在现有样机上进行破坏性整机刷写实测**，首次使用者请先确保自己已有完整备份与恢复方案。

再次提醒：**解锁、备份、刷机风险自负；数据丢失/设备损坏/无法开机，作者不承担任何责任。**
