# P60 Art 夜间全驱动聚焦调研 — 2026-12-18 21:00（第 4 轮）

> 只读调研。没有碰手机、没有改 ego；本地 O:\agent-tmp\wiki_nura\ 有 partial clone；只在 C 盘 staging 写本文件和 drivers/kernel/upstream-patches/night/（小文件：12KB 固件、12KB 源码、357KB 模块）。
> 与上一轮 sm8475_more_linux_projects_round3_20261218.md / wiki_nura_sm8450_research_20261218.md 配套。新 GPU 线索放 §0。

## 0. 新 GPU 线索：Pong 的 a730_zap.mbn 找到了

### 0.1 文件位置 / URL / 校验

- **TheMuppets/proprietary_vendor_nothing_Pong**，branch **lineage-23.2**，commit **1dc6e7ff9f25c8e7028132e20536bc9e6de3d56d**
  https://github.com/TheMuppets/proprietary_vendor_nothing_Pong
- 文件：proprietary/vendor/firmware/a730_zap.mbn
  - raw: https://raw.githubusercontent.com/TheMuppets/proprietary_vendor_nothing_Pong/lineage-23.2/proprietary/vendor/firmware/a730_zap.mbn
  - blob: https://github.com/TheMuppets/proprietary_vendor_nothing_Pong/blob/lineage-23.2/proprietary/vendor/firmware/a730_zap.mbn
  - **size 12088 B；sha256 06bb4d55936aebb2153d0b072cdc48c0248f2d5974b83edaa84e103ba258b2b5**
  - git blob sha1 cda046d64a0f8518a4c5ab6b4b80447545e700c8
- 我已把它取出来放在 **drivers/kernel/upstream-patches/night/a730_zap_pong.mbn**（同 sha256）；可直接 scp/推到手机。
- 同目录该 branch 还有 Pong 完整 a730 固件族（git ls-tree -l）：
  a730_sqe.fw 75924 B（blob 30cca6af…）；a730_zap.b00 148 / b01 2236 / b02 3896 / .elf 6332 / .mdt 4044 / .mbn 12088；gmu_gen70000.bin 57272 B（blob 0c04d164…）。
  需要 split 格式（b01/b02/mdt）也在这个仓库的 proprietary/vendor/firmware/ 里。
- 其它 Pong 固件/源码：spike0en/pong_flashable_firmware、spike0en/nothing_archive/releases、LineageOS/android_device_nothing_Pong；TheMuppets 这个最直接有 .mbn。

### 0.2 与 linux-firmware 通用件对比：只差 zap

- linux-firmware（GitLab kernel-firmware/linux-firmware，branch main）的 qcom/sm8450/a730_zap.mbn：size 也是 12088 B，但 sha256 是 **e861acbe5553fb291da8b74b1ef513262db1aa5dd7e986786fef9dd2d2324266**（内容不同！同大小仍可能是不同的签名）。
- 加入该文件的 commit：**42e9d5a5994cf8178558cc2f8d9733e0dedddc0c** “qcom: Add firmwares for sm8450 GPU”，2025-12-11。
- 对比另两个：
  - linux-firmware qcom/a730_sqe.fw：75924 B，git blob 30cca6af3baf9b162d8f75642a630ee37510f608 → **与 Pong vendor 的 a730_sqe.fw 同 blob（字节完全相同）**
  - linux-firmware qcom/gmu_gen70000.bin：57272 B，git blob 0c04d164fd20e3fa426c317c21eebfc8addfd77b → **与 Pong vendor 的 gmu_gen70000.bin 同 blob**
  - **只有 a730_zap.mbn 不同**（generic e861… vs Pong 06bb…）→ 很符合“zap 是 device-specific 签名的安全镜像”。a730_sqe/gmu 已经同一个东西，不用换。

### 0.3 为什么 qcom_scm_pas_init_image 会 -22（EINVAL）

