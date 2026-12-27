// SPDX-License-Identifier: GPL-2.0-only
// p60q6mi: read-only inventory of host-side topology metadata for live graphs.
#include <linux/module.h>
#include <linux/init.h>
#include <linux/idr.h>
#include <linux/mutex.h>
#include <linux/list.h>
#include "q6apm.h"

static unsigned long gapm;
module_param(gapm, ulong, 0444);

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }

static void dump_info(struct audioreach_graph_info *info)
{
	struct list_head *p, *q, *r;
	struct list_head *sgh = &info->sg_list;
	struct audioreach_sub_graph *sg;
	struct audioreach_container *c;
	struct audioreach_module *m;
	unsigned int ns = 0, nc, nm, i;

	pr_info("p60q6mi: INFO info=%px id=%d nsub=%u dpcm=%08x:%u->%08x:%u\n",
		info, info->id, info->num_sub_graphs, info->src_mod_inst_id,
		info->src_mod_op_port_id, info->dst_mod_inst_id, info->dst_mod_ip_port_id);
	if (info->num_sub_graphs > 64) { pr_info("p60q6mi: BAD_NSUB\n"); return; }
	if (!ptr_ok(sgh->next)) { pr_info("p60q6mi: BAD_SG_HEAD_NEXT %px\n", sgh->next); return; }
	for (p = sgh->next; p != sgh && ns < 64; p = p->next, ns++) {
		if (!ptr_ok(p)) { pr_info("p60q6mi: BAD_SG_NODE %px\n", p); return; }
		sg = list_entry(p, struct audioreach_sub_graph, node);
		pr_info("p60q6mi: SG g=%d i=%u ptr=%px id=%08x dir=%u perf=%08x scen=%08x ncont=%u info=%px\n",
			info->id, ns, sg, sg->sub_graph_id, sg->direction, sg->perf_mode,
			sg->scenario_id, sg->num_containers, sg->info);
		if (sg->num_containers > 64) { pr_info("p60q6mi: BAD_NCONT\n"); continue; }
		if (!ptr_ok(sg->container_list.next)) { pr_info("p60q6mi: BAD_CONT_HEAD_NEXT %px\n", sg->container_list.next); continue; }
		for (q = sg->container_list.next, nc = 0; q != &sg->container_list && nc < 64; q = q->next, nc++) {
			if (!ptr_ok(q)) { pr_info("p60q6mi: BAD_CONT_NODE %px\n", q); break; }
			c = list_entry(q, struct audioreach_container, node);
			pr_info("p60q6mi: CONT sg=%08x i=%u ptr=%px id=%08x cap=%08x pos=%u stack=%u proc=%u nmod=%u\n",
				sg->sub_graph_id, nc, c, c->container_id, c->capability_id,
				c->graph_pos, c->stack_size, c->proc_domain, c->num_modules);
			if (c->num_modules > 256) { pr_info("p60q6mi: BAD_NMOD\n"); continue; }
			if (!ptr_ok(c->modules_list.next)) { pr_info("p60q6mi: BAD_MOD_HEAD_NEXT %px\n", c->modules_list.next); continue; }
			for (r = c->modules_list.next, nm = 0; r != &c->modules_list && nm < 256; r = r->next, nm++) {
				if (!ptr_ok(r)) { pr_info("p60q6mi: BAD_MOD_NODE %px\n", r); break; }
				m = list_entry(r, struct audioreach_module, node);
				pr_info("p60q6mi: MOD sg=%08x cont=%08x i=%u ptr=%px mid=%08x iid=%08x in=%u out=%u nconn=%u\n",
					sg->sub_graph_id, c->container_id, nm, m, m->module_id, m->instance_id,
					m->in_port, m->out_port, m->num_connections);
				if (m->num_connections <= AR_MAX_MOD_LINKS) {
					for (i = 0; i < m->num_connections; i++)
						pr_info("p60q6mi: CONN srcmid=%08x src_iid=%08x op=%u dst_iid=%08x ip=%u\n",
							m->module_id, m->instance_id, m->src_mod_op_port_id[i],
							m->dst_mod_inst_id[i], m->dst_mod_ip_port_id[i]);
				}
			}
		}
	}
}

static int __init p60q6mi_init(void)
{
	struct q6apm *apm;
	struct audioreach_graph *ag;
	struct audioreach_graph_info *info;
	int id, n = 0, ni = 0;
	/* gapm is the address of the q6apm.c static pointer storage. */
	apm = READ_ONCE(*(struct q6apm **)gapm);
	pr_info("p60q6mi: RAW storage=%px apm=%px\n", (void *)gapm, apm);
	if (!ptr_ok(apm)) { pr_info("p60q6mi: G_APM_NULL_OR_BAD\n"); return -ENODEV; }
	mutex_lock(&apm->lock);
	idr_for_each_entry(&apm->graph_idr, ag, id) {
		if (!ptr_ok(ag)) continue;
		pr_info("p60q6mi: GRAPH id=%d ptr=%px start=%d state=%d info=%px graph=%px\n",
			id, ag, ag->start_count, ag->state, ag->info, ag->graph);
		if (ptr_ok(ag->info)) dump_info(ag->info);
		else pr_info("p60q6mi: BAD_INFO\n");
		n++;
	}
	pr_info("p60q6mi: TOTAL %d\n", n);
	idr_for_each_entry(&apm->graph_info_idr, info, id) {
		if (!ptr_ok(info)) continue;
		pr_info("p60q6mi: INFOLIST id=%d ptr=%px\n", id, info);
		dump_info(info);
		ni++;
	}
	pr_info("p60q6mi: INFO_TOTAL %d\n", ni);
	mutex_unlock(&apm->lock);
	return 0;
}
static void __exit p60q6mi_exit(void) { pr_info("p60q6mi: EXIT\n"); }
module_init(p60q6mi_init); module_exit(p60q6mi_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 read-only host AudioReach graph topology inventory");
