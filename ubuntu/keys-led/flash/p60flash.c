// SPDX-License-Identifier: GPL-2.0-only
#include <linux/module.h>
#include <linux/of.h>
#include <linux/of_platform.h>
#include <linux/platform_device.h>

/* PM8350C flash/torch LED controller (4 channels) overlay + parent fix. */
static const unsigned char p60_flash_dtbo[] = {
#include "p60flash.dtbo.inc"
};

static int __init p60flash_init(void)
{
	struct device_node *np, *gpio_np;
	struct platform_device *bad, *gpdev, *newdev;
	struct device *parent;
	struct platform_device_info pdevinfo = {};
	int id = 0, ret;

	ret = of_overlay_fdt_apply(p60_flash_dtbo, sizeof(p60_flash_dtbo), &id, NULL);
	pr_info("p60flash: overlay ret=%d id=%d\n", ret, id);
	if (ret < 0)
		return ret;

	np = of_find_node_by_path("/soc@0/spmi@c400000/pmic@2/p60-flash");
	if (!np)
		return -ENODEV;

	bad = of_find_device_by_node(np);
	if (bad)
		platform_device_unregister(bad);

	gpio_np = of_find_node_by_path("/soc@0/spmi@c400000/pmic@2/gpio@8800");
	if (!gpio_np) {
		of_node_put(np);
		return -ENODEV;
	}
	gpdev = of_find_device_by_node(gpio_np);
	of_node_put(gpio_np);
	if (!gpdev) {
		of_node_put(np);
		return -ENODEV;
	}
	parent = get_device(gpdev->dev.parent);

	pdevinfo.parent = parent;
	pdevinfo.fwnode = of_fwnode_handle(np);
	pdevinfo.name = "p60-flash";
	pdevinfo.id = PLATFORM_DEVID_AUTO;
	newdev = platform_device_register_full(&pdevinfo);
	put_device(&gpdev->dev);
	of_node_put(np);
	if (IS_ERR(newdev)) {
		put_device(parent);
		return PTR_ERR(newdev);
	}
	pr_info("p60flash: created %s parent=%s\n", dev_name(&newdev->dev),
		dev_name(parent));
	put_device(parent);
	return 0;
}

static void __exit p60flash_exit(void) { }

module_init(p60flash_init);
module_exit(p60flash_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 PM8350C flash LED overlay and parent fix");
