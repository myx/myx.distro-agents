#!/usr/bin/env bash
## Behavioural check: the comms reader measures its cadences in seconds, not in passes, so a long pass stretches none of them.
## Every pass of the reader is made four seconds long by a stand-in for AgentsToolsScheduleThreadAskDue (the last call of a pass),
## loaded through BASH_ENV, which also writes `<now> active|idle` for a rig session, asked of AgentsToolsSessionCommsActive. Held:
##   1. THE 15 S RULE. CONTROL: the session waiting since 1 to 9 s is active. Waiting since 24 to 32 s, it is not.
##   2. THE CODE TEST, every 30 s. An include of the copy touched: the reader ends as its code changed within 45 s.
## Red where the beat is 15 passes ago (60 s here), or the code test every 30 passes (120 s here): rows 1 and 2 fail, the control holds.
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
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionCommsClockCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws" ; rigOrigin="$rigTmp/origin"
rigStarted=""
trap 'rigProcSignalWithChildren KILL $rigStarted ; rigControlThreadsEnd "$rigWs" ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigTmp/data" "$rigTmp/skills/keeper-rig" "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigOrigin"
printf 'keeper-rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md"
rigCopyTree "$MDLT_ORIGIN" "$rigOrigin" || rigRefuse "the rig copy of the origin could not be made"
( rigOwnerSessionFolder rig-clock ) || rigRefuse "the session store could not make the folder of the rig session"
rigCode="$( grep -l -E '^AgentsToolsCommsTransferSlack\(\)[{]' "$rigOrigin/myx/myx.distro-agents/sh-lib"/*/*.include 2> /dev/null )"
case "$rigCode" in ''|*$'\n'*) rigRefuse "the copy of the origin defines AgentsToolsCommsTransferSlack in no one include of sh-lib/*/: ${rigCode:-none}" ;; esac
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl"
chmod +x "$rigTmp/bin/curl"
rigPath="$rigTmp/bin:$PATH"
## The stand-in pass end: the rig session asked of the 15 s rule, then four seconds.
## The gate of the file the stand-in replaces is defined with it, so the reader's guarded load leaves the stand-in as it is.
printf '%s\n' 'AgentsToolsScheduleThread(){ : ; }' 'AgentsToolsScheduleThreadAskDue(){' \
	'	if AgentsToolsSessionCommsActive rig-clock "$commsNow" ; then printf "%s active\n" "$commsNow" ; else printf "%s idle\n" "$commsNow" ; fi >> "$RIG_PASSES"' \
	'	sleep 4' \
	'}' > "$rigTmp/bash-env"
rigPasses="$rigTmp/passes"

rigFails=0 rigPassCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigSaid(){ ## from, to -- the words of the rows whose age since the touch lies in from..to, one each
	awk -v touchAt="$rigTouchAt" -v ageFrom="$1" -v ageTo="$2" '$1 - touchAt >= ageFrom && $1 - touchAt <= ageTo { seenWord[$2] = 1 ; } END { for ( oneWord in seenWord ) printf "%s ", oneWord ; }' "$rigPasses" 2> /dev/null
}
rigNewest(){ ## the moment of the reader last row, 0 before its first
	awk 'END { print ( NR ? $1 : 0 ) ; }' "$rigPasses" 2> /dev/null || echo 0
}

( cd "$rigWs" && exec env -u MDAT_DATA_ROOT -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_CONVERSATION_THREADS \
	-u MDAT_TEAM_MEMBER -u MDAT_SPAWN_AGENT -u MDAT_COMMS_READER -u MDAT_COMMS_IDLE_SECONDS -u MDAT_COMMS_CODE_TEST_SECONDS \
	"BASH_ENV=$rigTmp/bash-env" "RIG_PASSES=$rigPasses" "HOME=$rigTmp/home" "PATH=$rigPath" "MMDAPP=$rigWs" "MDLT_ORIGIN=$rigOrigin" \
	"MDAT_DATA_ROOT=$rigTmp/data" "MDAT_SKILLSET_ROOT=$rigTmp/skills" MDAT_WAIT_REMIND=off MDAT_WORKSPACE_MODE=team-rig MDAT_SCHEDULE_THREAD=off \
	bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-session-comms --run ) > "$rigTmp/reader.out" 2>&1 &
rigReader=$!
rigProcNote "$rigReader" ; rigStarted="$rigStarted $rigReader"
disown "$rigReader" 2> /dev/null || :
rigLeft=60
while [ "$rigLeft" -gt 0 ] && [ "$( rigNewest )" = 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigFirst="$( rigNewest )"
[ "$rigFirst" != 0 ] || rigRefuse "the reader of the copy wrote no pass through the stand-in: $( tail -3 "$rigTmp/reader.out" "$rigWs/.local/agents/comms/log" 2> /dev/null )"

echo "-- 1. the 15 s rule over passes of four seconds --"
## Twenty seconds of passes first, so the ring holds beats older than 15 s.
rigLeft=90
while [ "$rigLeft" -gt 0 ] && [ "$(( $( rigNewest ) - rigFirst ))" -lt 20 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigTouchAt="$( date +%s )"
: > "$rigWs/.local/agents/sessions/rig-clock/session.chat.waiting"
rigLeft=90
while [ "$rigLeft" -gt 0 ] && [ "$(( $( rigNewest ) - rigTouchAt ))" -lt 33 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "control: waiting since 1 to 9 s, the session is active" "$( rigSaid 1 9 )" "active "
rigAssert "waiting since 24 to 32 s, the session is not active" "$( rigSaid 24 32 )" "idle "

echo "-- 2. the code test every 30 s over passes of four seconds --"
rigLog="$rigWs/.local/agents/comms/log"
grep -q ' ends: ' "$rigLog" 2> /dev/null && rigRefuse "the reader ended before its code was touched: $( sed -n 's/.* ends: //p' "$rigLog" | head -1 )"
touch "$rigCode"
rigCodeAt="$SECONDS"
rigLeft=60
while [ "$rigLeft" -gt 0 ] && ! grep -q ' ends: ' "$rigLog" 2> /dev/null ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigEndIn="$(( SECONDS - rigCodeAt ))"
rigAssert "the include touched: the reader ends as its code changed, naming it" "$( sed -n 's/.* ends: //p' "$rigLog" 2> /dev/null | head -1 )" "its code changed: ${rigCode##*/}"
rigAssert "it ends within 45 s of the touch (took ${rigEndIn}s)" "$( [ "$rigEndIn" -le 45 ] && echo within || echo late )" "within"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ SESSION COMMS CLOCK CHECK FAILED: $rigFails of $(( rigPassCount + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_COMMS_CLOCK: OK (%d assertions, offline)\n' "$rigPassCount"
