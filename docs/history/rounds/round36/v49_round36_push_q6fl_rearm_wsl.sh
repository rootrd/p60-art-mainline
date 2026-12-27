#!/bin/bash
cd /mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round36 || exit 2
export SSH_ASKPASS=/mnt/o/agent-tmp/p60_workspace/v39/p60_askpass.sh
export SSH_ASKPASS_REQUIRE=force
export DISPLAY=:0
SSHOPTS='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/mnt/o/agent-tmp/p60_workspace/v39/v39_known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=10 -o LogLevel=ERROR'
cat p60q6fl.ko | timeout 120 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/p60q6fl.ko; chmod 600 /opt/p60snd/p60q6fl.ko; sha256sum /opt/p60snd/p60q6fl.ko'
echo PUSH_Q6FL_RC=${PIPESTATUS[1]}
cat v49_capture_2ch_q6fl_rearm.py | timeout 120 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/tools/v49_capture_2ch_q6fl_rearm.py; chmod 700 /opt/p60snd/tools/v49_capture_2ch_q6fl_rearm.py; sha256sum /opt/p60snd/tools/v49_capture_2ch_q6fl_rearm.py'
echo PUSH_Q6FL_REARM_PY_RC=${PIPESTATUS[1]}
