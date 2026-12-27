# Round52 — Battery / charging / USB power telemetry working (qcom pmic-glink + battmgr) — 2026-12-18 night

## Result
/sys/class/power_supply now has qcom-battmgr-bat / qcom-battmgr-usb / qcom-battmgr-wls with real data after boot:
- bat: status=Charging, capacity=38, voltage_now=3682983, current_now=726938 (positive, flipped by P60 patch), temp=140 (=14.0°C after /10)
- usb: voltage_now=5024000, current_now=397000, online=1
- wls: online=0, voltage_now=-5000, current_now=397000
No more invalid payload warnings after using the SM8450 property layout (see below).

## Build / config
- WSL .config had no QCOM_PMIC_GLINK/BATTERY_QCOM_BATTMGR and `# CONFIG_TYPEC is not set`.
- Did: scripts/config --module TYPEC → olddefconfig → scripts/config --module QCOM_PMIC_GLINK --module BATTERY_QCOM_BATTMGR → olddefconfig. Result: CONFIG_TYPEC=m, CONFIG_QCOM_PMIC_GLINK=m, CONFIG_BATTERY_QCOM_BATTMGR=m. Built modules (2m47s).
- Uploaded to /lib/modules/6.17.0-rc1-gc25f056e0c20-dirty/extra/p60drm/: typec.ko, aux-hpd-bridge.ko (from drivers/gpu/drm/bridge), pmic_glink.ko, qcom_battmgr.ko.
- Built `/root/p60powertry/p60powerovl.ko`: adds a minimal root node `pmic-glink { compatible = "qcom,sm8450-pmic-glink", "qcom,pmic-glink"; };` (no connector children needed by pmic_glink probe).
- Appended to /usr/local/sbin/p60-audio-up.sh (after audio bringup/mixer): insmod p60powerovl.ko → typec → aux-hpd-bridge → pmic_glink → qcom_battmgr. Ordering matters: power overlay must exist BEFORE pmic_glink module register, otherwise rpmsg qcom_pmic_glink_rpmsg fails ENODEV 'no pmic_glink device to attach to' and battery values stay empty.

## Important SM8475 variant experiment (do NOT use sm8475 compatible on P60)
- First trial used compatible "qcom,sm8475-pmic-glink",... → power_supply exists but every second: `driver failed to report charge_full property -110` + `invalid payload length for 0x12 request: 132`.
- Reason: 6.17 qcom_battmgr has QCOM_BATTMGR_SM8475 variant that assumes firmware inserts BATT_CONSTANT_CURRENT at 12 (property ids >=12 shifted +1). P60's battery firmware uses the normal SM8450/SM8350 property layout (0x12 = BATT_MODEL_NAME and payload 132 = strval).
- Fix: power overlay compatible is only `qcom,sm8450-pmic-glink`, `qcom,pmic-glink` (driver falls back to QCOM_BATTMGR_SM8350). Then values populate correctly: status Charging, capacity, voltage_now, usb online=1, temp=140.
- No need to apply Marble 0020/0026 patches on this 6.17 tree (it already has QCOM_BATTMGR_SM8475 code, but P60 doesn't use that variant).

## Current-sign patch for huawei,p60-art
- With SM8350 variant, charging current_now came out negative (-670175 while status Charging) = the known SM8475 firmware sign behavior from Marble 0026.
- Patched drivers/power/supply/qcom_battmgr.c BATT_CURR_NOW: if variant == QCOM_BATTMGR_SM8350 && of_machine_is_compatible("huawei,p60-art") → negate status.current_now. Rebuilt qcom_battmgr.ko and reuploaded.
- After reboot: current_now=726938 positive; status Charging; no warnings. Display/audio services remain active.

## Files / paths
- phone: /usr/local/sbin/p60-audio-up.sh (now also brings up battery after audio), /root/p60displaytry/p60powerovl.ko, extra/p60drm/{typec,aux-hpd-bridge,pmic_glink,qcom_battmgr}.ko
- WSL: /root/p60powertry, /root/linux-sm8450-liuqin/.config (TYPEC+PMIC_GLINK+BATTMGR enabled; note this .config also has DRM from earlier builds; p60_v35_running.config is the original v35).
- Reports: night_driver_research_20261218.md (subagent details), drivers/kernel/upstream-patches/night/a730_zap_pong.mbn.

## Notes on GPU (same night)
- Pong signed a730_zap.mbn (sha256 06bb4d55...) tried; still qcom_scm_pas_init_image -22 → not P60 TZ-signature. Need Huawei-signed zap from vendor partitions (not found on mounted sde6/sde11/vendor_dlkm). GPU driver path otherwise fully enabled (gpucc + iommu + adreno bound, GMU fw loads).
