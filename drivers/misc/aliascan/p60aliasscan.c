#include <linux/module.h>
#include <linux/slab.h>
#include <linux/init.h>
static unsigned long addr;
module_param(addr, ulong, 0);
static void *p60_alias_alloc(u64 size, u64 align) { return kzalloc(size, GFP_KERNEL); }
static int __init p60aliasscan_init(void)
{
    void (*fn)(void *(*)(u64, u64));
    if (!addr) { pr_warn("p60aliasscan: no addr\n"); return -EINVAL; }
    fn = (void *)addr;
    fn(p60_alias_alloc);
    pr_info("p60aliasscan: called of_alias_scan at %px\n", (void *)addr);
    return 0;
}
static void __exit p60aliasscan_exit(void) { }
module_init(p60aliasscan_init);
module_exit(p60aliasscan_exit);
MODULE_LICENSE("GPL");
