// SPDX-License-Identifier: GPL-2.0-only
// p60q6gr: read-only inventory of all live AudioReach graph objects.
#include <linux/module.h>
#include <linux/init.h>
#include <linux/idr.h>
#include <linux/mutex.h>
#include "q6apm.h"

static unsigned long gapm, cardaddr;
module_param(gapm, ulong, 0444);
module_param(cardaddr, ulong, 0444);

static bool ptr_ok(const void *p)
{ return p && (unsigned long)p >= 0xffff000000000000UL; }

static int __init p60q6gr_init(void)
{
	struct q6apm *apm;
	struct audioreach_graph *ag;
	int id, n=0;
	/* gapm is the address of q6apm.c's static pointer, NOT the apm itself. */
	apm=READ_ONCE(*(struct q6apm **)gapm);
	pr_info("p60q6gr: RAW storage=%px apm=%px offset lock=%zu state=%zu graph_idr=%zu inline_size=%zu\n", (void *)gapm, apm, offsetof(struct q6apm,lock), offsetof(struct q6apm,state), offsetof(struct q6apm,graph_idr), sizeof(struct q6apm));
	if (!ptr_ok(apm)) { pr_info("p60q6gr: G_APM_NULL_OR_BAD\n"); return -ENODEV; }
	mutex_lock(&apm->lock);
	idr_for_each_entry(&apm->graph_idr, ag, id) {
		if (!ptr_ok(ag)) continue;
		pr_info("p60q6gr: GRAPH id=%d state=%d start_count=%d info=%px graph=%px\n", id, ag->state, ag->start_count, ag->info, ag->graph);
		n++;
	}
	pr_info("p60q6gr: TOTAL %d apmstate=%u\n", n, apm->state);
	mutex_unlock(&apm->lock);
	return 0;
}
static void __exit p60q6gr_exit(void) { pr_info("p60q6gr: EXIT\n"); }
module_init(p60q6gr_init); module_exit(p60q6gr_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 read-only AudioReach graph inventory");
