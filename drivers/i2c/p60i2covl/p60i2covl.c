#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>

static const unsigned char p60_i2c_dtbo[] = {
#include "p60i2covl.dtbo.inc"
};

static int __init p60i2covl_init(void)
{
	int id = 0, ret;

	ret = of_overlay_fdt_apply(p60_i2c_dtbo, sizeof(p60_i2c_dtbo), &id, NULL);
	pr_info("p60i2covl: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_i2c_dtbo));
	return ret < 0 ? ret : 0;
}

static void __exit p60i2covl_exit(void) { }

module_init(p60i2covl_init);
module_exit(p60i2covl_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 enable qupv3 i2c1 (haptics) and i2c9 (NFC)");
