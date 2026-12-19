// SPDX-License-Identifier: GPL-2.0-only
// p60q6gc: send one bounded read-only APM_CMD_GET_CFG path-delay query from
// a dedicated dynamic GPR reply port, record the terminal APM response, and
// never alter graph state, clocks, muxes, PM, or regulators.
#include <linux/module.h>
#include <linux/init.h>
#include <linux/slab.h>
#include <linux/completion.h>
#include <linux/spinlock.h>
#include <linux/delay.h>
#include <linux/jiffies.h>
#include <linux/err.h>
#include <linux/string.h>
#include <linux/soc/qcom/apr.h>
#include "q6apm.h"

#define P60_PATH_DELAY_PID 0x08001119u
#define P60_TOKEN 0x6037a1u
#define P60_MAX_REC 4
#define P60_MAX_PAYLOAD 128

struct p60_path_defn {
	u32 src_iid, src_port, dst_iid, dst_port, delay_us;
} __packed;

struct p60_rec {
	u32 version, hdr_size, pkt_size, dest_domain, src_domain;
	u32 src_port, dest_port, token, opcode;
	int payload_size;
	u8 data[P60_MAX_PAYLOAD];
};

struct p60_q6gc_ctx {
	spinlock_t lock;
	struct completion done;
	gpr_port_t *port;
	u32 token;
	unsigned int n;
	bool terminal;
	struct p60_rec rec[P60_MAX_REC];
};

static unsigned long gapm;
static unsigned int src_iid = 0x6080, dst_iid = 0x6024, npaths;
static unsigned int timeout_ms = 10000;
module_param(gapm, ulong, 0444);
module_param(src_iid, uint, 0444);
module_param(dst_iid, uint, 0444);
module_param(npaths, uint, 0444);
module_param(timeout_ms, uint, 0444);

static struct p60_q6gc_ctx *live_ctx;
static gpr_port_t *live_port;

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }

static u32 p60rd(const u8 *d, int len, int off)
{
	__le32 v;
	if (off < 0 || off + 4 > len) return 0;
	memcpy(&v, d + off, 4);
	return le32_to_cpu(v);
}

static int p60q6gc_cb(struct gpr_resp_pkt *d, void *priv, int op)
{
	struct p60_q6gc_ctx *ctx = priv;
	unsigned long f;
	bool terminal = false;

	if (!ctx || !d) return 0;
	spin_lock_irqsave(&ctx->lock, f);
	if (ctx->n < P60_MAX_REC) {
		struct p60_rec *r = &ctx->rec[ctx->n];
		memset(r, 0, sizeof(*r));
		r->version = d->hdr.version;
		r->hdr_size = d->hdr.hdr_size;
		r->pkt_size = d->hdr.pkt_size;
		r->dest_domain = d->hdr.dest_domain;
		r->src_domain = d->hdr.src_domain;
		r->src_port = d->hdr.src_port;
		r->dest_port = d->hdr.dest_port;
		r->token = d->hdr.token;
		r->opcode = d->hdr.opcode;
		r->payload_size = d->payload_size;
		if (d->payload_size > 0 && d->payload)
			memcpy(r->data, d->payload, min_t(size_t, d->payload_size, P60_MAX_PAYLOAD));
	}
	ctx->n++;
	if (d->hdr.opcode == APM_CMD_RSP_GET_CFG || d->hdr.opcode == GPR_BASIC_RSP_RESULT) {
		ctx->terminal = true;
		terminal = true;
	}
	spin_unlock_irqrestore(&ctx->lock, f);
	if (terminal) complete_all(&ctx->done);
	return 0;
}

static void p60q6gc_dump(struct p60_q6gc_ctx *ctx)
{
	unsigned long f;
	unsigned int n, i;
	struct p60_rec snap[P60_MAX_REC];

	spin_lock_irqsave(&ctx->lock, f);
	n = ctx->n;
	if (n > P60_MAX_REC) n = P60_MAX_REC;
	for (i = 0; i < n; i++) snap[i] = ctx->rec[i];
	spin_unlock_irqrestore(&ctx->lock, f);
	pr_info("p60q6gc: MSG_COUNT total=%u captured=%u terminal=%d\n", ctx->n, n, ctx->terminal);
	for (i = 0; i < n; i++) {
		struct p60_rec *r = &snap[i];
		int j, m = r->payload_size / 4;
		if (m > 16) m = 16;
		pr_info("p60q6gc: MSG i=%u ver=%u hsz=%u psz=%u ddom=%u sdom=%u sport=%x dport=%x tok=%x op=%08x plen=%d\n",
			i, r->version, r->hdr_size, r->pkt_size, r->dest_domain, r->src_domain,
			r->src_port, r->dest_port, r->token, r->opcode, r->payload_size);
		for (j = 0; j < m; j++)
			pr_info("p60q6gc: W i=%u j=%d v=%08x\n", i, j, p60rd(r->data, r->payload_size, j * 4));
		if (r->opcode == APM_CMD_RSP_GET_CFG && r->payload_size >= 4)
			pr_info("p60q6gc: RSP_GET_CFG status=%08x\n", p60rd(r->data, r->payload_size, 0));
		if (r->payload_size >= 20)
			pr_info("p60q6gc: PARAMHDR iid=%08x pid=%08x psz=%u err=%08x\n",
				p60rd(r->data, r->payload_size, 4), p60rd(r->data, r->payload_size, 8),
				p60rd(r->data, r->payload_size, 12), p60rd(r->data, r->payload_size, 16));
		if (r->payload_size >= 44)
			pr_info("p60q6gc: PATHRSP n=%u src=%08x sp=%u dst=%08x dp=%u delay_us=%u\n",
				p60rd(r->data, r->payload_size, 20), p60rd(r->data, r->payload_size, 24),
				p60rd(r->data, r->payload_size, 28), p60rd(r->data, r->payload_size, 32),
				p60rd(r->data, r->payload_size, 36), p60rd(r->data, r->payload_size, 40));
		if (r->opcode == GPR_BASIC_RSP_RESULT && r->payload_size >= 8)
			pr_info("p60q6gc: BASIC_RESULT reqop=%08x status=%08x\n",
				p60rd(r->data, r->payload_size, 0), p60rd(r->data, r->payload_size, 4));
	}
}