- 你的日志 “error -22 initializing firmware qcom/sm8450/a730_zap.mbn” 来自 **drivers/soc/qcom/mdt_loader.c:289 qcom_mdt_pas_init()**。该函数先做 mdt_header_valid(fw)、读 phdr、qcom_mdt_read_metadata()，再把 metadata 交 qcom_scm_pas_init_image(...)。既然走到了 SCM 这句日志，**不是 ELF header/size 解析失败**；是安全世界拒绝这份 image 的 metadata。
- qcom_scm_pas_init_image() 返回 ret ?: res.result[0]。-22 = SCM/TZ 返回的 EINVAL（或 SCM call 本身失败）。adreno_gpu.c 的 zap_shader_load_mdt 注释原话：“firmware that may be signed with device specific keys, allowing us to have a different zap fw path for different devices”。**-22 最可能：linux-firmware 通用 a730_zap.mbn 的签名不是 P60 这台 TZ 接受的。**
- 但注意：zap-shader firmware-name 只是路径字符串，**不是签名证明**。你从 sde13 boot 分区读到的 qcom/sm8475/nothing/pong/a730_zap.mbn 如果来自 team 的 Pong-derived p60.dtb（model=Nothing Phone (2)、compatible nothing,pong），只能说明 DT 是 Pong 抄来的；如果确实来自 P60 原厂 vendor boot DTB，那么原厂也用了该路径。前者不证明 P60 的 TZ 接受 Pong 签名，后者值得马上试。请确认 sde13 DTB 的来源；ego 的 p60.dtb 的 model 是 Nothing Phone (2)。

### 0.4 可以立刻试（未上机验证）

1. 用 staging 的 a730_zap_pong.mbn 覆盖手机上 **/lib/firmware/qcom/sm8450/a730_zap.mbn**（先备份通用件）；DTS firmware-name 保持不变 → 重试。request_firmware_direct 用的就是 DTS 的完整路径，只换内容。
2. 或保留 DTS 的 qcom/sm8475/nothing/pong/a730_zap.mbn：把文件复制到 /lib/firmware/qcom/sm8475/nothing/pong/a730_zap.mbn。
3. 如果还是 -22：P60 的 TZ/OEM key 很可能只接受 Huawei 自己签的 zap；从 P60 自己的 vendor 分区 / vendor_boot / OTA 里提取它（只读）。可查 /vendor/firmware、/vendor/firmware_mnt、/vendor_boot、boot 分区里文件名含 a730_zap 的。
4. 不要只看文件大小：通用件和 Pong 件都是 12088 B，hash 不同。不要把 .mdt/.b01/.b02 的拆分混给 .mbn 路径；.mbn 才是合并签名镜像。

---

## 1. 电池 / 充电 / pmic-glink

### 1.1 P60 DTB 里到底有什么

- **ego 上没有真正的 P60 原厂全量 DTB**。找到的 p60.dtb 是 /home/user/unixnu/uefi-pong/Resources/DTBs/p60.dtb（与 p60win.dtb、p60Pkg/FdtBlob、p60winPkg/FdtBlob 的 sm8475-huawei-p60.dtb 同 md5）。它开头是 **model = "Nothing Phone (2)"；compatible = "nothing,pong", "qcom,sm8475"** —— Pong DTB 改的。
- 该 p60.dtb 的 pmic-glink 节点（dump 6675-6710 行）：
  - compatible = "qcom,sm8475-pmic-glink", "qcom,sm8450-pmic-glink", "qcom,pmic-glink";
  - #address-cells = <1>; #size-cells = <0>; orientation-gpios = <&tlmm 91 GPIO_ACTIVE_HIGH>;
  - **没有 interrupts、没有 mboxes、没有 battery-manager/battery 子节点、没有 monitored-battery**；
  - connector@0: compatible="usb-c-connector", reg=<0>, power-role="dual", data-role="dual"; ports: port@0→usb HS、port@2→fsa4480 sbu（**没有 port@1 USB3**，Pong 板）。
  - 没有 pmic8998（老平台不存在）。同 DTB 有 pm8350、pm8350b、pm8350c、pm8450、pmk8350、pmr735a；pmk8350 有 PON/RTC/ADC/GPIO，pm8350c 有 PWM/flash 等。
