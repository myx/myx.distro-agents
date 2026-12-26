#!/usr/bin/env bash
## Behavioural check on what reaches magic-coordinator after a question stopped needing an answer. A question the tooling opened by its own
## operation is withdrawn, closed with an answer, or withdrawn and left to age, and the late-reply pass (--intern-op-pending-reply-late) reads its thread
## from the kept rows the close wrote. Rows:
##   1. the withdrawn note says nothing waits on an answer, and that an answer or a criticism is still welcome.
##   2. a reply in a withdrawn question's thread, and one in a closed question's thread, each arrive as one inquiry (it wakes the duty) in the coordinator's inbox naming the question,
##      its item and the run that asked; the answer that closed the second one is no late reply.
##   3. a pass before any reply delivers nothing; a second pass over the same replies delivers nothing, and it did read the threads again.
##   4. a withdrawn question past the kept window is not looked at: its thread is not read and its row is gone.
##   5. no Wait round or harness file names the late-reply pass or its rows, and its only glob is its own rows folder.
## Red: on a tree without the pass, rows 2 to 4 fail on an invalid operation and row 1 on the old note text.
## Offline: the fake curl opens no socket, and the rig is a folder of the workspace scratch.
## Guards: sh-lib/questions/AgentsTools.InternOpPendingReplyLate.exec.include, sh-lib/questions/AgentsTools.InternOpPendingReplyClose.exec.include
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTest="$rigPackage/sh-test"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="magic-tester"
rigSid="rig-late-acting"
rigChannel="CRIG00001"
rigItem="task-20261202T0000Z-rig-late"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigTest/check-fixtures/harness-ask-forms.curl.stub.sh" ] || rigRefuse "the fake curl fixture is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPendingReplyLateCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap '[ -n "${RIG_KEEP:-}" ] || rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigSkills="$rigTmp/skills" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/pending" "$rigTmp/bin" "$rigData" || rigRefuse "could not create the rig"
## The members these calls name, in a skillset root of the rig's own.
for rigNeed in "$rigMember" magic-coordinator magic-team ; do
	mkdir -p "$rigSkills/$rigNeed" || rigRefuse "could not create the rig's member directory $rigNeed"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigNeed/$rigNeed.basic.md"
done
printf 'SLACK_CHANNEL_MAGIC_TEAM=%s\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' "$rigChannel" > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigWs/.local/.agents/$rigMember.agent.env"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

cp "$rigTest/check-fixtures/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" ; export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"
RIG_CURL_LOG="$rigTmp/curl.log" ; export RIG_CURL_LOG ; : > "$RIG_CURL_LOG"
RIG_SCENARIO="$rigTmp/scenario" ; export RIG_SCENARIO ; mkdir -p "$RIG_SCENARIO"
mkdir -p "$rigWs/.local/agents/sessions/$rigSid" || rigRefuse "could not create the rig's session store"

