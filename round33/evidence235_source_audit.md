# Round 33 — October q6apm patch applicability audit (read-only)

Date: 2026-12-18 (host). Phone last hardware snapshot remains round51 (2026-04-28T03:09:43Z, uptime 26449.72 s, boot b9e76b46-0a9f-4f82-8698-b1bd463b11e0, kernel #18, taint4740).
No phone access, module load, build, or hardware write was made in round 33. Local source was inspected in WSL /root/linux-sm8450-liuqin at HEAD c25f056e0c20e7a9fd0632598909568005fdfc56 (matches live uname). No nonzero microphone PCM has ever been captured.

## Sources checked
- v1 1/3: https://lkml.iu.edu/hypermail/linux/kernel/2610.2/08165.html
- v2 1/3: https://lkml.iu.edu/hypermail/linux/kernel/2610.2/12518.html
- v2 2/3: https://lkml.iu.edu/hypermail/linux/kernel/2610.2/12520.html
- stale channel-map report: https://lkml.iu.edu/hypermail/linux/kernel/2610.3/08806.html
- failed data receipts RFC 4/4: https://lkml.iu.edu/hypermail/linux/kernel/2610.1/01926.html (explicitly not hardware-tested)

## A. Early-mapping unmap corrections do not apply to the legacy path
Local struct audioreach_graph_info (audioreach.h:732-741) has id, num_sub_graphs, sg_list, src/dst module-instance/port IDs only: no mem_map_handle or pos_buf_mem_map_handle. Local q6apm apm_callback (q6apm.c:830-873) handles APM_CMD_RSP_GET_SPF_STATE and a small GPR_BASIC_RSP_RESULT allowlist (GRAPH_START/OPEN/PREPARE/CLOSE/FLUSH/STOP/SET_CFG); it has no APM_CMD_SHARED_MEM_UNMAP_REGIONS case. Local git object lookup also reports no 8ea6e25c8536, 7c1ac23b178a or c663014e452d objects.

Local shared-memory unmap is per-graph: q6apm_unmap_memory_regions (q6apm.c:295-324) sends APM_CMD_SHARED_MEM_UNMAP_REGIONS with token=dir through audioreach_graph_send_cmd_sync, whose response is handled in graph_callback (q6apm.c:618-629). That branch already keys off result->opcode (line 621), not hdr->opcode, so the v1 wrong-opcode 5-second timeout does not apply here.

However graph_callback sets graph->result.status = 0 unconditionally for UNMAP (line 622) and clears the handle without checking result->status (623-626). audioreach_send_cmd_sync (audioreach.c:614-628) therefore cannot detect a positive DSP UNMAP error. This is a latent error-reporting blind spot in the old local path, not proof any UNMAP failed, and not established as a cause of zero microphone data. No new command or write was attempted for it.

## B. Stale channel map fix depends on code that is absent locally
Local qdsp6 has no active_channel_maps symbol and no c663014e452d commit object. q6dma_set_channel_map only fills the requested first entries; the patch relies on active-mask derivation from nonzero channel_map entries to turn stale wider entries into the reported DSP start error (status 0x1001002 / -EINVAL). That mechanism is not present here. Current starts succeed with status0. Saved logs contain no 4-channel capture history; this is not a claim about unrecorded DSP state. No channel-map change is justified.

## C. Ignored RD_DONE status: a real local source risk, not an established cause
q6apm graph_callback (q6apm.c:591-612) indexes tx_data.buf[hdr->token] and updates atomic hw_ptr before address validation, stores rd_done->status in graph->result.status (604-605), then calls graph->cb unconditionally when the address matches (606-607). It does not reject nonzero status or validate payload size/handle/token as the RFC proposes. The ALSA event_handler in q6apm-dai.c:123-145 has cases for DATA_WRITE_DONE and DATA_READ_DONE only; for READ_DONE it calls snd_pcm_period_elapsed and, while RUNNING, calls q6apm_read again. It never inspects graph->result.status. Thus a nonzero-status RD completion would be treated like a normal period, matching the condition described by the October RFC.

Historical round29 logs did record completions (including a hardware-pointer advance), but no diagnostic saved graph->result.status for those receipts; later diagnostics report only grstat=0 from the last map response after the graph stopped producing completions. The RFC is not a fix for "no completion at all", is explicitly not hardware-tested, and has not been applied. Nothing in this observation proves the old zero-frame completions carried an error status. With no current RD receipt, there is no immediate test that can turn this into evidence; do not edit/reload core q6apm, blindly retry capture, or send guessed parameters on this basis.

## Bottom line
None of the three checked October patch classes authorizes a change or new phone action in round 33. The only newly stated code gap is the unobserved RD_DONE.status field; it is a source-grounded diagnostic question, not a proven root cause and not a successful capture. Goal remains active/incomplete. Last phone state remains round51; O: remains off-limits.