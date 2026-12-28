#!/usr/bin/env bash
## Behavioural check that a pending handback addressed to the duty is a ready input. The work-duty scan lists the review items addressed to the member's duty
## (`review-by: <member>.work-duty.routine`) under `## Handbacks ready for the duty`, with `# ready: <N>`, and a Wait on `scan:work-duty` returns at once while a
## ready one is left: the duty takes its ready inputs, and a Wait that finds the report as it last gave it still returns where one stands (AgentsToolsMemberWaitChatProbeScan).
## Held, in steps through the real Wait and the real scan:
##   1. the first wait reads the report: RECEIVED, with no ready handback in it (`# ready: 0`)
##   2. read again, nothing changed: TIMEOUT (the control: a wait on an unchanged report must be able to idle)
##   3. a review item addressed to the duty appears: RECEIVED, with the item listed and `# ready: 1`
##   4. not taken, the next wait returns at once again, with the same item: RECEIVED
##   5. an item addressed to another member's duty is no input of this one: the report is as before, and a wait on it idles once the ready one is taken
##   6. taken (moved out of review): the report changes once (RECEIVED, `# ready: 0`), and the wait after it idles: TIMEOUT
##   7. an inquiry standing in the member's inbox is a ready input too, under `## Inquiries standing in the inbox` with its own `# ready: <N>` line, and a
##      handback section that keeps to handbacks: a note alone and a reflection alone leave the wait idle (TIMEOUT), an inquiry makes it return at once, twice
##      in a row (RECEIVED), and once the inquiry is marked processed the report changes once and the wait idles again
##   8. the table of spawned sessions that a scan prints comes from a render kept for each question it answers: the live form the housekeeping asks leaves the
##      copy of the agents view as it was, so a scan does not lose its table at some look and a wait on it does not return on lines it has only lost
## Offline: a Slack-shaped fake curl logs and answers any call; every tree is this rig's own; the collect window of the scan is one second.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyHandbackReadyCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## An origin that holds this rig is refused: the rig copies its origin whole, so a rig inside it would be copied into itself.
case "$rigTmp/" in
	"$( cd "${rigHere%/myx/myx.distro-agents/sh-lib}" && pwd -P )/"*) rmdir "$rigTmp" 2> /dev/null ; rigRefuse "the origin ${rigHere%/myx/myx.distro-agents/sh-lib} holds this rig's folder, so its copy would copy the rig into itself; run the check from the source tree (MDLT_ORIGIN)" ;;
