set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime)
echo Q6APM_MODULES
grep -E "q6apm" /proc/modules
echo ALL_QDSP6_MODULES
grep -E "q6apm|qdsp6" /proc/modules
echo MODULE_FILES
find /lib/modules /usr/lib/modules /opt/p60snd -xdev -type f \( -name "q6apm-dai.ko*" -o -name "snd-q6apm.ko*" \) -print 2>/dev/null
echo MODULE_HASHES
find /lib/modules /usr/lib/modules /opt/p60snd -xdev -type f \( -name "q6apm-dai.ko*" -o -name "snd-q6apm.ko*" \) -exec sha256sum {} \; 2>/dev/null
echo DONE
