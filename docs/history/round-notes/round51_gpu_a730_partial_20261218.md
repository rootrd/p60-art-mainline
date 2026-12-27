# Round51 — GPU A730 bring-up progress: drivers bind, GMU loads, zap PAS auth fails -22 (2026-12-18 night)

After display/audio were stabilized, we started enabling the Adreno 730 GPU.

## What was done
- Downloaded from linux-firmware (pop-os mirror): qcom/a730_sqe.fw (75924 B, sha256 4f8b288f...), qcom/gmu_gen70000.bin (57272 B, sha256 b2d3f0e2...), qcom/sm8450/a730_zap.mbn (12088 B, sha256 e861acbe...).
- Put them on phone: /lib/firmware/qcom/a730_sqe.fw, /lib/firmware/qcom/gmu_gen70000.bin, /lib/firmware/qcom/a730_zap.mdt (copy of mbn, temporary), /lib/firmware/qcom/sm8450/a730_zap.mbn.
- Built `/root/p60gputry/p60gpuovl.ko` (dtbo 413 B; includes gpu@3d00000 status okay, gmu@3d6a000 status okay, and zap-shader firmware-name = "qcom/sm8450/a730_zap.mbn").
- Found missing clock/power driver: gpucc-sm8450.ko (built from WSL tree) was NOT in phone's p60drm modules. Copied to /lib/modules/.../extra/p60drm/gpucc-sm8450.ko; depmod -a. On next reboot udev auto-loaded it.
- Inserted `insmod /root/p60displaytry/p60gpuovl.ko` at top of /usr/local/sbin/p60-display-up.sh (so the overlay is loaded before deferred-probe timeout).

## Result after reboot
- after gpucc present: `3d90000.clock-controller -> sm8450-gpucc`, `3da0000.iommu -> arm-smmu`, `3d00000.gpu -> adreno` all bound. `3d6a000.gmu` driver symlink NONE (gmu handled by adreno).
- logs: `[drm] Loaded GMU firmware v4.0.7`, then repeated:
  - `adreno 3d00000.gpu: error -22 initializing firmware qcom/sm8450/a730_zap.mbn`
  - `msm_dpu ... gpu hw init failed: -22`
  - `a6xx_gmu_set_oob ... Timeout waiting for GMU OOB set GPU_SET: 0x0`
- Root (code): qcom_mdt_pas_init → `qcom_scm_pas_init_image()` returns -EINVAL (-22) at drivers/soc/qcom/mdt_loader.c:577. So the generic linux-firmware a730_zap.mbn is rejected by Huawei's SCM (signed zap / device auth differs).
- Display 120Hz & audio (VA DMIC) services remain active after the GPU overlay boots; no regression observed.

## Key new clue: vendor DTB firmware path
- `strings` on boot partition (sde13) shows vendor GPU DT node `qcom,adreno-730.1` zap-shader `firmware-name = "qcom/sm8475/nothing/pong/a730_zap.mbn"`.
- That's the Pong-derived path (P60 DT is Pong-derived). Need that file (probably signed for Nothing Phone 2/SM8475; may or may not pass P60 SCM).
- Searched phone /lib/firmware (not present), / filesystem (not present), sde6/sde11/sde13/sde24/sde17/sde25 blocks for 'zap' strings; only vendor DT path (sde13) and generic driver strings (sde24), no actual firmware file. sde6 mounted ro: image/verinfo only.

## How to undo / caution
- If GPU failure causes trouble, remove the insmod line from /usr/local/sbin/p60-display-up.sh and reboot. Display/audio unaffected in our tests.
