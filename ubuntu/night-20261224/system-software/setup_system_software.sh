#!/bin/bash
# System-level desktop locale + Plyra launcher entry.
mkdir -p /usr/local/share/applications
cat > /usr/local/share/applications/plyra-preview.desktop <<'DESK'
[Desktop Entry]
Type=Application
Name=Plyra Mobile
Name[zh_CN]=Plyra 移动预览
Comment=Touch-first mobile shell preview (Godot 4.8 / Vulkan / quantum wallpapers)
Comment[zh_CN]=触摸优先的移动桌面预览（Godot 4.8 / Vulkan / 量子壁纸）
Exec=/usr/local/bin/plyra-preview-start.sh
Icon=applications-system
Terminal=false
Categories=System;Utility;
StartupNotify=true
DESK
chmod 644 /usr/local/share/applications/plyra-preview.desktop
update-desktop-database /usr/local/share/applications >/dev/null 2>&1 || true
# System-wide Chinese locale for apps outside Phosh too.
if ! grep -q '^LANG=zh_CN.UTF-8' /etc/default/locale 2>/dev/null; then
  printf 'LANG=zh_CN.UTF-8\nLANGUAGE=zh_CN:zh\n' > /etc/default/locale
fi
echo "--- locale ---"; cat /etc/default/locale
echo "--- desktop entry ---"; cat /usr/local/share/applications/plyra-preview.desktop
echo "--- osk/ibus state ---"
E="XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus"
runuser -u p60 -- env $E gsettings get org.gnome.desktop.input-sources sources
runuser -u p60 -- env $E gsettings get sm.puri.phosh.osk completion-mode
runuser -u p60 -- env $E gsettings get sm.puri.phosh.osk.Completers.Pipe command
