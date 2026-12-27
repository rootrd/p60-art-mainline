#!/bin/sh
echo Q6_ROOT_BEFORE
ls -l /opt/p60snd/p60q6* 2>/dev/null
echo Q6_TOOLS_BEFORE
ls -l /opt/p60snd/tools/v49_round36_q6* 2>/dev/null
echo Q6_MODULES
grep -Ew "p60q6gr|p60q6fl|p60q6sr|p60q6tp|p60q6mi|p60q6gc|p60q6rtd|p60q6poll|p60q6diag" /proc/modules || echo OWN_DIAG_NONE
