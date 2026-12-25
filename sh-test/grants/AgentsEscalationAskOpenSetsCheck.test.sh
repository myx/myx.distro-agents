#!/usr/bin/env bash
## Behavioural check of the open permission-set asks an escalation ask names (AgentsToolsPermissionParticipantsEscalationAsk): its `set-requests:`
## line holds each set still pending whose set names the ask's item or session, and leaves out a set already answered, a set of another
## item and session, and a pending ask with no set beside its record. The asks are opened and closed by their own operations and the
## board item is written by the board's owner. Offline: a temp workspace and data root, a fake curl first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subject by its function's name, wherever its include stands.
rigLib="$( grep -l '^AgentsToolsPermissionParticipantsEscalationAsk()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigLib" ] || rigRefuse "no include of the package defines AgentsToolsPermissionParticipantsEscalationAsk"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsEscalationAskOpenSetsCheck.XXXXXX" )" || exit 1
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
mkdir -p "$rigStore" "$rigData" "$rigHome" "$rigTmp/skills" "$rigTmp/bin" "$rigTmp/scenario" "$rigWs/.local/.agents" || rigRefuse "the rig folders could not be made"
## Nothing here should reach Slack; the Slack-shaped fake curl is first on PATH in case anything tries.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigOp(){ ## output name, op, arguments... (stdin passes through)
	local opName="$1" ; shift
	( cd "$rigWs" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_WORKSPACE_MODE=team-rig PATH="$rigTmp/bin:$PATH" \
		RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/scenario/curl.log" HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigData" bash "$rigTool" "$@" ) > "$rigTmp/$opName.out" 2> "$rigTmp/$opName.err" \
		|| rigRefuse "the $1 of $opName failed: $( cat "$rigTmp/$opName.err" )"
}
rigOpen(){ ## name, session, item or empty: an open ask by its own operation; its id is in rigId
	printf 'A rig ask, %s?\n' "$1" | rigOp "$1" --intern-op-pending-reply-open magic-tester --to human-owner --session-id "$2" ${3:+--item "$3"}
	rigId="$( head -1 "$rigTmp/$1.out" )"
}
## A set is written only by the permission-set ask, which posts to Slack; its sibling checks write it as that ask does, and so does this one.
rigSet(){ ## record id, item, session, entry
	printf 'scope: task\nitem: %s\nsession-id: %s\nentry: %s\n' "$2" "$3" "$4" > "$rigStore/$1.set" || rigRefuse "the set of $1 could not be written"
}
rigOwnerBoardReady || rigRefuse "the board could not be made ready"
printf -- '---\ntype: task\nowner: magic-tester\n---\n\n# Rig task\n' | rigOwnerBoardPut backlog task-rig.md || rigRefuse "the board item could not be written"
rigOpen esc-1 rig-session task-rig ; rigEsc="$rigId"
rigOpen set-a rig-session "" ; rigSet "$rigId" task-other rig-session 'Read /rig/a' ; rigSetA="$rigId"
rigOpen set-b rig-session "" ; rigSet "$rigId" task-rig rig-session 'Read /rig/b'
rigOp close-b --intern-op-pending-reply-close "$rigId" --if-open --status reply-received --verdict deny --answered-by URIGOWNER
rigOpen set-c other-session "" ; rigSet "$rigId" task-other other-session 'Read /rig/c'
rigOpen set-d rig-session ""
rigOpen set-e other-session "" ; rigSet "$rigId" task-rig other-session 'Write /rig/e' ; rigSetE="$rigId"

rigAsk="$( MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" bash -c '. "$1" ; AgentsToolsPermissionParticipantsEscalationAsk magic-coordinator "$2" "$3" 2026-12-01' rig "$rigLib" "$rigWs" "$rigEsc" 2> "$rigTmp/ask.err" )" \
	|| rigRefuse "the escalation ask failed: $( cat "$rigTmp/ask.err" )"
rigLine="$( printf '%s\n' "$rigAsk" | sed -n 's/^set-requests: //p' )"
rigNamed(){ ## text -- yes where the set-requests line holds it
	case "$rigLine" in *"$1"*) printf yes ;; *) printf no ;; esac
}
rigAssert "control: the ask is printed for its own id" "$( printf '%s\n' "$rigAsk" | awk -v wantText="## permission ask $rigEsc" '$0 == wantText { seenCount++ ; } END { print seenCount + 0 ; }' )" 1
rigAssert "the open set of the ask's session is named" "$( rigNamed "$rigSetA (Read /rig/a)" )" yes
rigAssert "the open set of the ask's item is named" "$( rigNamed "$rigSetE (Write /rig/e)" )" yes
rigAssert "an answered set, a set of another item and session, and an ask with no set are not" \
	"$( rigNamed '/rig/b' ):$( rigNamed '/rig/c' ):$( printf '%s' "$rigLine" | awk -F'; ' '{ print NF ; }' )" "no:no:2"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ESCALATION ASK OPEN SETS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ESCALATION_ASK_OPEN_SETS: OK (%d assertions, offline, temp workspace only)\n' "$rigPassCount"