rigEnv(){ ## command... -- the rig's workspace, as the acting member of its own session
	( cd "$rigWs" && env -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD \
		-u CLAUDE_CODE_SESSION_ID -u harnessSessionId -u harnessAgent -u MDAT_TEAM_MEMBER \
		-u ANTHROPIC_API_KEY -u OPENAI_API_KEY -u MDAT_COMMS_READER -u MDAT_COLLECT_THREAD \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="$rigSid" MDAT_WORKSPACE_MODE="$MDAT_WORKSPACE_MODE" \
		MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_SCHEDULE_THREAD=off MDAT_WAIT_REMIND=off \
		RIG_SCENARIO="$RIG_SCENARIO" RIG_CURL_LOG="$RIG_CURL_LOG" "$@" )
}
rigLoop(){ ## command... -- the same workspace as the main loop runs the pass: no acting member, no model, no reader of its own
	( cd "$rigWs" && env -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD \
		-u CLAUDE_CODE_SESSION_ID -u harnessSessionId -u harnessAgent -u MDAT_TEAM_MEMBER \
		-u ANTHROPIC_API_KEY -u OPENAI_API_KEY \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDAT_WORKSPACE_MODE="$MDAT_WORKSPACE_MODE" MDAT_COLLECT_THREAD=off MDAT_COMMS_READER=off MDAT_WAIT_REMIND=off \
		MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_SCHEDULE_THREAD=off MDAT_PENDING_LATE_EVERY_MINUTES=0 MDAT_PENDING_LATE_BACKOFF=0 \
		RIG_SCENARIO="$RIG_SCENARIO" RIG_CURL_LOG="$RIG_CURL_LOG" "$@" )
}
rigPass(){ ## output name, extra environment word -- one late-reply pass, its output kept
	## Passes run seconds apart here and in use a quarter of an hour apart, past any kept copy of a thread, so none is kept between them.
	rm -rf -- "${rigWs:?}/.local/cache/comms"
	rigLoop env "${2:-RIG_NOTHING=1}" bash "$rigTool" --intern-op-pending-reply-late --context rig > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" || :
}
rigField(){ ## id, field -- the record's own header value, wherever the record lives
	local fieldFile="$rigWs/.local/agents/pending/$1.md"
	[ -f "$fieldFile" ] || fieldFile="$rigWs/.local/agents/pending/closed/$1.md"
	LC_ALL=C awk -F': ' -v wantField="$2" '$1 == wantField { print substr( $0, length( wantField ) + 3 ) ; exit ; }' "$fieldFile" 2> /dev/null
}
rigNotes(){ ## fixed text -- how many notes in the coordinator's inbox hold it ('' counts them all)
	local noteFile noteCount=0
	for noteFile in "$rigData/inboxes/magic-coordinator/incoming/"inquiry-*-late-*.md ; do
		[ -f "$noteFile" ] || continue
		[ -z "$1" ] || grep -q -F -- "$1" "$noteFile" || continue
		noteCount=$(( noteCount + 1 ))
	done
	printf '%s' "$noteCount"
}
rigReads(){ ## -- how many thread reads the fake Slack has served
	awk '$0 == "conversations.replies" { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG"
}
rigPostHolding(){ ## fixed text -- how many posted bodies hold it
	local postFile postCount=0
	for postFile in "$RIG_SCENARIO"/post.* ; do
		[ -f "$postFile" ] || continue
		! grep -q -F -- "$1" "$postFile" || postCount=$(( postCount + 1 ))
	done
	printf '%s' "$postCount"
}
rigThread(){ ## root ts, later messages -- one thread: the asker's opener, then those messages
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"opener"}%s],"has_more":false}\n' "$1" "$2" > "$RIG_SCENARIO/replies.$1.json"
}
rigAsk(){ ## root ts, question ts, extra open arguments... -- the id of a question opened by the store's own operation
	local askRoot="$1" askTs="$2"
	shift 2
	printf '# Ask\n\nMay I keep the late reports?\n' | rigEnv bash "$rigTool" --intern-op-pending-reply-open "$rigMember" --to "$rigChannel" \
		--kind question --channel "$rigChannel" --question-ts "$askTs" --thread-ts "$askRoot" \
		--addressees URIGOWNER --asking-accounts ' URIGSELF1 ' "$@" 2> "$rigTmp/open.err"
}

echo "-- the item the questions belong to, written by the board's own writer --"
rigOwnerBoardWrite running "$rigItem.md" -- '---\ntype: task\nowner: rig\n---\n\nrig item\n' || rigRefuse "the board item could not be written"

