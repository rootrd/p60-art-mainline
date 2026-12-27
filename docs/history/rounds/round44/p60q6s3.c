// SPDX-License-Identifier: GPL-2.0-only
// p60q6s3: after hw_params but BEFORE q6apm_dai_prepare, send the
// RD_SHARED_MEM media-format SET_CFG missing from the normal capture path, with the upstream-corrected inner
// payload_size (18 instead of 36 for stereo).  Packet allocation/alignment,
// param_data.param_size (32), and APM transport remain identical to prepare.
// Mirrors torvalds commit 394e1d6c5ede, 'Fix payload_size in
// audioreach_shmem_set_media_format()'.  No state or DSP memory is written.
#include <linux/module.h>
#include <linux/init.h>
#include <linux/err.h>
#include <linux/errno.h>
#include <linux/kernel.h>
#include <linux/list.h>
#include <linux/mutex.h>
#include <linux/slab.h>
#include <linux/stddef.h>
#include <linux/types.h>
#include <sound/soc.h>
#include <sound/pcm.h>
#include "q6apm.h"

/* Prefix of q6apm_dai_rtd through graph; identical to q6apm-dai.c. */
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

static unsigned long gapm, cardaddr;
module_param(gapm, ulong, 0444);
module_param(cardaddr, ulong, 0444);

struct p60_sh_module_media_fmt_cmd {
	struct media_format header;
	struct payload_media_fmt_pcm cfg;
} __packed;

#define P60_SHMEM_FMT_CFG_PSIZE(ch) ALIGN(sizeof(struct p60_sh_module_media_fmt_cmd) + (ch) * sizeof(u8), 8)

static struct q6apm_graph *the_graph;

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }

