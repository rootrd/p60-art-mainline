#!/bin/bash
cd /mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round37 || exit 2
export SSH_ASKPASS=/mnt/o/agent-tmp/p60_workspace/v39/p60_askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
SSHOPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/mnt/o/agent-tmp/p60_workspace/v39/v39_known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=8 -o LogLevel=ERROR"
echo PUSH_LOCAL_SHA=$(sha256sum p60q6cf.ko | cut -d" " -f1) PY_SHA=$(sha256sum v49_round37_q6cf_capture.py | cut -d" " -f1) SH_SHA=$(sha256sum v49_round37_q6cf_capture.sh | cut -d" " -f1)
cat p60q6cf.ko | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/p60q6cf.ko; chmod 600 /opt/p60snd/p60q6cf.ko; sha256sum /opt/p60snd/p60q6cf.ko' 2>&1
echo PUSH_KO_RC=${PIPESTATUS[1]}
cat v49_round37_q6cf_capture.py | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/tools/v49_round37_q6cf_capture.py; chmod 700 /opt/p60snd/tools/v49_round37_q6cf_capture.py; sha256sum /opt/p60snd/tools/v49_round37_q6cf_capture.py' 2>&1
echo PUSH_PY_RC=${PIPESTATUS[1]}
cat v49_round37_q6cf_capture.sh | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/tools/v49_round37_q6cf_capture.sh; chmod 700 /opt/p60snd/tools/v49_round37_q6cf_capture.sh; sha256sum /opt/p60snd/tools/v49_round37_q6cf_capture.sh' 2>&1
echo PUSH_SH_RC=${PIPESTATUS[1]}