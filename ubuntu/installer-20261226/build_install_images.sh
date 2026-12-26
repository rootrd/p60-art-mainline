#!/bin/bash
set -uo pipefail
B=/data/install-build
LOG=$B/build.log
mkdir -p "$B"
exec > >(tee -a "$LOG") 2>&1
echo "=== START $(date -Is) ==="
set -e

# Stop Android before snapshotting /data so its image files are quiescent.
systemctl stop waydroid-container 2>/dev/null || true
sleep 1

rm -rf "$B/rootfs" "$B/data" "$B"/*.img "$B"/*.gz "$B"/*.sha256 "$B"/meta.txt 2>/dev/null || true
mkdir -p "$B/rootfs" "$B/data"

echo "=== [1/8] rootfs tar $(date -Is) ==="
tar --one-file-system --numeric-owner --xattrs --xattrs-include='*' --acls \
  --exclude=./data --exclude=./proc --exclude=./sys --exclude=./dev \
  --exclude=./run --exclude=./tmp --exclude=./mnt --exclude=./media \
  --exclude=./lost+found --exclude=./newroot \
  -C / -cf - . | tar -C "$B/rootfs" --numeric-owner --xattrs --xattrs-include='*' --acls -xf -

echo "=== [2/8] rootfs cleanup + bind mountpoints ==="
# Ensure all fstab bind mountpoints exist as directories.
awk '$4 ~ /bind/ {print $2}' /etc/fstab | while read -r mnt; do
  [ -n "$mnt" ] && mkdir -p "$B/rootfs$mnt"
done
rm -f "$B/rootfs/etc/NetworkManager/system-connections/"* 2>/dev/null || true
rm -rf "$B/rootfs/var/log/"* "$B/rootfs/var/tmp/"* "$B/rootfs/tmp/"* \
       "$B/rootfs/root/.cache" "$B/rootfs/root/.bash_history" \
       "$B/rootfs/root/.viminfo" "$B/rootfs/root/.wget-hsts" 2>/dev/null || true

cat > "$B/rootfs/usr/local/sbin/p60-data-grow.sh" <<'EOS'
#!/bin/sh
set -u
LOG=/var/log/p60-data-grow.log
exec >>"$LOG" 2>&1
echo "=== $(date -Is) p60 data grow ==="
DEV=$(findmnt -no SOURCE /data 2>/dev/null || true)
if [ ! -b "$DEV" ]; then
  echo "no /data block device: $DEV"
  exit 0
fi
BLK=$(dumpe2fs -h "$DEV" 2>/dev/null | awk -F: '/Block count:/ {gsub(/ /,"",$2); print $2}')
SEC=$(blockdev --getsz "$DEV" 2>/dev/null || echo 0)
echo "dev=$DEV ext4_blocks=$BLK device_512sectors=$SEC"
resize2fs "$DEV"
rc=$?
echo "resize2fs rc=$rc"
if [ "$rc" -eq 0 ]; then
  touch /data/.p60-data-grown
fi
exit "$rc"
EOS
chmod 755 "$B/rootfs/usr/local/sbin/p60-data-grow.sh"

cat > "$B/rootfs/etc/systemd/system/p60-data-grow.service" <<'EOS'
[Unit]
Description=P60 Art grow /data filesystem to full partition
After=local-fs.target
RequiresMountsFor=/data
ConditionPathExists=!/data/.p60-data-grown
Before=p60-modem.service p60-ipa.service p60-waydroid-modules.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/p60-data-grow.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOS
mkdir -p "$B/rootfs/etc/systemd/system/multi-user.target.wants"
ln -sfn ../p60-data-grow.service "$B/rootfs/etc/systemd/system/multi-user.target.wants/p60-data-grow.service"

echo "=== [3/8] rootfs.img $(date -Is) ==="
truncate -s 2G "$B/rootfs.img"
mkfs.ext4 -q -F -L p60root -d "$B/rootfs" "$B/rootfs.img"
e2fsck -fn "$B/rootfs.img" > "$B/rootfs.e2fsck.txt" 2>&1 || { echo "rootfs e2fsck failed"; tail -30 "$B/rootfs.e2fsck.txt"; exit 1; }
dumpe2fs -h "$B/rootfs.img" 2>/dev/null | grep -E 'Filesystem volume name|Block count|Free blocks|Inode count|Free inodes|Filesystem UUID' || true
echo "rootfs_used_kb=$(du -sk "$B/rootfs" | awk '{print $1}')"

echo "=== [4/8] data tar $(date -Is) ==="
tar --numeric-owner --xattrs --xattrs-include='*' --acls \
  --exclude=./install-build --exclude=./kexec --exclude=./backups \
  --exclude=./apt --exclude=./apt-cache --exclude=./apt-lists --exclude=./lost+found \
  --exclude=./tools/modules-off \
  --exclude='./waydroid/lineage-*.zip' --exclude='./waydroid/*.log' \
  --exclude=./p60-opt/p60wifi/wpa_supplicant.conf \
  --exclude=./home/p60/core --exclude=./home/p60/.cache \
  --exclude=./home/p60/p60shots --exclude='./home/p60/*.png' \
  --exclude=./home/p60/.bash_history --exclude=./home/p60/.viminfo \
  --exclude='./home/p60/.xsession-errors*' --exclude=./home/p60/.dbus \
  --exclude=./home/p60/.ICEauthority --exclude=./home/p60/.Xauthority \
  --exclude='./*.log' --exclude=./netd.bin --exclude=./powertop_idle.csv \
  --exclude=./p60-coldboot-config-backup-20261224.tar.gz \
  --exclude=./backup-617-scripts-20261225 --exclude='./p60-apt-install-*' \
  --exclude='./lxc*' --exclude=./nfc_watch_test.log --exclude=./grim_debug.log \
  -C /data -cf - . | tar -C "$B/data" --numeric-owner --xattrs --xattrs-include='*' --acls -xf -

echo "=== [5/8] data cleanup + checks ==="
mkdir -p "$B/data/apt" "$B/data/apt-cache" "$B/data/apt-lists"
chmod 755 "$B/data/apt" "$B/data/apt-cache" "$B/data/apt-lists"
rm -f "$B/data/p60-opt/p60wifi/wpa_supplicant.conf" 2>/dev/null || true
find "$B/data" -name '*.nmconnection' -delete 2>/dev/null || true

# All fstab bind sources must exist in the data image.
while read -r src; do
  rel=${src#/data/}
  [ -e "$B/data/$rel" ] || echo "WARN missing bind source: $src"
done < <(awk '$4 ~ /bind/ {print $1}' /etc/fstab)
# All rootfs symlinks pointing into /data must resolve inside the data staging.
while read -r l; do
  tgt=$(readlink "$l")
  rel=${tgt#/data/}
  [ -e "$B/data/$rel" ] || echo "WARN dangling data symlink: $l -> $tgt"
done < <(find "$B/rootfs" -type l -lname '/data*' 2>/dev/null)

USED_MB=$(du -sm "$B/data" | awk '{print $1}')
IMG_GIB=$(( (USED_MB + 2048 + 1023) / 1024 ))
[ "$IMG_GIB" -lt 8 ] && IMG_GIB=8
echo "data_used_mb=$USED_MB data_img_gib=$IMG_GIB"
echo "$USED_MB $IMG_GIB" > "$B/data_size.txt"

echo "=== [6/8] data.img $(date -Is) ==="
truncate -s "${IMG_GIB}G" "$B/data.img"
mkfs.ext4 -q -F -L p60data -d "$B/data" "$B/data.img"
e2fsck -fn "$B/data.img" > "$B/data.e2fsck.txt" 2>&1 || { echo "data e2fsck failed"; tail -30 "$B/data.e2fsck.txt"; exit 1; }
dumpe2fs -h "$B/data.img" 2>/dev/null | grep -E 'Filesystem volume name|Block count|Free blocks|Inode count|Free inodes|Filesystem UUID' || true

echo "=== [7/8] loop mount verification ==="
mkdir -p /mnt/imgtest
if mount -o loop,ro,noload -t ext4 "$B/rootfs.img" /mnt/imgtest 2>/dev/null; then
  echo "rootfs image OK: $(ls /mnt/imgtest | wc -l) top entries; fstab=$(wc -l < /mnt/imgtest/etc/fstab) lines"
  [ -f /mnt/imgtest/etc/systemd/system/p60-data-grow.service ] && echo "grow service present"
  [ -e /mnt/imgtest/etc/NetworkManager/system-connections ] && echo "NM dir present, files=$(ls -A /mnt/imgtest/etc/NetworkManager/system-connections | wc -l)"
  umount /mnt/imgtest
else
  echo "WARN rootfs loop mount failed"
fi
if mount -o loop,ro,noload -t ext4 "$B/data.img" /mnt/imgtest 2>/dev/null; then
  echo "data image OK: waydroid images=$(ls /mnt/imgtest/waydroid-extra/images 2>/dev/null | tr '\n' ' '); p60opt=$(ls /mnt/imgtest/p60-opt | wc -l) entries"
  [ -e /mnt/imgtest/p60-opt/p60wifi/wpa_supplicant.conf ] && echo "WARN wpa conf still present" || echo "wpa_supplicant.conf removed"
  umount /mnt/imgtest
else
  echo "WARN data loop mount failed"
fi
rmdir /mnt/imgtest 2>/dev/null || true

echo "=== [8/8] hashes + gzip $(date -Is) ==="
sha256sum "$B/rootfs.img" | tee "$B/rootfs.img.sha256.raw"
sha256sum "$B/data.img" | tee "$B/data.img.sha256.raw"
for f in rootfs.img data.img; do
  echo "--- sample $f"
  echo "first4m $(head -c 4194304 "$B/$f" | sha256sum | awk '{print $1}')"
  echo "last4m $(tail -c 4194304 "$B/$f" | sha256sum | awk '{print $1}')"
done | tee "$B/samples.txt"
gzip -1 -c "$B/rootfs.img" > "$B/rootfs.img.gz"
gzip -1 -c "$B/data.img" > "$B/data.img.gz"
sha256sum "$B/rootfs.img.gz" "$B/data.img.gz" | tee "$B/gz.sha256"
ls -lh "$B/rootfs.img" "$B/rootfs.img.gz" "$B/data.img" "$B/data.img.gz"
sync
echo "=== BUILD_DONE $(date -Is) ==="
