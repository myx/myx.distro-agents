#!/usr/bin/env bash
## RED SCENE for item 3 of the session-delivery epic: a message appended to the session floor while a long tool call
## runs must appear inside that call's own result text, not only a notice that a message arrived.
## AgentsToolsTaskMessagePending (sh-lib/session/AgentsTools.ToolTask.include:72) only detects, and its watcher at :148
## raises the early return. The text a caller reads is `agentsTaskOut`, composed by AgentsToolsTaskCall at :176 for a
## call that ended in time and at :236 for a returned task. Nothing in either is ever the message itself.
## Held through the real call wrapper, offline, with no live harness turn. Each block reads the floor as a member of
## its own, so no block's message is owed to the next one:
##   1. CONTROL, two ways: the detector answers one member's empty floor with nothing owed, and answers that same
##      member's floor, once the message is appended for it, with what is owed. So the probe does look, and can tell
##      the two apart.
##   2. The call's own result carries the message appended while it ran, once. Its control: that same message is still
##      owed to that member after the call, so the rig did append it and no delivery consumed it.
##   3. CONTROL: a call with nothing owed answers its own stdout and carries no message text, so 2 cannot be met by
##      the wrapper, or by this rig, echoing what it already has.
##   4. CONTROL: a message addressed to another member is not carried into this member's result.
## Red today: 2 of 8. Offline: a rig workspace and a rig session, every call through `env -i`, and a message appended
## by this rig itself while the call runs.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/session/AgentsTools.ToolTask.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the tool task include is not in the package: $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsToolTaskResultCarriesMessageCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws" rigSession="rig-call-session" rigProc="$rigWs/.local/agents/sessions/rig-call-session/processes"
mkdir -p "$rigWs/.local/agents/sessions/$rigSession" "$rigWs/.local/temp" "$rigTmp/home" || exit 1
rigStarted=""
rigReap(){
	local reapFile reapPid
	rigProcSignalWithChildren KILL ${rigStarted:-} 2> /dev/null || :
	for reapFile in "$rigProc"/*.pid ; do
		[ -f "$reapFile" ] || continue
		reapPid="$( head -1 "$reapFile" )"
		[ -z "$reapPid" ] || kill -TERM -- "-$reapPid" 2> /dev/null || kill -TERM "$reapPid" 2> /dev/null || :
	done
	sleep 0.3
}
trap 'rigReap ; rm -rf -- "$rigTmp"' EXIT
printf 'CRIGCAL01:1700000000.000001\n' > "$rigWs/.local/agents/sessions/$rigSession/session.thread"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
## One call in a clean shell of the rig: `<detached>|<rc>|<handle>` on its first line, then the text a caller reads.
rigCall(){ ## env words (NAME=value)..., then label, background, timeout, action, the body the task runs
	local rigEnvWords=()
	while [ $# -gt 5 ] ; do rigEnvWords+=( "$1" ) ; shift ; done
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_TOOL_TASK_CEILING=120 "${rigEnvWords[@]+"${rigEnvWords[@]}"}" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ToolTask.include" || exit 3
rigBody(){ eval "$1" ; }
AgentsToolsTaskCall "$1" "$2" "$3" "$4" rigBody "$5"
printf "%s|%s|%s\n%s\n" "$agentsTaskDetached" "$agentsTaskRc" "$agentsTaskHandle" "$agentsTaskOut"' rig "$@" 2> "$rigTmp/err"
}
rigHead(){ printf '%s\n' "$1" | sed -n 1p ; }
rigText(){ printf '%s\n' "$1" | sed '1d' ; }
## One block on the floor as the tooling appends it: the body on stdin, from the coordinator to the member named.
rigAppend(){ ## the member it is addressed to
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SESSION_ID="$rigSession" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include" || exit 3
AgentsToolsSessionChatAppend "'"$rigSession"'" magic-coordinator "'"$1"'" 1700000001.000002 CRIGCAL01:1700000000.000001 slack' > /dev/null 2>&1
}
## The detector's own answer for a member: rc 0 where something is owed to it.
rigOwed(){ ## the member, the mark's own name
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_SESSION_ID="$rigSession" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ToolTask.include" || exit 3
AgentsToolsTaskMessagePending "'"$rigSession"'" "'"$1"'" "$MMDAPP/.local/temp/'"$2"'" 20 ; printf "rc=%s\n" "$?"' 2>&1
}

echo "-- 1. control, two ways: the detector tells an empty floor from one owing a message --"
rigAssert "a member's empty floor owes nothing" "$( rigOwed keeper-probe mark-empty )" "rc=1"
printf '%s\n' 'RIG-OWED-MESSAGE-ONE' | rigAppend keeper-probe
rigAssert "and the same member's floor, with that message, owes it" "$( rigOwed keeper-probe mark-full )" "rc=0"

echo "-- 2. a message appended while a call runs is in that call's own result --"
( sleep 2 ; printf '%s\n' 'RIG-OWED-MESSAGE-TWO' | rigAppend keeper-two ) > /dev/null 2>&1 &
rigStarted="$rigStarted $!"
rigOut="$( rigCall MDAT_TOOL_TASK_POLL=1 MDAT_TOOL_TASK_RECHECK=1 harnessAgent=keeper-two "rig long" "" "" "" 'sleep 8 ; echo body-ended' )"
wait $! 2> /dev/null || :
rigAssert "the call's own result carries the message's words" \
	"$( rigText "$rigOut" | LC_ALL=C grep -c -F -- 'RIG-OWED-MESSAGE-TWO' )" "1"
rigAssert "and the call ran to its own end" \
	"$( rigText "$rigOut" | LC_ALL=C grep -c -F -- 'body-ended' )" "1"
rigAssert "control: that message was owed after the call too, so the rig did append it and nothing delivered it" \
	"$( rigOwed keeper-two mark-after )" "rc=0"

echo "-- 3. control: a call with nothing owed carries no message text --"
rigOut="$( rigCall MDAT_TOOL_TASK_POLL=1 MDAT_TOOL_TASK_RECHECK=1 harnessAgent=keeper-three "rig short" "" "" "" 'sleep 1 ; echo quiet' )"
rigAssert "the call answered its own stdout and nothing else" "$( rigHead "$rigOut" ):$( rigText "$rigOut" )" "no|0|:quiet"
rigAssert "and no message text rode along" \
	"$( rigText "$rigOut" | LC_ALL=C grep -c -F -- 'RIG-OWED-MESSAGE' )" "0"

echo "-- 4. control: a message for another member is not carried into this one --"
( sleep 2 ; printf '%s\n' 'RIG-OTHER-MEMBER-THREE' | rigAppend magic-developer ) > /dev/null 2>&1 &
rigStarted="$rigStarted $!"
rigOut="$( rigCall MDAT_TOOL_TASK_POLL=1 MDAT_TOOL_TASK_RECHECK=1 harnessAgent=keeper-four "rig quiet" "" "" "" 'sleep 8 ; echo quiet-ended' )"
wait $! 2> /dev/null || :
rigAssert "the call ran to its own end" "$( rigText "$rigOut" | LC_ALL=C grep -c -F -- 'quiet-ended' )" "1"
rigAssert "and the other member's message is not carried into it" \
	"$( rigText "$rigOut" | LC_ALL=C grep -c -F -- 'RIG-OTHER-MEMBER-THREE' )" "0"

if [ "$rigFails" -ne 0 ] ; then
	printf 'TOOL TASK RESULT CARRIES MESSAGE: FAILED, %d of %d assertions red\n' "$rigFails" "$(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'TOOL TASK RESULT CARRIES MESSAGE: OK (%d assertions, offline)\n' "$rigPasses"
