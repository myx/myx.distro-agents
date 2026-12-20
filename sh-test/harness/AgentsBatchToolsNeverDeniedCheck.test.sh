#!/usr/bin/env bash
## Behavioural check: no session is refused BatchTools as a tool, whatever a permission row says, and each call inside a batch keeps the session's own rules. Held:
##   1. a root-harness session whose routine and standing rows deny BatchTools calls it, and both permitted calls of the batch answer;
##   2. a tool the same routine denies is refused as a batch entry, and the entry says it is denied;
##   3. no routine of the skillset names BatchTools in a deny row, with a control that the scan finds a known one.
## Offline: one rig workspace and skillset of this check's own, read off the wire of a real server (--intern-mcp-server --run).
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPkg/sh-scripts/DistroAgentsTools.fn.sh"
[ -f "$rigTool" ] || { echo "⛔ ERROR: the tooling is not at the origin this workspace resolves: $rigTool" >&2 ; exit 1 ; }
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPkg/sh-test/check-fixtures/rig-copy.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBatchToolsNeverDeniedCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigHolds(){ case "$1" in *"$2"*) printf yes ;; *) printf no ;; esac ; }
rigCall(){ ## id, tool, arguments object
	printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"%s","arguments":%s}}\n' "$1" "$2" "$3"
}
rigLine(){ ## wire file, id -- the answer line of that id
	LC_ALL=C grep "\"id\":$2," "$1" 2> /dev/null | head -1
}

## A rig workspace whose routine and standing rows deny BatchTools, and whose routine denies Read too.
mkdir -p "$rigTmp/ws/.local/agents" "$rigTmp/home" "$rigTmp/skills/magic-coordinator" "$rigTmp/skills/human-owner"
rigRoutine="$rigTmp/skills/magic-coordinator/magic-coordinator.root-harness.routine.md"
rigCopyTree "$rigPkg/skillset/magic-team/magic-coordinator/magic-coordinator.root-harness.routine.md" "$rigRoutine" || exit 1
rigRoutineRows="$( sed 's/^access-control: /access-control: participants:deny-tool:Read, participants:deny-tool:BatchTools, /' "$rigRoutine" )"
printf '%s\n' "$rigRoutineRows" > "$rigRoutine" || exit 1
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"
printf 'magic-coordinator:ws:deny:deny-tool:BatchTools\n' > "$rigTmp/ws/.local/agents/permissions.registry"
printf 'RIG-FILE-CONTENT\n' > "$rigTmp/ws/rig-file.txt"
rigAssert "the rig routine denies BatchTools and Read in its access-control rows" \
	"$( grep -c -F 'participants:deny-tool:Read, participants:deny-tool:BatchTools,' "$rigRoutine" ):$( grep -c -F 'deny-tool:BatchTools' "$rigTmp/ws/.local/agents/permissions.registry" )" "1:1"

{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	rigCall 3 RootSession '{"operation":"mint","member":"magic-coordinator"}'
	rigCall 4 BatchTools '{"calls":[{"tool":"CheckList","arguments":{"todos":[{"content":"rig item one","status":"pending","activeForm":"rigging"}]}},{"tool":"ListAgents","arguments":{}}]}'
	rigCall 5 BatchTools '{"calls":[{"tool":"Read","arguments":{"file_path":"'"$rigTmp"'/ws/rig-file.txt"}},{"tool":"ListAgents","arguments":{}}]}'
} | env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_DATA_ROOT -u MDAT_MCP_SERVED_MARKER -u MDAT_SPAWN_SANDBOX_ROOT \
	HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_WORKSPACE_MODE=team-rig \
	bash "$rigTool" --intern-mcp-server --run > "$rigTmp/wire" 2> "$rigTmp/err" || :
[ -s "$rigTmp/wire" ] || { sed 's/^/    /' "$rigTmp/err" >&2 ; echo "⛔ ERROR: the server answered nothing" >&2 ; exit 1 ; }

echo "-- 1. a session whose rows deny BatchTools calls it --"
rigAssert "the root session is minted" "$( rigHolds "$( rigLine "$rigTmp/wire" 3 )" 'SESSION:' )" yes
rigAssert "BatchTools is not refused: both permitted calls answer" \
	"$( rigHolds "$( rigLine "$rigTmp/wire" 4 )" 'BATCH-ENTRY: 1 CheckList ok' ):$( rigHolds "$( rigLine "$rigTmp/wire" 4 )" 'BATCH-ENTRY: 2 ListAgents ok' ):$( rigHolds "$( rigLine "$rigTmp/wire" 4 )" 'BATCH-RESULT: sequence-all-through 2/2' )" "yes:yes:yes"
rigAssert "and no denial is named" "$( rigHolds "$( rigLine "$rigTmp/wire" 4 )" 'is denied to this session' )" no

echo "-- 2. a tool the routine denies is refused as a batch entry --"
rigAssert "the Read entry is an error that names the denial, and the call beside it still answers" \
	"$( rigHolds "$( rigLine "$rigTmp/wire" 5 )" 'BATCH-ENTRY: 1 Read error' ):$( rigHolds "$( rigLine "$rigTmp/wire" 5 )" 'Read is denied to this session' ):$( rigHolds "$( rigLine "$rigTmp/wire" 5 )" 'BATCH-ENTRY: 2 ListAgents ok' ):$( rigHolds "$( rigLine "$rigTmp/wire" 5 )" 'BATCH-RESULT: sequence-all-through 1/2' )" "yes:yes:yes:yes"
rigAssert "the denied Read ran nothing" "$( rigHolds "$( rigLine "$rigTmp/wire" 5 )" 'RIG-FILE-CONTENT' )" no

echo "-- 3. no routine of the skillset names BatchTools in a deny row --"
printf 'access-control: participants:deny-tool:BatchTools\n' > "$rigTmp/control.md"
rigAssert "control: the same scan finds a known deny row" "$( LC_ALL=C grep -rl 'deny-tool:BatchTools' "$rigTmp/control.md" 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" "1"
rigAssert "the skillset holds no deny-tool:BatchTools row" \
	"$( LC_ALL=C grep -rl 'deny-tool:BatchTools' "$rigPkg/skillset" 2> /dev/null | LC_ALL=C tr '\n' ' ' )" ""

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ BATCHTOOLS NEVER DENIED CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'BATCHTOOLS_NEVER_DENIED: OK (%d assertions, offline)\n' "$rigPass"
