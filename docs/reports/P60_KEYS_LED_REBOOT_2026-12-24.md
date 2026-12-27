# P60 Art 夜间续推：电源/音量按键、PM8350C RGB LED、有序重启与剩余硬件盘点（2026-12-24 夜）

> 内核 `6.17.0-rc1-gc25f056e0c20-dirty #33` · 在 Phosh/12GB/454GB 基线上继续；用户休息期间远程完成，需人工/物理确认的项列在末尾。

## 1. 电源键与音量上键（输入设备已注册并开机自启）

### 根因

- 电源键：主线 `pmk8350.dtsi` 的 `pon_pwrkey` (`compatible="qcom,pmk8350-pwrkey"`, `KEY_POWER`) 默认 `status = "disabled"`，P60 DTS 未启用；同时 `CONFIG_POWER_RESET_QCOM_PON=m` 的 `qcom-pon` 未加载，所以 `pon@1300` 的 `devm_of_platform_populate()` 从未创建 pwrkey 子设备。
- 音量上键：vendor runtime FDT 根节点 `gpio_keys/vol_up` 使用 PM8350 (SID1) gpio6、active-low、KEY_VOLUMEUP；主线 P60 DTS 无此节点；`CONFIG_KEYBOARD_GPIO=y` 已内建。

### 实现

- `drivers/input/keys-led/p60keysovl.dts`（模块 `p60keysovl.ko`，md5 `97fd9a53...`）：
  - overlay 启用 `/soc@0/spmi@c400000/pmic@0/pon@1300/pwrkey` status=okay；
  - 在 PM8350 `gpio@8800` 下增加 `key_vol_up_default`（gpio6，input-enable，bias-pull-up，power-source 1）；
  - 根节点增加 `gpio_keys/vol_up`：`gpios=<&pm8350_gpios 6 GPIO_ACTIVE_LOW>`（当前 DTB phandle `0xdc`），`linux,code=KEY_VOLUMEUP(0x73)`，wakeup，debounce 15ms。
- 加载顺序很重要：先 `p60keysovl.ko` 应用 overlay（新增 gpio-keys 平台设备；pwrkey 只是 status 变更不会自动建平台设备），再 `qcom-pon.ko`（md5 `42d3c0a0...`）绑定 `pon@1300` 并在 probe 中 populate 出 pwrkey 平台设备 → `pm8941-pwrkey` 内建驱动注册输入设备。
- 已写入 `/usr/local/sbin/p60-display-up.sh`（源 `drm_full_up.sh`）开机自动加载；模块放在 `/root/p60displaytry/`。

### 验收（冷启动后）

```text
/proc/bus/input/devices:
  p60thp          event0
  gpio-keys       kbd event1   key cap 0x8000000000000  (bit 51 -> KEY_VOLUMEUP=115)
  pmic_pwrkey     kbd event2   key cap 0x10000000000000 (bit 52 -> KEY_POWER=116)
  SM8450-HDK Headset Jack kbd event3
/proc/modules: p60keysovl + qcom_pon 自动加载
```
**物理按下验证（用户 2026-12-24 实测）**：电源键 / 音量上键实体按下、Phosh 电源菜单、息屏按键唤醒、长按关机/重启 **全部正常**。后续 `systemctl poweroff` 可结合电源键开机继续验证。

## 2. PM8350C RGB LED（LPG）已出现并可控

- 硬件/主线：`pm8350c.dtsi` 已有 `pwm` (`qcom,pm8350c-pwm`, disabled) 与 `led-controller@ee00` (`qcom,pm8350c-flash-led`, disabled)；mainline `leds-qcom-lpg.c` 支持 `qcom,pm8350c-pwm`（4 通道 0xe800/0xe900/0xea00/0xeb00，TRILED 0xef00），驱动模块 `CONFIG_LEDS_QCOM_LPG=m` 原未加载，且依赖 `led-class-multicolor` 和 `qcom-pbs` 导出符号。
- 实现：
  - `p60ledovl.ko`（md5 `d7275b47...`）在 `pmic@2` 下新增 `p60-lpg` (`qcom,pm8350c-pwm`) 及 `multi-led`（color RGB=9；led@1/2/3 = red/green/blue）节点。
  - 由于 overlay 自动创建的 platform device 无 parent，导致 `dev_get_regmap(parent)` 返回 -ENXIO；`p60lpgfix.ko`（md5 `80eccb83...`）删除该顶层设备并用 `platform_device_register_full()` 以 SPMI `0-02` 设备为 parent 重新创建，驱动 probe 成功。
  - 依赖模块：`led-class-multicolor.ko`、`qcom-pbs.ko`、`leds-qcom-lpg.ko`；已全部放入 `/root/p60displaytry/` 并由 `drm_full_up.sh` 按序加载。