- 当前主线 **sm8450-huawei-p60.dts**（~/p60-mainline/linux 与 linux-6.18.58 同）：95-96 行 pmic-glink 的 compatible 只有 "qcom,sm8450-pmic-glink", "qcom,pmic-glink"（**没有 sm8475 前缀**）。它有 HDK 风格 connector@0 的 port@0/1/2；model="HUAWEI P60 (MNA-00)"，compatible="huawei,mna-al00","qcom,sm8450"。
- **没有任何 PMIC GLINK 中断需要加**：平台驱动靠 pmic_glink 节点 + PDR/rpmsg，不用 DT interrupts。sm8450.dtsi 的 remoteproc_adsp 已有 glink-edge；P60 的 &remoteproc_adsp 已 status=okay，ADSP 正在运行。
- 在 sm8450.dtsi / hdk dts 中 **没有** qcom,glink-channels="PMIC_RTR_ADSP_APPS" 的 DT 子节点，这是正常的：pmic_glink.c 的 rpmsg_driver id_table 里是 "PMIC_RTR_ADSP_APPS"；GLINK 的 remote open 会创建 channel。**不要编造它的 DT child**。
- **没有 monitored-battery 属性**：6.18.58 sm8450/sm8550 dts 和 qcom,pmic-glink.yaml grep 均无；qcom_battmgr 自己注册名字 "battery" 的 power_supply（qcom_battmgr_battery[] = {"battery"}），不需要 simple-battery。
- 也没有要特别加的 regulator / supply。

### 1.2 mainline 驱动链（6.18.58）

- drivers/soc/qcom/pmic_glink.c 的 of_match 只有 **qcom,pmic-glink**（generic）；probe 用 pdr_handle_alloc + pdr_add_lookup(pg->pdr, "tms/servreg", "msm/adsp/charger_pd")（失败日志 "failed adding pdr lookup for charger_pd"）；然后 auxiliary_device_add "power-supply" → qcom_battmgr 以 auxiliary id "pmic_glink.power-supply" 绑定。
- drivers/power/supply/qcom_battmgr.c 的 qcom_battmgr_of_variants 按 dev->parent（即 pmic-glink 节点）取 variant：6.18.58 表只有 sc8180x/sc8280xp/sm8550/x1e80100；**没 sm8450/sm8475 → 未匹配回退 QCOM_BATTMGR_SM8350**（SM8450 的正确默认）。所以 vendor/Pong 节点写 sm8475 也无妨，还是回退 SM8350。
- auxiliary id 是 "pmic_glink.power-supply"；必须是 pmic_glink probe 成功后才会有 aux device。注册出的 psy 名：qcom-battmgr-bat / qcom-battmgr-usb / qcom-battmgr-wls（看 variant）。

### 1.3 CONFIG：6.17 当前缺少哪些

- **6.18.58 .config**：CONFIG_QCOM_PMIC_GLINK=m、CONFIG_BATTERY_QCOM_BATTMGR=m、CONFIG_UCSI_PMIC_GLINK=m **已经在**。
- **真正手机在用的 6.17 树**（WSL /root/linux-sm8450-liuqin，/.config mtime 20:14）：
  - **没有 CONFIG_QCOM_PMIC_GLINK，没有 CONFIG_BATTERY_QCOM_BATTMGR**（grep 无），且 **# CONFIG_TYPEC is not set**。
  - 其它：RPMSG=y、NET=y、DRM=m、OF=y、AUXILIARY_BUS=y、QCOM_PDR_HELPERS=m、QCOM_QMI_HELPERS=m、QCOM_SMEM=y。
  - → “未适配 / 没 power_supply”的直接原因之一；只加 DTS 不够。
- **需要 CONFIG_QCOM_PMIC_GLINK + CONFIG_BATTERY_QCOM_BATTMGR 吗？是**，还要它的依赖 **CONFIG_TYPEC**。
  QCOM_PMIC_GLINK: depends on RPMSG, TYPEC, DRM, NET, OF; select AUXILIARY_BUS, QCOM_PDR_HELPERS, DRM_AUX_HPD_BRIDGE。BATTERY_QCOM_BATTMGR: depends on QCOM_PMIC_GLINK; select AUXILIARY_BUS。
  6.17 的 drivers/gpu/drm/bridge/Kconfig:25 有 DRM_AUX_HPD_BRIDGE。
