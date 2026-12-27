// SPDX-License-Identifier: GPL-2.0-only
// p60q6buf: inspect an active q6apm capture runtime DMA buffer WITHOUT changing
// hardware state. mode=0 read-only scan. mode=1, while PREPARED/start_count=0,
// fills only the host-side capture destination with the 0xA5 canary.
#include <linux/module.h>
#include <linux/init.h>
#include <linux/kernel.h>
#include <linux/errno.h>
#include <linux/idr.h>
#include <linux/mutex.h>
#include <linux/stddef.h>
#include <linux/types.h>
#include <sound/soc.h>
#include <sound/pcm.h>
#include "q6apm.h"

enum p60_stream_state { P60_IDLE=0, P60_STOPPED, P60_RUNNING, P60_PREPARED };
struct p60_dai_rtd {
	struct snd_pcm_substream *substream;
	struct snd_compr_stream *cstream;
	struct snd_codec codec;
	struct snd_compr_params codec_param;
	struct snd_dma_buffer dma_buffer;
	phys_addr_t phys;
	unsigned int pcm_size, pcm_count, periods, bytes_sent, bytes_received, copied_total;
	uint16_t bits_per_sample;
	snd_pcm_uframes_t queue_ptr;
	bool next_track;
	enum p60_stream_state state;
	struct q6apm_graph *graph;
};

static unsigned long cardaddr;
static int mode = 0;
static int serial = 0;
module_param(cardaddr, ulong, 0444);
module_param(mode, int, 0444);
module_param(serial, int, 0444);

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }
static u16 rd16(const u8 *p) { return (u16)p[0] | ((u16)p[1] << 8); }

