#!/usr/bin/env bash
## Behavioural check: a long pass of the comms reader says where its time went, one log line a pass of 5 s or more, naming
## each phase's seconds (want, take, ticks, push, activity, pull, ask). Every pass is made six seconds long by a stand-in for
## AgentsToolsScheduleThreadAskDue (the last call of a pass), loaded through BASH_ENV. Held:
##   1. a pass of six seconds is said, once a pass
##   2. the line names every phase
##   3. the slow phase is named with its seconds: ask, 6 or more
##   4. the phases add up to the pass
##   5. a pass builds the line only where it says it: at the stand-in, the pass's last call, no variable holds a phase line yet
## Red where the reader says nothing of its passes: every row fails. Red where every pass builds the line: 5 fails.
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
rigTmp="$( rigTempDir AgentsSessionCommsPassPhasesCheck )" || exit 1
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
rigPath="$rigTmp/bin:$PATH"
## The stand-in pass end: a row for the pass, then six seconds.
## The gate of the file the stand-in replaces is defined with it, so the reader's guarded load leaves the stand-in as it is.
printf '%s\n' 'AgentsToolsScheduleThread(){ : ; }' 'AgentsToolsScheduleThreadAskDue(){' \
	'	printf "%s pass\n" "$commsNow" >> "$RIG_PASSES"' \
	'	( set -o posix ; set ) | LC_ALL=C awk "/want=[0-9]/ { wantCount++ ; } END { print wantCount + 0 ; }" >> "$RIG_BUILT" || :' \
	'	sleep 6' \
	'}' > "$rigTmp/bash-env"
rigPasses="$rigTmp/passes"
rigBuilt="$rigTmp/built"

rigFails=0 rigPassCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigNewest(){ ## the moment of the reader last row, 0 before its first
	awk 'END { print ( NR ? $1 : 0 ) ; }' "$rigPasses" 2> /dev/null || echo 0
}

( cd "$rigWs" && exec env -u MDAT_DATA_ROOT -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_CONVERSATION_THREADS \
	-u MDAT_TEAM_MEMBER -u MDAT_SPAWN_AGENT -u MDAT_COMMS_READER -u MDAT_COMMS_IDLE_SECONDS -u MDAT_COMMS_CODE_TEST_SECONDS \
	"BASH_ENV=$rigTmp/bash-env" "RIG_PASSES=$rigPasses" "RIG_BUILT=$rigBuilt" "HOME=$rigTmp/home" "PATH=$rigPath" "MMDAPP=$rigWs" "MDLT_ORIGIN=$rigOrigin" \
	"MDAT_DATA_ROOT=$rigTmp/data" "MDAT_SKILLSET_ROOT=$rigTmp/skills" MDAT_WAIT_REMIND=off MDAT_WORKSPACE_MODE=team-rig MDAT_SCHEDULE_THREAD=off \
	bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-session-comms --run ) > "$rigTmp/reader.out" 2>&1 &
rigReader=$!
rigProcNote "$rigReader" ; rigStarted="$rigStarted $rigReader"
disown "$rigReader" 2> /dev/null || :
rigLeft=60
while [ "$rigLeft" -gt 0 ] && [ "$( rigNewest )" = 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigFirst="$( rigNewest )"
[ "$rigFirst" != 0 ] || rigRefuse "the reader of the copy wrote no pass through the stand-in: $( tail -3 "$rigTmp/reader.out" "$rigWs/.local/agents/comms/log" 2> /dev/null )"

echo "-- 1. a pass of six seconds is said --"
rigLog="$rigWs/.local/agents/comms/log"
rigLeft=90
rigSaidCount(){ ## how many passes the log has said
	local saidCount
	saidCount="$( grep -c ' a pass took ' "$rigLog" 2> /dev/null )"
	printf '%s' "${saidCount:-0}"
}
while [ "$rigLeft" -gt 0 ] && [ "$( rigSaidCount )" -lt 2 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigLine="$( LC_ALL=C grep ' a pass took ' "$rigLog" 2> /dev/null | sed -n 2p )"
rigAssert "two passes said, a line each" "$( [ "$( rigSaidCount )" -ge 2 ] && echo yes || echo no )" "yes"
echo "-- 2. every phase is named --"
rigAssert "the line names want, take, ticks, push, activity, pull and ask" "$( printf '%s\n' "$rigLine" | LC_ALL=C awk '{ for ( fieldIdx = 1 ; fieldIdx <= NF ; fieldIdx++ ) { split( $fieldIdx, pairPart, "=" ) ; if ( pairPart[2] ~ /^[0-9]+$/ ) { printf "%s ", pairPart[1] ; } ; } ; }' )" "want take ticks push activity pull ask "
echo "-- 3. the slow phase is named with its seconds --"
rigAssert "ask took six seconds or more" "$( printf '%s\n' "$rigLine" | LC_ALL=C awk '{ for ( fieldIdx = 1 ; fieldIdx <= NF ; fieldIdx++ ) { if ( $fieldIdx ~ /^ask=[0-9]+$/ ) { split( $fieldIdx, pairPart, "=" ) ; print ( pairPart[2] + 0 >= 6 ? "yes" : "no" ) ; } ; } ; }' )" "yes"
echo "-- 4. the phases add up to the pass --"
rigAssert "the sum of the phases is the pass, within a second" "$( printf '%s\n' "$rigLine" | LC_ALL=C awk '{ for ( fieldIdx = 1 ; fieldIdx <= NF ; fieldIdx++ ) { if ( $fieldIdx ~ /^[0-9]+s:$/ ) { passTotal = $fieldIdx + 0 ; } ; if ( $fieldIdx ~ /^[a-z]+=[0-9]+$/ ) { split( $fieldIdx, pairPart, "=" ) ; phaseSum += pairPart[2] ; } ; } ; print ( passTotal > 0 && passTotal - phaseSum <= 1 && phaseSum - passTotal <= 1 ? "yes" : "no" ) ; }' )" "yes"

echo "-- 5. a pass builds its phase line only where it says it --"
rigAssert "control: the stand-in looked at two passes or more" "$( [ "$( awk 'END { print NR + 0 ; }' "$rigBuilt" 2> /dev/null )" -ge 2 ] && echo yes || echo no )" yes
rigAssert "no pass held a phase line before its end" "$( awk '$1 > 0 { builtCount++ ; } END { print builtCount + 0 ; }' "$rigBuilt" 2> /dev/null )" 0

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ SESSION COMMS PASS PHASES CHECK FAILED: $rigFails of $(( rigPassCount + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_COMMS_PASS_PHASES: OK (%d assertions, offline)\n' "$rigPassCount"