- 建议在 6.17 树：scripts/config --enable TYPEC --module QCOM_PMIC_GLINK --module BATTERY_QCOM_BATTMGR；make olddefconfig；重编 Image/modules。若没自动载：modprobe pmic_glink; modprobe qcom_battmgr。看 dmesg 有没有 pdr lookup / pdr_handle_alloc 错误。可选 CONFIG_UCSI_PMIC_GLINK 不是电量必须。
- **DTS 必须给 pmic-glink 的 compatible 加 qcom,sm8475-pmic-glink 前缀**（我做了 patch，见 §5）。6.17 的 qcom_battmgr 有 QCOM_BATTMGR_SM8475 variant，匹配表 { "qcom,sm8475-pmic-glink" → QCOM_BATTMGR_SM8475 }；只写 sm8450 会 fallback SM8350，不会走 SM8475 修正。6.18.58 的 Marble 0020 也是靠 of_device_is_compatible(parent,"qcom,sm8475-pmic-glink") 才开 shift。pmic_glink 平台驱动仍只需 generic qcom,pmic-glink，加前缀完全兼容（放第一）。

### 1.4 6.17 树已经有完整 SM8475 qcom_battmgr 支持（不要照搬 Marble 0020/0026）

WSL 6.17 /root/linux-sm8450-liuqin/drivers/power/supply/qcom_battmgr.c 已不是 vanilla（来自 linux-sm8450-liuqin 的改动）：
- enum qcom_battmgr_variant 有 QCOM_BATTMGR_SM8475，of variants 有 qcom,sm8475-pmic-glink 项；
- qcom_battmgr_bat_fw_property()：“SM8475 inserts constant-charge-current before temperature.” property >= BATT_TEMP 时 +1，host 反向 -1 → **与 Marble 0020 等价，已做**；
- CURRENT_NOW：SM8475 下 val->intval = -val->intval（注释 “Xiaomi charger firmware uses positive current for discharge.”）→ **等价 Marble 0026，已做**；
- 还处理 mAh→uAh（charge counter *1000）、sm8475_bat_props 去掉 POWER_NOW/时间（Xiaomi 占位值不可信）、USB input current limit、Xiaomi raw 0x50 刷新等。
- 所以 **Marble 0020 / 0026 在 6.17 树是重复的，git apply --check 也确实失败（RC=1，代码版本不同）→ 不要打**。6.17 要做的只是 (a) 打开 CONFIG_TYPEC + QCOM_PMIC_GLINK + BATTERY_QCOM_BATTMGR；(b) DTS 加 sm8475 compatible 来选中该 variant。
- **6.18.58 主线树**：上次实测 0020、0026 git apply --check 都 RC=0；那边没有 SM8475 variant（vanilla）。如果最终在 6.18.58 跑电池，可打 0020+0026，然后同样加 DTS sm8475 前缀（否则 0020 gate 不开，还是 fallback SM8350）。
- 注意：6.17 的 SM8475 variant 是从 Xiaomi（liuqin）改的，是否和 Huawei P60 的 ADSP firmware 表完全一致未知。启用后先看 model_name、temp、current_now 是否合理。pmic_glink 的 PDR 服务是 msm/adsp/charger_pd；ADSP 已在运行，但请 dmesg 确认 probe 没报错。

---

## 2. GPU：最小 enable / firmware / 已知 patch

### 2.1 sm8450.dtsi 节点状态（6.18.58）

- **gpu: gpu@3d00000**（2416 行）的 **status = "disabled" 在 2435 行**。compatible "qcom,adreno-730.1","qcom,adreno"；iommus 两个 adreno_smmu（0/1，0x400）；qcom,gmu=<&gmu>；operating-points-v2=<&gpu_opp_table>；zap-shader { memory-region=<&gpu_micro_code_mem>; }。
- **gmu: gmu@3d6a000**（2506 行）**没有 status 属性（默认 enabled）**，不是 disabled；gpucc、adreno_smmu 也没有 status=disabled。启用 &gpu 即可；若你在别处看到 gmu disabled，可能是别的树/overlay。
- gpu_micro_code_mem：memory@8b91a000，size 0x2000（8KiB，no-map）。
- **主线 P60 board DTS 已经写了**（644-649 行）：&gpu { status="okay"; zap-shader { firmware-name="qcom/sm8450/a730_zap.mbn"; }; }; 若用 sm8450-huawei-p60.dts 重建 DTB，不必再加；如果当前 overlay 没有，就加：
  &gpu { status = "okay"; zap-shader { firmware-name = "qcom/sm8450/a730_zap.mbn"; }; };
  &gmu { status = "okay"; };
