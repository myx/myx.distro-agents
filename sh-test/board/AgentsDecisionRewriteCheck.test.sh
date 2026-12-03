#!/usr/bin/env bash
## Behavioural check on a decision rewriting the item's own text: a member's decision that lands now
## carries the exact text it binds and its correction, the item's text is rewritten where it stands,
## and a bare line appended at the end is refused. A confirmed readback still lands as asked.
## Offline: the board is this rig's own temp store, written through the owner fixtures.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsQuestions.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the questions tool is not at the origin this workspace resolves: $rigTool"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
. "${MDLT_ORIGIN}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDecisionRewriteCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigTask="task-20261008T1200Z-rig-rewrite"
rigItem="$rigData/board/running/$rigTask.md"
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/questions" "$rigTmp/skills"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"

. "${MDLT_ORIGIN}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills"
rigOwnerBoardReady
printf -- '---\ntype: task\nowner: magic-developer\n---\n\nThe scope is the old helper.\n\nThe pull set reads MDV and MEL.\n\nThe twin line.\n\nThe twin line.\n' | rigOwnerBoardPut running "$rigTask.md"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigOp(){ ## output name, arguments... -- one call of the questions tool in this rig
	local opOut="$1" ; shift
	rigRc=0
	( cd "$rigTmp/ws" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigData" \
		bash "$rigTool" "$@" ) > "$rigTmp/$opOut" 2> "$rigTmp/$opOut.err" || rigRc=$?
}
rigSection(){ ## item file -> its Decisions lines, in file order
	LC_ALL=C awk '/^## Decisions[ \t]*$/ { on = 1 ; next ; } on && /^##? / { on = 0 ; } on && /^- / { print ; }' "$1"
}
rigHolds(){ ## exact line -> how many lines of the item equal it
	LC_ALL=C grep -c -x -F -- "$1" "$rigItem"
}
rigVerdict(){ ## pending id, question -- an ask the human-owner answered yes
	printf -- '---\nstatus: reply-received\nowner: magic-developer\nkind: question\naddress-to: human-owner\nitem: %s\nverdict: yes\nanswered-by: URIGOWNER\nresolved-at: 2026-10-08 12:40 +0300\n---\n\n# Question asked\n\n%s\n' \
		"$rigTask" "$2" > "$rigTmp/ws/.local/questions/$1.md"
}
rigConfirmed(){ ## pending id, understood text
	printf -- '---\nstatus: reply-received\nowner: magic-developer\nkind: readback\naddress-to: human-owner\nitem: %s\nverdict: yes\nanswered-by: URIGOWNER\nresolved-at: 2026-10-08 12:30 +0300\n---\n\n# Question asked\n\n# 🔁 Readback\n\nConfirm my reading.\n\n**📥 What I understood**\n%s\n\n**📎 Where it came from**\nthe rig\n' \
		"$rigTask" "$2" > "$rigTmp/ws/.local/questions/$1.md"
}

echo "-- a decision with no text to rewrite is refused, and appends nothing --"
rigVerdict q-bare "Does the pull set read NDM too?"
rigOp r1 --record-decision --team-member magic-developer "$rigTask" --kind resolved --text "The pull set reads MDV, MEL and NDM." --source q-bare
rigAssert "it is refused"                              "$( [ "$rigRc" -ne 0 ] && echo refused || echo taken )" refused
rigAssert "the refusal names the two options"          "$( LC_ALL=C grep -c -e '--rewrite-from' "$rigTmp/r1.err" )" 1
rigAssert "no line was appended"                       "$( rigSection "$rigItem" | wc -l | tr -d ' ' )" 0
rigAssert "the item's text is as it was"               "$( rigHolds 'The pull set reads MDV and MEL.' )" 1

echo "-- the same decision with its text lands, and rewrites the item where it stands --"
rigVerdict q-rewrite "Does the pull set read NDM too?"
rigOp r2 --record-decision --team-member magic-developer "$rigTask" --kind resolved --text "The pull set reads MDV, MEL and NDM." --source q-rewrite \
	--rewrite-from "The pull set reads MDV and MEL." --rewrite-to "The pull set reads MDV, MEL and NDM."
rigAssert "it lands"                                   "$( [ "$rigRc" -eq 0 ] && echo landed || echo refused )" landed
rigAssert "the old text is gone"                       "$( rigHolds 'The pull set reads MDV and MEL.' )" 0
rigAssert "the corrected text stands in its place"     "$( LC_ALL=C awk '/^The scope is/ { s = NR ; } /^The pull set reads MDV, MEL and NDM\.$/ { p = NR ; } END { print ( p == s + 2 ) ? "in place" : "moved" ; }' "$rigItem" )" "in place"
rigAssert "and its receipt is recorded"                "$( rigSection "$rigItem" | LC_ALL=C grep -c 'his verdict q-rewrite' )" 1

echo "-- text the item does not hold is refused, and nothing changes --"
rigVerdict q-missing "Is the scope the new helper?"
rigOp r3 --record-decision --team-member magic-developer "$rigTask" --kind resolved --text "The scope is the new helper." --source q-missing \
	--rewrite-from "The scope is the absent helper." --rewrite-to "The scope is the new helper."
rigAssert "it is refused"                              "$( [ "$rigRc" -ne 0 ] && echo refused || echo taken )" refused
rigAssert "nothing was rewritten"                      "$( rigHolds 'The scope is the old helper.' )" 1
rigAssert "nothing was recorded"                       "$( rigSection "$rigItem" | LC_ALL=C grep -c 'q-missing' )" 0

echo "-- text the item holds twice is refused --"
rigVerdict q-twin "Is the twin line changed?"
rigOp r4 --record-decision --team-member magic-developer "$rigTask" --kind resolved --text "The twin line changes." --source q-twin \
	--rewrite-from "The twin line." --rewrite-to "The one line."
rigAssert "it is refused"                              "$( [ "$rigRc" -ne 0 ] && echo refused || echo taken )" refused
rigAssert "both lines stand"                           "$( rigHolds 'The twin line.' )" 2

echo "-- the tooling's own Decisions are never the text rewritten --"
rigVerdict q-section "Is the receipt changed?"
rigOp r5 --record-decision --team-member magic-developer "$rigTask" --kind resolved --text "The receipt changes." --source q-section \
	--rewrite-from "his verdict q-rewrite" --rewrite-to "nothing"
rigAssert "it is refused"                              "$( [ "$rigRc" -ne 0 ] && echo refused || echo taken )" refused
rigAssert "the receipt stands"                         "$( rigSection "$rigItem" | LC_ALL=C grep -c 'his verdict q-rewrite' )" 1

echo "-- one of the two options alone is refused --"
rigVerdict q-half "Is the scope the new helper?"
rigOp r6 --record-decision --team-member magic-developer "$rigTask" --kind resolved --text "The scope is the new helper." --source q-half \
	--rewrite-from "The scope is the old helper."
rigAssert "it is refused"                              "$( [ "$rigRc" -ne 0 ] && echo refused || echo taken )" refused
rigAssert "nothing was rewritten"                      "$( rigHolds 'The scope is the old helper.' )" 1

echo "-- control: a confirmed readback lands as asked, with no text to rewrite --"
rigConfirmed rb-landed "The rig scope is the decisions helper only."
rigOp r7 --record-decision --team-member magic-developer "$rigTask" --kind clarification --text "The rig scope is the decisions helper only." --readback rb-landed
rigAssert "it lands"                                   "$( [ "$rigRc" -eq 0 ] && echo landed || echo refused )" landed

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ DECISION REWRITE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
echo "✅ DECISION REWRITE CHECK PASSED: $rigPassCount assertion(s)"
