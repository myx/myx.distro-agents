#!/usr/bin/env bash
## Behavioural check: a comms reader whose pass will not end has the step it is in ended, and says what that step was.
## The pass is held by a stand-in for AgentsToolsScheduleThreadAskDue (the last call of a pass), loaded through BASH_ENV: its
## first call starts a sleep of a day and waits for it. Held:
##   1. control: the stand-in holds the pass, with the reader and the sleep both alive
##   2. while the beats are fresh the watch leaves the sleep alone, through one look of the watch and more
##   3. once every beat is old, the log says no pass ended and names the sleep
##   4. the sleep is ended
##   5. the reader is still its own process, and its next pass is made
## Red where the reader has no watch: 3, 4 and 5 fail. Red where a watch ends a step under fresh beats: 2 fails.
## Offline: a curl that fails is first on PATH, every workspace is the rig own, and every process this check starts is ended by it.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig fixture that ends threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-copy.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionCommsStuckStepCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws" ; rigOrigin="$rigTmp/origin"
rigStarted=""
trap 'rigProcSignalWithChildren KILL $rigStarted ; rigControlThreadsEnd "$rigWs" ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigTmp/data" "$rigTmp/skills/keeper-rig" "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigOrigin"
printf 'keeper-rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md"
rigCopyTree "$MDLT_ORIGIN" "$rigOrigin" || rigRefuse "the rig copy of the origin could not be made"
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl"
chmod +x "$rigTmp/bin/curl"
## The stand-in pass end: a row for the pass, and at its first call a sleep of a day that the pass waits for.
## The gate of the file the stand-in replaces is defined with it, so the reader's guarded load leaves the stand-in as it is.
printf '%s\n' 'AgentsToolsScheduleThread(){ : ; }' 'AgentsToolsScheduleThreadAskDue(){' \
	'	printf "%s pass\n" "$commsNow" >> "$RIG_PASSES"' \
	'	[ ! -e "$RIG_HELD" ] || return 0' \
	'	: > "$RIG_HELD"' \
	'	sleep 86400' \
	'}' > "$rigTmp/bash-env"
rigPasses="$rigTmp/passes"
rigHeld="$rigTmp/held"
rigLog="$rigWs/.local/agents/comms/log"

rigFails=0 rigPassCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigSleepAlive(){ ## yes where the day-long sleep the stand-in started is a process below the reader
	LC_ALL=C ps -A -o ppid= -o args= | LC_ALL=C awk -v readerPid="$rigReaderPid" '$1 == readerPid && $2 == "sleep" && $3 == "86400" { foundSleep = "yes" ; } END { print ( foundSleep == "yes" ? "yes" : "no" ) ; }'
}

( cd "$rigWs" && exec env -u MDAT_DATA_ROOT -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_CONVERSATION_THREADS \
	-u MDAT_TEAM_MEMBER -u MDAT_SPAWN_AGENT -u MDAT_COMMS_READER -u MDAT_COMMS_IDLE_SECONDS -u MDAT_COMMS_CODE_TEST_SECONDS \
	"BASH_ENV=$rigTmp/bash-env" "RIG_PASSES=$rigPasses" "RIG_HELD=$rigHeld" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:$PATH" "MMDAPP=$rigWs" "MDLT_ORIGIN=$rigOrigin" \
	"MDAT_DATA_ROOT=$rigTmp/data" "MDAT_SKILLSET_ROOT=$rigTmp/skills" MDAT_WAIT_REMIND=off MDAT_WORKSPACE_MODE=team-rig MDAT_SCHEDULE_THREAD=off \
	bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-session-comms --run ) > "$rigTmp/reader.out" 2>&1 &
rigReader=$!
rigProcNote "$rigReader" ; rigStarted="$rigStarted $rigReader"
disown "$rigReader" 2> /dev/null || :
rigLeft=60
while [ "$rigLeft" -gt 0 ] && [ ! -e "$rigHeld" ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
[ -e "$rigHeld" ] || rigRefuse "the reader of the copy made no pass through the stand-in: $( tail -3 "$rigTmp/reader.out" "$rigLog" 2> /dev/null )"
## The reader's own process, as its lock names it: the pid the subshell above became.
rigReaderPid="$rigReader"
sleep 2

echo "-- 1. control: the stand-in holds the pass --"
rigAssert "the reader is alive and the sleep of a day is below it" "$( kill -0 "$rigReaderPid" 2> /dev/null && echo alive || echo gone ):$( rigSleepAlive )" "alive:yes"
rigAssert "one pass reached the stand-in" "$( LC_ALL=C awk 'END { print NR + 0 ; }' "$rigPasses" 2> /dev/null )" "1"

echo "-- 2. fresh beats: the watch leaves the step alone --"
sleep 75
rigAssert "after 75 seconds the sleep is still alive and the log says nothing of a pass that will not end" "$( rigSleepAlive ):$( LC_ALL=C grep -c 'no pass of the reader ended' "$rigLog" 2> /dev/null )" "yes:0"

echo "-- 3. old beats: the step is named and ended --"
touch -t 202001010000 "$rigWs/.local/agents/comms/beat"/* 2> /dev/null || rigRefuse "the beats of the reader could not be made old"
rigLeft=90
while [ "$rigLeft" -gt 0 ] && [ "$( rigSleepAlive )" = yes ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigLine="$( LC_ALL=C grep 'no pass of the reader ended' "$rigLog" 2> /dev/null | sed -n 1p )"
rigAssert "the log says no pass ended, once" "$( LC_ALL=C grep -c 'no pass of the reader ended' "$rigLog" 2> /dev/null )" "1"
rigAssert "the line names the sleep of a day" "$( case "$rigLine" in (*'sleep 86400'*) echo yes ;; (*) echo no ;; esac )" "yes"

echo "-- 4. the step is ended --"
rigAssert "the sleep of a day is gone" "$( rigSleepAlive )" "no"

echo "-- 5. the reader goes on --"
rigLeft=30
while [ "$rigLeft" -gt 0 ] && [ "$( LC_ALL=C awk 'END { print NR + 0 ; }' "$rigPasses" 2> /dev/null )" -lt 2 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the reader is still alive" "$( kill -0 "$rigReaderPid" 2> /dev/null && echo alive || echo gone )" "alive"
rigAssert "a later pass reached the stand-in" "$( [ "$( LC_ALL=C awk 'END { print NR + 0 ; }' "$rigPasses" 2> /dev/null )" -ge 2 ] && echo yes || echo no )" "yes"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ SESSION COMMS STUCK STEP CHECK FAILED: $rigFails of $(( rigPassCount + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_COMMS_STUCK_STEP: OK (%d assertions, offline)\n' "$rigPassCount"
