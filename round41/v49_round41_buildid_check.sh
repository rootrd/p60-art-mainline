set +e
echo DATE=$(date -u +%FT%TZ) UPTIME=$(cut -d" " -f1 /proc/uptime)
for m in q6apm_dai snd_q6apm; do
 echo MODULE_$m
 ls -l /sys/module/$m/notes 2>&1
 for n in /sys/module/$m/notes/*; do echo NOTE=$n; od -An -v -tx1 "$n" | tr -d " \n"; echo; done
done
echo DONE
