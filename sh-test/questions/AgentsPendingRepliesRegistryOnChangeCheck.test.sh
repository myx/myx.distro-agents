#!/usr/bin/env bash
## Behavioural check of the pending-replies registry as a reader on a call path takes it (AgentsToolsRegistryPendingRepliesCurrent):
## with no input changed nothing is read and the registry stands, while a new ask, and an edit of a board item the waiting-replies index
## lists, each reach the rows at the next read. The
## asks are opened by their own operation and the board item is written by the board's owner. Offline: a temp workspace and data root.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subject by its function's name, wherever its include stands.
rigLib="$( grep -l '^AgentsToolsRegistryPendingRepliesCurrent()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigLib" ] || rigRefuse "no include of the package defines AgentsToolsRegistryPendingRepliesCurrent"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsPendingRepliesRegistryOnChangeCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the owner-writes fixture is missing from the package"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigWs="$rigTmp/ws" ; rigData="$rigTmp/data" ; rigHome="$rigTmp/home" ; rigAs=magic-tester
rigStore="$rigWs/.local/agents/pending"
mkdir -p "$rigStore" "$rigData" "$rigHome" "$rigTmp/skills" "$rigTmp/bin" "$rigTmp/scenario" "$rigTmp/shim" "$rigWs/.local/.agents" || rigRefuse "the rig folders could not be made"
## Nothing here should reach Slack; the Slack-shaped fake curl is first on PATH in case anything tries.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigAsk(){ ## name: an open ask of the rig session, made by its own operation; its id is in open-<name>.out
	printf 'A rig question, %s?\n' "$1" | ( cd "$rigWs" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_WORKSPACE_MODE=team-rig PATH="$rigTmp/bin:$PATH" \
		RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/scenario/curl.log" HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigData" bash "$rigTool" --intern-op-pending-reply-open magic-tester --to human-owner --session-id rig-session ) \
		> "$rigTmp/open-$1.out" 2> "$rigTmp/open-$1.err" || rigRefuse "the open of $1 failed: $( cat "$rigTmp/open-$1.err" )"
}
rigBoardBlock(){ ## from-state, blocked-on value with no space: the board item blocked on it by the board's own move-edit, which keeps the index
	rigOwnerBoardMove "$1" blocked task-rig.md "upsert:blocked-on:$2" || rigRefuse "the board item could not be blocked on $2"
}
rigStampsBack(){ ## every input set back, so the registry written after it is newer than each
	touch -t 202001010000 "$rigStore" "$rigStore"/*.md "$rigData/board/blocked/task-rig.md" "$rigWs/.local/agents/board/waiting-replies.index" || rigRefuse "the stamps of the inputs could not be set back"
	[ ! -d "$rigStore/closed" ] || touch -t 202001010000 "$rigStore/closed" || rigRefuse "the stamp of the closed folder could not be set back"
}
rigOwnerBoardReady || rigRefuse "the board could not be made ready"
rigAsk ask-a
printf -- '---\ntype: task\nowner: magic-tester\n---\n\n# Rig task\n' | rigOwnerBoardPut backlog task-rig.md || rigRefuse "the board item could not be written"
rigBoardBlock backlog vendor-contract
[ -f "$rigWs/.local/agents/board/waiting-replies.index" ] || rigRefuse "the board's write kept no waiting-replies index"
## A shim before awk on PATH notes the words of each start, so a read of the store by the rows program is counted.
rigReal="$( command -v awk )" || rigRefuse "no awk on PATH"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s"\nexec "%s" "$@"\n' "$rigTmp/awk.log" "$rigReal" > "$rigTmp/shim/awk" && chmod +x "$rigTmp/shim/awk" || rigRefuse "the awk shim could not be written"
rigRebuild(){ ## the rebuild as the tooling runs it, the shim first on PATH; prints how often the rows program ran
	: > "$rigTmp/awk.log"
	( PATH="$rigTmp/shim:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" bash -c '. "$1" ; AgentsToolsRegistryPendingRepliesCurrent' rig "$rigLib" ) \
		|| rigRefuse "the rebuild failed"
	awk 'index( $0, "AgentsRegistryHeaderRows.awk" ) { rowsRuns++ ; } END { print rowsRuns + 0 ; }' "$rigTmp/awk.log"
}
rigRows(){ ## the registry rows that hold a word
	awk -v rowWord="$1" 'index( $0, rowWord ) { rowCount++ ; } END { print rowCount + 0 ; }' "$rigWs/.local/agents/pending-replies.registry"
}
rigAskA="$( head -1 "$rigTmp/open-ask-a.out" )"

echo "-- the first rebuild reads the inputs --"
rigAssert "control: the shim sees the rows program read the inputs" "$( rigRebuild )" 1
rigAssert "the ask is a row" "$( rigRows "$rigAskA.md ask rig-session" )" 1
rigAssert "the board item is a row, with its blocked-on" "$( rigRows ' vendor-contract ' )" 1
## Every input set back only now: set back before the first rebuild, they would hide the changes it is there to read.
rigStampsBack

echo "-- nothing changed: nothing is read --"
rigAssert "a rebuild with no input changed starts no reader" "$( rigRebuild )" 0

echo "-- a new ask reaches the rows --"
rigAsk ask-b
rigAssert "the rebuild after a new ask reads the inputs" "$( rigRebuild )" 1
rigAssert "the new ask is a row" "$( rigRows "$( head -1 "$rigTmp/open-ask-b.out" ).md ask rig-session" )" 1
rigStampsBack
rigAssert "and with nothing changed after it, nothing is read" "$( rigRebuild )" 0

echo "-- a closed ask reaches the rows --"
rigAssert "control: no row is answered yet" "$( rigRows ' reply-received ' )" 0
## The first ask answered, closed by its own operation, which moves its record into the closed folder.
( cd "$rigWs" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_WORKSPACE_MODE=team-rig PATH="$rigTmp/bin:$PATH" \
	RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/scenario/curl.log" HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigData" bash "$rigTool" --intern-op-pending-reply-close "$rigAskA" --if-open --status reply-received --verdict "rig yes" --answered-by URIGOWNER ) \
	> "$rigTmp/close.out" 2> "$rigTmp/close.err" || rigRefuse "the close of the first ask failed: $( cat "$rigTmp/close.err" )"
rigAssert "the rebuild after a close reads the inputs" "$( rigRebuild )" 1
rigAssert "the closed ask's row says it is answered" "$( rigRows ' reply-received ' )" 1

echo "-- an edit of a listed board item reaches the rows --"
rigBoardBlock blocked rig-port
rigAssert "the rebuild after the item changed reads the inputs" "$( rigRebuild )" 1
rigAssert "the item's new blocked-on is its row" "$( rigRows ' rig-port ' )" 1

echo "-- an item the item upsert blocks is a row as well --"
printf -- '---\ntype: task\nowner: magic-tester\nblocked-on: other-wait\n---\n\n# Rig task two\n' | rigOwnerBoardPut blocked task-rig-two.md || rigRefuse "the second board item could not be written"
rigRebuild > /dev/null
rigAssert "its blocked-on is a row, whichever writer wrote it" "$( rigRows ' other-wait ' )" 1

echo "-- the waiting-replies index holds each item once, however often the board is written --"
printf -- '---\ntype: task\nowner: magic-tester\nblocked-on: third-wait\n---\n\n# Rig task three\n' | rigOwnerBoardPut running task-rig-three.md || rigRefuse "the third board item could not be written"
rigBoardBlock blocked rig-port-again
rigAssert "three items listed, none twice" "$( LC_ALL=C sort "$rigWs/.local/agents/board/waiting-replies.index" | LC_ALL=C uniq -d | awk 'END { print NR ; }' ):$( awk 'END { print NR ; }' "$rigWs/.local/agents/board/waiting-replies.index" )" "0:3"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PENDING REPLIES REGISTRY ON CHANGE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PENDING_REPLIES_REGISTRY_ON_CHANGE: OK (%d assertions, offline, temp workspace only)\n' "$rigPassCount"
