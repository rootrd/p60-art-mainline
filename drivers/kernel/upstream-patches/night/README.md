# night/ — 2026-12-18 夜间驱动调研产物

说明见上级 ../night_driver_research_20261218.md。

- 0001-arm64-dts-qcom-sm8450-huawei-p60-add-sm8475-pmic-glink-compatible.patch
  在 6.18.58 主树 sm8450-huawei-p60.dts 的 pmic-glink compatible 前补 qcom,sm8475-pmic-glink。
  已只读 git apply --check RC=0。6.17 树要命中 QCOM_BATTMGR_SM8475 / Marble 0020 的 SM8475 gate 也必须加它。
- a730_zap_pong.mbn
  来源：TheMuppets/proprietary_vendor_nothing_Pong (branch lineage-23.2, commit 1dc6e7ff...)
  proprietary/vendor/firmware/a730_zap.mbn；size 12088；sha256 06bb4d55936aebb2153d0b072cdc48c0248f2d5974b83edaa84e103ba258b2b5。
  blob sha1 cda046d64a0f8518a4c5ab6b4b80447545e700c8。
  可放在 /lib/firmware/qcom/sm8450/a730_zap.mbn（覆盖 linux-firmware 通用件）或 /lib/firmware/qcom/sm8475/nothing/pong/a730_zap.mbn 并改 DTS firmware-name。
- p60thp_input.c / p60thp_input.ko
  O:\agent-tmp\p60_workspace\v43 的 v43 产物副本（防止 O: 再不可用）。
  sha256: c=1b22dd7b817b94d17210a3acffe546d5d6b05869b6dbd52d44f559ba4a22c096; ko=e40a79f52f80ca4233085920dec26ae67b1bc5f7700b421001e6b3bc53e95f4e

未上机、未编译；全部只读调研。
