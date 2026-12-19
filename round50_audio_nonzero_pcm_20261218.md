# Round50 — VA DMIC capture finally got NONZERO PCM (2026-12-18 late evening)

After the 120Hz display success and several reboots, audio state was rebuilt from scratch. **First verified nonzero microphone PCM in this record**: hw:0,2 S16_LE 48kHz 2ch, VA DMIC0 route.

## Successful fresh-boot audio sequence (`/root/p60audio-up.sh`, tested twice)
1. ADSP core (from /opt/p60adsp/modules): qcom_glink_smem → qcom_common → qcom_pil_info → qcom_sysmon → qcom_q6v5 → qcom_q6v5_pas; then `/opt/p60audio/qrtr-smd.ko` (must be before ADSP start); then p60adspovl.ko → remoteproc0 running + 8 rpmsg devices.
2. q6/ALSA 18 modules /opt/p60audio/modules in order: qcom_pdr_msg → pdr_interface → apr → q6core → snd-q6dsp-common → soundcore → snd → snd-timer → snd-pcm → snd-compress → snd-pcm-dmaengine → snd-soc-core → snd-q6apm → q6apm-dai → q6apm-lpass-dais → q6prm → q6prm-clocks → THEN qcom_pd_mapper.ko (needs servreg_* symbols from qcom_pdr_msg, so it fails with Unknown symbol if loaded too early).
3. after ~10 s: aprbus service:2:1 and 2:2, q6prm clock-controller.
4. VA: snd-soc-lpass-macro-common → snd-soc-lpass-va-macro → p60vaovl (enable node) → pinctrl-lpass-lpi → pinctrl-sm8450-lpass-lpi → p60vaovl2 → p60vaovl3 → p60vaovl4.
5. machine closure: soundwire-bus → snd-soc-qcom-common → snd-soc-qcom-sdw → snd-soc-sc8280xp → p60addphandle → patched p60cardovl110 → card0 SM8450HDK (controlC0, pcmC0D0p/1p/2c/3c).

## cardovl 110 binary patch (avoid the fatal unbind)
- p60cardovl.ko embedded DTB has sound-dai = <0x50002002 0x78> (120 = TX_CODEC_DMA_TX_3). Patched the 4-byte cell at file offset 0x2ae (0x166 FDT + 328) 0x78→0x6e (110 = VA_CODEC_DMA_TX_0), wrote `/opt/p60snd/p60cardovl110.ko` md5 56911ffb664cecd5026d34b2adcb971a. dtc confirms 0x6e.
- Unbind/rebind attempt with the old 120 card: `echo p60-snd > .../snd-sc8280xp/unbind` OK, p60card110 applied, but rebind failed: q6apm-dai trying to bind component ... already bound to card SM8450-HDK → -19. Do NOT unbind card; use p60cardovl110 from the start (reboot clears the state).
- Also tried p60varebind after vaovl2-4 (detached VA macro only), then bind returned EACCES; reboot to clear. On the successful fresh sequence we did NOT call p60varebind.

## Pinctrl
- After this fresh sequence, pinmux-pins show gpio6-9 UNCLAIMED (va_macro probed before pinctrl props appeared; driver didn't claim).
- Used pinctrl debugfs `pinmux-select` (no ownership): echo 'gpio6 dmic1_clk' > /sys/kernel/debug/pinctrl/3440000.pinctrl/pinmux-select ; gpio7 dmic1_data; gpio8 dmic2_clk; gpio9 dmic2_data. All rc 0. /sys/kernel/debug/gpio then shows gpio6-9 func0. (functions: dmic1_clk=0,gpio6; dmic1_data=1,gpio7; dmic2_clk=2,gpio8; dmic2_data=3,gpio9).

## Mixer route (ctypes libasound, no amixer present)
- snd_mixer_open/attach('hw:0')... enumerated 40 simple mixer elems.
- set playback switch all channels: `MultiMedia3 Mixer VA_CODEC_DMA_TX_0` =1; `VA_AIF1_CAP Mixer DEC0` =1.
- enum `VA DMIC MUX0` items [ZERO, DMIC0, DMIC1, ... DMIC7]; set_enum_item(ch0, 1)=DMIC0 (was ZERO).
- VA DEC0 MUX default 0 (VA_DMIC) not changed.

## Capture result (hw:0,2, S16_LE, RW_INTERLEAVED, 2ch,48000, latency 500000us)
- First test after setting route: 5×960 frames → TOTAL 4800, PEAK 5740, NONZERO 4703.
- 10×960 re-capture: saved `/root/p60_capture_success.raw` 38400 B (WAV copied to staging as p60_capture_success_20261218.wav): peak 14070 min -3408 (left channel), **right channel all zeros** (mono-in-2ch).
- Per 960-frame block RMS (left): 2329, 513, 378, 244, 178, 70, 1.7, 69, 76, 50 → start transient then persistent small noise/signal. mean74.7, rms770.8 overall. FFT dominated by <50Hz transient.
- Baseline: setting VA DMIC MUX0=0 (ZERO) then capture gave no frames at all (snd_pcm_readi returned error; script aborted); restored DMIC0 (1) → 4800 frames peak 8313 nonzero 4500. This supports the data comes from DMIC0 route.

## Files
- `/root/p60audio-up.sh` on phone (the sequence above, no mixer/pinmux).
- `/opt/p60snd/p60cardovl110.ko` (patched cardovl).
- staging: p60_capture_success_20261218.wav / .raw (38,400 B raw = 10×960 frames).

## Next
- [DONE - see below] Automate audio bring-up + pinmux + mixer via systemd service.
- Repeat capture to confirm persistent signal; optional louder-tap test.

## Auto-service + reboot verification (round50 second half)
- Installed `/usr/local/sbin/p60-audio-up.sh` (runs /root/p60audio-up.sh → debugfs pinmux-select gpio6-9 → python3 /usr/local/sbin/p60-audio-mix.py), `/usr/local/sbin/p60-audio-mix.py` (ctypes sets the 3 mixer controls), `/etc/systemd/system/p60-audio-up.service` (After/Requires p60-display-up.service, oneshot, enabled).
- Reboot test: BACK uptime 8.97; at +~30s both p60-display-up.service and p60-audio-up.service are **active**; `/proc/asound/cards` = `0 [SM8450HDK]`; dpms On, enabled; p60audio-up.log ends `p60-audio-mix: VA DMIC MUX0=DMIC0 rc 0 elems 40`.
- Immediately after that auto boot, ctypes capture hw:0,2: open0/set_params0/start0; 5×960 frames → 4800 frames peak 32767 nz 4768. Then 10×960 → 9600 frames peak 32767 nz 8659.
- Block statistics of the auto capture (left channel): block0 rms 5970 (startup DC transient, peak 32767 clipped), block1 511, block2 371, block3 276, block4 243, block5 76, block6 58, block7 2, block8 1, block9 65. So block0 clipping is the per-start transient; the sustained data is nonzero (~50-500 RMS) with changing peaks. Nonzero PCM is reproducible after reboot through the auto service.
- Extra evidence candidate: /root/p60_capture_auto.raw (9600 frames, 38400 B) copied to staging as p60_capture_auto_20261218.raw.
- **Bottom line: the record's old blocker (never any nonzero microphone PCM) is now cleared: nonzero VA DMIC0 PCM has been captured multiple times (five total streams: 4800/9600/4800/4800/9600 frames, all nonzero).**

