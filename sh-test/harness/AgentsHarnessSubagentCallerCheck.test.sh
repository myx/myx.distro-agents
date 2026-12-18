#!/usr/bin/env bash
## Behavioural check of the subagent id `caller_agent_id` beyond the CheckList. Offline: a rig workspace, no socket. Held:
##   1. a subagent is refused idle-wait, a routine move and a Wait on session messages, and may Wait on its own process
##   2. a call carried by BatchTools on the served path keeps the outer call's id, and an inner call cannot name its own
##   3. our own harness loop takes no id from a model: the key is no parameter of a tool there
##   4. the id never reaches a child process of the call
##   5. a list is scoped by the id in the caller's own session only, never for the member's list of another session
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="rig-helper"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessSubagentCallerCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents/spawned/child-folder" "$rigWs/.local/temp/agent-mcp.999" "$rigTmp/skills/$rigMember" "$rigTmp/data"
printf '%s\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf -- '---\nspawn-id: rig-child-id\nparent-spawn-id: none\nowner: %s\nreports-to: magic-coordinator\n---\n' "$rigMember" > "$rigWs/.local/agents/spawned/child-folder/rig-child-id.spawn.md"
rigList="$rigWs/.local/agents/spawned/child-folder/$rigMember.checklist.md"
rigSubList="$rigWs/.local/agents/spawned/child-folder/subagents/agent-sub1/$rigMember.checklist.md"
mkdir -p "${rigSubList%/*}"
printf -- '- [ ] Parent item\n' > "$rigList"
printf -- '- [ ] Subagent item\n' > "$rigSubList"

rigPass=0 rigFail=0
## Every JSON with braces is built in a variable: a literal {a,b} inside "$( )" is brace-expanded by bash 3.2 into several words.
rigAssert(){ ## what is asserted, got, want
	[ "$#" -eq 3 ] || { rigFail=$(( rigFail + 1 )) ; printf '  FAIL  %s\n        the assertion took %s arguments, not 3\n' "$1" "$#" ; return 0 ; }
	if [ "$2" = "$3" ] ; then rigPass=$(( rigPass + 1 )) ; else rigFail=$(( rigFail + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; fi
}
rigEnv(){
	env -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_CALLER_AGENT_ID MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" \
		MDAT_SPAWN_SESSION_ID=rig-child-id MDAT_SPAWN_AGENT="$rigMember" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_CALLER_WAITS=true MDAT_MCP_WAIT_SERVED_BOUND=2 "$@"
}
rigCall(){ ## tool name, the whole arguments object
	( cd "$rigWs" && printf '%s' "$2" | rigEnv bash "$rigHarness" --intern-tool "$1" 2> "$rigTmp/err" )
}

echo "-- 1. refused: idle-wait, routine moves, a Wait on session messages --"
for rigArgs in '{"operation":"idle-wait","caller_agent_id":"agent-sub1"}' '{"operation":"routine-stack","move":"push","routine":"x","message":"y","caller_agent_id":"agent-sub1"}' '{"operation":"routine-run-inline","routine":"x","caller_agent_id":"agent-sub1"}' ; do
	rigAssert "ThisSession refused: $rigArgs" "$( rigCall ThisSession "$rigArgs" | grep -c '^REFUSED: ThisSession: you are a subagent' )" "1"
done
for rigArgs in '{"timeout":1,"caller_agent_id":"agent-sub1"}' '{"timeout":1,"sources":"slack:magic-team","caller_agent_id":"agent-sub1"}' '{"timeout":1,"mode":"continue","caller_agent_id":"agent-sub1"}' ; do
	rigAssert "Wait refused: $rigArgs" "$( rigCall Wait "$rigArgs" | grep -c '^REFUSED: Wait: you are a subagent' )" "1"
done
: > "$rigTmp/watched"
rigArgs="{\"timeout\":1,\"sources\":\"file:$rigTmp/watched\",\"caller_agent_id\":\"agent-sub1\"}"
rigAssert "control: a Wait on its own file is not refused" "$( rigCall Wait "$rigArgs" | grep -c '^REFUSED: ' )" "0"

echo "-- 2. a served BatchTools carries the id to each call --"
rigBatch(){ ## the arguments object
	( cd "$rigWs" && printf '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"BatchTools","arguments":%s}}' "$1" \
		| rigEnv env -u MDAT_SPAWN_SESSION_ID MDAT_SPAWN_SESSION_ID=rig-child-id bash "$rigTool" --intern-mcp-request 999 1 3> "$rigTmp/wire" > /dev/null 2> "$rigTmp/err" )
	cat "$rigTmp/wire"
}
rigArgs='{"calls":[{"tool":"CheckList","arguments":{}}],"caller_agent_id":"agent-sub1"}'
rigAssert "the batched read is the subagent's list" "$( rigBatch "$rigArgs" | grep -c 'Subagent item' ):$( grep -c 'Parent item' "$rigTmp/wire" )" "1:0"
rigArgs='{"calls":[{"tool":"CheckList","arguments":{}}]}'
rigAssert "control: with no id the batched read is the member's list" "$( rigBatch "$rigArgs" | grep -c 'Parent item' )" "1"
rigArgs='{"calls":[{"tool":"CheckList","arguments":{"caller_agent_id":"agent-sub1"}}]}'
rigAssert "an inner call that names an id is refused" "$( rigBatch "$rigArgs" | grep -c 'caller_agent_id is set by the client hook alone' ):$( grep -c 'Subagent item' "$rigTmp/wire" )" "1:0"

echo "-- 3 and 4. the own harness loop, and no child of a call sees the id --"
rigLoop(){ ## harnessToolOnly, arguments object -- AgentsHarnessRunTool alone, its tool run replaced by a child that says what it sees
	rigEnv bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRun.decl.include"
		harnessToolOnly="$1" harnessCallerAgent="" harnessToolArgsRead=yes harnessToolArgs_PostHandback="outcome description"
		AgentsHarnessRunToolNow(){ harnessResult="shell=${harnessCallerAgent:-none} child=$( bash -c "printf %s \"\${MDAT_CALLER_AGENT_ID:-none}\${harnessCallerAgent:-}\"" )" ; }
		AgentsHarnessDismissedAfter(){ :; }
		AgentsHarnessWait(){ :; }
		harnessResult=""
		AgentsHarnessRunTool PostHandback "$2"
		printf "%s\n" "$harnessResult"
	' rig "$1" "$2" 2>&1
}
rigArgs='{"outcome":"x","caller_agent_id":"agent-sub1"}'
rigAssert "the own loop refuses the key" "$( rigLoop "" "$rigArgs" | grep -c 'caller_agent_id is not a parameter of PostHandback' )" "1"
rigAssert "a served call takes it, and its child sees none" "$( rigLoop 1 "$rigArgs" )" "shell=agent-sub1 child=none"

echo "-- 5. scoped in the caller's own session alone --"
rigPlace(){ ## run or session
	rigEnv bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.CheckListSeed.decl.include"
		harnessCallerAgent=agent-sub1 harnessAgent="$2"
		AgentsSessionChecklistFileInto rigPlaced "$1" "$2" && printf "%s\n" "$rigPlaced"
	' rig "$1" "$rigMember" 2>&1
}
rigAssert "its own session: its own folder" "$( rigPlace rig-child-id | grep -c '/subagents/agent-sub1/' )" "1"
rigAssert "another session: the member's list as it is" "$( rigPlace rig-other-session | grep -c '/subagents/' )" "0"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ HARNESS SUBAGENT CALLER CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_SUBAGENT_CALLER: OK (%d assertions, offline)\n' "$rigPass"