static int __init p60q6buf_init(void)
{
	struct snd_soc_card *card;
	struct snd_soc_pcm_runtime *srtd;
	struct q6apm_graph *g;
	struct p60_dai_rtd *prtd;
	struct snd_pcm_substream *ss;
	struct snd_pcm_runtime *rt;
	unsigned int len, i, nzero=0, na5=0, nnz16=0, peak=0, firstnz=0, firstdiff=0;
	u64 sumsq=0;
	int hw, dspbuf, nper;

	if (!cardaddr) { pr_err("p60q6buf[%d]: REFUSE cardaddr=0\n", serial); return -EINVAL; }
	card = (struct snd_soc_card *)cardaddr;
	if (!ptr_ok(card)) { pr_err("p60q6buf[%d]: REFUSE bad_card=%px\n", serial, card); return -ENODEV; }
	ss = NULL;
	list_for_each_entry(srtd, &card->rtd_list, list) {
		if (ptr_ok(srtd) && ptr_ok(srtd->pcm) && srtd->pcm->device == 2) {
			ss = srtd->pcm->streams[SNDRV_PCM_STREAM_CAPTURE].substream;
			while (ss && !ptr_ok(ss->runtime)) ss = ss->next;
			break;
		}
	}
	if (!ss || !ptr_ok(ss->runtime) || !ptr_ok(ss->runtime->private_data)) { pr_err("p60q6buf[%d]: REFUSE bad_substream ss=%px\n", serial, ss); return -ENODEV; }
	rt = ss->runtime;
	prtd = (struct p60_dai_rtd *)rt->private_data;
	g = prtd->graph;
	if (!ptr_ok(g) || !ptr_ok(g->ar_graph) || !ptr_ok(g->apm) || g->priv != prtd) { pr_err("p60q6buf[%d]: REFUSE bad_graph g=%px priv=%px ar_graph=%px apm=%px prtd=%px\n", serial, g, g ? g->priv : NULL, g ? g->ar_graph : NULL, g ? g->apm : NULL, prtd); return -ENODEV; }
	len = prtd->pcm_size;
	if (!ptr_ok(rt->dma_area) || len < 6144 || len > 524288 || len > rt->dma_bytes) {
		pr_err("p60q6buf[%d]: REFUSE bounds area=%px len=%u dma_bytes=%zu\n", serial, rt->dma_area, len, rt->dma_bytes);
		return -EINVAL;
	}
	if (g->id != 2 || g->ar_graph->id != 2 || prtd->graph != g) {
		pr_err("p60q6buf[%d]: REFUSE mismatch gid=%u arid=%u graph=%px prtdgraph=%px\n", serial, g->id, g->ar_graph->id, g, prtd->graph);
		return -EINVAL;
	}
	if (rt->channels != 2 || prtd->bits_per_sample != 16) {
		pr_err("p60q6buf[%d]: REFUSE format ch=%u bw=%u\n", serial, rt->channels, prtd->bits_per_sample);
		return -EINVAL;
	}
	pr_info("p60q6buf[%d]: STATE mode=%d g=%px priv=%px ss=%px rt=%px rstate=%d pstate=%d start=%d pcm_size=%u pcm_count=%u periods=%u rt.dma_bytes=%zu rt.buffer=%lu rt.period=%lu rt.periods=%u area=%px dma_addr=%pad\n",
		serial, mode, g, prtd, ss, rt, rt->state, (int)prtd->state, g->ar_graph->start_count,
		prtd->pcm_size, prtd->pcm_count, prtd->periods, rt->dma_bytes, (unsigned long)rt->buffer_size,
		(unsigned long)rt->period_size, rt->periods, rt->dma_area, &rt->dma_addr);

	if (mode == 1) {
		if (rt->state != SNDRV_PCM_STATE_PREPARED || g->ar_graph->start_count != 0) {
			pr_err("p60q6buf[%d]: REFUSE_CANARY_NOT_FRESHLY_PREPARED\n", serial);
			return -EBUSY;
		}
		memset(rt->dma_area, 0xA5, len);
		wmb();
		for (i=0; i<len; i++) if (((const u8 *)rt->dma_area)[i] != 0xA5) na5++;
		pr_info("p60q6buf[%d]: CANARY_FILL len=%u not_a5=%u\n", serial, len, na5);
		return 0;
	}

	hw = atomic_read(&g->tx_data.hw_ptr);
	dspbuf = READ_ONCE(g->tx_data.dsp_buf);
	nper = READ_ONCE(g->tx_data.num_periods);
	for (i=0; i<len; i++) {
		const u8 *p = (const u8 *)rt->dma_area + i;
		if (*p == 0) nzero++;
		if (*p == 0xA5) na5++;
		if (i & 1) { u16 v = rd16(p-1); int s; if (v) { nnz16++; if (!firstnz) firstnz=i-1; } s=(int)(s16)v; if (s<0) s=-s; if (s>peak) peak=s; }
	}
	for (i=0; i<len && i<64; i++) { if (((const u8 *)rt->dma_area)[i] != 0xA5) { firstdiff=i; break; } }
	for (i=0; i<len; i+=2) { s16 v=(s16)rd16((const u8 *)rt->dma_area+i); sumsq += (s64)v*v; }
	pr_info("p60q6buf[%d]: SCAN rstate=%d start=%d hw_ptr=%d dsp_buf=%d num_periods=%d mem_map_handle=%#x\n",
		serial, rt->state, g->ar_graph->start_count, hw, dspbuf, nper, g->tx_data.mem_map_handle);
	pr_info("p60q6buf[%d]: RAW len=%u zero_bytes=%u a5_bytes=%u nonzero_s16=%u first_nz_byte=%u first_non_a5=%u peak_abs=%u sumsq=%llu\n",
		serial, len, nzero, na5, nnz16, firstnz, firstdiff, peak, (unsigned long long)sumsq);
	for (i=0; i<3 && i<(unsigned int)nper; i++) {
		struct audio_buffer *b = &g->tx_data.buf[i];
		pr_info("p60q6buf[%d]: PERIOD %u phys=%pad size=%u host_va=%px\n", serial, i, &b->phys, b->size, (const u8 *)rt->dma_area + i*b->size);
	}
	pr_info("p60q6buf[%d]: HEAD64 %*phN\n", serial, 32, rt->dma_area);
	return 0;
}

static void __exit p60q6buf_exit(void)
{ pr_info("p60q6buf[%d]: EXIT\n", serial); }
module_init(p60q6buf_init); module_exit(p60q6buf_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 read-only q6apm capture DMA-buffer content probe and pre-start canary");