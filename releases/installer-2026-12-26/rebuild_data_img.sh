#!/bin/bash
set -euo pipefail
B=/data/install-build
echo "=== rebuild data $(date -Is) ==="
USED_MB=$(du -sm "$B/data" | awk '{print $1}')
IMG_GIB=$(( (USED_MB + 2048 + 1023) / 1024 )); [ "$IMG_GIB" -lt 8 ] && IMG_GIB=8
echo "used_mb=$USED_MB img_gib=$IMG_GIB"
rm -f "$B/data.img" "$B/data.img.gz"
truncate -s "${IMG_GIB}G" "$B/data.img"
mkfs.ext4 -q -F -L p60data -d "$B/data" "$B/data.img"
e2fsck -fn "$B/data.img" > "$B/data.e2fsck.txt" 2>&1 || { tail -30 "$B/data.e2fsck.txt"; exit 1; }
dumpe2fs -h "$B/data.img" 2>/dev/null | grep -E 'Filesystem volume name|Block count|Free blocks|Inode count|Free inodes|Filesystem UUID' || true
sha256sum "$B/data.img" | tee "$B/data.img.sha256.raw"
echo "first4m $(head -c 4194304 "$B/data.img" | sha256sum | awk '{print $1}')"
echo "last4m $(tail -c 4194304 "$B/data.img" | sha256sum | awk '{print $1}')"
gzip -1 -c "$B/data.img" > "$B/data.img.gz"
sync
ls -lh "$B/data.img" "$B/data.img.gz"
echo "=== REBUILD_DATA_DONE $(date -Is) ==="
