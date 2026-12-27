// SPDX-License-Identifier: GPL-2.0-only
#include <linux/module.h>
#include <linux/timer.h>
#include <linux/reboot.h>

static int seconds = 45;
module_param(seconds, int, 0444);
MODULE_PARM_DESC(seconds, "reboot after N seconds unless module is unloaded");

static struct timer_list p60_timer;

static void p60_failsafe_timeout(struct timer_list *t)
{
	pr_emerg("p60failsafe: timeout, rebooting\n");
	emergency_restart();
}

static int __init p60failsafe_init(void)
{
	timer_setup(&p60_timer, p60_failsafe_timeout, 0);
	mod_timer(&p60_timer, jiffies + msecs_to_jiffies(seconds * 1000));
	pr_info("p60failsafe: armed %ds\n", seconds);
	return 0;
}

static void __exit p60failsafe_exit(void)
{
	timer_delete_sync(&p60_timer);
	pr_info("p60failsafe: disarmed\n");
}

module_init(p60failsafe_init);
module_exit(p60failsafe_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 test failsafe reboot timer");