echo "-- a question asked inside its thread, then withdrawn: its note says nothing waits, and an answer is welcome --"
rigRootFirst="1700000100.000100" rigAskFirst="1700000100.000200"
rigThread "$rigRootFirst" ',{"ts":"1700000100.000200","user":"URIGSELF1","text":"RIG-ASK-A","thread_ts":"1700000100.000100"}'
rigIdFirst="$( rigAsk "$rigRootFirst" "$rigAskFirst" --item "$rigItem" --session-id rig-asker-run )"
[ -n "$rigIdFirst" ] && [ -f "$rigWs/.local/agents/pending/$rigIdFirst.md" ] || rigRefuse "the first question was not opened: $( head -2 "$rigTmp/open.err" )"
rigEnv bash "$rigTool" --settle-pending-reply --team-member "$rigMember" "$rigIdFirst" --reason "the rig went on by itself" --withdraw < /dev/null > "$rigTmp/withdraw.out" 2> "$rigTmp/withdraw.err" || :
rigAssert "the question is withdrawn" "$( rigField "$rigIdFirst" status )" withdrawn
rigAssert "the note in its thread says nothing waits on an answer" "$( rigPostHolding 'nothing waits on one' )" 1
rigAssert "and that an answer or a criticism is still welcome and will be read" "$( rigPostHolding 'An answer or a criticism is still welcome here, and it will be read.' )" 1

echo "-- a question closed with an answer, as the asker's own wait closes it --"
rigRootSecond="1700000300.000100"
rigThread "$rigRootSecond" ',{"ts":"1700000300.000200","user":"URIGOWNER","text":"yes, keep them","thread_ts":"1700000300.000100"}'
rigIdSecond="$( rigAsk "$rigRootSecond" "$rigRootSecond" --item "$rigItem" --session-id rig-asker-run )"
[ -n "$rigIdSecond" ] && [ -f "$rigWs/.local/agents/pending/$rigIdSecond.md" ] || rigRefuse "the second question was not opened: $( head -2 "$rigTmp/open.err" )"
rigEnv bash "$rigTool" --intern-op-pending-reply-close "$rigIdSecond" --if-open --status reply-received --verdict "yes, keep them" --answered-by URIGOWNER --answer-ts 1700000300.000200 --context rig \
	< /dev/null > "$rigTmp/close.out" 2> "$rigTmp/close.err" || :
rigAssert "the question is closed with the answer" "$( rigField "$rigIdSecond" status ):$( rigField "$rigIdSecond" verdict )" "reply-received:yes, keep them"
rigAssert "the close kept one row for each closed question" "$( [ -f "$rigWs/.local/agents/pending-late/$rigIdFirst" ] && [ -f "$rigWs/.local/agents/pending-late/$rigIdSecond" ] && printf yes || printf no )" yes

echo "-- a pass before any reply delivers nothing --"
rigReadsBefore="$( rigReads )"
rigPass pass0
rigAssert "it read both threads and delivered nothing" "$( tail -1 "$rigTmp/pass0.out" ):$(( $( rigReads ) - rigReadsBefore ))" "LATE: read=2 delivered=0 unreadable=0 dropped=0:2"
rigAssert "the coordinator's inbox holds no note" "$( rigNotes '' )" 0

echo "-- a late reply in each thread reaches the coordinator --"
rigThread "$rigRootFirst" ',{"ts":"1700000100.000200","user":"URIGSELF1","text":"RIG-ASK-A","thread_ts":"1700000100.000100"},{"ts":"1700000100.000900","user":"URIGOWNER","text":"RIG-LATE-WORD-A, I would still say yes","thread_ts":"1700000100.000100"}'
rigThread "$rigRootSecond" ',{"ts":"1700000300.000200","user":"URIGOWNER","text":"yes, keep them","thread_ts":"1700000300.000100"},{"ts":"1700000300.000400","user":"URIGOWNER","text":"RIG-LATE-WORD-B, on second thought no","thread_ts":"1700000300.000100"}'
rigPass pass1
rigAssert "the pass delivered one note for each" "$( tail -1 "$rigTmp/pass1.out" )" "LATE: read=2 delivered=2 unreadable=0 dropped=0"
rigAssert "two notes stand in the coordinator's inbox" "$( rigNotes '' )" 2
rigAssert "the withdrawn question's note names the question, its item, the run that asked and the words" \
	"$( rigNotes "$rigIdFirst" ):$( rigNotes "$rigItem" ):$( rigNotes 'rig-asker-run' ):$( rigNotes 'RIG-LATE-WORD-A' )" "1:2:2:1"
