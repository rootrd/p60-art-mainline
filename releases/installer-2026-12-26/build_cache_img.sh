#!/bin/bash
set -e
PKG=/mnt/o/P60Art-Install-20261226
SRC=/mnt/o/agent-tmp/p60_imgs_out/p60cache_fat_usb7311_20261225.img
IMG=/mnt/o/agent-tmp/p60_workspace/cache_build_tmp.img
WORK=/root/cache_pkg_work
rm -rf "$WORK"; mkdir -p "$WORK"
cp -f "$SRC" "$IMG"
# Clean old logs/backups/manifest
mdeltree -i "$IMG" ::/P60LOG 2>/dev/null || true
mdel -i "$IMG" ::/P60DTB~1.BAK 2>/dev/null || true
mdel -i "$IMG" ::/MANIFEST.TXT 2>/dev/null || true
mdel -i "$IMG" ::/EFI/BOOT/P60DTB~1.BAK 2>/dev/null || true
# Replace kernel Image with current 7.3.11 #11 compat image
mcopy -o -i "$IMG" /mnt/o/agent-tmp/p60_workspace/kernel-upgrade/Image_7311_binder_compat2 ::/EFI/BOOT/BOOTAA64.EFI
# Verify P60.DTB in image
mcopy -o -i "$IMG" ::/P60.DTB "$WORK/P60.DTB"
mcopy -o -i "$IMG" ::/EFI/BOOT/P60.DTB "$WORK/P60.DTB.boot"
mcopy -o -i "$IMG" ::/EFI/BOOT/BOOTAA64.EFI "$WORK/BOOTAA64.EFI"
md5sum "$WORK/P60.DTB" "$WORK/P60.DTB.boot" "$WORK/BOOTAA64.EFI"
cat > "$WORK/MANIFEST.TXT" <<'TXT'
P60 Art (MNA-AL00A / MNA-AL00, SM8475) mainline Linux 7.3.11 #11 boot payload
Kernel Image: 7.3.11 #11 SMP PREEMPT Fri Dec 25 23:06:23 CST 2026
  EFI/BOOT/BOOTAA64.EFI : md5 be3d31b2cc12955938c8d56e41fbb5f4
  size                  : 52390400 bytes
Device Tree Blob:
  P60.DTB / EFI/BOOT/P60.DTB : md5 93e825f40a20544e99ba6fa384e61a97
  size                       : 112367 bytes
Includes: binder/PSI, COMPAT + allow_mismatched_32bit_el0, P60 Art display/GPU/touch/audio/BT/WiFi/SLPI/IPA/modem support.
Rootfs: label p60root (ext4, partition #42); Data: label p60data (ext4, partition #43).
Cache partition: GPT #8, size 109051904 bytes.
TXT
mcopy -o -i "$IMG" "$WORK/MANIFEST.TXT" ::/MANIFEST.TXT
echo ===final image listing
mdir -i "$IMG" ::/ ::/EFI/BOOT
cp -f "$IMG" "$PKG/images/cache_p60art.img"
md5sum "$PKG/images/cache_p60art.img"
ls -l "$PKG/images/cache_p60art.img"
