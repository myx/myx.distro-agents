#!/usr/bin/env bash
## Behavioural check: a long-lived thread of the tooling ends when any include of its package changes, or its dispatcher script,
## not only a file of a hand-kept list (AgentsToolsThreadCodeChanged, sh-lib/common/AgentsTools.ThreadLock.decl.include). Run on a copy
## of the origin, whose files this check touches; the live package is never touched.
## Held:
##   1. THE COMMS READER (--intern-session-comms --run, a code test every loop). CONTROL: nothing touched, it lives and logs no end.
##      The include of the copy defining AgentsToolsCommsTransferSlack touched: its log says it ends as its code changed, naming that file.
##   2. THE ASK FOR THE SCHEDULE THREAD (AgentsToolsScheduleThreadAsk), a stand-in holding the lock. CONTROL: `alive <pid>`. That
##      include newer than the lock, then the dispatcher script newer: `ending - its code changed: <that file>`, the stand-in ended.
##   3. AN ON-DEMAND THREAD (AgentsToolsOnDemandThreadServe) whose starter named no code file. CONTROL: it lives past its code test.
##      That include newer than its lock: its log says it ends as its code changed, naming the file.
##   5. THE SCHEDULE THREAD'S CODE TEST (--intern-schedule --run, its serve a stand-in that makes one code test under xtrace): every file
##      is compared with the lock once. CONTROL: the look compares every include. Red where its starter names the includes again.
## Red where a thread tests only a hand-kept list: the rows naming a file fail, the controls hold.
## Offline: a curl that fails is first on PATH, every workspace is the rig's own, and every process this check starts is ended by it.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigDefines(){ ## variable, package root, function -- sets the variable to the one include of its sh-lib/*/ that defines the function; the check refuses where there is not one
	local definesFile="$( LC_ALL=C grep -l -E "^$3\\(\\)[{]" "$2/sh-lib"/*/*.include 2> /dev/null )"
	case "$definesFile" in ''|*$'\n'*) rigRefuse "$3 is defined in no one include of $2/sh-lib/*/: ${definesFile:-none}" ;; esac
	printf -v "$1" '%s' "$definesFile"
}
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-copy.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsThreadCodeWatchCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws" ; rigOrigin="$rigTmp/origin"
rigStarted=""
trap 'rigCommsThreadEnd ; rigControlThreadsEnd "$rigWs" ; rigProcSignalWithChildren KILL $rigStarted ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigTmp/data" "$rigTmp/skills/keeper-rig" "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/sessions" "$rigOrigin"
printf 'keeper-rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md"
rigCopyTree "$MDLT_ORIGIN" "$rigOrigin" || rigRefuse "the rig's copy of the origin could not be made"
rigDefines rigCode "$rigOrigin/myx/myx.distro-agents" AgentsToolsCommsTransferSlack
rigDefines rigThreadLock "$rigPackage" AgentsToolsThreadLockTake
rigDefines rigScheduleThread "$rigOrigin/myx/myx.distro-agents" AgentsToolsScheduleThreadAsk
rigDefines rigOnDemand "$rigOrigin/myx/myx.distro-agents" AgentsToolsOnDemandThreadServe
rigSchedule="$( grep -l -E '^[[:space:]]+--intern-schedule\)' "$rigOrigin/myx/myx.distro-agents/sh-lib"/*/*.include 2> /dev/null )"
case "$rigSchedule" in ''|*$'\n'*) rigRefuse "no one include of the copy holds the --intern-schedule operation: ${rigSchedule:-none}" ;; esac
rigScript="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
[ -f "$rigScript" ] || rigRefuse "the copy of the origin holds no sh-scripts/DistroAgentsTools.fn.sh"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s/curl.calls"\nexit 7\n' "$rigTmp" > "$rigTmp/bin/curl"
chmod +x "$rigTmp/bin/curl"
rigPath="$rigTmp/bin:$PATH"
[ "$( PATH="$rigPath" command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the rig's curl is not first on its PATH"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigEndWord(){ ## log -- what its first end line says, after `ends: `
	sed -n 's/.* ends: //p' "$1" 2> /dev/null | head -1
}
rigLives(){ ## pid -- a zombie this check has not collected is ended
	case "$( ps -o stat= -p "$1" 2> /dev/null )" in ''|*Z*) echo ended ;; *) echo lives ;; esac
}

