#!/usr/bin/env bash
## Behavioural check that a subagent never sees or is bound by its parent session's CheckList: a call carrying `caller_agent_id`, the id the
## client hook adds for a call made inside a subagent, uses the list of that agent alone. Through the real PostHandback and CheckList tools,
## a Slack-shaped fake curl that opens no socket, and the lists the CheckList tool keeps. Held:
##   1. the parent with two pending items and no declared count is refused (control: the check can fail)
##   2. a subagent with none declared is accepted and nothing is sent: the answer says NOT SENT and carries the report, no item of the parent in it
##   3. a subagent with a pending item of its own is refused naming that item and not the parent's
##   4. the same subagent declaring 1 is accepted, and its answer carries its own item alone
##   5. a subagent handback leaves no mark, no post, no inbox item and no NEXT line
##   6. a subagent's CheckList write lands in its own list, and reads back as that list alone
##   7. an id that is no bare name is an ERROR, and nothing is posted
##   8. a subagent ReportFindings is not sent either
##   9. a subagent reads another participant's list, not an empty one of its own folder
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigMember="rig-helper"
rigCurrent="CSESS001:1700000002.000202"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessHandbackSubagentListCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/skills"
mkdir -p "$rigTmp/skills/$rigMember"
printf '%s\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:/usr/bin:/bin"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigScenarioDir="" rigList="" rigSubDir="" rigSubList=""
rigScene(){ ## scenario directory name
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/.local/agents/spawned/child-folder" "$rigScenarioDir/data"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
	printf -- '---\nspawn-id: rig-child-id\nparent-spawn-id: none\nsession-thread: %s\nowner: %s\nreports-to: magic-coordinator\n---\n' "$rigCurrent" "$rigMember" \
		> "$rigScenarioDir/ws/.local/agents/spawned/child-folder/rig-child-id.spawn.md"
	rigList="$rigScenarioDir/ws/.local/agents/spawned/child-folder/$rigMember.checklist.md"
	rigSubDir="$rigScenarioDir/ws/.local/agents/spawned/child-folder/subagents/agent-sub1"
	rigSubList="$rigSubDir/$rigMember.checklist.md"
}
rigCall(){ ## tool name, the call's JSON object fields, each leading with its own comma
	( cd "$rigScenarioDir/ws" && printf '{"description":"rig call"%s}' "${2:-}" | \
		env -u MDAT_DATA_ROOT -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_CALLER_AGENT_ID \
		RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigScenarioDir/data" \
		MDAT_SESSION_THREAD="$rigCurrent" MDAT_SPAWN_SESSION_ID=rig-child-id MDAT_SPAWN_AGENT="$rigMember" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_CALLER_WAITS=true \
		bash "$rigHarness" --intern-tool "$1" > "$rigScenarioDir/tool.out" 2> "$rigScenarioDir/tool.err" )
}
rigPosts(){ ls "$rigScenarioDir"/post.* 2> /dev/null | awk 'END { print NR + 0 ; }' ; }
rigPostText(){ ## post number
	[ -f "$rigScenarioDir/post.${1:-1}" ] || return 0
	LC_ALL=C awk -v jsonPath=text -v optionalFlag=1 -f "$rigHere/harness/AgentsHarnessJsonField.awk" < "$rigScenarioDir/post.${1:-1}" 2> /dev/null
}
rigParentItems='- [ ] Fix the index
- [ ] Run the suite'

echo "-- 1. the parent with two pending and no declared count is refused --"
rigScene control
printf '%s\n' "$rigParentItems" > "$rigList"
rigCall PostHandback ',"outcome":"the work is done"'
rigAssert "the control is refused" "$( sed -n '1s/:.*//p' "$rigScenarioDir/tool.out" )" "REFUSED"

echo "-- 2. a subagent with none declared is accepted, and lists none of the parent's --"
rigScene sub-clean
printf '%s\n' "$rigParentItems" > "$rigList"
rigCall PostHandback ',"outcome":"the work is done","caller_agent_id":"agent-sub1"'
rigAssert "it is not refused" "$( grep -c '^REFUSED: ' "$rigScenarioDir/tool.out" )" "0"
rigAssert "nothing is posted" "$( rigPosts )" "0"
rigAssert "the answer says it was not sent, by design" "$( grep -c '^NOT SENT by design: you are a subagent' "$rigScenarioDir/tool.out" )" "1"
rigAssert "it carries the report" "$( grep -c 'the work is done' "$rigScenarioDir/tool.out" )" "1"
rigAssert "it lists none of the parent's items, nor a still-open block" "$( grep -c -e 'Fix the index' -e 'Run the suite' -e 'Still open in this session' "$rigScenarioDir/tool.out" )" "0"
rigAssert "the parent's list is as it was" "$( cat "$rigList" )" "$rigParentItems"

echo "-- 3. a subagent with a pending item of its own is refused naming that item --"
rigScene sub-own
printf '%s\n' "$rigParentItems" > "$rigList"
mkdir -p "$rigSubDir" ; printf -- '- [ ] Check the log\n' > "$rigSubList"
rigCall PostHandback ',"outcome":"the work is done","caller_agent_id":"agent-sub1"'
rigAssert "the first line says 1 pending, 0 declared" "$( sed -n '1p' "$rigScenarioDir/tool.out" | grep -cF 'REFUSED: the CheckList holds 1 pending item(s), and this call declares 0.' )" "1"
rigAssert "it names its own item" "$( grep -c '^- \[ \] Check the log$' "$rigScenarioDir/tool.out" )" "1"
rigAssert "it names none of the parent's" "$( grep -c -e 'Fix the index' -e 'Run the suite' "$rigScenarioDir/tool.out" )" "0"
rigAssert "and nothing was posted" "$( rigPosts )" "0"

echo "-- 4. the same subagent declaring 1 is accepted, carrying its own item alone --"
rigCall PostHandback ',"outcome":"the work is done","caller_agent_id":"agent-sub1","checklist_pending_count":1'
rigAssert "nothing is posted" "$( rigPosts )" "0"
rigAssert "the answer carries its own item" "$( grep -c '^- \[ \] Check the log$' "$rigScenarioDir/tool.out" )" "1"
rigAssert "and none of the parent's" "$( grep -c -e 'Fix the index' -e 'Run the suite' "$rigScenarioDir/tool.out" )" "0"

echo "-- 5. a subagent handback leaves nothing behind --"
rigScene sub-mark
printf '%s\n' "$rigParentItems" > "$rigList"
rigCall PostHandback ',"outcome":"the work is done","caller_agent_id":"agent-sub1"'
rigAssert "no handback mark anywhere" "$( find "$rigScenarioDir" -name 'handback.given' | grep -c . )" "0"
rigAssert "no inbox item" "$( find "$rigScenarioDir" -name 'inquiry-*' | grep -c . )" "0"
rigAssert "no NEXT line" "$( grep -c '^NEXT:' "$rigScenarioDir/tool.out" )" "0"

echo "-- 6. a subagent's CheckList write lands in its own list --"
rigScene sub-write
printf '%s\n' "$rigParentItems" > "$rigList"
rigCall CheckList ',"caller_agent_id":"agent-sub1","todos":[{"content":"Check the log","status":"pending","activeForm":"Checking the log"}]'
rigAssert "the subagent's list holds its item" "$( grep -c 'Check the log' "$rigSubList" 2> /dev/null )" "1"
rigAssert "the parent's list is as it was" "$( cat "$rigList" )" "$rigParentItems"
rigCall CheckList ',"caller_agent_id":"agent-sub1"'
rigAssert "the subagent reads its own list back" "$( grep -c 'Check the log' "$rigScenarioDir/tool.out" )" "1"
rigAssert "and none of the parent's" "$( grep -c -e 'Fix the index' -e 'Run the suite' "$rigScenarioDir/tool.out" )" "0"

echo "-- 7. an id that is no bare name is an ERROR, and nothing is posted --"
rigScene sub-bad-id
printf '%s\n' "$rigParentItems" > "$rigList"
rigCall PostHandback ',"outcome":"the work is done","caller_agent_id":"../x"'
rigAssert "the call is an ERROR" "$( sed -n '1s/:.*//p' "$rigScenarioDir/tool.out" )" "ERROR"
rigAssert "and nothing was posted" "$( rigPosts )" "0"

echo "-- 8. a subagent ReportFindings is not sent --"
rigScene sub-findings
rigCall ReportFindings ',"subject":"rig subject","findings":"rig finding one","caller_agent_id":"agent-sub1"'
rigAssert "nothing is posted" "$( rigPosts )" "0"
rigAssert "the answer says so and carries the finding" "$( grep -c -e '^NOT SENT by design' -e 'rig finding one' "$rigScenarioDir/tool.out" )" "2"

echo "-- 9. a subagent reads another participant's list --"
rigScene sub-reads
printf '%s\n' "$rigParentItems" > "$rigList"
printf -- '- [ ] Another member item\n' > "${rigList%/*}/other-member.checklist.md"
rigCall CheckList ',"caller_agent_id":"agent-sub1","member":"other-member"'
rigAssert "it reads that participant's item" "$( grep -c 'Another member item' "$rigScenarioDir/tool.out" )" "1"
rigCall CheckList ',"caller_agent_id":"agent-sub1","member":"*"'
rigAssert "and finds it in the read of every participant, its own list empty" "$( grep -c -e 'Another member item' "$rigScenarioDir/tool.out" ):$( grep -c 'Fix the index' "$rigScenarioDir/tool.out" )" "1:0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS HANDBACK SUBAGENT LIST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_HANDBACK_SUBAGENT_LIST: OK (%d assertions, offline)\n' "$rigPassCount"
