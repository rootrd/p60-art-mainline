#!/bin/bash
cd /mnt/o/agent-tmp/p60_workspace/v49 || exit 2
export SSH_ASKPASS=/mnt/o/agent-tmp/p60_workspace/v39/p60_askpass.sh
export SSH_ASKPASS_REQUIRE=force
export DISPLAY=:0
timeout 20 setsid ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/mnt/o/agent-tmp/p60_workspace/v39/v39_known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=10 -o LogLevel=ERROR root@192.168.42.1 "bash -s" < "$1"
echo SSH_RC=$?
exit 0
