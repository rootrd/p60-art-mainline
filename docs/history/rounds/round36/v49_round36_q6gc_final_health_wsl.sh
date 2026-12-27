#!/bin/bash
export SSH_ASKPASS=/tmp/p60_askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
S=/mnt/c/Users/Administrator/Documents/deepseek-harness/default-workspace/p60-doc-staging/round36
timeout 40 setsid ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/root/.ssh/known_hosts -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=8 -o LogLevel=ERROR root@192.168.42.1 sh -s < "$S/v49_round36_q6gc_final_health_remote.sh" 2>&1
RC=$?; echo FINAL_HEALTH_SSH_RC=$RC; exit $RC
