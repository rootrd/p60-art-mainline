#!/bin/bash
export SSH_ASKPASS=/mnt/o/agent-tmp/p60_workspace/v39/p60_askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
timeout 60 setsid ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/mnt/o/agent-tmp/p60_workspace/v39/v39_known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=8 -o LogLevel=ERROR root@192.168.42.1 "bash /opt/p60snd/tools/v49_round41_dmesg_scan.sh | head -6; echo PIPE_DONE" 2>&1
RC=$?
echo ROUND41_HEADER_SSH_RC=$RC
exit $RC
