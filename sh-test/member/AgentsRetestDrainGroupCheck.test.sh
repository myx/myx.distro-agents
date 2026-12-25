#!/usr/bin/env bash
## Behavioural check on the drain's own run record: the lock names the run's process group, so the end path of a
## second process ends the whole runner tree, and the lock is given back only once that tree is gone. The run here is
## a pipeline started as the drain starts its own, `runner | tee &` under job control, whose `$!` is the tee.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigInclude="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/member/AgentsTools.RetestQueue.decl.include"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the queue library is not at the origin this workspace resolves: $rigInclude"

## A group this rig starts is ended only while one of its members is still the process noted as it began.
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRetestDrainGroupCheck )" || exit 1
rigGroups=""
rigCleanup(){
	rigProcGroupSignal KILL $rigGroups || :
	rm -rf -- "$rigTmp"
}
trap rigCleanup EXIT

. "$rigInclude" || rigRefuse "the queue library does not load"
## The rig's own queue folder, never the machine's.
retestStore="$rigTmp/queue"

rigPasses=0
rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
## How many processes that group holds now.
rigMembers(){ ## group id
	ps -ax -o pgid= 2> /dev/null | awk -v groupId="$1" '$1 == groupId { memberCount++ ; } END { print memberCount + 0 ; }'
}
## A run started as the drain starts its own: a pipeline in the background, in a group of its own.
rigRunPid=""
rigRunGroup=""
rigStart(){
	set -m
	sleep 300 | tee -a "$rigTmp/run.out" > /dev/null &
	rigRunPid=$!
	set +m
	rigProcNote "$rigRunPid"
	rigRunGroup="$( ps -o pgid= -p "$rigRunPid" 2> /dev/null | LC_ALL=C tr -d ' ' )"
	[ -n "$rigRunGroup" ] || rigRefuse "the rig's own run has no process group, so nothing below would be measured"
	rigGroups="$rigGroups $rigRunGroup"
}
## The end path as a second process runs it: the library loaded afresh, on the rig's queue.
rigEndFromAnother(){
	MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" ; retestStore="$2" ; AgentsToolsRetestQueueDrainEnd' rig "$rigInclude" "$retestStore"
}

echo "-- the rig's own premise: \$! of the pipeline is not its group --"
mkdir -p "$retestStore/drain.lock"
rigStart
rigAssert "the pipeline's last member is not the group's leader" "$( [ "$rigRunPid" != "$rigRunGroup" ] && printf differ || printf same )" differ
rigAssert "the group holds both members before the end" "$( rigMembers "$rigRunGroup" )" 2

echo "-- the record names the run's group --"
if type AgentsToolsRetestQueueRunRecord > /dev/null 2>&1 ; then
	AgentsToolsRetestQueueRunRecord "$rigRunPid" > "$retestStore/drain.lock/run"
else
	## the record as the drain wrote it before it had a record writer
	printf 'pid: %s\nstarted: %s\n' "$rigRunPid" "$( AgentsToolsRetestQueueProcess "$rigRunPid" )" > "$retestStore/drain.lock/run"
fi
rigAssert "the recorded number is the group's id" "$( sed -n 's/^pid: //p' "$retestStore/drain.lock/run" )" "$rigRunGroup"

echo "-- the end path of a second process ends the whole group, then gives the lock back --"
rigEndFromAnother
rigAssert "no member of the run's group is alive when the end path returns" "$( rigMembers "$rigRunGroup" )" 0
rigAssert "and the lock is given back" "$( [ -e "$retestStore/drain.lock" ] && printf held || printf gone )" gone

echo "-- control: a record that names no live process signals nothing --"
mkdir -p "$retestStore/drain.lock"
rigStart
printf 'pid: 999999\nstarted: Thu Jan  1 00:00:00 2026\n' > "$retestStore/drain.lock/run"
rigEndFromAnother
rigAssert "a bystander group keeps both members" "$( rigMembers "$rigRunGroup" )" 2
rigAssert "and the lock a dead drain left is given back" "$( [ -e "$retestStore/drain.lock" ] && printf held || printf gone )" gone

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ RETEST DRAIN GROUP CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'RETEST_DRAIN_GROUP: OK (%d assertions, offline, rig processes only)\n' "$rigPasses"
