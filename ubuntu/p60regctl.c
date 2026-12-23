// SPDX-License-Identifier: GPL-2.0-only
#include <linux/module.h>
#include <linux/regulator/consumer.h>

static char *name = "vreg_l7e_2p8";
module_param(name, charp, 0444);
MODULE_PARM_DESC(name, "regulator name");
static int action = 1; /* 0=status, 1=enable, 2=disable */
module_param(action, int, 0444);
MODULE_PARM_DESC(action, "0=status, 1=enable, 2=disable");
static int persist = 1;
module_param(persist, int, 0444);
MODULE_PARM_DESC(persist, "keep regulator enabled after init");

static struct regulator *reg;

static int __init p60regctl_init(void)
{
	int ret = 0, uv = -1, on = -1;

	reg = regulator_get(NULL, name);
	if (IS_ERR(reg)) {
		pr_err("p60regctl: get %s failed %ld\n", name, PTR_ERR(reg));
		return PTR_ERR(reg);
	}
	if (action == 1) {
		ret = regulator_enable(reg);
		pr_info("p60regctl: enable %s ret=%d\n", name, ret);
	} else if (action == 2) {
		ret = regulator_disable(reg);
		pr_info("p60regctl: disable %s ret=%d\n", name, ret);
	}
	on = regulator_is_enabled(reg);
	uv = regulator_get_voltage(reg);
	pr_info("p60regctl: %s is_enabled=%d voltage=%d\n", name, on, uv);
	if (action == 2)
		ret = 0;
	if (ret < 0)
		return ret;
	if (!persist) {
		regulator_put(reg);
		reg = NULL;
	}
	return 0;
}

static void __exit p60regctl_exit(void)
{
	if (reg)
		regulator_put(reg);
	reg = NULL;
}

module_init(p60regctl_init);
module_exit(p60regctl_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 regulator test helper");
