#!/bin/sh
# d428 (DRM=m): modprobe brings typec/aux_bridge/qmp-combo/drm deps; -> UDC a600000.usb -> p60-usb-gadget OK
# WARNING: loading drm on d428 freezes simplefb display (see STATUS doc); kept disabled in current state
modprobe phy-qcom-qmp-combo
sleep 1
systemctl restart p60-usb-gadget.service
sh /usr/local/sbin/p60-dpi96.sh 2>/dev/null
