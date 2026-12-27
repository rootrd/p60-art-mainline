#!/bin/bash
export SSH_ASKPASS=/tmp/p60_askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
timeout 50 setsid ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/root/.ssh/known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=8 -o LogLevel=ERROR root@192.168.42.1 "python3 /opt/p60snd/tools/v49_round36_q6mi_run.py" 2>&1
RC=$?
echo Q6MI_SSH_RC=$RC
exit $RC
