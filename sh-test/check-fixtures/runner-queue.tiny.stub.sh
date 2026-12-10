#!/usr/bin/env bash
## The rig test of AgentsRunTestsQueueCheck: says in $RIG_SHARED/log when it begins and ends and what holds the line; with RIG_HOLD it ends once let go.
rigTinyId="${0##*/RigTiny}" ; rigTinyId="${rigTinyId%.test.sh}"
RIG_SUITE="$RIG_SUITE${rigTinyId:+.$rigTinyId}"
printf 'BEGIN %s\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
printf 'NICE %s %s\n' "$RIG_SUITE" "$( ps -o nice= -p $$ 2> /dev/null | LC_ALL=C tr -d ' ' )" >> "$RIG_SHARED/log"
printf 'HELD %s lock=%s line=%s\n' "$RIG_SUITE" \
	"$( sed -n '/^runner-pid: /{s///p;q;}' "$MMDAPP/.local/temp/suite-run.lock/holder.txt" 2> /dev/null )" \
	"$( sed -n 's/^session=//p' "$HOME/.agents/magic-team/suite-queue"/*.ticket 2> /dev/null | LC_ALL=C tr '\n' ' ' )" >> "$RIG_SHARED/log"
rigHeldFor=600
while [ -n "${RIG_HOLD:-}" ] && [ ! -e "$RIG_SHARED/let.$RIG_SUITE" ] && [ "$rigHeldFor" -gt 0 ] ; do sleep 0.2 ; rigHeldFor=$(( rigHeldFor - 1 )) ; done
printf 'END %s\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
echo "RIG_TINY: OK"
