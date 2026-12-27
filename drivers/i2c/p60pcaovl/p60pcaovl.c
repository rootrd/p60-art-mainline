#include <linux/module.h>
#include <linux/of.h>
#include <linux/init.h>

static const unsigned char p60_pca_dtbo[] = {
#include "p60pcaovl.dtbo.inc"
};

static int __init p60pcaovl_init(void)
{
	int id = 0, ret;

	ret = of_overlay_fdt_apply(p60_pca_dtbo, sizeof(p60_pca_dtbo), &id, NULL);
	pr_info("p60pcaovl: apply ret=%d id=%d size=%zu\n", ret, id, sizeof(p60_pca_dtbo));
	return ret < 0 ? ret : 0;
}

static void __exit p60pcaovl_exit(void) { }

module_init(p60pcaovl_init);
module_exit(p60pcaovl_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 enable PCA6416 GPIO expander on i2c0");