- 该 P60 DTS include 的是 sm8450.dtsi（6.18.58 mainline 没有 sm8475.dtsi）→ 默认 GPU OPP 是 **12 个 818000000..220000000 的 SM8450 表**（没 18 个那么多）。P60 是 SM8475、A730 标称 900MHz，之后可用 diting 0013 的 SM8475 OPP（13 档：900/862/815/765/710/645/580/515/439/364/324/285/220）。

### 2.2 Firmware 清单 / 来源

- drivers/gpu/drm/msm/adreno/a6xx_catalog.c 的 A730：ADRENO_FW_SQE "a730_sqe.fw"、ADRENO_FW_GMU "gmu_gen70000.bin"、.zapfw "a730_zap.mdt"（默认 fallback）。
- Board DTS 的 zap-shader firmware-name 覆盖默认：adreno_gpu.c 的 request_firmware_direct 用完整路径 qcom/sm8450/a730_zap.mbn。
- linux-firmware（GitLab kernel-firmware/linux-firmware，branch main）实际路径：
  - qcom/a730_sqe.fw 75924 B
  - qcom/gmu_gen70000.bin 57272 B
  - qcom/sm8450/a730_zap.mbn 12088 B（generic，SCM 现在拒）
  - 加入 commit **42e9d5a5994cf8178558cc2f8d9733e0dedddc0c**，2025-12-11 "qcom: Add firmwares for sm8450 GPU"。Debian/Ubuntu 的 firmware-qcom-soc 包也是 /usr/lib/firmware/... 同路径。
- 你已成功加载 GMU fw v4.0.7（gmu_gen70000.bin）；a730_sqe + gmu 的 Pong 版与 linux-firmware 字节一致（blob id 相同，见 §0.2）→ 那两份没问题。**a730_zap.mbn 要换成 Pong 文件**。若仍 -22，再找 P60/Huawei 自己的 zap。
- 我放到 staging 的 a730_zap_pong.mbn 和 TheMuppets vendor 原件一致；若替换后 -22 不变，优先确认 0.4 的第 3 条。

### 2.3 diting / Thor 的 GPU 成功 patch

- diting 6.17/7.2.10：GPU 工作（FD730 GL ES 3.2、Turnip Vulkan 1.4）。相关 patch：
  - 0013 arm64: dts: qcom: sm8475: Use the SM8475 GPU OPP table（13 档 900..220 + RPMh corner；加进 sm8475.dtsi）
  - 0014 … Enable the GPU：&gpu { status="okay"; zap-shader { firmware-name="qcom/sm8475/xiaomi/diting/a730_zap.mbn"; }; };
  - 0027 a6xx: Give the GMU 100 ms to come out of reset（原 10ms；SM8475 实测 12ms）
  - 0092 a6xx: Keep the A730 powered for 1 s after it ...（inactive_period=1000，避免 GMU OOB 无响应）
  - 0103 HFI IRQ 只清 CM3 fault bit；0104 boot 前 mask HFI interrupt；0107 force cold boot on hang recovery；0090 bounded fault coredump。
- Thor：patches/adreno-hfi-ack-timeout.patch；GPU Adreno730 也标 ✅。都不是可直接 6.18.58 apply 的整套，作为启动通过后稳定性参考。

---

## 3. Huawei THP / S3911 触摸

- **O: 现在能访问，v43 产物还在**：
  - O:\agent-tmp\p60_workspace\v43\p60thp_input.c 12,381 B，sha256 1b22dd7b817b94d17210a3acffe546d5d6b05869b6dbd52d44f559ba4a22c096
  - O:\agent-tmp\p60_workspace\v43\p60thp_input.ko 357,072 B，sha256 e40a79f52f80ca4233085920dec26ae67b1bc5f7700b421001e6b3bc53e95f4e
  - 同目录还有 Makefile.input、build_thp_input.sh、v43_thp_input1_load.txt 等。
  - 我已把 src+ko 复制到 **p60-doc-staging\ego_wiki_patches\night\p60thp_input.c / .ko**，防再次丢。
