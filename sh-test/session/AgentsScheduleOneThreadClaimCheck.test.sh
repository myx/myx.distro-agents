#!/usr/bin/env bash
## Behavioural check on one workspace running one schedule thread, claimed by the start (board item
## task-20261204T1652Z-routine-lock-gate-deadlocks-the-start-that-needs-it, statement 3; `--intern-schedule` in
## AgentsTools.InternSchedule.include).
##
## THE FAULT IT GUARDS: the schedule's own lock was taken only by the serve, which runs after the sources, the store
## and the log. So a second `--intern-schedule --run` lived through all of that and only then refused, writing its
## refusal into the serving thread's log: several such processes were alive on one workspace at once (five at 20:19
## +0200 on 2026-12-04). Held, run rather than read:
##   1. THE REFUSAL COMES FROM THE START, ON ITS OWN STDERR, AND NOT INTO THE SHARED LOG: while a thread serves, a
##      second `--run` says why on the stderr its caller reads, and adds no refusal line to the serving thread's log.
##   2. TWO STARTS AT ONCE FROM A CLEAN FOLDER LEAVE ONE SERVE, and the refused one says so on its own stderr.
## RED RECIPE: run this check with RIG_PACKAGE pointing at the tree at HEAD, where its subject is absent. row 1 fails, the second start's
## stderr holding no reason and the shared log gaining the refusal instead.
## Offline: a rig of this check's own, and the real operation over it. No spawner, git or network is reached.
## Guards: sh-lib/schedule/AgentsTools.InternSchedule.include, the start's thread claim before its log.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigFn="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "the dispatcher is not at $rigFn"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends threads is missing"
rigTmp="$( rigTempDir AgentsScheduleOneThreadClaimCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws"
rigSch="$rigWs/.local/agents/schedule-thread"
## EVERY THREAD THIS CHECK STARTS IS ENDED AT THE TRAP, through the package's own fixture, and so is the subshell
## that waits for it: the fixture ends a serve by its lock, and the subshell goes once its own child has.
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigProcSignalWithChildren KILL ${rigFirstPid:-0} 2> /dev/null ; rigProcSignalWithChildren KILL ${rigRaceA:-0} 2> /dev/null ; rigProcSignalWithChildren KILL ${rigRaceB:-0} 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigWs/.local/agents" "$rigTmp/store/board" "$rigWs/.local/temp" "$rigTmp/home" || exit 1
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
## One real `--intern-schedule --run`, with the rig's own environment and nothing of this check's.
rigRunSchedule(){ ## the file this call's own output goes to
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigTmp/store" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigFn" --intern-schedule --run ) > "$1" 2>&1
}
## The pid serving, once one answers in the log.
rigServeWait(){
	local waitLeft=150
	while [ "$waitLeft" -gt 0 ] ; do
		[ ! -s "$rigSch/thread.lock" ] || ! LC_ALL=C grep -q -F 'the thread runs as pid' "$rigSch/thread.log" 2> /dev/null || break
		sleep 0.2 ; waitLeft=$(( waitLeft - 1 ))
	done
	LC_ALL=C awk '{ print $1 ; exit ; }' "$rigSch/thread.lock" 2> /dev/null
}
## How many lines of the serving thread's log carry a refusal to start a second one.
rigRefusalLines(){
	LC_ALL=C grep -c -F 'one schedule thread already runs' "$rigSch/thread.log" 2> /dev/null || :
}

echo "-- 1. the refusal comes from the start, on its own stderr, not into the shared log --"
rigRunSchedule "$rigTmp/first.log" &
rigFirstPid="$!" ; rigProcNote "$rigFirstPid" || :
rigServePid="$( rigServeWait )"
[ -n "$rigServePid" ] || rigRefuse "no schedule thread served the rig, so this row would assert on nothing"
rigProcNote "$rigServePid" || :
rigRefusalsBefore="$( rigRefusalLines )"
rigRunSchedule "$rigTmp/second.log"
rigSecondRc=$?
rigAssert "the second start refuses" "$rigSecondRc" 1
rigAssert "and says on its own stderr that one already runs" \
	"$( LC_ALL=C grep -c -F 'one schedule thread already runs' "$rigTmp/second.log" 2> /dev/null || : )" 1
rigAssert "and the serving thread's log gained no refusal from it" "$( rigRefusalLines )" "$rigRefusalsBefore"
rigAssert "the serving thread still runs" "$( kill -0 "$rigServePid" 2> /dev/null && printf alive || printf gone )" alive

echo "-- 2. two starts at once from a clean folder leave one serve --"
rigControlThreadsEnd "$rigTmp"
rm -rf "$rigSch"
rigRunSchedule "$rigTmp/race-a.log" &
rigRaceA="$!" ; rigProcNote "$rigRaceA" || :
rigRunSchedule "$rigTmp/race-b.log" &
rigRaceB="$!" ; rigProcNote "$rigRaceB" || :
rigLeft=300
while [ "$rigLeft" -gt 0 ] ; do
	{ kill -0 "$rigRaceA" 2> /dev/null || kill -0 "$rigRaceB" 2> /dev/null ; } || break
	sleep 0.1 ; rigLeft=$(( rigLeft - 1 ))
done
rigAssert "exactly one of the two serves" \
	"$( LC_ALL=C grep -c -h -F 'the thread runs as pid' "$rigSch/thread.log" 2> /dev/null || : )" 1
rigAssert "and the other says on its own stderr that one already runs" \
	"$( LC_ALL=C grep -l -F 'one schedule thread already runs' "$rigTmp/race-a.log" "$rigTmp/race-b.log" 2> /dev/null | LC_ALL=C wc -l | tr -d ' ' )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCHEDULE ONE THREAD CLAIM CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'SCHEDULE_ONE_THREAD_CLAIM: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
