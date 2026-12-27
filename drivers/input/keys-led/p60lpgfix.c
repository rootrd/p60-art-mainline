// SPDX-License-Identifier: GPL-2.0-only
#include <linux/module.h>
#include <linux/of.h>
#include <linux/of_platform.h>
#include <linux/platform_device.h>

/*
 * Overlay-added platform devices are created with no parent, so the
 * leds-qcom-lpg driver cannot find the PMIC regmap via dev.parent.
 * Recreate the p60-lpg platform device with the SPMI PMIC device as parent.
 */
static int __init p60lpgfix_init(void)
{
	struct device_node *np, *gpio_np;
	struct platform_device *bad, *gpdev, *newdev;
	struct device *parent;
	struct platform_device_info pdevinfo = {};

	np = of_find_node_by_path("/soc@0/spmi@c400000/pmic@2/p60-lpg");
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
	pdevinfo.name = "p60-lpg";
	pdevinfo.id = PLATFORM_DEVID_AUTO;

	newdev = platform_device_register_full(&pdevinfo);
	put_device(&gpdev->dev);
	of_node_put(np);
	if (IS_ERR(newdev)) {
		put_device(parent);
		return PTR_ERR(newdev);
	}
	pr_info("p60lpgfix: created %s parent=%s\n",
		dev_name(&newdev->dev), dev_name(parent));
	put_device(parent);
	return 0;
}

static void __exit p60lpgfix_exit(void) { }

module_init(p60lpgfix_init);
module_exit(p60lpgfix_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 PM8350C LPG platform device parent fix");
