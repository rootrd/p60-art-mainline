#!/bin/bash
set -euo pipefail
echo "=== start $(date) ==="
df -h /
# 1) move old root screenshots out of rootfs
mkdir -p /data/backups/root-old-xwd-20261225
shopt -s nullglob
xwds=(/root/*.xwd)
if [ ${#xwds[@]} -gt 0 ]; then
  mv "${xwds[@]}" /data/backups/root-old-xwd-20261225/
  echo "moved ${#xwds[@]} xwd files"
fi
# 2) migrate selected /usr/share subdirs to /data and bind mount
mkdir -p /data/p60-system
for d in fonts icons locale locale-langpack help poppler i18n ibus-table perl; do
  src="/usr/share/$d"
  dst="/data/p60-system/usr-share-$d"
  [ -d "$src" ] || { echo "skip missing $src"; continue; }
  if mountpoint -q "$src"; then echo "already mounted $src"; continue; fi
  if [ -L "$src" ]; then echo "symlink skip $src -> $(readlink "$src")"; continue; fi
  mkdir -p "$dst"
  if [ -d "$dst" ] && [ -n "$(ls -A "$dst" 2>/dev/null)" ]; then
    echo "destination already populated: $dst (skip copy)"
  else
    echo "copying $src -> $dst"
    cp -a "$src/." "$dst/"
  fi
  # verify at least file counts match roughly (allow hidden)
  sc=$(find "$src" | wc -l); dc=$(find "$dst" | wc -l)
  echo "$d files src=$sc dst=$dc"
  if [ "$dc" -lt "$sc" ]; then echo "ERROR file count mismatch for $d"; exit 1; fi
  rm -rf "$src"
  mkdir -p "$src"
  mount --bind "$dst" "$src"
  grep -qF "$dst $src none bind" /etc/fstab || echo "$dst $src none bind,x-systemd.requires-mounts-for=/data 0 0" >> /etc/fstab
done
# 3) vacuum journal a little
journalctl --vacuum-size=8M >/dev/null 2>&1 || true
sync
echo "=== after ==="
df -h /
findmnt -R / -o TARGET,SOURCE,FSTYPE | grep -E 'p60-system|/data' || true
tail -15 /etc/fstab
