#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>
#include <linux/kernel.h>
static const unsigned char p60_slpi_dtbo[] = {
#include "p60slpi.dtbo.inc"
};
static int __init p60slpiovl_init(void)
{
    int id = 0, ret;
    ret = of_overlay_fdt_apply(p60_slpi_dtbo, sizeof(p60_slpi_dtbo), &id, NULL);
    pr_info("p60slpiovl: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_slpi_dtbo));
    return ret < 0 ? ret : 0;
}
static void __exit p60slpiovl_exit(void) { }
module_init(p60slpiovl_init);
module_exit(p60slpiovl_exit);
MODULE_LICENSE("GPL");
