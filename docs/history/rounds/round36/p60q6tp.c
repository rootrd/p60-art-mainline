// SPDX-License-Identifier: GPL-2.0-only
// p60q6tp: bounded read-only snapshot of live q6apm capture graph plus
// GPR/GLINK transport bookkeeping while userspace capture is RUNNING.
#include <linux/module.h>
#include <linux/kthread.h>
#include <linux/delay.h>
#include <linux/mutex.h>
#include <linux/refcount.h>
#include <linux/init.h>
#include <linux/err.h>
#include <linux/of.h>
#include <linux/platform_device.h>
#include <linux/slab.h>
#include <linux/rpmsg.h>
#include <linux/idr.h>
#include <linux/workqueue.h>
#include <linux/spinlock.h>
#include <linux/kref.h>
#include <linux/completion.h>
#include <linux/wait.h>
#include <linux/jiffies.h>
#include <sound/soc.h>
#include <sound/pcm.h>
#include <sound/pcm_params.h>
#include "q6apm.h"

/* Exact private copies from drivers/rpmsg/qcom_glink_native.c (same kernel build). */
struct p60_glink_pipe {
	size_t length;
	void *avail;
	void *peek;
	void *advance;
	void *write;
	void *kick;
};
struct p60_glink_core_rx_intent {
	void *data;
	u32 id;
	size_t size;
	bool reuse;
	bool in_use;
	u32 offset;
	struct list_head node;
};
struct p60_qcom_glink;
struct p60_glink_channel {
	struct rpmsg_endpoint ept;
	struct rpmsg_device *rpdev;
	struct p60_qcom_glink *glink;
	struct kref refcount;
	spinlock_t recv_lock;
	char *name;
	unsigned int lcid;
	unsigned int rcid;
	spinlock_t intent_lock;
	struct idr liids;
	struct idr riids;
	struct work_struct intent_work;
	struct list_head done_intents;
	struct p60_glink_core_rx_intent *buf;
	int buf_offset;
	int buf_size;
	struct list_head pending_rx;
	struct completion open_ack;
	struct completion open_req;
	struct mutex intent_req_lock;
	int intent_req_result;
	bool intent_received;
	wait_queue_head_t intent_req_wq;
};
struct p60_qcom_glink {
	struct device *dev;
	const char *label;
	struct p60_glink_pipe *rx_pipe;
	struct p60_glink_pipe *tx_pipe;
	struct work_struct rx_work;
	spinlock_t rx_lock;
	struct list_head rx_queue;
	spinlock_t tx_lock;
	spinlock_t idr_lock;
	struct idr lcids;
	struct idr rcids;
	unsigned long features;
	bool intentless;
	wait_queue_head_t tx_avail_notify;
	bool sent_read_notify;
	bool abort_tx;
};
/* Exact private copy from drivers/soc/qcom/apr.c. */
struct p60_packet_router {
	struct rpmsg_endpoint *ch;
	struct device *dev;
	spinlock_t svcs_lock;
	spinlock_t rx_lock;
	struct idr svcs_idr;
	int dest_domain_id;
	int type;
	void *pdr;
	void *rxwq;
	struct work_struct rx_work;
	struct list_head rx_list;
};
/* Exact private copy from drivers/rpmsg/qcom_glink_smem.c. */
struct p60_smem_pipe {
	struct p60_glink_pipe native;
	__le32 *tail;
	__le32 *head;
	void *fifo;
	void *smem;
};

static unsigned long gapm, cardaddr;
module_param(gapm, ulong, 0444);
module_param(cardaddr, ulong, 0444);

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
	spinlock_t lock;
	bool notify_on_drain;
};

static struct task_struct *task;
static struct snd_soc_card *the_card;
static struct snd_pcm_substream *the_ss;
static unsigned long samples;
static bool saw_active_rtd, saw_graph, saw_transport;
static int max_start=-1, max_txdsp=-1, max_txhw=-1;

static bool ptr_ok(const void *p)
{
	return p && (unsigned long)p >= 0xffff000000000000UL;
}
static unsigned int list_count(struct list_head *h)
{
	unsigned int n=0;
	struct list_head *p;
	list_for_each(p, h) n++;
	return n;
}

