#!/bin/sh
echo TOOLS_Q6_ALL
ls -1 /opt/p60snd/tools | grep -Ei "q6" || true
echo REMOVING_GENERATED_DIAG_KO
rm -f /opt/p60snd/p60q6diag.ko /opt/p60snd/p60q6fl.ko /opt/p60snd/p60q6gc.ko /opt/p60snd/p60q6gr.ko /opt/p60snd/p60q6mi.ko /opt/p60snd/p60q6poll.ko /opt/p60snd/p60q6rtd.ko /opt/p60snd/p60q6sr.ko /opt/p60snd/p60q6tp.ko
echo RM1_RC=$?
rm -f /opt/p60snd/tools/v49_round36_q6gc_run.py /opt/p60snd/tools/v49_round36_q6mi_run.py
echo RM2_RC=$?
echo AFTER_ROOT
ls -l /opt/p60snd/p60q6* 2>/dev/null || echo NO_Q6_DIAG_KO
echo AFTER_NEW_RUNNERS
ls -l /opt/p60snd/tools/v49_round36_q6gc_run.py /opt/p60snd/tools/v49_round36_q6mi_run.py 2>/dev/null || echo NO_NEW_Q6_RUNNERS
echo LOADED
grep -Ew "p60q6gr|p60q6fl|p60q6sr|p60q6tp|p60q6mi|p60q6gc|p60q6rtd|p60q6poll|p60q6diag" /proc/modules || echo OWN_DIAG_NONE
echo STATE=$(cat /sys/class/remoteproc/remoteproc0/state) TAINT=$(cat /proc/sys/kernel/tainted)
