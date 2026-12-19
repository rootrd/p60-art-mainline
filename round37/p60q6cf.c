// SPDX-License-Identifier: GPL-2.0-only
// p60q6cf: after the normal capture prepare and before ALSA start, resend
// exactly the PCM_CNV and PCM_ENC media-format SET_CFG commands with the
// parameter-size and inner-payload length corrected from 32/20 to 30/18.
// Allocation and APM command transport length remain 48 bytes.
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

/* same packed layout as audioreach.c:121 and audioreach.h:130/136 */
struct p60_pcm_fmt_cmd {
	struct apm_module_param_data param_data;
	struct param_id_pcm_output_format_cfg header;
	struct payload_pcm_output_format_cfg media_cfg;
} __packed;

static unsigned long gapm, cardaddr;
module_param(gapm, ulong, 0444);
module_param(cardaddr, ulong, 0444);

static struct q6apm_graph *the_graph;

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }

static int p60_send_one(struct q6apm_graph *graph, struct audioreach_module *module, u16 bw, u16 ch)
{
	struct q6apm *apm = graph->apm;
	struct gpr_pkt *pkt;
	struct apm_cmd_header *apmh;
	struct p60_pcm_fmt_cmd *cfg;
	struct payload_pcm_output_format_cfg *m;
	int rc;

	BUILD_BUG_ON(sizeof(struct p60_pcm_fmt_cmd) != 44); /* flexible tail; 2 mapping bytes follow */
	BUILD_BUG_ON(offsetof(struct p60_pcm_fmt_cmd, header) != 16);
	BUILD_BUG_ON(offsetof(struct p60_pcm_fmt_cmd, media_cfg) != 28);
	BUILD_BUG_ON(offsetof(struct p60_pcm_fmt_cmd, media_cfg.channel_mapping) != 44);
	if (ch != 2 || bw != 16) return -EINVAL;

	/* RFC-corrected declared lengths, same 48-byte allocated payload. */
	pkt = audioreach_alloc_apm_cmd_pkt(48, APM_CMD_SET_CFG, 0);
	if (IS_ERR(pkt)) return PTR_ERR(pkt);
	apmh = (void *)pkt + GPR_HDR_SIZE;
	cfg = (void *)apmh + APM_CMD_HDR_SIZE;
	if (apmh->payload_size != 48) { kfree(pkt); return -EINVAL; }
	cfg->param_data.module_instance_id = module->instance_id;
	cfg->param_data.param_id = PARAM_ID_PCM_OUTPUT_FORMAT_CFG;
	cfg->param_data.param_size = 30;
	cfg->param_data.error_code = 0;
	cfg->header.data_format = DATA_FORMAT_FIXED_POINT;
	cfg->header.fmt_id = MEDIA_FMT_ID_PCM;
	cfg->header.payload_size = 18;
	m = &cfg->media_cfg;
	m->bit_width = bw;
	m->alignment = PCM_LSB_ALIGNED;
	m->bits_per_sample = bw;
	m->q_factor = bw - 1;
	m->endianness = PCM_LITTLE_ENDIAN;
	m->interleaved = module->interleave_type;
	m->num_channels = ch;
	m->channel_mapping[0] = PCM_CHANNEL_FL;
	m->channel_mapping[1] = PCM_CHANNEL_FR;

	pr_info("p60q6cf: SEND modid=%#x iid=%#x interleave=%u bw=%u ch=%u gpr_pkt_size=%u outer_payload=%u param_size=%u inner_payload=%u\n",
		module->module_id, module->instance_id, module->interleave_type, bw, ch,
		pkt->hdr.pkt_size, apmh->payload_size, cfg->param_data.param_size, cfg->header.payload_size);
	rc = audioreach_send_cmd_sync(&apm->gdev->dev, apm->gdev, &apm->result,
		&apm->lock, NULL, &apm->wait, pkt, 0);
	pr_info("p60q6cf: RESULT iid=%#x rc=%d raw_reqop=%#x raw_status=%u\n",
		module->instance_id, rc, apm->result.opcode, apm->result.status);
	kfree(pkt);
	return rc;
}

static int __init p60q6cf_init(void)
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
	struct audioreach_module *targets[2];
	int ntarget = 0, i, rc;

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
	pr_info("p60q6cf: STATE graph=%px id=%u arid=%u start=%d prtdstate=%d rstate=%d ch=%u bw=%u\n",
		g, g->id, g->ar_graph->id, g->ar_graph->start_count, (int)prtd->state, (int)rt->state, rt->channels, prtd->bits_per_sample);
	if (g->id != 2 || g->ar_graph->id != 2 || prtd->state != P60_PREPARED || g->ar_graph->start_count != 0) {
		pr_err("p60q6cf: REFUSE_NOT_FRESHLY_PREPARED\n");
		return -EBUSY;
	}
	if (rt->channels != 2 || prtd->bits_per_sample != 16) { pr_err("p60q6cf: REFUSE_NOT_S16_STEREO\n"); return -EINVAL; }
	list_for_each_entry(sgs, &g->info->sg_list, node) {
		list_for_each_entry(container, &sgs->container_list, node) {
			list_for_each_entry(module, &container->modules_list, node) {
				if (module->module_id == MODULE_ID_PCM_CNV || module->module_id == MODULE_ID_PCM_ENC) {
					pr_info("p60q6cf: TARGET modid=%#x iid=%#x interleave=%u\n", module->module_id, module->instance_id, module->interleave_type);
					if (ntarget < 2) targets[ntarget] = module;
					ntarget++;
				}
			}
		}
	}
	if (ntarget != 2) { pr_err("p60q6cf: REFUSE_TARGET_COUNT %d\n", ntarget); return -ENOENT; }
	for (i = 0; i < ntarget; i++) {
		rc = p60_send_one(g, targets[i], prtd->bits_per_sample, rt->channels);
		if (rc) { pr_err("p60q6cf: STOP_AFTER_FAILURE rc=%d index=%d\n", rc, i); return rc; }
	}
	pr_info("p60q6cf: BOTH_ACCEPTED graph=%px start=%d\n", g, g->ar_graph->start_count);
	return 0;
}
static void __exit p60q6cf_exit(void)
{
	pr_info("p60q6cf: EXIT graph=%px\n", the_graph);
}
module_init(p60q6cf_init);
module_exit(p60q6cf_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 pre-start corrected PCM media-format length diagnostic");