echo STATE_FILES
for f in /sys/kernel/debug/asoc/SM8450-HDK/*Capture/state; do echo ===$f; cat "$f"; done
echo DAPM_SAMPLE_FILES
find /sys/kernel/debug/asoc/SM8450-HDK -path "*/dapm/*" -type f | head -6 | while read -r f; do echo ===$f; head -6 "$f"; done
echo GREP_ON
grep -RIl "^On" /sys/kernel/debug/asoc/SM8450-HDK/33f0000.codec/dapm 2>/dev/null | head -8