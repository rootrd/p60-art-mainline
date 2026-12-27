set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d' ' -f1 /proc/uptime)
python3 - <<'PY'
syms=[]
for l in open('/proc/kallsyms'):
 p=l.split()
 if len(p)>=3: syms.append((int(p[0],16),p[1],p[2]))
ga=[x for x in syms if x[2] in ('g_apm','g_apm_lock')]
print('GAPM_SYMS',ga)
if ga:
 a=ga[0][0]
 for x in syms:
  if a-256 <= x[0] < a+1024: print('NEAR',hex(x[0]),x[1],x[2])
PY
echo RECENT_DMESG
dmesg | tail -60
echo DMESG_GREP
dmesg | grep -iE 'BINFO|WARNING|BUG:|Oops|general protection|p60q6gr|p60q6tp' | tail -30
echo CHECK_RC=$?
echo MEMINFO
head -3 /proc/meminfo
