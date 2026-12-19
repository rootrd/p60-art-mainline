#!/bin/bash
cd /mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round41 || exit 2
export SSH_ASKPASS=/mnt/o/agent-tmp/p60_workspace/v39/p60_askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
SSHOPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/mnt/o/agent-tmp/p60_workspace/v39/v39_known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=8 -o LogLevel=ERROR"
echo PUSH_LOCAL_SHA=$(sha256sum v49_round41_buildid_check.sh)
cat v49_round41_buildid_check.sh | timeout 60 setsid ssh $SSHOPTS root@192.168.42.1 'set -e; cat > /opt/p60snd/tools/v49_round41_buildid_check.sh; chmod 700 /opt/p60snd/tools/v49_round41_buildid_check.sh; sha256sum /opt/p60snd/tools/v49_round41_buildid_check.sh' 2>&1
echo PUSH_BUILDID_SH_RC=${PIPESTATUS[1]}
