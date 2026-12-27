#!/bin/bash
cd /mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round40 || exit 2
export SSH_ASKPASS=/mnt/o/agent-tmp/p60_workspace/v39/p60_askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
SSHOPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/mnt/o/agent-tmp/p60_workspace/v39/v39_known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=8 -o LogLevel=ERROR"
echo PUSH_LOCAL_SHA=$(sha256sum ../round39/p60q6buf.ko p60q6rret.ko v49_round40_return_probe.py v49_round40_capture.sh)
cat ../round39/p60q6buf.ko | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/p60q6buf.ko; chmod 600 /opt/p60snd/p60q6buf.ko; sha256sum /opt/p60snd/p60q6buf.ko' 2>&1
echo PUSH_Q6BUF_RC=${PIPESTATUS[1]}
cat p60q6rret.ko | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/p60q6rret.ko; chmod 600 /opt/p60snd/p60q6rret.ko; sha256sum /opt/p60snd/p60q6rret.ko' 2>&1
echo PUSH_Q6RRET_RC=${PIPESTATUS[1]}
cat v49_round40_return_probe.py | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/tools/v49_round40_return_probe.py; chmod 700 /opt/p60snd/tools/v49_round40_return_probe.py; sha256sum /opt/p60snd/tools/v49_round40_return_probe.py' 2>&1
echo PUSH_PY_RC=${PIPESTATUS[1]}
cat v49_round40_capture.sh | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/tools/v49_round40_capture.sh; chmod 700 /opt/p60snd/tools/v49_round40_capture.sh; sha256sum /opt/p60snd/tools/v49_round40_capture.sh' 2>&1
echo PUSH_SH_RC=${PIPESTATUS[1]}
