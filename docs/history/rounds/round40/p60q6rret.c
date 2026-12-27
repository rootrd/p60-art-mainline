// SPDX-License-Identifier: GPL-2.0-only
// p60q6rret: after a normal snd_pcm_start, call the same exported q6apm_read()
// twice, but SAVE and print its return value.  The stock q6apm_dai_prepare()
// discards this return, so a negative send result is otherwise invisible.
// This deliberately queues two additional capture read requests, nothing else.
#include <linux/module.h>
#include <linux/init.h>
#include <linux/kernel.h>
#include <linux/errno.h>
#include <linux/idr.h>
#include <linux/mutex.h>
#include <linux/stddef.h>
#include <linux/types.h>
#include <linux/delay.h>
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
static int serial = 0;
module_param(cardaddr, ulong, 0444);
module_param(serial, int, 0444);

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }

static void snap(struct q6apm_graph *g, int hw0, int dsp0)
{
	pr_info("p60q6rret[%d]: SNAP hw_ptr=%d dsp_buf=%d delta_hw=%d delta_dsp=%d start=%d mem_map_handle=%#x num_periods=%d\n",
		serial, atomic_read(&g->tx_data.hw_ptr), READ_ONCE(g->tx_data.dsp_buf),
		atomic_read(&g->tx_data.hw_ptr) - hw0, READ_ONCE(g->tx_data.dsp_buf) - dsp0,
		g->ar_graph->start_count, g->tx_data.mem_map_handle, READ_ONCE(g->tx_data.num_periods));
}

static int __init p60q6rret_init(void)
{
	struct snd_soc_card *card;
	struct snd_soc_pcm_runtime *srtd;
	struct q6apm_graph *g;
	struct p60_dai_rtd *prtd;
	struct snd_pcm_substream *ss;
	struct snd_pcm_runtime *rt;
	int hw0, dsp0, rc1, rc2;

	if (!cardaddr) { pr_err("p60q6rret[%d]: REFUSE cardaddr=0\n", serial); return -EINVAL; }
	card = (struct snd_soc_card *)cardaddr;
	if (!ptr_ok(card)) { pr_err("p60q6rret[%d]: REFUSE bad_card=%px\n", serial, card); return -ENODEV; }
	ss = NULL;
	list_for_each_entry(srtd, &card->rtd_list, list) {
		if (ptr_ok(srtd) && ptr_ok(srtd->pcm) && srtd->pcm->device == 2) {
			ss = srtd->pcm->streams[SNDRV_PCM_STREAM_CAPTURE].substream;
			while (ss && !ptr_ok(ss->runtime)) ss = ss->next;
			break;
		}
	}
	if (!ss || !ptr_ok(ss->runtime) || !ptr_ok(ss->runtime->private_data)) { pr_err("p60q6rret[%d]: REFUSE bad_substream ss=%px\n", serial, ss); return -ENODEV; }
	rt = ss->runtime;
	prtd = (struct p60_dai_rtd *)rt->private_data;
	g = prtd->graph;
	if (!ptr_ok(g) || !ptr_ok(g->ar_graph) || !ptr_ok(g->apm) || g->priv != prtd) { pr_err("p60q6rret[%d]: REFUSE bad_graph g=%px priv=%px\n", serial, g, g ? g->priv : NULL); return -ENODEV; }
	if (g->id != 2 || g->ar_graph->id != 2 || prtd->graph != g) { pr_err("p60q6rret[%d]: REFUSE mismatch gid=%u arid=%u\n", serial, g->id, g->ar_graph->id); return -EINVAL; }
	if (rt->channels != 2 || prtd->bits_per_sample != 16 || prtd->pcm_size < 6144 || prtd->pcm_size > 524288) { pr_err("p60q6rret[%d]: REFUSE format ch=%u bw=%u size=%u\n", serial, rt->channels, prtd->bits_per_sample, prtd->pcm_size); return -EINVAL; }
	if (rt->state != SNDRV_PCM_STATE_RUNNING || g->ar_graph->start_count < 1) { pr_err("p60q6rret[%d]: REFUSE_STATE rstate=%d start=%d\n", serial, rt->state, g->ar_graph->start_count); return -EBUSY; }
	hw0 = atomic_read(&g->tx_data.hw_ptr);
	dsp0 = READ_ONCE(g->tx_data.dsp_buf);
	pr_info("p60q6rret[%d]: PRE rstate=%d pstate=%d start=%d hw_ptr=%d dsp_buf=%d mem_map_handle=%#x num_periods=%d\n",
		serial, rt->state, (int)prtd->state, g->ar_graph->start_count, hw0, dsp0,
		g->tx_data.mem_map_handle, READ_ONCE(g->tx_data.num_periods));
	pr_info("p60q6rret[%d]: CALL1_BEGIN api=q6apm_read(g) (stock prepare ignores this return)\n", serial);
	rc1 = q6apm_read(g);
	pr_info("p60q6rret[%d]: CALL1_RETURN rc=%d\n", serial, rc1);
	snap(g, hw0, dsp0);
	msleep(500);
	pr_info("p60q6rret[%d]: AFTER1_500MS\n", serial);
	snap(g, hw0, dsp0);
	pr_info("p60q6rret[%d]: CALL2_BEGIN\n", serial);
	rc2 = q6apm_read(g);
	pr_info("p60q6rret[%d]: CALL2_RETURN rc=%d\n", serial, rc2);
	snap(g, hw0, dsp0);
	msleep(1000);
	pr_info("p60q6rret[%d]: AFTER2_1000MS\n", serial);
	snap(g, hw0, dsp0);
	pr_info("p60q6rret[%d]: DONE rstate=%d start=%d hw_ptr=%d dsp_buf=%d rc1=%d rc2=%d\n",
		serial, rt->state, g->ar_graph->start_count, atomic_read(&g->tx_data.hw_ptr),
		READ_ONCE(g->tx_data.dsp_buf), rc1, rc2);
	return 0;
}

static void __exit p60q6rret_exit(void)
{ pr_info("p60q6rret[%d]: EXIT\n", serial); }
module_init(p60q6rret_init); module_exit(p60q6rret_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 q6apm_read return-value probe after normal capture start");
