// SPDX-License-Identifier: GPL-2.0-only
/*
 * HISTORICAL DIAGNOSTIC ONLY (do not load on P60):
 * TLMM GPIO82 is the WCN6855 SW_CTRL output (host input). Driving it from
 * the SoC contends with the chip output and can crash the BT controller.
 * Kept for reference; see P60_BLUETOOTH_RF_TX_INVESTIGATION_2026-12-23.md.
 */
#include <linux/module.h>
#include <linux/gpio.h>
#include <linux/gpio/consumer.h>

static int gpio_num = 594; /* TLMM GPIO82 has global gpio base 512 */
module_param(gpio_num, int, 0644);
MODULE_PARM_DESC(gpio_num, "GPIO number to drive (default 594 = TLMM GPIO82)");
static int value = 1;
module_param(value, int, 0644);
MODULE_PARM_DESC(value, "raw output value 0/1");
static int persist = 0;
module_param(persist, int, 0644);
MODULE_PARM_DESC(persist, "keep reference after module init");

static struct gpio_desc *desc;

static int __init p60btgpio_init(void)
{
	desc = gpio_to_desc(gpio_num);
	if (!desc) {
		pr_err("p60btgpio: invalid gpio %d\n", gpio_num);
		return -EINVAL;
	}
	gpiod_direction_output_raw(desc, value);
	gpiod_set_raw_value(desc, value);
	pr_info("p60btgpio: gpio%d set raw value %d\n", gpio_num, value);
	if (!persist)
		desc = NULL;
	return 0;
}

static void __exit p60btgpio_exit(void)
{
	desc = NULL;
}

module_init(p60btgpio_init);
module_exit(p60btgpio_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 WCN BT switch GPIO helper");
