#!/bin/bash
set -euo pipefail
mkdir -p /data/p60-system
for d in backgrounds X11 mime gtk-3.0 gtk-4.0 themes gnome-shell gtksourceview-5 tcltk gnome-maps color groff ibus-libpinyin libwacom ghostscript help-langpack iso-codes xml libgweather-4; do
  src="/usr/share/$d"
  dst="/data/p60-system/usr-share-$d"
  [ -d "$src" ] || continue
  if mountpoint -q "$src" || [ -L "$src" ]; then echo "skip $src"; continue; fi
  mkdir -p "$dst"
  if [ -z "$(ls -A "$dst" 2>/dev/null)" ]; then
    cp -a "$src/." "$dst/"
  fi
  sc=$(find "$src" | wc -l); dc=$(find "$dst" | wc -l)
  echo "$d src=$sc dst=$dc"
  [ "$dc" -ge "$sc" ] || { echo "mismatch $d"; exit 1; }
  rm -rf "$src"; mkdir -p "$src"; mount --bind "$dst" "$src"
  grep -qF "$dst $src none bind" /etc/fstab || echo "$dst $src none bind,x-systemd.requires-mounts-for=/data 0 0" >> /etc/fstab
done
sync
df -h /
