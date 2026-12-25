from pathlib import Path
p = Path('/root/linux-7.3.11-p60/drivers/power/supply/qcom_battmgr.c')
s = p.read_text()

# 1) Fix BATT_STATUS property GET: firmware returns bitmask (BIT0 discharging, BIT1 charging)
old = '''\t\tcase BATT_STATUS:
\t\t\tbattmgr->status.status = le32_to_cpu(resp->intval.value);
\t\t\tbreak;
'''
new = '''\t\tcase BATT_STATUS: {
\t\t\tunsigned int state = le32_to_cpu(resp->intval.value);

\t\t\tif (state & BIT(1))
\t\t\t\tbattmgr->status.status = POWER_SUPPLY_STATUS_CHARGING;
\t\t\telse if (state & BIT(0))
\t\t\t\tbattmgr->status.status = POWER_SUPPLY_STATUS_DISCHARGING;
\t\t\telse
\t\t\t\tbattmgr->status.status = POWER_SUPPLY_STATUS_NOT_CHARGING;
\t\t\tbreak;
\t\t}
'''
assert old in s, 'BATT_STATUS anchor not found'
s = s.replace(old, new, 1)

# 2) Remove P60-only current sign inversion: firmware uses normal sign convention
old2 = '''\t\tcase BATT_CURR_NOW:
\t\t\tbattmgr->status.current_now = le32_to_cpu(resp->intval.value);
\t\t\tif (battmgr->variant == QCOM_BATTMGR_SM8350 && of_machine_is_compatible("huawei,p60-art"))
\t\t\t\tbattmgr->status.current_now = -battmgr->status.current_now;
\t\t\tbreak;
'''
new2 = '''\t\tcase BATT_CURR_NOW:
\t\t\tbattmgr->status.current_now = le32_to_cpu(resp->intval.value);
\t\t\tbreak;
'''
assert old2 in s, 'BATT_CURR_NOW anchor not found'
s = s.replace(old2, new2, 1)

# 3) Compute sane POWER_NOW from voltage/current instead of bogus firmware field
old3 = '''\tcase POWER_SUPPLY_PROP_POWER_NOW:
\t\tval->intval = battmgr->status.power_now;
\t\tbreak;
'''
new3 = '''\tcase POWER_SUPPLY_PROP_POWER_NOW: {
\t\ts64 power = (s64)battmgr->status.voltage_now * battmgr->status.current_now / 1000000;

\t\tval->intval = power < 0 ? -power : power;
\t\tbreak;
\t}
'''
assert old3 in s, 'POWER_NOW getter anchor not found'
s = s.replace(old3, new3, 1)

# 4) Add USB input current limit setter (PMIC GLINK BATTMGR_USB_PROPERTY_SET 0x33)
old4 = '''static const enum power_supply_property sm8350_usb_props[] = {
'''
new4 = '''static int qcom_battmgr_usb_set_property(struct power_supply *psy,
\t\t\t\t\t enum power_supply_property psp,
\t\t\t\t\t const union power_supply_propval *val)
{
\tstruct qcom_battmgr *battmgr = power_supply_get_drvdata(psy);
\tint ret;

\tif (!battmgr->service_up)
\t\treturn -EAGAIN;

\tif (psp != POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT)
\t\treturn -EINVAL;

\tmutex_lock(&battmgr->lock);
\tret = qcom_battmgr_request_property(battmgr, BATTMGR_USB_PROPERTY_SET,
\t\t\t\t\t    USB_INPUT_CURR_LIMIT, val->intval);
\tif (!ret)
\t\tbattmgr->usb.current_limit = val->intval;
\tmutex_unlock(&battmgr->lock);

\treturn ret;
}

static int qcom_battmgr_usb_property_is_writeable(struct power_supply *psy,
\t\t\t\t\t\t  enum power_supply_property psp)
{
\treturn psp == POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT ? 1 : 0;
}

static const enum power_supply_property sm8350_usb_props[] = {
'''
assert old4 in s, 'sm8350_usb_props anchor not found'
s = s.replace(old4, new4, 1)

old5 = '''\t.get_property = qcom_battmgr_usb_get_property,
\t.usb_types = BIT(POWER_SUPPLY_USB_TYPE_UNKNOWN) |
'''
new5 = '''\t.get_property = qcom_battmgr_usb_get_property,
\t.set_property = qcom_battmgr_usb_set_property,
\t.property_is_writeable = qcom_battmgr_usb_property_is_writeable,
\t.usb_types = BIT(POWER_SUPPLY_USB_TYPE_UNKNOWN) |
'''
assert old5 in s, 'sm8350_usb_psy_desc anchor not found'
s = s.replace(old5, new5, 1)

# 5) Handle SET responses in sm8350 callback
old6 = '''\tcase BATTMGR_REQUEST_NOTIFICATION:
\tcase BATTMGR_CHG_CTRL_LIMIT_EN:
\t\tbattmgr->error = 0;
\t\tbreak;
'''
new6 = '''\tcase BATTMGR_USB_PROPERTY_SET:
\t\tbattmgr->error = le32_to_cpu(resp->intval.result);
\t\tbreak;
\tcase BATTMGR_REQUEST_NOTIFICATION:
\tcase BATTMGR_CHG_CTRL_LIMIT_EN:
\t\tbattmgr->error = 0;
\t\tbreak;
'''
assert old6 in s, 'callback anchor not found'
s = s.replace(old6, new6, 1)

p.write_text(s)
print('qcom_battmgr status/current/power/usb-current-limit patched')