- 闪光/手电（PM8350C 4 通道）：`p60flash.ko`（md5 `63d4fe45...`，overlay 加 `p60-flash` 节点 + 以 SPMI 0-02 为 parent 重建设备）→ 加载 `leds-qcom-flash.ko`（md5 `d8bf7bfd...`，依赖 `led-class-flash.ko` md5 `07c3254f...`）；`/sys/class/leds/white:flash-0..3` 已注册，`brightness=0`、`flash_strobe=0`（未点亮）。均放入 `/root/p60displaytry/` 并由 `drm_full_up.sh` 按序加载。
- 验收：`/sys/class/leds/p60-rgb`（max_brightness=511，`multi_index=blue green red`）；`multi_intensity` 写入 `1 0 0` 与 `brightness` 写 1/0 均 rc=0 无错误，已关灯。**物理灯珠发光位置/颜色留明早确认**。

## 3. 有序 reboot / poweroff

- 先用 `p60failsafe.ko seconds=10` 验证内核 timer → `emergency_restart()` 路径正常（设备 10s 后重启、boot id 变化）。
- 随后带 `p60failsafe.ko seconds=45` 兜底测试 `systemctl reboot`：**连续两次成功**（首次 32s 返回、第二次 26s 返回，均未触发 failsafe；上一 boot journal 正常到达 `reboot.target - System Reboot`、`systemd-shutdown: Syncing filesystems.../Sending SIGTERM.../Journal stopped`）。此前“systemctl reboot 卡死”在当前 Phosh/panel v41/新模块配置下未复现，已从阻塞项降级。
- `systemctl poweroff` 未测试（会关机且需物理按键开机；留明早电源键验证后一起测；failsafe 兜底思路同上）。
- 仍建议保留 `sync; echo b > /proc/sysrq-trigger` 作为极端情况兜底。

## 4. 剩余硬件盘点（vendor FDT vs 主线）

| 硬件 | vendor FDT / 现状 | 主线驱动/阻塞 | 下一步 |
|---|---|---|---|
| 电源/音量键 | PMK8350 pwrkey + PM8350 gpio6 gpio_keys | ✅ 已用 overlay + qcom-pon 启用（输入设备已注册） | 明早物理按键/长按/息屏唤醒实测 |
| RGB LED | PM8350C LPG 3 通道 tri-led | ✅ 已用 LPG 驱动 + overlay + parent fix 出现 `/sys/class/leds/p60-rgb` | 明早看灯珠实际位置/颜色 |
| 振动马达 | vendor `aw869xx_haptic@5A` / `haptic_hv@5B` 在 `qupv3_se1_i2c` (`i2c@984000`)，reset gpio 0x2a(42)、irq gpio 0x62(98)；PM8350B `qcom,hv-haptics@f000` 标了 `qcom,haptics_not_onboard` | 主线无 AW869xx/AW8692x 驱动；i2c1 未启用；vendor 树无该开源驱动源码 | 需移植 AW869xx 驱动 + 使能 i2c1 + reset/irq pinctrl；物理振动验证放明早/下一阶段 |
| 闪光灯/手电筒 | PM8350C `led-controller@ee00` `qcom,pm8350c-flash-led`（4 通道 flash+torch） | ✅ 已通过外置模块启用：`led-class-flash.ko` + `leds-qcom-flash.ko` + `p60flash.ko`（overlay + SPMI parent fix）；`/sys/class/leds/white:flash-0..3` 已出现（brightness=0，flash_strobe=0，未点亮），已写入开机脚本 | 物理手电/闪光效果由用户按低亮度验证；避免强闪刺眼 |
| NFC | `nfc@28` `qcom,nq-pn547`（`nfc_chip_type=sn110u`，NXP SN110+ESE p61），位于 `qupv3_se9_i2c` (`i2c@a84000`)，int gpio 0x2e(46)、ven 0x22(34)、firm 0x2d(45) | 主线 `nxp-nci` 绑定 `nxp,nxp-nci-i2c` 且需固件/供电/时钟；i2c9 未启用 | 需写 DT overlay + 固件（NXP SN110）；可先用 i2c scan/NFC tag 验证明早后推进 |
| GNSS | vendor 仅 `gnss,chiptype=qcom_v2`，无独立 DT 节点 | 集成在 modem/SLPI 路径，主线无 P60 GNSS | 与 Modem 一起列为 blocked |
| 相机 | vendor CAMSS/CSIPHY (`qcom,csiphy-v2.1.3`) | 主线 6.17 CAMSS 无 SM8450/Waipio/P60 支持 | blocked/后续大工程 |
| Modem | vendor `remoteproc-mss@04080000` `qcom,cape-modem-pas` | 主线缺 cape modem/P60 固件与 IPA 适配 | blocked |
| SLPI proximity `near_far` | raw_adc 遮挡已通，`near_far` 仍 0 | TCS3718 vendor 阈值/校准未知；改阈值曾破坏 raw 输出已回滚 | 保持现状，后续按 vendor 校准资料推进 |