struct p60_tp_snap {
	u64 a[48];
	u32 rxlen, rxh, rxt, rxavail;
	u32 txlen, txh, txt, txfree;
	char name[64];
};

static void sample_pipe(struct p60_glink_pipe *p, u64 *len, u64 *h, u64 *t, u64 *avail, bool rx)
{
	struct p60_smem_pipe *sp;
	__le32 hv, tv;
	u32 hh, tt, ll, a;

	if (!ptr_ok(p)) return;
	ll = READ_ONCE(p->length);
	*len = ll;
	sp = container_of(p, struct p60_smem_pipe, native);
	if (!ptr_ok(sp->head) || !ptr_ok(sp->tail)) return;
	hv = READ_ONCE(*sp->head);
	tv = READ_ONCE(*sp->tail);
	hh = le32_to_cpu(hv);
	tt = le32_to_cpu(tv);
	*h = hh; *t = tt;
	if (!ll || hh >= ll || tt >= ll) return;
	if (rx)
		a = (hh < tt) ? (ll - tt + hh) : (hh - tt);
	else
		a = (tt <= hh) ? (ll - hh + tt) : (tt - hh);
	*avail = a;
}

static void sample_transport(struct q6apm *apm, struct p60_tp_snap *s)
{
	struct pkt_router_svc *port;
	struct p60_packet_router *pr = NULL;
	struct rpmsg_endpoint *ept = NULL;
	struct p60_glink_channel *ch = NULL;
	struct p60_qcom_glink *glink = NULL;
	struct p60_glink_core_rx_intent *it;
	unsigned long f;
	int id;
	u32 svc=0, rxq=0, prrx=0, ri_total=0, ri_used=0, li_total=0, pend=0, done=0;

	if (!apm) return;
	/* q6apm->port is unused (NULL); APM uses the service embedded in gdev. */
	if (!ptr_ok(apm->gdev)) return;
	port = &apm->gdev->svc;
	s->a[0]=(u64)(unsigned long)port;
	s->a[1]=port->id;
	pr = (struct p60_packet_router *)port->pr;
	if (!ptr_ok(pr)) return;
	s->a[2]=(u64)(unsigned long)pr;
	spin_lock_irqsave(&pr->svcs_lock, f);
	idr_for_each_entry(&pr->svcs_idr, it, id) { (void)it; svc++; }
	spin_unlock_irqrestore(&pr->svcs_lock, f);
	spin_lock_irqsave(&pr->rx_lock, f);
	prrx=list_count(&pr->rx_list);
	spin_unlock_irqrestore(&pr->rx_lock, f);
	s->a[13]=prrx;
	s->a[14]=work_pending(&pr->rx_work) ? 1 : 0;
	s->a[15]=svc;
	ept=READ_ONCE(pr->ch);
	if (!ptr_ok(ept)) return;
	s->a[3]=(u64)(unsigned long)ept;
	ch=container_of(ept, struct p60_glink_channel, ept);
	if (!ptr_ok(ch)) return;
	s->a[4]=(u64)(unsigned long)ch;
	glink=READ_ONCE(ch->glink);
	if (!ptr_ok(glink)) return;
	saw_transport=true;
	s->a[5]=(u64)(unsigned long)glink;
	s->a[6]=ch->lcid; s->a[7]=ch->rcid;
	s->a[8]=(u64)(unsigned long)ch->name;
	if (ptr_ok(ch->name)) {
		size_t n=strnlen(ch->name, sizeof(s->name)-1);
		memcpy(s->name, ch->name, n); s->name[n]=0;
	}
	s->a[9]=(ch->glink->intentless ? 1ULL : 0ULL) |
		((ch->glink->abort_tx ? 1ULL : 0ULL)<<1) |
		((ch->glink->sent_read_notify ? 1ULL : 0ULL)<<2);
	s->a[10]=READ_ONCE(glink->features);
	s->a[33]=(u64)(unsigned long)apm;

	spin_lock_irqsave(&ch->intent_lock, f);
	idr_for_each_entry(&ch->riids, it, id) { ri_total++; if (READ_ONCE(it->in_use)) ri_used++; }
	idr_for_each_entry(&ch->liids, it, id) { li_total++; }
	done=list_count(&ch->done_intents);
	spin_unlock_irqrestore(&ch->intent_lock, f);
	spin_lock_irqsave(&ch->recv_lock, f);
	pend=list_count(&ch->pending_rx);
	spin_unlock_irqrestore(&ch->recv_lock, f);
	s->a[16]=ri_total; s->a[17]=ri_used; s->a[18]=li_total;
	s->a[19]=pend; s->a[20]=done;

	spin_lock_irqsave(&glink->rx_lock, f);
	rxq=list_count(&glink->rx_queue);
	spin_unlock_irqrestore(&glink->rx_lock, f);
	s->a[11]=rxq; s->a[12]=work_pending(&glink->rx_work) ? 1 : 0;
	{
		u64 len=0,h=0,t=0,av=0;
		struct p60_glink_pipe *p=READ_ONCE(glink->rx_pipe);
		sample_pipe(p, &len, &h, &t, &av, true);
		s->rxlen=(u32)len; s->rxh=(u32)h; s->rxt=(u32)t; s->rxavail=(u32)av;
		len=h=t=av=0;
		p=READ_ONCE(glink->tx_pipe);
		sample_pipe(p, &len, &h, &t, &av, false);
		s->txlen=(u32)len; s->txh=(u32)h; s->txt=(u32)t; s->txfree=(u32)av;
	}
}