echo "-- 1. the comms reader --"
rigLog="$rigWs/.local/agents/comms/log"
MDLT_ORIGIN="$rigOrigin" rigCommsThreadStart MDAT_WORKSPACE_MODE=team-rig "HOME=$rigTmp/home" "PATH=$rigPath" "MMDAPP=$rigWs" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
	"MDAT_DATA_ROOT=$rigTmp/data" "MDAT_SKILLSET_ROOT=$rigTmp/skills" MDAT_COMMS_CODE_TEST_SECONDS=0 MDAT_SCHEDULE_THREAD=off
rigReader="${rigCommsThreadPids##* }"
grep -q 'runs as pid' "$rigLog" 2> /dev/null || rigRefuse "the comms reader of the copy did not start: $( tail -3 "$rigTmp/rig-comms-thread.log" 2> /dev/null )"
sleep 5
rigAssert "control: nothing touched, the reader lives and logs no end" "$( rigLives "$rigReader" ):$( rigEndWord "$rigLog" )" "lives:"
touch "$rigCode"
rigLeft=60
while [ "$rigLeft" -gt 0 ] && [ -z "$( rigEndWord "$rigLog" )" ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the include touched: the reader ends as its code changed, naming it" "$( rigEndWord "$rigLog" )" "its code changed: ${rigCode##*/}"
rigCommsThreadEnd
rigControlThreadsEnd "$rigWs"

echo "-- 2. the ask for the schedule thread --"
rigDir="$rigWs/.local/agents/schedule-thread"
rigPid=""
rigAskLeg(){ ## lock stamp, file made newer (empty for none), its stamp -- a stand-in holds the lock; the ask of the copy, its answer in ask.out
	rm -rf "$rigDir" ; mkdir -p "$rigDir"
	sleep 600 > /dev/null 2>&1 < /dev/null &
	rigPid=$!
	rigProcNote "$rigPid" ; rigStarted="$rigStarted $rigPid"
	disown "$rigPid" 2> /dev/null || :
	( . "$rigThreadLock" && AgentsToolsThreadLockTake "$rigDir/thread.lock" "$( rigProcBegan "$rigPid" )" ) > /dev/null || rigRefuse "the lock of the stand-in could not be taken by the owner"
	touch -t "$1" "$rigDir/thread.lock"
	[ -z "$2" ] || touch -t "$3" "$2"
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig agentsRigHostKept=yes agentsRigHostKeptFor="$rigWs" PATH="$rigPath" HOME="$rigTmp/home" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" RIG_SCHEDULE_THREAD="$rigScheduleThread" \
		bash -c '. "$RIG_SCHEDULE_THREAD" || exit 90 ; AgentsToolsScheduleThreadAsk' ) > "$rigTmp/ask.out" 2> "$rigTmp/ask.err" < /dev/null
}
rigAskLeg 209901010000 "" ""
rigAssert "control: nothing newer than the lock, the ask says alive and the stand-in lives" "$( sed -n '1p' "$rigTmp/ask.out" ):$( rigLives "$rigPid" )" "alive $rigPid:lives"
kill -TERM "$rigPid" 2> /dev/null
for rigLeg in "$rigCode 209901020000 ${rigCode##*/}" "$rigScript 209901040000 DistroAgentsTools.fn.sh" ; do
	set -- $rigLeg
	rigAskLeg "$(( $2 - 10000 ))" "$1" "$2"
	rigLeft=25
	while [ "$( rigLives "$rigPid" )" = lives ] && [ "$rigLeft" -gt 0 ] ; do sleep 0.2 ; rigLeft=$(( rigLeft - 1 )) ; done
	rigAssert "$3 newer than the lock: the ask ends the thread and names it" "$( sed -n '1p' "$rigTmp/ask.out" ):$( rigLives "$rigPid" )" "ending - its code changed: $3:ended"
	kill -TERM "$rigPid" 2> /dev/null
done

echo "-- 3. an on-demand thread whose starter named no code file --"
rigServeDir="$rigWs/.local/agents/rig-on-demand"
env -i PATH="$rigPath" HOME="$rigTmp/home" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" RIG_SERVE_DIR="$rigServeDir" RIG_ON_DEMAND="$rigOnDemand" bash -c '
	cd / || exit 91
	. "$RIG_ON_DEMAND" || exit 90
	rigServeNothing(){ return 0 ; }
	AgentsToolsOnDemandThreadServe "$RIG_SERVE_DIR" 600 rigServeNothing - no
' > "$rigTmp/serve.log" 2>&1 < /dev/null &
rigServe=$!
rigProcNote "$rigServe" ; rigStarted="$rigStarted $rigServe"
disown "$rigServe" 2> /dev/null || :
rigLeft=50
while [ "$rigLeft" -gt 0 ] && ! grep -q 'runs as pid' "$rigTmp/serve.log" 2> /dev/null ; do sleep 0.2 ; rigLeft=$(( rigLeft - 1 )) ; done
grep -q 'runs as pid' "$rigTmp/serve.log" || rigRefuse "the on-demand thread of the copy did not start: $( tail -3 "$rigTmp/serve.log" 2> /dev/null )"
touch -t 209902010000 "$rigServeDir/thread.lock"
## Its code test runs every 30 s.
sleep 35
rigAssert "control: nothing newer than its lock, past its code test it lives and logs no end" "$( rigLives "$rigServe" ):$( rigEndWord "$rigTmp/serve.log" )" "lives:"
touch -t 209902020000 "$rigCode"
rigLeft=45
while [ "$rigLeft" -gt 0 ] && [ -z "$( rigEndWord "$rigTmp/serve.log" )" ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the include newer than its lock: the thread ends as its code changed, naming it" "$( rigEndWord "$rigTmp/serve.log" )" "its code changed: ${rigCode##*/}"

echo "-- 5. the schedule thread's code test compares each file once --"
touch -t 209912310000 "$rigTmp/code.lock"
env -i PATH="$rigPath" HOME="$rigTmp/home" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
	MDAT_WORKSPACE_MODE=team-rig MDSC_CMD=rig RIG_LOCK="$rigTmp/code.lock" RIG_TRACE="$rigTmp/code.trace" RIG_ON_DEMAND="$rigOnDemand" RIG_SCHEDULE="$rigSchedule" bash -c '
	. "$RIG_ON_DEMAND" || exit 90
	AgentsToolsOnDemandThreadServe(){ ( set -x ; AgentsToolsThreadCodeChanged rigCode "$RIG_LOCK" ${agentsOnDemandCodeFiles:-} ) 2> "$RIG_TRACE" ; return 0 ; }
	rigArm(){ . "$RIG_SCHEDULE" ; }
	rigArm --intern-schedule --run
' > "$rigTmp/arm.out" 2>&1 < /dev/null
awk '{ for ( fieldAt = 2 ; fieldAt < NF ; fieldAt++ ) if ( $(fieldAt + 1) == "-nt" ) print $fieldAt ; }' "$rigTmp/code.trace" 2> /dev/null > "$rigTmp/code.tested"
printf 'one code test of the schedule thread: %s comparisons, %s files\n' "$( awk 'END { print NR ; }' "$rigTmp/code.tested" )" "$( awk '! ( $0 in fileSeen ) { fileSeen[$0] = 1 ; fileCount++ ; } END { print fileCount + 0 ; }' "$rigTmp/code.tested" )"
rigAssert "control: the look compares every include of the copy with the lock" \
	"$( awk '/\/sh-lib\/[^\/]*\/[^\/]*[.]include$/ && ! ( $0 in includeSeen ) { includeSeen[$0] = 1 ; includeCount++ ; } END { print includeCount + 0 ; }' "$rigTmp/code.tested" )" "$( ls "$rigOrigin/myx/myx.distro-agents/sh-lib"/*/*.include | awk 'END { print NR ; }' )"
rigAssert "no include is compared twice in one look" "$( awk '/[.]include$/ && ++includeSeen[$0] == 2 { twiceCount++ ; } END { print twiceCount + 0 ; }' "$rigTmp/code.tested" )" 0

echo "-- 4. nothing is left running, and nothing was asked of the network --"
rigControlThreadsEnd "$rigWs"
rigProcSignalWithChildren KILL $rigStarted
sleep 1
rigAssert "the on-demand thread is ended" "$( rigLives "$rigServe" )" "ended"
rigAssert "no request was made" "$( [ -e "$rigTmp/curl.calls" ] && echo called || echo none )" "none"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ THREAD CODE WATCH CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'THREAD_CODE_WATCH: OK (%d assertions, offline)\n' "$rigPasses"
