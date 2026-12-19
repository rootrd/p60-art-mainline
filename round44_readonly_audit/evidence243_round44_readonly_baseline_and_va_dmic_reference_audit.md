# Round44 read-only phone baseline + VA DMIC reference audit (evidence 243)

Recorded: 2026-12-18T08:16:40.1893671+08:00 (host). Phone clock seen: 2026-04-28T04:43:27Z.
Scope: one bounded read-only SSH session from WSL p60build (no PCM open/capture, no module load/unload, no build, no hardware write); plus host-side reading of the existing DTS and public mailing-list messages. No access to O:.

## 1. Phone baseline (same boot, no new warnings)
- PHONE_UTC=2026-04-28T04:43:27Z, UPTIME_S=32073.37 (round40 30610.73 -> +1462.64 s), boot_id b9e76b46-0a9f-4f82-8698-b1bd463b11e0, uname 6.17.0-rc1-gc25f056e0c20-dirty, tainted 4740.
- remoteproc0=running, rpmsg devices=8, CARD0_ID=SM8450HDK, pcm2c=closed, pcm3c=closed, P60Q6=0 (no self-built q6 diagnostics), 29 old p60 modules still loaded, q6apm_lpass_dais/q6apm_dai/snd_q6apm/snd_soc_core/snd_pcm/snd_q6dsp_common/apr loaded.
- dmesg warning-pattern count 22 (same old set), tail is still round51 p60q6sa lines (uptime 26450.001069..26450.012234). codec runtime_status: 33f0000.codec=suspended; 31e0000/3200000/3220000/3240000 codec = unsupported.
- The last actual PCM capture remains round51 (03:09:43Z, uptime 26449.72); no PCM action in this round. Still never any nonzero microphone PCM; goal active/incomplete.

## 2. Live VA DMIC DT/pinctrl state (new readback)
- pinctrl 3440000.pinctrl pinmux-pins: pin6/gpio6 -> 33f0000.codec function dmic1_clk; pin7/gpio7 -> dmic1_data; pin8/gpio8 -> dmic2_clk; pin9/gpio9 -> dmic2_data (all group names match).
- pinconf-pins for pins 6-9 prints an empty config (no readable conf) and there is no pinconf-config file in this driver's debugfs. So this read does NOT prove that drive-strength=8 / output-high from the dmic01_default/dmic23_default state was applied; it also is not a new defect (the same code was already in the previously-read states). Do not state the pinconf was verified.
- Live DT at /soc@0/codec@33f0000: pinctrl-names="default"; pinctrl-0 phandles 0x50001145 and 0x50001146 (two states); qcom,dmic-sample-rate = 0x000927c0 = 600000; vdd-micb-supply exists.
- These match the P60 vendor-derived values recorded earlier (gpio6-9, 600000). Upstream sm8450-hdk.dts uses the identical dmic01_default/dmic23_default states (same gpio6-9 functions, plus drive-strength 8 and output-high) with vdd-micb-supply vreg_s10b_1p8 and qcom,dmic-sample-rate 600000; Xiaomi cupid uses the same 600000 and supply. So no missing DT property was found in this read.

## 3. Reference comparison (host-side, public source only)
- Upstream sm8450-hdk.dts and sm8450-xiaomi-cupid.dts 'VA Capture' links name q6apmbedai TX_CODEC_DMA_TX_3 (120), copy-pasted from the WCD capture link. Those are not evidence that 120 is the VA DMIC DMA: qrb4210-rb2's verified VA capture patch and the X1E80100 (Lenovo Yoga Slim 7x) DMIC report use VA_CODEC_DMA_TX_0 (110). Our p60card110 choice of 110 is consistent with the verified VA examples. No change.
- qrb4210-rb2 patch 13/14 (Alexey Klimov, 2024-12-12) gives verified commands: MultiMedia3 Mixer VA_CODEC_DMA_TX_0=1; VA_AIF1_CAP Mixer DEC0=1; VA_DEC0 Volume 110; VA DMIC MUX0 2; arecord -D hw:0,2 -f S16_LE -c 2 -r 48000 -d 5. The topology/route shape matches ours. Their enum numbering/volume scale is not ours: our VA_DEC0 Volume raw 84 is the 0.00 dB point of the -84..40 dB, 1 dB-step TLV (SOC_SINGLE_S8_TLV in lpass-va-macro.c:1302), and our VA DMIC MUX0 index 1 is DMIC0. Thus Volume 110 is not a known missing setting.
- A public x1p42100 (Acer) report shows digital-zero DMIC capture with missing pinctrl/supply/qcom,dmic-sample-rate. Our live DT already has those three. Reference only, not P60 firmware evidence.
- The 2019/2021 VA macro unmute-all-decimators fix is not a new lead: local va_macro_digital_mute() loops over active_ch_mask and has .mute_stream with no .no_capture_mute (already audited evidence240). No new source-backed hardware variable found.

## 4. Conclusion / boundary
No new source-backed and safe phone action. Did not repeat PCM/flush/start/clock/PM/regulator/DMIC tests, did not guess APM params. Root cause of the post-round32 no-completion stall is still unknown. Last actual capture remains round51; never any nonzero microphone PCM; goal active/incomplete. Temp files: WSL /tmp/p60_probe.py (prior session leftover) removed; /tmp/.p60ask removed after each SSH call; /tmp/p60_readonly44.py and /tmp/p60_ro44b.py removed after each run.
