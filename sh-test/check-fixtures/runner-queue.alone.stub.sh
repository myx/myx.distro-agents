#!/usr/bin/env bash
## lane: alone
## The rig test of AgentsRunTestsQueueCheck that takes every lane: logs how many lanes are held for it.
RIG_SUITE="$RIG_SUITE.alone"
printf 'BEGIN %s\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
rigLaneFirst=0
grep -q '^runner-pid: ' "$MMDAPP/.local/temp/suite-run.lock/holder.txt" 2> /dev/null && rigLaneFirst=1
rigLaneRest="$( ls "$HOME/.agents/magic-team/suite-lanes" 2> /dev/null | grep -c '^lane\.' )"
case "$rigLaneRest" in ''|*[!0-9]*) rigLaneRest=0 ;; esac
printf 'LANES %s\n' "$(( rigLaneFirst + rigLaneRest ))" >> "$RIG_SHARED/log"
rigHeldFor=600
while [ -n "${RIG_HOLD:-}" ] && [ ! -e "$RIG_SHARED/let.$RIG_SUITE" ] && [ "$rigHeldFor" -gt 0 ] ; do sleep 0.2 ; rigHeldFor=$(( rigHeldFor - 1 )) ; done
printf 'END %s\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
echo "RIG_ALONE: OK"
