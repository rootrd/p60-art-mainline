// SPDX-License-Identifier: GPL-2.0-only
// p60q6s6: immediately after snd_pcm_open, before hw_params/prepare: first send
// PARAM_ID_RD_SH_MEM_CFG (already accepted alone in round46); after its status0,
// send RD_SHARED_MEM media format with upstream merged fix (inner payload_size=18,
// param_size=32). Both target the same iid 0x6024 in graph2.
// p60q6s6 source is derived from p60q6s5 with p60q6s6 logs.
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

struct p60_sh_module_media_fmt_cmd {
	struct media_format header;
	struct payload_media_fmt_pcm cfg;
} __packed;
#define P60_SHMEM_FMT_CFG_PSIZE(ch) ALIGN(sizeof(struct p60_sh_module_media_fmt_cmd) + (ch) * sizeof(u8), 8)

static unsigned long gapm, cardaddr;
module_param(gapm, ulong, 0444);
module_param(cardaddr, ulong, 0444);
static struct q6apm_graph *the_graph;

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }

static int __init p60q6s6_init(void)
{
	struct snd_soc_card *card = (struct snd_soc_card *)cardaddr;
	struct snd_soc_pcm_runtime *rtd;
	struct snd_pcm_substream *ss = NULL;
	struct snd_pcm_runtime *rt;
	struct p60_dai_rtd *prtd;
	struct q6apm_graph *g;
	struct audioreach_sub_graph *sgs;
	struct audioreach_container *container;
	struct audioreach_module *module, *target = NULL;
	struct gpr_pkt *pkt;
	struct apm_cmd_header *apmh;
	struct apm_module_param_data *pd;
	struct param_id_rd_sh_mem_cfg *rdcfg;
	int ntarget = 0, rc;
	u32 payload_size;
	struct media_format *header;
	struct payload_media_fmt_pcm *mfmt;
	void *mp;
	u32 media_payload, param_size, inner_size;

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
	pr_info("p60q6s6: STATE graph=%px id=%u arid=%u start=%d prtdstate=%d rstate=%d ch=%u bw=%u rate=%u\n",
		g, g->id, g->ar_graph->id, g->ar_graph->start_count, (int)prtd->state, (int)rt->state,
		rt->channels, prtd->bits_per_sample, rt->rate);
	if (g->id != 2 || g->ar_graph->id != 2 || prtd->state != P60_IDLE || rt->state != SNDRV_PCM_STATE_OPEN || g->ar_graph->start_count != 0) {
		pr_err("p60q6s6: REFUSE_NOT_FRESH_OPEN_BEFORE_HW_PARAMS\n");
		return -EBUSY;
	}
	list_for_each_entry(sgs, &g->info->sg_list, node) {
		list_for_each_entry(container, &sgs->container_list, node) {
			list_for_each_entry(module, &container->modules_list, node) {
				if (module->module_id == MODULE_ID_RD_SHARED_MEM_EP) {
					pr_info("p60q6s6: TARGET modid=%#x iid=%#x\n", module->module_id, module->instance_id);
					target = module; ntarget++;
				}
			}
		}
	}
	if (ntarget != 1 || !target || target->instance_id != 0x6024) {
		pr_err("p60q6s6: REFUSE_TARGET n=%d\n", ntarget);
		return -ENOENT;
	}
	if (!ptr_ok(g->port)) { pr_err("p60q6s6: NO_GRAPH_PORT\n"); return -ENODEV; }
	BUILD_BUG_ON(sizeof(struct apm_module_param_data) != 16);
	BUILD_BUG_ON(sizeof(struct param_id_rd_sh_mem_cfg) != 8);
	payload_size = sizeof(struct apm_module_param_data) + sizeof(struct param_id_rd_sh_mem_cfg);
	if (payload_size != 24) return -EINVAL;
	pkt = audioreach_alloc_cmd_pkt(payload_size, APM_CMD_SET_CFG, 0,
				       g->port->id, target->instance_id);
	if (IS_ERR(pkt)) return PTR_ERR(pkt);
	apmh = (void *)pkt + GPR_HDR_SIZE;
	if (apmh->payload_size != payload_size) { kfree(pkt); return -EINVAL; }
	pd = (void *)pkt + GPR_HDR_SIZE + APM_CMD_HDR_SIZE;
	pd->module_instance_id = target->instance_id;
	pd->error_code = 0;
	pd->param_id = PARAM_ID_RD_SH_MEM_CFG;
	pd->param_size = sizeof(struct param_id_rd_sh_mem_cfg);
	rdcfg = (void *)pd + sizeof(*pd);
	rdcfg->num_frames_per_buffer = 12000;
	rdcfg->metadata_control_flags = 0;
	pr_info("p60q6s6: SEND iid=%#x port=%u gpr_pkt_size=%u outer_payload=%u param_id=%#x param_size=%u frames_per_buffer=%u metadata_flags=%u\n",
		target->instance_id, g->port->id, pkt->hdr.pkt_size, apmh->payload_size,
		pd->param_id, pd->param_size, rdcfg->num_frames_per_buffer, rdcfg->metadata_control_flags);
	rc = audioreach_graph_send_cmd_sync(g, pkt, 0);
	pr_info("p60q6s6: RESULT iid=%#x rc=%d raw_reqop=%#x raw_status=%u start=%d\n",
		target->instance_id, rc, g->result.opcode, g->result.status, g->ar_graph->start_count);
	kfree(pkt);
	if (rc) { pr_err("p60q6s6: SEND_FAILED rc=%d\n", rc); return rc; }
	pr_info("p60q6s6: RD_CFG_ACCEPTED graph=%px; now media format\n", g);
	BUILD_BUG_ON(sizeof(struct media_format) != 12);
	BUILD_BUG_ON(sizeof(struct payload_media_fmt_pcm) != 16);
	media_payload = P60_SHMEM_FMT_CFG_PSIZE(2) + APM_MODULE_PARAM_DATA_SIZE;
	param_size = media_payload - APM_MODULE_PARAM_DATA_SIZE;
	inner_size = sizeof(*mfmt) + 2;
	if (media_payload != 48 || param_size != 32 || inner_size != 18) return -EINVAL;
	pkt = audioreach_alloc_cmd_pkt(media_payload, APM_CMD_SET_CFG, 0,
				       g->port->id, target->instance_id);
	if (IS_ERR(pkt)) return PTR_ERR(pkt);
	apmh = (void *)pkt + GPR_HDR_SIZE;
	if (apmh->payload_size != media_payload) { kfree(pkt); return -EINVAL; }
	mp = (void *)pkt + GPR_HDR_SIZE + APM_CMD_HDR_SIZE;
	pd = mp;
	pd->module_instance_id = target->instance_id;
	pd->error_code = 0;
	pd->param_id = PARAM_ID_MEDIA_FORMAT;
	pd->param_size = param_size;
	mp += sizeof(*pd);
	header = mp;
	header->data_format = DATA_FORMAT_FIXED_POINT;
	header->fmt_id = MEDIA_FMT_ID_PCM;
	header->payload_size = inner_size;
	mp += sizeof(*header);
	mfmt = mp;
	mfmt->sample_rate = 48000;
	mfmt->bit_width = 16;
	mfmt->alignment = PCM_LSB_ALIGNED;
	mfmt->bits_per_sample = 16;
	mfmt->q_factor = 15;
	mfmt->endianness = PCM_LITTLE_ENDIAN;
	mfmt->num_channels = 2;
	mfmt->channel_mapping[0] = PCM_CHANNEL_FL;
	mfmt->channel_mapping[1] = PCM_CHANNEL_FR;
	pr_info("p60q6s6: SEND_MEDIA iid=%#x port=%u gpr_pkt_size=%u outer_payload=%u param_id=%#x param_size=%u inner_payload=%u (old_inner=36)\n",
		target->instance_id, g->port->id, pkt->hdr.pkt_size, apmh->payload_size, pd->param_id, pd->param_size, header->payload_size);
	rc = audioreach_graph_send_cmd_sync(g, pkt, 0);
	pr_info("p60q6s6: MEDIA_RESULT iid=%#x rc=%d raw_reqop=%#x raw_status=%u start=%d\n",
		target->instance_id, rc, g->result.opcode, g->result.status, g->ar_graph->start_count);
	kfree(pkt);
	if (rc) { pr_err("p60q6s6: MEDIA_FAILED rc=%d\n", rc); return rc; }
	pr_info("p60q6s6: BOTH_ACCEPTED graph=%px\n", g);
	return 0;
}
static void __exit p60q6s6_exit(void)
{
	pr_info("p60q6s6: EXIT graph=%px\n", the_graph);
}
module_init(p60q6s6_init);
module_exit(p60q6s6_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 pre-prepare RD_SHARED_MEM config then corrected media format diagnostic");
