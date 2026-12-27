#!/bin/sh
# Install safe GPU+KMS bring-up as p60-display-up service.
set -e
D=/root/p60displaytry
[ -f /usr/local/sbin/p60-display-up.sh ] && cp -f /usr/local/sbin/p60-display-up.sh /opt/p60display-up.sh.pre_drmfix.bak 2>/dev/null || true
cp -f "$D/drm_full_up.sh" /usr/local/sbin/p60-display-up.sh
chmod 0755 /usr/local/sbin/p60-display-up.sh
cat > /etc/systemd/system/p60-display-up.service <<'EOF'
[Unit]
Description=P60 GPU+KMS display bring-up (gpuovl + dispfix + msm + panel + lightdm)
After=multi-user.target network.target systemd-udev-settle.service
Wants=systemd-udev-settle.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/p60-display-up.sh
TimeoutSec=120

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable p60-display-up.service
echo INSTALL_DONE
