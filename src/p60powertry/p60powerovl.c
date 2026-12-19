#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>
#include <linux/kernel.h>
static const unsigned char p60_power_dtbo[] = {
#include "p60power.dtbo.inc"
};
static int __init p60powerovl_init(void)
{
    int id = 0, ret;
    ret = of_overlay_fdt_apply(p60_power_dtbo, sizeof(p60_power_dtbo), &id, NULL);
    pr_info("p60powerovl: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_power_dtbo));
    return ret < 0 ? ret : 0;
}
static void __exit p60powerovl_exit(void) { }
module_init(p60powerovl_init);
module_exit(p60powerovl_exit);
MODULE_LICENSE("GPL");
