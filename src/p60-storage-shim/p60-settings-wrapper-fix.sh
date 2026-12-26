#!/bin/sh
# Move a real Settings ELF to settings.real and install the LD_PRELOAD wrapper
# at /usr/lib/denial-apps/settings (used initially and by the pacman hook).
BIN=/usr/lib/denial-apps/settings
REAL=/usr/lib/denial-apps/settings.real
[ -f "$BIN.pacnew" ] && mv -f "$BIN.pacnew" "$REAL"
if [ -f "$BIN" ] && head -c 4 "$BIN" | grep -q ELF; then
  mv -f "$BIN" "$REAL"
fi
cat > "$BIN" <<'W'
#!/bin/sh
export LD_PRELOAD="/usr/lib/p60-storage-shim.so${LD_PRELOAD:+:$LD_PRELOAD}"
exec /usr/lib/denial-apps/settings.real "$@"
W
chmod 755 "$BIN" "$REAL"