esac
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/work-duty.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/members/magic-coordinator" "$rigHome"
rigCopyTree "${rigHere%/myx/myx.distro-agents/sh-lib}" "$rigWs/source" || rigRefuse "the rig's source copy could not be made"
printf '# magic-coordinator\n' > "$rigWs/.local/agents/members/magic-coordinator/SKILL.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-COORD\n' > "$rigWs/.local/.agents/magic-coordinator.agent.env"
printf '{"ok":true,"messages":{"total":0,"paging":{"count":100,"total":0,"page":1,"pages":1},"matches":[]}}\n' > "$rigTmp/search.rig-user-token-COORD.json"
rigReview(){ ## item stem, review-by -- a handback in review
	printf -- '---\ntype: dispatch\nowner: keeper-rig\nstatus: dispatch-review\nreview-by: %s\nreview-since-epoch: %s\n---\n\n# Rig handback\n' "$2" "$( date +%s )" | rigOwnerBoardPut review "$1.md"
}
rigSession="rig-handback-ready-session" rigRun="rig-handback-ready-run"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerSkills="$rigTmp/skills"
rigOwnerBoardReady
rigWait(){ ## result name -- one Wait on the scan source, timeout 0, as a run of the team session
	local waitRc=0
	( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT -u CLAUDE_CODE_SESSION_ID HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$rigWs/source" MDAT_DATA_ROOT="$rigData" RIG_SCENARIO="$rigTmp" \
		MDAT_SESSION_ID="$rigSession" MDAT_SPAWN_SESSION_ID="$rigRun" MDAT_SPAWN_AGENT=magic-coordinator MDAT_WAIT_REMIND=off \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigWs/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member magic-coordinator --wait-source scan:work-duty --wait-timeout 0 ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null 4> /dev/null || waitRc=$?
	printf '%s' "$waitRc" > "$rigTmp/$1.rc"
}
rigResult(){ ## result name -- the outcome word of its WAIT-RESULT line, or none
	local resultWord
	resultWord="$( LC_ALL=C sed -n 's/^WAIT-RESULT: \([A-Z]*\).*/\1/p' "$rigTmp/$1.out" | sed -n 1p )"
	printf '%s' "${resultWord:-none}"
}
rigHolds(){ ## result name, text -- yes or no
	grep -q -F -e "$2" "$rigTmp/$1.out" && printf yes || printf no
}

rigSection(){ ## result name -- the lines of the report's `Handbacks ready for the duty` section (the board digest of a coordinator names every review item, so only that section tells whose they are)
	awk '/^## Handbacks ready for the duty/ { onFlag = 1 ; next ; } onFlag && /^## / { exit ; } onFlag { print ; }' "$rigTmp/$1.out"
}

rigReportOf(){ ## result name -- the scan report a wait returned: the lines inside the block of its source
	awk '/^# --- what that source holds now follows ---$/ { onFlag = 1 ; next ; } /^# --- end ---$/ { onFlag = 0 ; } onFlag { print ; }' "$rigTmp/$1.out"
}
rigViewOfReport(){ ## report file -- its view, with the run's spawn id named, as a wait compares it
	( export MMDAPP="$rigWs" MDLT_ORIGIN="$rigWs/source"
		. "$rigWs/source/myx/myx.distro-agents/sh-lib/session/AgentsTools.InputScanDef.decl.include"
		AgentsToolsInputScanReportView "$1" "$rigRun" ) 2> /dev/null
}
rigDiffReports(){ ## first result name, second result name -- the lines of the second report's view that the first lacks, and the lines gone, as a failure names them
	rigReportOf "$1" > "$rigTmp/$1.report" ; rigReportOf "$2" > "$rigTmp/$2.report"
	rigViewOfReport "$rigTmp/$1.report" > "$rigTmp/$1.view" ; rigViewOfReport "$rigTmp/$2.report" > "$rigTmp/$2.view"
	printf '        lines of the view: %s before, %s after\n' "$( wc -l < "$rigTmp/$1.view" | LC_ALL=C tr -d ' ' )" "$( wc -l < "$rigTmp/$2.view" | LC_ALL=C tr -d ' ' )"
	LC_ALL=C grep -v -x -F -f "$rigTmp/$1.view" "$rigTmp/$2.view" | sed -n 1,8p | LC_ALL=C cut -c1-200 | sed 's/^/        new line: /'
	LC_ALL=C grep -v -x -F -f "$rigTmp/$2.view" "$rigTmp/$1.view" | sed -n 1,8p | LC_ALL=C cut -c1-200 | sed 's/^/        gone line: /'
}

echo "-- 1. the first wait reads the report --"
rigWait w1
rigAssert "RECEIVED, with no ready handback" "$( rigResult w1 ):$( rigHolds w1 '# ready: 0' )" "RECEIVED:yes"
echo "-- 2. nothing changed: TIMEOUT --"
rigWait w2
rigAssert "the second read finds the report as it was" "$( rigResult w2 )" "TIMEOUT"
## A failure of this row names what made the two reports differ.
[ "$( rigResult w2 )" = TIMEOUT ] || rigDiffReports w1 w2
echo "-- 3. a handback addressed to the duty appears --"
rigReview dispatch-rig-ready magic-coordinator.work-duty.routine
rigWait w3
rigAssert "RECEIVED, with the item listed and one ready" "$( rigResult w3 ):$( rigHolds w3 'dispatch-rig-ready' ):$( rigHolds w3 '# ready: 1' )" "RECEIVED:yes:yes"
echo "-- 4. not taken: the next wait returns at once --"
rigWait w4
rigAssert "RECEIVED again, with the same item" "$( rigResult w4 ):$( rigHolds w4 'dispatch-rig-ready' )" "RECEIVED:yes"
echo "-- 5. another member's handback is no input of this duty --"
rigReview dispatch-rig-other keeper-other.work-duty.routine
rigWait w5
rigAssert "the section lists this duty's item and not the other's, with one ready" "$( rigSection w5 | grep -c 'dispatch-rig-ready' || : ):$( rigSection w5 | grep -c 'dispatch-rig-other' || : ):$( rigSection w5 | grep -c '# ready: 1' || : )" "1:0:1"
echo "-- 6. taken: the report changes once, then the wait idles --"
rm -f "$rigData/board/review/dispatch-rig-ready.md"
rigWait w6
rigAssert "RECEIVED once, with nothing ready" "$( rigResult w6 ):$( rigHolds w6 '# ready: 0' )" "RECEIVED:yes"
rigWait w7
rigAssert "and the wait after it idles" "$( rigResult w7 )" "TIMEOUT"

rigInquirySection(){ ## result name -- the lines of the report's `Inquiries standing in the inbox` section
	awk '/^## Inquiries standing in the inbox/ { onFlag = 1 ; next ; } onFlag && /^## / { exit ; } onFlag { print ; }' "$rigTmp/$1.out"
}
rigIncoming="$rigData/inboxes/magic-coordinator/incoming"
rigInboxReady "$rigData" magic-coordinator
rigDoc(){ ## file name, type -- one document in the coordinator's incoming/
	printf -- '---\ntype: %s\nfrom: keeper-rig\ndate: 2026-10-18 09:00 +0000\n---\n\n# Rig document %s\n' "$2" "$1" > "$rigIncoming/$1"
}
echo "-- 7. an inquiry standing in the inbox is ready input, a note or a reflection alone is not --"
rigAssert "the report of step 6 says none stand, in the section of the inquiries" "$( rigInquirySection w6 | grep -c '^# ready: 0$' || : )" "1"
rigDoc note-20261018T0900Z-rig.md note
rigWait w9
rigAssert "a note alone: the wait idles" "$( rigResult w9 )" "TIMEOUT"
rigDoc reflection-20261018T0900Z-rig.md reflection
rigWait w10
rigAssert "a reflection beside the note: the wait idles" "$( rigResult w10 )" "TIMEOUT"
rigDoc inquiry-20261018T0900Z-rig.md inquiry
rigWait w11
rigAssert "an inquiry: RECEIVED, one stands" "$( rigResult w11 ):$( rigInquirySection w11 | grep -c '^# ready: 1$' || : )" "RECEIVED:1"
rigWait w12
rigAssert "not taken: RECEIVED again at once, one stands" "$( rigResult w12 ):$( rigInquirySection w12 | grep -c '^# ready: 1$' || : )" "RECEIVED:1"
rigWait w13
rigAssert "and a third time" "$( rigResult w13 )" "RECEIVED"
rigAssert "the handbacks section still holds no inquiry, and its own count is as it was" "$( rigSection w13 | grep -c 'inquiry' || : ):$( rigSection w13 | grep -c '^# ready: 0$' || : )" "0:1"
mv "$rigIncoming/inquiry-20261018T0900Z-rig.md" "$rigData/inboxes/magic-coordinator/processed/inquiry-20261018T0900Z-rig.md"
rigWait w14
rigAssert "marked processed: the report changes once, with none standing" "$( rigResult w14 ):$( rigInquirySection w14 | grep -c '^# ready: 0$' || : )" "RECEIVED:1"
rigWait w15
rigAssert "and the wait after it idles, the note and the reflection still in the inbox" "$( rigResult w15 )" "TIMEOUT"
echo "-- 8. the render of the spawned sessions that a scan prints is kept for each question it answers --"
## The scan prints the table of spawned sessions from a copy kept for the question (AgentsToolsRegistryRenderSpawnedSessionsKept). The pass of the housekeeping asks the
## render in its live form, by the fifth argument, and a copy of that form is never kept in the file of the agents view: a scan whose table came and went would be a different
## report at the next look, and a wait on it would return on lines it had only lost. The order is fixed here, not left to the hour the housekeeping runs at: the copy of the
## agents view goes stale, the live form is asked, its refresh is waited for, and the agents view is asked again.
rigRenderCall(){ ## function, arguments -- one call of the render, as a pass of the tooling makes it, in the rig's own workspace
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigWs/source" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" ; "$@"' rig-render "$@" ) 2> /dev/null < /dev/null
}
rm -f "$rigWs/.local/agents"/spawned-sessions.render.agents.* 2> /dev/null
rigRenderCall AgentsToolsRegistryRenderSpawnedSessions agents > /dev/null
rigKeptFirst="$( rigRenderCall AgentsToolsRegistryRenderSpawnedSessionsKept agents 1 )"
sleep 2
rigRenderCall AgentsToolsRegistryRenderSpawnedSessionsKept agents 1 "" "" live > /dev/null
rigTries=0
while [ -n "$( find "$rigWs/.local/agents" -maxdepth 1 -name 'spawned-sessions.render.??????' 2> /dev/null | sed -n 1p )" ] && [ "$rigTries" -lt 60 ] ; do sleep 0.5 ; rigTries=$(( rigTries + 1 )) ; done
sleep 1
rigKeptSecond="$( rigRenderCall AgentsToolsRegistryRenderSpawnedSessionsKept agents 600 )"
rigAssert "control: the agents view prints the table of spawned sessions" "$( printf '%s\n' "$rigKeptFirst" | grep -c '^columns: ' || : )" 1
rigAssert "the live form asked in between leaves the copy of the agents view as it was" "$( [ "$rigKeptFirst" = "$rigKeptSecond" ] && printf same || printf differs ):$( printf '%s\n' "$rigKeptSecond" | grep -c '^columns: ' || : )" "same:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ DUTY HANDBACK READY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'DUTY_HANDBACK_READY: OK (%d assertions, offline)\n' "$rigPassCount"
