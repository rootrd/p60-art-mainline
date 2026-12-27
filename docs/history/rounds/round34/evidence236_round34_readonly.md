# Round 34 — read-only phone baseline and two residual clock-path checks

Host date: 2026-12-18 (Asia/Shanghai). Phone clock at the read-only baseline: 2026-04-28T03:38:28Z, uptime 28174.21 s. No new PCM capture, module load, build, or hardware write was made in round 34. The latest actual capture remains round51. There has never been a nonzero microphone sample; the goal stays active/incomplete.

## Phone read-only baseline (SSH, no service or stream change)
- Same boot as round51: `b9e76b46-0a9f-4f82-8698-b1bd463b11e0`; recorded uname `Linux 6.17.0-rc1-gc25f056e0c20-dirty`; tainted `4740`.
- `remoteproc0/state = running`; PCM2 and PCM3 `closed`; no own `p60q6…` diagnostic module loaded. dmesg tail still shows round51 `p60q6sa` result/EXIT (`graph=ffff00007f30c3c0`). Warning scan found only the previously known old entries at uptimes 11817, 12468, 13064 and 20079.
- Read-only `/sys/kernel/debug/clk/clk_summary`: `LPASS_HW_DCODEC` enable/prepare 1/1 and `LPASS_HW_MACRO` 1/1; `fsgen` 0/0 at 19200000; `LPASS_CLK_ID_TX_CORE_MCLK` 1/1 at 19200000, consumer `33f0000.codec` / `mclk`; `LPASS_CLK_ID_VA_CORE_MCLK` 0/0 at 19200000 with `deviceless no_connection_id`; `LPASS_CLK_ID_VA_CORE_2X_MCLK` 0/0; `LPASS_CLK_ID_TX_CORE_NPL_MCLK` 0/0. These are host CCF counts after stream close, not a claim about DSP-internal state.

## A. GFMUX whole-word write: the sibling-bit clobber hypothesis is not supported by the saved values
`drivers/clk/qcom/lpass-gfm-sm8250.c:38–61` implements the normal parent setter as a read-modify-write of `mux_mask`; for this VA mux the mask is `BIT(0)` (`:69–71`). A raw whole-word write was therefore a theoretical way to clear unrelated bits. However the full preserved round41 dmesg scan shows the actual values:

- `round41/v49_round41_dmesg_scan.txt:116`: round31 begin, mux PRE `0x00000000` (armed=0).
- `:119`: later round31 armed=1 begin, mux PRE `0x00000000`; `:122` enable rc=0, MUX AFTER `0x00000000`.
- `:133`: EXIT_PRE held=1, MUX `0x00000000`; `:134`: after disable, `0x00000000`.
- `:136`: round32 raw mux begin, MUX_PRE `0x00000000`; `:140`: wrote `0x00000001`, readback `0x00000001`; `:152`: restore 0, readback `0x00000000`; `:153`: after clock toggle, `0x00000000`.

With only bit 0 used, those raw values 0→1→0 are the same register values the RMW code would produce starting from zero. Thus the logs do not support a claim that the raw writes cleared any sibling bits. This excludes that specific clobber mechanism only: it does not prove the temporary clock switch was harmless, nor establish what caused capture to stop producing completions. Do not retry clock or GFMUX writes.

## B. Q6PRM release acknowledgement: a real observation gap, but no observed failure in the saved full log
`sound/soc/qcom/qdsp6/q6dsp-lpass-clocks.c:36–61`: prepare returns the result of `lpass_set_clk(..., clk->rate)`, while unprepare calls `lpass_set_clk(..., 0)` from a `void` callback and discards its return. In `q6prm.c:112–190`, nonzero frequency sends request opcode `0x0100100F`; zero frequency sends release `0x01001010`, expecting response `0x02001002` / `0x02001003` respectively (q6prm.c:27–30). `prm_callback` at `:193–213` records the received opcode/status and wakes the waiter.
`audioreach.c:591–634` (`audioreach_send_cmd_sync`) resets result, sends, then waits up to 5 s. A timeout emits `dev_err(... "CMD timeout ...")`; a positive `result->status` emits `dev_err(... "DSP returned error...")` and returns `-EINVAL`. The round41 scan is a full `dmesg` from 13377.307852 onward and covers the round31 clock events at 17108–17175. Its only q6prm/related lines are at 116, 119, 137 and a module list at 326; it contains neither diagnostic. The later q6s4/q6s6 DSP errors at about 25550/26034 are unrelated and after these events. Therefore the normal timeout and positive-DSP-error release paths can be ruled out for this logged round31 release; an early negative send result bypasses those `dev_err` lines, and the formal CCF unprepare result is still not stored. This is a source-level observability gap only, not evidence of an outstanding clock vote, release failure, or root cause. No new safe phone test follows from it.

## Bottom line
Round 34 added only read-only evidence and log/source cross-checks. It ruled out one concrete GFMUX clobber mechanism and documented the Q6PRM return-value blind spot without converting it into a failure claim. No new source-supported executable variable was established; no old PCM/clock/PM/regulator experiment was repeated, no core driver edited/reloaded, and O: was not accessed. Goal active/incomplete.