- **v41 vendor THP 全源码**仍在：O:\agent-tmp\p60_workspace\v41\thp_src\drivers\devkit\tpkit\hostprocessing\：huawei_thp_core.c 207,575 B、synaptics_thp.c 83,316 B、huawei_thp.h 37,692 B、huawei_thp_attr.c、huawei_thp_mt_wrapper.c、thread/ioctl 等全套；还有 drivers/huawei_platform/inputhub/default/thp_channel.c。就是 P60 vendor（新版）源码。没搜到字面 “S3911”（IC 名来自 identify 包 S3911-15.2.1），但是 v41/v43 的实现祖先。
- **ego 上 vendor 二进制也在**：/home/user/ohos/p60_vendor_dlkm.img → /lib/modules/thp.ko 557936 B、synaptics_thp.ko 85744 B（还 focaltech/goodix/novatek_thp）。它们没被 reboot 影响（ego 的镜像文件）。可只读 debugfs -R 'ls -l /lib/modules' …；或 debugfs -R 'dump /lib/modules/synaptics_thp.ko /tmp/x'（WSL 临时，不是 ego）。
- **公共 THP 源码**：GitHub **Supersonic/android_kernel_huawei_els**（P40 Pro 4.14.116 kernel，main）有 drivers/devkit/tpkit/hostprocessing/：
  - huawei_thp_core.c 166,741 B；synaptics_thp.c 58,506 B；huawei_thp.h 29,821 B；huawei_thp_attr.c 43,614；huawei_thp_mt_wrapper.c 52,674；huawei_thp_log.c、mt_wrapper.h 等。
  - https://github.com/Supersonic/android_kernel_huawei_els/tree/main/drivers/devkit/tpkit/hostprocessing
  - 有 MESSAGE_MARKER 0xa5、MESSAGE_HEADER_SIZE 4、3909 函数；没有字面 S3911（和 vendor 源类似）。协议家族一致，可作公共参考（4.14 的旧 Huawei 接口，不是 mainline）。
  - 另搜到 LineageOS/android_kernel_huawei_kirin970、Coconutat/...kirin970 等，太老（Kirin970）。
- 没有找到 Huawei P60 原厂 5.10/SM8475 的公开 kernel source。v41/v43 本机源码最贴近。
- 注意 O: 如果又挂掉，night 只备份了 v43 源/ko（v41 太大没备份）。

---

## 4. Camera / sensors / 其它（简略）

- Camera CAMSS：6.18.58 的 drivers/media/platform/qcom/camss 仍无 SM8450/Waipio 支持（之前 grep 无）；P60 DTS 无 camss/csiphy；diting BRINGUP 仍写 camera not started；Marble 的 camera work 只在 marble-7.2-unstable / 7.3。短期无可打新 patch。
- Sensors：P60 mainline DTS 里 &remoteproc_slpi 已 status="okay"，firmware-name qcom/sm8450/slpi.mbn；SLPI/SSC 基础在。这轮无新调研。
- USB/display 已验证（此前轮）。
- 6.17 的 .config 当前可能还有其它缺项（例如 QCOM_PMIC_GLINK 相关）；先按 §1.3 打开。

---

## 5. night 补丁/文件（p60-doc-staging/drivers/kernel/upstream-patches/night/）

- **0001-arm64-dts-qcom-sm8450-huawei-p60-add-sm8475-pmic-glink-compatible.patch**
  - 在 sm8450-huawei-p60.dts 的 pmic-glink compatible 里加 qcom,sm8475-pmic-glink 前缀。
  - 已在 6.18.58 上 git apply --check RC=0。
  - 这是 6.17 QCOM_BATTMGR_SM8475 variant 的开关；不做，6.17 battmgr 会 fall back SM8350。
- **a730_zap_pong.mbn**：Pong 签名 zap（§0）。
- **p60thp_input.c / .ko**：v43 备份。
- README.md。

未做：不动手机；没编译；没向 ego 写任何文件；C 盘只写了 staging 里的小文件（3 个产物 < 400KB）。

## 6. 推荐顺序（给夜里自动推进）

1. GPU：把 a730_zap_pong.mbn 放到指定固件路径重试；仍 -22 就找 P60/Huawei 自己的 zap；成功后处理 GPU OPP（diting 0013）/GMU timeout。
2. Battery：在 6.17 树开 CONFIG_TYPEC + CONFIG_QCOM_PMIC_GLINK + CONFIG_BATTERY_QCOM_BATTMGR；打 0001 DTS patch；重编；看 /sys/class/power_supply 与 dmesg。若无 power_supply，按 pmic_glink/pdr 日志定位。
3. Touch：从 staging night 取回 v43 src/ko 或 O: v41 全源码；重新加载/上机遵循先前的用户许可，不要自动上机。
4. Camera/sensors 暂缓。
