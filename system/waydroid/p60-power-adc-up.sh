#!/bin/sh
set -u
R=$(uname -r)
PWMOD=/opt/p60power/modules; [ -d "$PWMOD/$R" ] && PWMOD="$PWMOD/$R"
PWR=/root/p60power; [ -d "$PWR/$R" ] && PWR="$PWR/$R"
AUDMOD=/opt/p60audio/modules; [ -d "$AUDMOD/$R" ] && AUDMOD="$AUDMOD/$R"
ADSPMOD=/opt/p60adsp/modules; [ -d "$ADSPMOD/$R" ] && ADSPMOD="$ADSPMOD/$R"
ADCDIR=/opt/p60adc; [ -d "$ADCDIR/$R" ] && ADCDIR="$ADCDIR/$R"
LOG=/var/log/p60-power-adc.log
exec >>"$LOG" 2>&1
echo "=== $(date -Is) p60 power/adc start ==="
load() {
  mod="$1"; name="$2"
  grep -q "^${name} " /proc/modules 2>/dev/null && { echo "already loaded $name"; return 0; }
  echo "loading $name from $mod"
  insmod "$mod" || echo "load failed $name rc=$?"
}
# GLINK transport and ADSP remoteproc must be present before PMIC GLINK.
load $PWMOD/qcom_glink_smem.ko qcom_glink_smem
load $PWR/p60powerovl.ko p60powerovl
load $AUDMOD/qmi_helpers.ko qmi_helpers
load $ADSPMOD/qcom_sysmon.ko qcom_sysmon
load $ADSPMOD/qcom_q6v5.ko qcom_q6v5
load $ADSPMOD/mdt_loader.ko mdt_loader
load $ADSPMOD/qcom_pil_info.ko qcom_pil_info
load $ADSPMOD/qcom_common.ko qcom_common
load $ADSPMOD/qcom_q6v5_pas.ko qcom_q6v5_pas
load $ADSPMOD/p60adspovl.ko p60adspovl
# Wait for the ADSP remoteproc and its PMIC GLINK rpmsg endpoint.
i=0
while [ "$i" -lt 20 ]; do
  if find /sys/bus/rpmsg/devices -maxdepth 1 -mindepth 1 -name '*PMIC_RTR_ADSP_APPS*' -print -quit 2>/dev/null | grep -q .; then
    echo "PMIC GLINK rpmsg ready after ${i}s"
    break
  fi
  sleep 1
  i=$((i + 1))
done
if ! find /sys/bus/rpmsg/devices -maxdepth 1 -mindepth 1 -name '*PMIC_RTR_ADSP_APPS*' -print -quit 2>/dev/null | grep -q .; then
  echo "WARNING: PMIC GLINK rpmsg endpoint not ready"
fi
load $AUDMOD/qcom_pdr_msg.ko qcom_pdr_msg
load $AUDMOD/pdr_interface.ko pdr_interface
load $PWR/pmic_glink.ko pmic_glink
load $PWR/qcom_battmgr.ko qcom_battmgr
# Raise SDP input current limit from PMIC default 100mA to 500mA.
i=0
while [ "$i" -lt 10 ]; do
  if [ -e /sys/class/power_supply/qcom-battmgr-usb/input_current_limit ]; then
    online=$(cat /sys/class/power_supply/qcom-battmgr-usb/online 2>/dev/null || echo 0)
    cur=$(cat /sys/class/power_supply/qcom-battmgr-usb/input_current_limit 2>/dev/null || echo 100000)
    if [ "$online" = "1" ] && [ "$cur" -lt 500000 ] 2>/dev/null; then
      echo 500000 > /sys/class/power_supply/qcom-battmgr-usb/input_current_limit 2>/dev/null || true
    fi
    break
  fi
  sleep 1; i=$((i+1))
done
# ADC/temperature IIO chain.
load $ADCDIR/p60adcovl.ko p60adcovl
load $ADCDIR/qcom-vadc-common.ko qcom_vadc_common
load $ADCDIR/qcom-spmi-adc5.ko qcom_spmi_adc5
sleep 2
load $ADCDIR/p60adcovl2.ko p60adcovl2
sleep 1
DEV=c400000.spmi:pmic@0:adc@3100
# The overlay can recreate the device without a driver-link entry. Unbind
# through the platform device path when already bound, then always request bind.
if [ -e /sys/bus/platform/devices/$DEV/driver ]; then
  echo "$DEV" > /sys/bus/platform/drivers/qcom-spmi-adc5/unbind || true
  sleep 1
fi
load $ADCDIR/p60adcfix.ko p60adcfix
sleep 1
if [ -e /sys/bus/platform/devices/$DEV ]; then
  echo "$DEV" > /sys/bus/platform/drivers/qcom-spmi-adc5/bind || true
fi
sleep 1
echo "power supplies:"
ls -d /sys/class/power_supply/* 2>/dev/null || true
for d in /sys/class/power_supply/qcom-battmgr-bat /sys/class/power_supply/qcom-battmgr-usb; do
  [ -d "$d" ] || continue
  for f in status capacity voltage_now current_now temp online; do
    [ -e "$d/$f" ] || continue
    v=$(cat "$d/$f" 2>/dev/null) && echo "$d/$f=$v" || echo "$d/$f=EAGAIN"
  done
done
echo "iio inputs: $(find -L /sys/bus/iio/devices -maxdepth 2 -name "*_input" 2>/dev/null | wc -l)"
echo "=== $(date -Is) p60 power/adc done ==="
