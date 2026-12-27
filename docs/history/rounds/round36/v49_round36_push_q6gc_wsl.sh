#!/bin/bash
cd /mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round36 || exit 2
export SSH_ASKPASS=/tmp/p60_askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
SSHOPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/root/.ssh/known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=8 -o LogLevel=ERROR"
echo PUSH_LOCAL_SHA=$(sha256sum p60q6gc.ko | cut -d" " -f1) PY_SHA=$(sha256sum v49_round36_q6gc_run.py | cut -d" " -f1)
cat p60q6gc.ko | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/p60q6gc.ko; chmod 600 /opt/p60snd/p60q6gc.ko; sha256sum /opt/p60snd/p60q6gc.ko' 2>&1
echo PUSH_KO_RC=${PIPESTATUS[1]}
cat v49_round36_q6gc_run.py | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/tools/v49_round36_q6gc_run.py; chmod 700 /opt/p60snd/tools/v49_round36_q6gc_run.py; sha256sum /opt/p60snd/tools/v49_round36_q6gc_run.py' 2>&1
echo PUSH_PY_RC=${PIPESTATUS[1]}
