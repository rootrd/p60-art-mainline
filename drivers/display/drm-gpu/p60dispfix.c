#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>
static const unsigned char p60_disp_dtbo[] = {
#include "p60dispfix.dtbo.inc"
};
static int __init p60dispfix_init(void)
{
    int id = 0, ret;
    ret = of_overlay_fdt_apply(p60_disp_dtbo, sizeof(p60_disp_dtbo), &id, NULL);
    pr_info("p60dispfix: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_disp_dtbo));
    return ret < 0 ? ret : 0;
}
static void __exit p60dispfix_exit(void) { }
module_init(p60dispfix_init);
module_exit(p60dispfix_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 display DT overlay with dynamic phandle fixups");
