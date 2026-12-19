echo PHONE_KO; ls -l /opt/p60snd/*q6gr*.ko /opt/p60snd/*q6mi*.ko 2>&1
echo MODULES; grep -Ew "p60q6gr|p60q6mi" /proc/modules || echo NONE
echo Q6GR_POINTER; grep -w "g_apm" /proc/kallsyms | head -3