#!/bin/bash
E="XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus"
runuser -u p60 -- env $E gsettings set sm.puri.phosh.osk completion-mode "['manual']"
runuser -u p60 -- env $E gsettings set org.gnome.desktop.input-sources sources "[('xkb', 'us'), ('ibus', 'pipe:zh_CN')]"
echo "sources=$(runuser -u p60 -- env $E gsettings get org.gnome.desktop.input-sources sources)"
echo "mode=$(runuser -u p60 -- env $E gsettings get sm.puri.phosh.osk completion-mode)"
echo "cmd=$(runuser -u p60 -- env $E gsettings get sm.puri.phosh.osk.Completers.Pipe command)"
systemctl restart phosh.service
sleep 9
echo "phosh=$(systemctl is-active phosh.service)"
ps -ef | grep -E "phosh-osk|ibus-daemon" | grep -v grep
PID=$(pgrep -u p60 -x phosh-osk-stub | head -1)
echo "osk_pid=$PID"
tr '\0' '\n' < /proc/$PID/environ 2>/dev/null | grep -E 'POS_DEBUG|LANG|LANGUAGE'
echo "=== osk logs ==="
journalctl -b _UID=1000 --no-pager -n 120 | grep -iE "osk|completer|pipe|ibus|pinyin|layout" | tail -30
