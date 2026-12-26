#!/bin/bash
set -e
A=/data/adapters
install -d -m 755 /usr/local/lib /usr/local/sbin
install -m 644 "$A/p60-ssc-probe.py" /usr/local/lib/p60-ssc-probe.py
install -m 755 "$A/p60-hapticd.py" /usr/local/sbin/p60-hapticd.py
install -m 755 "$A/p60-steinerd.py" /usr/local/sbin/p60-steinerd.py
install -m 644 "$A/p60-hapticd.service" /etc/systemd/system/p60-hapticd.service
install -m 644 "$A/p60-steinerd.service" /etc/systemd/system/p60-steinerd.service
install -m 644 "$A/p60-adapters.conf" /etc/dbus-1/system.d/p60-adapters.conf
systemctl reload dbus 2>/dev/null || kill -HUP $(pidof dbus-daemon | awk "{print $1}") 2>/dev/null || true
mkdir -p /etc/systemd/system/denial.service.d
cat > /etc/systemd/system/denial.service.d/10-p60-adapters.conf <<'EOS'
[Unit]
After=p60-steinerd.service p60-hapticd.service
Wants=p60-steinerd.service p60-hapticd.service
EOS
systemctl daemon-reload
systemctl enable p60-steinerd.service p60-hapticd.service
systemctl restart p60-steinerd.service p60-hapticd.service
sleep 3
systemctl status p60-steinerd.service p60-hapticd.service --no-pager -l | head -40
echo ===steinerd_log
journalctl -u p60-steinerd --no-pager | tail -20
echo ===hapticd_log
journalctl -u p60-hapticd --no-pager | tail -10