static int poll_fn(void *unused)
{
	u64 last[48] = {0};
	unsigned long changes=0;
	while (!kthread_should_stop()) {
		struct snd_pcm_runtime *rt=NULL;
		struct p60_dai_rtd *prtd=NULL;
		struct q6apm_graph *g=NULL;
		struct audioreach_graph *ar=NULL;
		struct q6apm *apm=NULL;
		struct p60_tp_snap s;
		enum p60_stream_state ps=P60_IDLE;
		int rstate=-1, pstate=-1, start=-1, refs=-1;
		int changed=0;
		memset(&s, 0, sizeof(s));
		samples++;
		if (ptr_ok(the_ss) && ptr_ok(the_ss->runtime)) {
			rt=the_ss->runtime; rstate=(int)rt->state;
			if (ptr_ok(rt->private_data)) {
				prtd=(struct p60_dai_rtd *)rt->private_data; ps=prtd->state;
				saw_active_rtd=true; pstate=(int)ps; g=prtd->graph;
			}
		}
		if (ptr_ok(g)) {
			saw_graph=true;
			ar=g->ar_graph;
			if (ptr_ok(ar)) { start=ar->start_count; refs=refcount_read(&ar->refcount.refcount); }
			if ((int)g->tx_data.dsp_buf > max_txdsp) max_txdsp=(int)g->tx_data.dsp_buf;
			if (atomic_read(&g->tx_data.hw_ptr) > max_txhw) max_txhw=atomic_read(&g->tx_data.hw_ptr);
			if (start > max_start) max_start=start;
		}
		apm=READ_ONCE(*(struct q6apm **)gapm);
		if (ptr_ok(apm)) {
			s.a[42]=apm->state;
			s.a[31]=apm->result.opcode; s.a[32]=apm->result.status;
			sample_transport(apm, &s);
		}
		if (ptr_ok(g)) {
			s.a[34]=(u64)start; s.a[35]=(u64)(long)refs; s.a[36]=(u64)g->tx_data.dsp_buf;
			s.a[37]=(u64)atomic_read(&g->tx_data.hw_ptr);
			s.a[38]=(u64)(long)rstate; s.a[39]=(u64)(long)pstate;
			s.a[40]=g->id; s.a[41]=(u64)(unsigned long)ar;
			s.a[29]=g->result.opcode; s.a[30]=g->result.status;
		}
		for (int i=0;i<48;i++) if (s.a[i]!=last[i]) changed=1;
		if (changed) {
			changes++;
			memcpy(last,s.a,sizeof(last));
			pr_info("p60q6tp: CHANGE sample=%lu ns=%llu g=%llx arid=%llu start=%lld refs=%lld rstate=%lld pstate=%lld txdsp=%lld txhw=%lld gropc=%llx grstat=%llu apmstate=%llu apmopc=%llx apmstat=%llu\n",
				samples, ktime_get_boottime_ns(), (unsigned long long)s.a[33] ? (unsigned long long)(unsigned long)g : 0ULL,
				s.a[40], (long long)s.a[34], (long long)s.a[35], (long long)s.a[38], (long long)s.a[39],
				(long long)s.a[36], (long long)s.a[37], s.a[29], s.a[30], s.a[42], s.a[31], s.a[32]);
			pr_info("p60q6tp: TP sample=%lu port=%llx poid=%llu pr=%llx ept=%llx ch=%llx glink=%llx lcid=%llu rcid=%llu flags=%llu features=%llx svc=%llu rxq=%llu rxwp=%llu prrx=%llu prwp=%llu ritot=%llu riused=%llu litot=%llu pending=%llu done=%llu name=%s\n",
				samples, s.a[0], s.a[1], s.a[2], s.a[3], s.a[4], s.a[5], s.a[6], s.a[7], s.a[9], s.a[10], s.a[15],
				s.a[11], s.a[12], s.a[13], s.a[14], s.a[16], s.a[17], s.a[18], s.a[19], s.a[20], s.name);
			pr_info("p60q6tp: FIFO sample=%lu rx_len=%u rx_head=%u rx_tail=%u rx_avail=%u tx_len=%u tx_head=%u tx_tail=%u tx_free=%u\n",
				samples, s.rxlen, s.rxh, s.rxt, s.rxavail, s.txlen, s.txh, s.txt, s.txfree);
		} else if (samples % 1000 == 0) {
			pr_info("p60q6tp: HEARTBEAT sample=%lu txhw=%lld txdsp=%llu riused=%llu/%llu rxq=%llu rxwp=%llu rxavail=%u txfree=%u gropc=%llx apmopc=%llx\n",
				samples, (long long)s.a[37], s.a[36], s.a[17], s.a[16], s.a[11], s.a[12], s.rxavail, s.txfree, s.a[29], s.a[31]);
		}
		usleep_range(700, 1200);
	}
	pr_info("p60q6tp: THREAD_DONE samples=%lu changes=%lu saw_rtd=%d saw_graph=%d saw_transport=%d max_start=%d max_txdsp=%d max_txhw=%d\n",
		samples, changes, saw_active_rtd, saw_graph, saw_transport, max_start, max_txdsp, max_txhw);
	return 0;
}

