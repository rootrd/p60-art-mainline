// SPDX-License-Identifier: GPL-2.0-only
// p60q6sr: one bounded APM_CMD_GRAPH_FLUSH on the live capture graph, then
// exactly two refill q6apm_read() requests only if the DSP acknowledged it.
#include <linux/module.h>
#include <linux/init.h>
#include <linux/err.h>
#include <linux/types.h>
#include <linux/mutex.h>
#include <linux/slab.h>
#include <sound/soc.h>
#include <sound/pcm.h>
#include <sound/pcm_params.h>
#include "q6apm.h"

static unsigned long gapm, cardaddr;
module_param(gapm, ulong, 0444);
module_param(cardaddr, ulong, 0444);

/* Prefix of q6apm_dai_rtd up to graph; copied from q6apm-dai.c. */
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

static struct snd_pcm_substream *the_ss;
static struct q6apm_graph *the_graph;
static struct p60_dai_rtd *the_prtd;

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }

static int __init p60q6sr_init(void)
{
	struct snd_soc_card *card=(struct snd_soc_card *)cardaddr;
	struct snd_soc_pcm_runtime *rtd;
	struct snd_pcm_substream *ss;
	struct snd_pcm_runtime *rt;
	int rc;
	if (!gapm || !cardaddr) return -EINVAL;
	if (!ptr_ok(card)) return -EINVAL;
	list_for_each_entry(rtd, &card->rtd_list, list) {
		if (ptr_ok(rtd) && ptr_ok(rtd->pcm) && rtd->pcm->device == 2) {
			ss=rtd->pcm->streams[SNDRV_PCM_STREAM_CAPTURE].substream;
			while (ss) { if (ptr_ok(ss->runtime)) { the_ss=ss; break; } ss=ss->next; }
			break;
		}
	}
	if (!the_ss || !ptr_ok(the_ss->runtime)) { pr_err("p60q6sr: no active capture runtime\n"); return -ENODEV; }
	rt=the_ss->runtime;
	if (!ptr_ok(rt->private_data)) { pr_err("p60q6sr: null private data\n"); return -ENODEV; }
	the_prtd=(struct p60_dai_rtd *)rt->private_data;
	the_graph=the_prtd->graph;
	if (!ptr_ok(the_graph) || !ptr_ok(the_graph->ar_graph)) { pr_err("p60q6sr: no live graph\n"); return -ENODEV; }
	pr_info("p60q6sr: BEFORE graph=%px arid=%u start=%d rstate=%d pstate=%d txdsp=%u txhw=%d gropc=%#x grstat=%u\n", the_graph, the_graph->ar_graph->id, the_graph->ar_graph->start_count, (int)rt->state, (int)the_prtd->state, the_graph->tx_data.dsp_buf, atomic_read(&the_graph->tx_data.hw_ptr), the_graph->result.opcode, the_graph->result.status);
	rc=q6apm_graph_flush(the_graph);
	pr_info("p60q6sr: FLUSH_RC %d graph=%px start=%d txdsp=%u txhw=%d gropc=%#x grstat=%u\n", rc, the_graph, the_graph->ar_graph->start_count, the_graph->tx_data.dsp_buf, atomic_read(&the_graph->tx_data.hw_ptr), the_graph->result.opcode, the_graph->result.status);
	if (rc == 0) {
		int src;
		msleep(50);
		pr_info("p60q6sr: SETTLED start=%d txdsp=%u txhw=%d apmopc=%#x apmstat=%u\n", the_graph->ar_graph->start_count, the_graph->tx_data.dsp_buf, atomic_read(&the_graph->tx_data.hw_ptr), the_graph->apm->result.opcode, the_graph->apm->result.status);
		src=q6apm_graph_stop(the_graph);
		pr_info("p60q6sr: STOP_RC %d start=%d txdsp=%u txhw=%d apmopc=%#x apmstat=%u gropc=%#x grstat=%u\n", src, the_graph->ar_graph->start_count, the_graph->tx_data.dsp_buf, atomic_read(&the_graph->tx_data.hw_ptr), the_graph->apm->result.opcode, the_graph->apm->result.status, the_graph->result.opcode, the_graph->result.status);
		if (src == 0) {
			src=q6apm_graph_start(the_graph);
			pr_info("p60q6sr: START_RC %d start=%d txdsp=%u txhw=%d apmopc=%#x apmstat=%u gropc=%#x grstat=%u\n", src, the_graph->ar_graph->start_count, the_graph->tx_data.dsp_buf, atomic_read(&the_graph->tx_data.hw_ptr), the_graph->apm->result.opcode, the_graph->apm->result.status, the_graph->result.opcode, the_graph->result.status);
		}
	}
	pr_info("p60q6sr: AFTER rc=%d start=%d rstate=%d pstate=%d txdsp=%u txhw=%d\n", rc, the_graph->ar_graph->start_count, (int)rt->state, (int)the_prtd->state, the_graph->tx_data.dsp_buf, atomic_read(&the_graph->tx_data.hw_ptr));
	return 0;
}

static void __exit p60q6sr_exit(void)
{
	pr_info("p60q6sr: EXIT txhw=%d\n", ptr_ok(the_graph) ? atomic_read(&the_graph->tx_data.hw_ptr) : -1);
}
module_init(p60q6sr_init); module_exit(p60q6sr_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 flush then one bounded graph stop/start; observe automatic read refill");