static void __exit p60q6gc_exit(void)
{
	if (live_ctx && live_ctx->terminal) {
		pr_info("p60q6gc: EXIT_FREE terminal=1 n=%u\n", live_ctx->n);
		gpr_free_port(live_port);
		kfree(live_ctx);
		live_ctx = NULL;
		live_port = NULL;
	} else {
		pr_info("p60q6gc: EXIT_UNSAFE_PENDING live=%d\n", !!live_ctx);
	}
}

static int __init p60q6gc_init(void)
{
	struct q6apm *apm;
	struct p60_q6gc_ctx *ctx;
	struct gpr_pkt *pkt;
	struct apm_cmd_header *ch;
	struct apm_module_param_data *pd;
	u32 *num;
	struct p60_path_defn *p;
	int payload_size, rc;
	unsigned long left;

	BUILD_BUG_ON(sizeof(struct apm_module_param_data) != 16);
	BUILD_BUG_ON(sizeof(struct p60_path_defn) != 20);
	if (npaths > 1) { pr_info("p60q6gc: BAD_NPATHS %u\n", npaths); return -EINVAL; }
	apm = READ_ONCE(*(struct q6apm **)gapm);
	pr_info("p60q6gc: RAW storage=%px apm=%px\n", (void *)gapm, apm);
	if (!ptr_ok(apm) || live_ctx) return -ENODEV;
	pr_info("p60q6gc: GDEV %px\n", apm->gdev);
	if (!ptr_ok(apm->gdev)) return -ENODEV;
	ctx = kzalloc(sizeof(*ctx), GFP_KERNEL);
	if (!ctx) return -ENOMEM;
	spin_lock_init(&ctx->lock);
	init_completion(&ctx->done);
	ctx->token = P60_TOKEN;
	ctx->port = gpr_alloc_port(apm->gdev, apm->dev, p60q6gc_cb, ctx);
	if (IS_ERR(ctx->port)) {
		rc = PTR_ERR(ctx->port); pr_info("p60q6gc: PORT_ALLOC_FAIL %d\n", rc);
		kfree(ctx); return rc;
	}
	payload_size = sizeof(struct apm_module_param_data) + sizeof(u32) + (npaths ? sizeof(struct p60_path_defn) : 0);
	pkt = audioreach_alloc_cmd_pkt(payload_size, APM_CMD_GET_CFG, P60_TOKEN, ctx->port->id, APM_MODULE_INSTANCE_ID);
	if (IS_ERR(pkt)) {
		rc = PTR_ERR(pkt); pr_info("p60q6gc: PKT_ALLOC_FAIL %d\n", rc);
		gpr_free_port(ctx->port); kfree(ctx); return rc;
	}
	ch = (void *)pkt + GPR_HDR_SIZE;
	ch->payload_size = payload_size;
	pd = (void *)(ch + 1);
	pd->module_instance_id = APM_MODULE_INSTANCE_ID;
	pd->param_id = P60_PATH_DELAY_PID;
	pd->param_size = sizeof(u32) + (npaths ? sizeof(struct p60_path_defn) : 0);
	pd->error_code = 0;
	num = (void *)(pd + 1);
	*num = npaths;
	if (npaths) {
		p = (void *)(num + 1);
		p->src_iid = src_iid; p->src_port = 0;
		p->dst_iid = dst_iid; p->dst_port = 0; p->delay_us = 0;
	}
	pr_info("p60q6gc: REQ port=%x token=%x opcode=%08x pkt_size=%u cmd_psize=%u param_iid=%x pid=%08x param_psize=%u npaths=%u src=%08x dst=%08x timeout_ms=%u\n",
		ctx->port->id, pkt->hdr.token, pkt->hdr.opcode, pkt->hdr.pkt_size, ch->payload_size,
		pd->module_instance_id, pd->param_id, pd->param_size, *num, src_iid, dst_iid, timeout_ms);
	rc = gpr_send_port_pkt(ctx->port, pkt);
	kfree(pkt);
	pr_info("p60q6gc: SEND rc=%d\n", rc);
	if (rc <= 0) {
		pr_info("p60q6gc: SEND_FAILED_FREED\n");
		gpr_free_port(ctx->port); kfree(ctx); return 0;
	}
	left = wait_for_completion_timeout(&ctx->done, msecs_to_jiffies(timeout_ms));
	pr_info("p60q6gc: WAIT left=%lu terminal=%d n=%u\n", left, ctx->terminal, ctx->n);
	msleep(50);
	p60q6gc_dump(ctx);
	if (!left) {
		pr_info("p60q6gc: TIMEOUT_KEEP_PORT_LOADED\n");
		live_ctx = ctx; live_port = ctx->port;
		return 0;
	}
	pr_info("p60q6gc: SUCCESS_DONE_FREE_ON_EXIT\n");
	live_ctx = ctx; live_port = ctx->port;
	return 0;
}
module_init(p60q6gc_init);
module_exit(p60q6gc_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 read-only APM GET_CFG path-delay diagnostic");