static int __init p60q6s3_init(void)
{
	struct snd_soc_card *card = (struct snd_soc_card *)cardaddr;
	struct snd_soc_pcm_runtime *rtd;
	struct snd_pcm_substream *ss = NULL;
	struct snd_pcm_runtime *rt;
	struct p60_dai_rtd *prtd;
	struct q6apm_graph *g;
	struct audioreach_sub_graph *sgs;
	struct audioreach_container *container;
	struct audioreach_module *module;
	struct audioreach_module *target = NULL;
	struct gpr_pkt *pkt;
	struct apm_cmd_header *apmh;
	struct apm_module_param_data *pd;
	struct media_format *header;
	struct payload_media_fmt_pcm *cfg;
	void *p;
	int ntarget = 0, rc;
	u32 payload_size, param_size, inner_size;

	if (!gapm || !cardaddr || !ptr_ok(card)) return -EINVAL;
	list_for_each_entry(rtd, &card->rtd_list, list) {
		if (ptr_ok(rtd) && ptr_ok(rtd->pcm) && rtd->pcm->device == 2) {
			ss = rtd->pcm->streams[SNDRV_PCM_STREAM_CAPTURE].substream;
			while (ss) { if (ptr_ok(ss->runtime)) break; ss = ss->next; }
			break;
		}
	}
	if (!ss || !ptr_ok(ss->runtime)) return -ENODEV;
	rt = ss->runtime;
	if (!ptr_ok(rt->private_data)) return -ENODEV;
	prtd = (struct p60_dai_rtd *)rt->private_data;
	g = the_graph = prtd->graph;
	if (!ptr_ok(g) || !ptr_ok(g->ar_graph) || !ptr_ok(g->info) || !ptr_ok(g->apm)) return -ENODEV;
	pr_info("p60q6s3: STATE graph=%px id=%u arid=%u start=%d prtdstate=%d rstate=%d ch=%u bw=%u rate=%u\n",
		g, g->id, g->ar_graph->id, g->ar_graph->start_count, (int)prtd->state, (int)rt->state,
		rt->channels, prtd->bits_per_sample, rt->rate);
	if (g->id != 2 || g->ar_graph->id != 2 || prtd->state != P60_IDLE || rt->state != SNDRV_PCM_STATE_SETUP || g->ar_graph->start_count != 0) {
		pr_err("p60q6s3: REFUSE_NOT_FRESH_SETUP_AFTER_HW_PARAMS prtd=%d rstate=%d start=%d\n", (int)prtd->state, (int)rt->state, g->ar_graph->start_count);
		return -EBUSY;
	}
	if (rt->channels != 2 || prtd->bits_per_sample != 16 || rt->rate != 48000) {
		pr_err("p60q6s3: REFUSE_NOT_48K_S16_STEREO\n");
		return -EINVAL;
	}
	list_for_each_entry(sgs, &g->info->sg_list, node) {
		list_for_each_entry(container, &sgs->container_list, node) {
			list_for_each_entry(module, &container->modules_list, node) {
				if (module->module_id == MODULE_ID_RD_SHARED_MEM_EP) {
					pr_info("p60q6s3: TARGET modid=%#x iid=%#x\n", module->module_id, module->instance_id);
					target = module;
					ntarget++;
				}
			}
		}
	}
	if (ntarget != 1 || !target) {
		pr_err("p60q6s3: REFUSE_TARGET_COUNT %d\n", ntarget);
		return -ENOENT;
	}
	if (target->instance_id != 0x6024) {
		pr_err("p60q6s3: REFUSE_UNEXPECTED_IID %#x\n", target->instance_id);
		return -EINVAL;
	}
	if (!ptr_ok(g->port)) { pr_err("p60q6s3: NO_GRAPH_PORT\n"); return -ENODEV; }

	BUILD_BUG_ON(sizeof(struct apm_module_param_data) != 16);
	BUILD_BUG_ON(sizeof(struct media_format) != 12);
	BUILD_BUG_ON(sizeof(struct payload_media_fmt_pcm) != 16);
	payload_size = P60_SHMEM_FMT_CFG_PSIZE(2) + APM_MODULE_PARAM_DATA_SIZE;
	param_size = payload_size - APM_MODULE_PARAM_DATA_SIZE;
	inner_size = sizeof(*cfg) + 2;
	if (payload_size != 48 || param_size != 32 || inner_size != 18) return -EINVAL;
	pkt = audioreach_alloc_cmd_pkt(payload_size, APM_CMD_SET_CFG, 0,
				       g->port->id, target->instance_id);
	if (IS_ERR(pkt)) return PTR_ERR(pkt);
	apmh = (void *)pkt + GPR_HDR_SIZE;
	if (apmh->payload_size != payload_size) { kfree(pkt); return -EINVAL; }
	p = (void *)pkt + GPR_HDR_SIZE + APM_CMD_HDR_SIZE;
	pd = p;
	pd->module_instance_id = target->instance_id;
	pd->error_code = 0;
	pd->param_id = PARAM_ID_MEDIA_FORMAT;
	pd->param_size = param_size;
	p += sizeof(*pd);
	header = p;
	header->data_format = DATA_FORMAT_FIXED_POINT;
	header->fmt_id = MEDIA_FMT_ID_PCM;
	header->payload_size = inner_size; /* upstream fix: was 36 */
	p += sizeof(*header);
	cfg = p;
	cfg->sample_rate = rt->rate;
	cfg->bit_width = prtd->bits_per_sample;
	cfg->alignment = PCM_LSB_ALIGNED;
	cfg->bits_per_sample = prtd->bits_per_sample;
	cfg->q_factor = prtd->bits_per_sample - 1;
	cfg->endianness = PCM_LITTLE_ENDIAN;
	cfg->num_channels = rt->channels;
	cfg->channel_mapping[0] = PCM_CHANNEL_FL;
	cfg->channel_mapping[1] = PCM_CHANNEL_FR;
	pr_info("p60q6s3: SEND iid=%#x port=%u gpr_pkt_size=%u outer_payload=%u param_size=%u inner_payload=%u (old_inner=36) rate=%u bw=%u ch=%u\n",
		target->instance_id, g->port->id, pkt->hdr.pkt_size, apmh->payload_size,
		pd->param_size, header->payload_size, cfg->sample_rate, cfg->bit_width, cfg->num_channels);
	rc = audioreach_graph_send_cmd_sync(g, pkt, 0);
	pr_info("p60q6s3: RESULT iid=%#x rc=%d raw_reqop=%#x raw_status=%u start=%d\n",
		target->instance_id, rc, g->result.opcode, g->result.status, g->ar_graph->start_count);
	kfree(pkt);
	if (rc) { pr_err("p60q6s3: SEND_FAILED rc=%d\n", rc); return rc; }
	pr_info("p60q6s3: ACCEPTED graph=%px\n", g);
	return 0;
}
static void __exit p60q6s3_exit(void)
{
	pr_info("p60q6s3: EXIT graph=%px\n", the_graph);
}
module_init(p60q6s3_init);
module_exit(p60q6s3_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 pre-start corrected RD_SHARED_MEM media-format payload_size diagnostic");