rigAssert "the closed question's note names its question and the words, and not the answer that closed it" \
	"$( rigNotes "$rigIdSecond" ):$( rigNotes 'RIG-LATE-WORD-B' ):$( rigNotes 'yes, keep them' )" "1:1:0"
rigAssert "the withdrawn question's note says how it closed" "$( rigNotes 'withdrawn by magic-tester (the rig went on by itself)' )" 1
rigAssert "the late reply is kept on the withdrawn question's record" \
	"$( grep -c -F -- '- 1700000100.000900 URIGOWNER: RIG-LATE-WORD-A' "$rigWs/.local/agents/pending/closed/$rigIdFirst.md" )" 1

echo "-- the same replies are not delivered twice --"
rigReadsBefore="$( rigReads )"
rigPass pass2
rigAssert "a second pass read both threads again and delivered nothing" "$( tail -1 "$rigTmp/pass2.out" ):$(( $( rigReads ) - rigReadsBefore ))" "LATE: read=2 delivered=0 unreadable=0 dropped=0:2"
rigAssert "the coordinator's inbox still holds two notes" "$( rigNotes '' )" 2

echo "-- a withdrawn question past the kept window is not looked at --"
rigRootThird="1700000500.000100" rigAskThird="1700000500.000200"
rigThread "$rigRootThird" ',{"ts":"1700000500.000200","user":"URIGSELF1","text":"RIG-ASK-C","thread_ts":"1700000500.000100"}'
rigIdThird="$( rigAsk "$rigRootThird" "$rigAskThird" --item "$rigItem" --session-id rig-asker-run )"
[ -n "$rigIdThird" ] && [ -f "$rigWs/.local/agents/pending/$rigIdThird.md" ] || rigRefuse "the third question was not opened: $( head -2 "$rigTmp/open.err" )"
rigEnv bash "$rigTool" --settle-pending-reply --team-member "$rigMember" "$rigIdThird" --reason "the rig went on by itself" --withdraw < /dev/null > "$rigTmp/withdrawC.out" 2> "$rigTmp/withdrawC.err" || :
rigThread "$rigRootThird" ',{"ts":"1700000500.000200","user":"URIGSELF1","text":"RIG-ASK-C","thread_ts":"1700000500.000100"},{"ts":"1700000500.000900","user":"URIGOWNER","text":"RIG-LATE-WORD-C","thread_ts":"1700000500.000100"}'
sleep 2
rigReadsBefore="$( rigReads )"
rigPass pass3 MDAT_PENDING_LATE_DAYS=0
rigAssert "the pass read no thread, and dropped every row past the window" "$( tail -1 "$rigTmp/pass3.out" ):$(( $( rigReads ) - rigReadsBefore ))" "LATE: read=0 delivered=0 unreadable=0 dropped=3:0"
rigAssert "no note names the old question's reply" "$( rigNotes 'RIG-LATE-WORD-C' )" 0
rigAssert "the rows are gone" "$( find "$rigWs/.local/agents/pending-late" -type f | awk 'END { print NR + 0 ; }' )" 0

echo "-- no Wait round and no harness file names the pass or its rows --"
rigAssert "none of the Wait or harness files names it" "$( grep -l -E 'pending-late|pending-reply-late|PendingReplyLate' "$rigPackage"/sh-lib/wait/* "$rigPackage"/sh-lib/harness/* 2> /dev/null | awk 'END { print NR + 0 ; }' )" 0
rigAssert "the control: the main loop does name the pass" "$( grep -c -F -- '--intern-op-pending-reply-late' "$rigPackage/sh-lib/magic/AgentsTools.InternMainLoop.exec.include" )" 1
rigAssert "the pass globs its own rows folder and no store of records" \
	"$( LC_ALL=C grep -v '^[[:space:]]*#' "$rigPackage/sh-lib/questions/AgentsTools.InternOpPendingReplyLate.exec.include" | grep -c -E '/(pending|pending/closed)"?/\*' || : )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	printf '⛔ PENDING REPLY LATE CHECK FAILED: %s of %s assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'PENDING_REPLY_LATE: OK (%s assertions, offline, rig tree only)\n' "$rigPassCount"