## 5. Plyra Mobile 前置检查

- 仓库已浅克隆 `O:\agent-tmp\plyra-mobile`（~50MB）。
- **Vulkan 已验证可用**：安装 `mesa-vulkan-drivers 25.2.8-0ubuntu0.24.04.5` + `vulkan-tools` 后，`vulkaninfo --summary` 识别到 **GPU0: Turnip Adreno (TM) 730，Vulkan API 1.4.318，driverVersion 25.2.8，DRIVER_ID_MESA_TURNIP**（`/usr/share/vulkan/icd.d/freedreno_icd.json` 生效；证据 `system/legacy-ubuntu/full-linux/evidence_vulkan_turnip_20261224.txt`）。
- 其余启动前需要：Godot 4.8 ARM64 包放 O:/data（不写 C:）、AetherLang 0.3.2/`aethc`（量子壁纸）、Rust/Smithay/OpenSSL（`--linux-apps`/`--pin`）。按用户要求等剩余硬件/稳定性项完成后再开始，不替换当前 Phosh 基线。

## 6. 归档与验证命令

- 仓库：`drivers/input/keys-led/`（overlay 源/dtb、模块、build 脚本、证据）、`system/legacy-ubuntu/full-linux/drm_full_up.sh`（已含按键/LED 自动加载）
- 关键 md5：`p60keysovl.ko 97fd9a53...`、`qcom-pon.ko 42d3c0a0...`、`p60ledovl.ko d7275b47...`、`p60lpgfix.ko 80eccb83...`、`leds-qcom-lpg.ko 70e65616...`、`qcom-pbs.ko 98ce038c...`、`led-class-multicolor.ko 38a1d2b6...`
- 设备落点：`/root/p60displaytry/{p60keysovl,qcom-pon,p60ledovl,p60lpgfix,leds-qcom-lpg,qcom-pbs,led-class-multicolor}.ko` + `drm_full_up.sh` → `/usr/local/sbin/p60-display-up.sh`
- 证据：`drivers/input/keys-led/evidence_keys_led_reboot_20261224.txt`

## 7. 明早 / 后续人工或物理确认

1. ✅ 实测电源键/音量上键（输入事件、Phosh 电源菜单、息屏按键唤醒、长按关机/重启）——用户确认全部正常。
2. 确认 RGB LED 物理位置/颜色（`/sys/class/leds/p60-rgb` 设低亮度颜色）。
3. 测试 `systemctl poweroff`（电源键开机已验证可用）。
4. 低亮度测试手电/闪光（`/sys/class/leds/white:flash-0..3`，避免强闪）；并确认冷启动后自动出现（脚本已加入加载顺序，待下次重启验证）。
4. 触摸唤醒 60s 息屏体验（`p60-screen-idle.service`，已实测自动关屏与 `SetActive(false)` 唤醒链路）。
5. 背光实际亮度手感、Phosh 亮度和屏幕关断效果。
6. 其余硬件项按上表顺序推进（振动/闪光灯/NFC 可做；GNSS/相机/Modem blocked）。
