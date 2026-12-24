#!/bin/bash
pkill -f '^gnome-text-editor' 2>/dev/null || true
cat > /home/p60/.config/autostart/sm.puri.OSK0.desktop <<'DESK'
[Desktop Entry]
Type=Application
Name=On-screen keyboard stub (P60 pinyin completion)
Comment=On-screen keyboard stub with forced completion for libpinyin pipe
Exec=/usr/bin/env POS_DEBUG=force-completion G_MESSAGES_DEBUG=pos-input-surface,pos-completer-pipe,pos-completer-manager /usr/bin/phosh-osk-stub --allow-replacement
Categories=System;GNOME;Core;
OnlyShowIn=Phosh;
Icon=input-keyboard-symbolic
NoDisplay=true
X-GNOME-Autostart-Phase=Panel
X-GNOME-Provides=inputmethod
X-GNOME-Autostart-Notify=true
X-GNOME-AutoRestart=true
X-Phosh-UsesFeedback=true
DESK
chown p60:p60 /home/p60/.config/autostart/sm.puri.OSK0.desktop
systemctl restart phosh.service
sleep 9
echo "phosh=$(systemctl is-active phosh.service)"
journalctl -b _UID=1000 --no-pager -n 160 | grep -iE "osk|completer|pipe|layout|pinyin" | tail -40