static int __init p60q6tp_init(void)
{
	struct snd_soc_pcm_runtime *rtd;
	struct snd_pcm_substream *ss;
	if (!gapm || !cardaddr) return -EINVAL;
	the_card=(struct snd_soc_card *)cardaddr;
	pr_info("p60q6tp: ARMED gapm=%px card=%px\n", (void *)gapm, the_card);
	if (ptr_ok(the_card)) {
		list_for_each_entry(rtd, &the_card->rtd_list, list) {
			if (ptr_ok(rtd) && ptr_ok(rtd->pcm) && rtd->pcm->device == 2) {
				ss=rtd->pcm->streams[SNDRV_PCM_STREAM_CAPTURE].substream;
				while (ss) { if (ptr_ok(ss->runtime)) { the_ss=ss; break; } ss=ss->next; }
				pr_info("p60q6tp: MATCH rtd=%px pcmdev=%d ss=%px rt=%px\n", rtd, rtd->pcm->device, the_ss, the_ss ? the_ss->runtime : NULL);
				break;
			}
		}
	}
	if (!the_ss) { pr_err("p60q6tp: no active capture substream\n"); return -ENODEV; }
	task=kthread_run(poll_fn, NULL, "p60q6tp");
	if (IS_ERR(task)) { task=NULL; return -ENOMEM; }
	return 0;
}
static void __exit p60q6tp_exit(void)
{
	if (task) kthread_stop(task);
	pr_info("p60q6tp: EXIT samples=%lu saw_transport=%d max_start=%d max_txdsp=%d max_txhw=%d\n", samples, saw_transport, max_start, max_txdsp, max_txhw);
}
module_init(p60q6tp_init); module_exit(p60q6tp_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 read-only q6apm GPR/GLINK transport probe");
