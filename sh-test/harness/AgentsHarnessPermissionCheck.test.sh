#!/usr/bin/env bash
## Behavioural check on a permission escalation answered through the team operation: it goes to the
## member that holds a standing permission for the refused call and runs in the session, and that holder
## answers, forwards it to the human-owner, or its allow goes up where it no longer holds the call; the
## coordinator holds no write and grants none. Also the native PermissionRequest hook. Run through
## --intern-tool, the path the myx.distro MCP stub uses. Offline: a Slack-shaped fake curl is first on PATH,
## a ps that lists the rig's own runs only is beside it, and every scenario runs in its own workspace under
## this check's temp tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigMember="magic-tester"
## The member the rig's registry gives the workspace by a standing row: the one that grants a refused call
## there (--intern-op-permission-grant-open), and the holder an escalation goes to. The coordinator holds no
## write and grants none.
rigGranter="magic-devops"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}

[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to record under"

. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessPermissionCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT

mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/harness-ask-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
## THE RIG'S OWN PROCESS LIST. A spawn is found running by a process list read from the host
## (ps -A). A rig that read the real one would take whatever command line of this host holds
## one of its ids for a run of its own, and another copy of this check for its own. So the ps
## first on PATH answers the whole-host listing from the rig's own list, beside it, one
## `<pid> <command line>` line a process, and hands every other call to the real ps.
mkdir -p "$rigTmp/bin"
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
cat > "$rigTmp/bin/ps" <<'RIGPS'
#!/bin/sh
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "${0%/*}/../ps.list" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "${0%/*}/../ps.list" 2> /dev/null ;;
		esac
		exit 0
	;;
esac
exec "${0%/*}/ps.real" "$@"
RIGPS
chmod +x "$rigTmp/bin/ps"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH, so this check would read the host's process list"
## A served call is measured by its result: on a loaded machine it must not outlast its tool's window, or
## be cut short by a message waiting in the session chat, and come back as a task handle instead.
MDAT_TOOL_TASK_SECONDS=900
MDAT_TOOL_TASK_NO_MESSAGE=yes
export MDAT_TOOL_TASK_SECONDS MDAT_TOOL_TASK_NO_MESSAGE

rigPassCount=0
rigFailCount=0
rigScenarioCount=0
rigScenarioPass=0
rigScenarioFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigScenarioPass=$(( rigScenarioPass + 1 ))
	else
		rigScenarioFail=$(( rigScenarioFail + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}

rigVerdict(){ ## scenario title
	local verdictMark=PASS
	[ "$rigScenarioFail" = 0 ] || verdictMark=FAIL
	printf '  %s  %s -- %d of %d assertions\n' "$verdictMark" "$1" "$rigScenarioPass" "$(( rigScenarioPass + rigScenarioFail ))"
	rigPassCount=$(( rigPassCount + rigScenarioPass ))
	rigFailCount=$(( rigFailCount + rigScenarioFail ))
	rigScenarioCount=$(( rigScenarioCount + 1 ))
	rigScenarioPass=0
	rigScenarioFail=0
}

rigHolds(){ ## file, text
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	case "$( cat "$1" )" in
		*"$2"*) printf 'yes' ;;
		*)      printf 'no' ;;
	esac
}

rigFirstLine(){ ## file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk 'NR == 1 { firstLine = $0 ; } END { if ( NR == 0 ) { firstLine = "empty-output" ; } print firstLine ; }' "$1"
}

rigCalls(){ ## method
	LC_ALL=C awk -v wantMethod="$1" '$0 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG" 2>/dev/null || printf 'no-such-log'
}

## The refusal id the tool result carries, or none.
rigRefusalId(){
	LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" | head -1
}

## One field of one refusal record, or a value saying there is no record.
rigRecordField(){ ## refusal id, field
	local recordFile="$rigScenarioDir/ws/.local/agents/sessions/rig-session/$1.md"
	[ -n "$1" ] && [ -f "$recordFile" ] || { printf 'no-record' ; return 0 ; }
	LC_ALL=C awk -F': ' -v wantField="$2" '$1 == wantField { print substr( $0, length( wantField ) + 3 ) ; exit ; }' "$recordFile"
}

rigRecordCount(){
	local recordCount=0 recordFile
	for recordFile in "$rigScenarioDir/ws/.local/agents/sessions"/*/refusal-*.md ; do
		[ -f "$recordFile" ] || continue
		recordCount=$(( recordCount + 1 ))
	done
	printf '%s' "$recordCount"
}

rigScenarioDir=""
RIG_DATA_ROOT=""
rigStart(){ ## scenario directory name, event-track configured (yes|no)
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/IN" "$rigScenarioDir/ws/OUT" "$rigScenarioDir/home"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	[ "$2" != "yes" ] || printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	## The answering URIGOWNER is the human-owner's account. The rig workspace is held by one standing
	## row, the granter's: the coordinator holds no write and grants none.
	printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigScenarioDir/ws/.local/agents"
	printf '%s:ws:workspace:Edit(/%s/**)\n' "$rigGranter" "$rigScenarioDir/ws" > "$rigScenarioDir/ws/.local/agents/permissions.registry"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
	## THE SCENARIO'S OWN HOME. The tooling reads the machine-wide grant pointers, the member index and the member homes from
	## $HOME/.agents/magic-team, which would bring the rows of every other workspace of the machine into the rig. So every
	## scenario runs under a HOME of its own, empty but for what the scenario makes in it.
	HOME="$rigScenarioDir/home"
	export HOME
}

## One served tool call with its session and launch values stated outright.
rigTool(){ ## session id (may be empty), tool, argument object
	( cd "$rigScenarioDir/ws" && printf '%s' "$3" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		${1:+MDAT_SPAWN_SESSION_ID="$1"} ${RIG_DATA_ROOT:+MDAT_DATA_ROOT="$RIG_DATA_ROOT"} RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT="$rigMember" \
		bash "$rigHarness" --intern-tool "$2" --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws/IN" ) \
		> "$rigScenarioDir/out" 2> "$rigScenarioDir/err"
}
## One grant through the tooling op, as the verdict path will call it.
rigGrant(){ ## granting member, session id, refusal id, kind
	( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT MMDAPP="$rigScenarioDir/ws" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-open "$1" \
		--session-id "$2" --refusal-id "$3" --kind "$4" ) > "$rigScenarioDir/grant.out" 2> "$rigScenarioDir/grant.err"
	LC_ALL=C sed -n 's/^\(GRANT: .*\)$/\1/p' "$rigScenarioDir/grant.out" | head -1
}
rigWriteCall(){ ## session id, path
	rigTool "$1" Write "{\"path\":\"$2\",\"content\":\"x\"}"
	rigFirstLine "$rigScenarioDir/out"
}
rigOkLine(){ ## path
	printf 'OK: wrote %s' "$1"
}

rigAskPid=""
rigAskFinish(){ ## guard seconds; prints yes when the ask ended on its own
	local finishLeft="$1"
	while kill -0 "$rigAskPid" 2>/dev/null && [ "$finishLeft" -gt 0 ] ; do sleep 1 ; finishLeft=$(( finishLeft - 1 )) ; done
	if kill -0 "$rigAskPid" 2>/dev/null ; then
		{ kill -TERM -- "-$rigAskPid" ; sleep 1 ; kill -KILL -- "-$rigAskPid" ; wait "$rigAskPid" ; } 2>/dev/null
		printf 'no'
		return 0
	fi
	wait "$rigAskPid" 2>/dev/null || :
	printf 'yes'
}

rigLineOf(){ ## prefix
	LC_ALL=C awk -v wantPrefix="$1" 'index( $0, wantPrefix ) == 1 { print ; found = 1 ; exit ; } END { if ( ! found ) { print "no-" wantPrefix "line" ; } ; }' "$rigScenarioDir/out"
}

## One team operation, run as a given member in the scenario workspace.
rigOp(){ ## operation and its arguments; the caller's session is RIG_OP_SESSION, or none, acting as RIG_OP_AGENT, or none
	( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT ${RIG_OP_SESSION:+MDAT_SPAWN_SESSION_ID="$RIG_OP_SESSION"} \
		${RIG_OP_AGENT:+MDAT_SPAWN_AGENT="$RIG_OP_AGENT"} MMDAPP="$rigScenarioDir/ws" RIG_SCENARIO="$rigScenarioDir" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ) > "$rigScenarioDir/op.out" 2> "$rigScenarioDir/op.err"
}
RIG_OP_SESSION="rig-coordinator-session"
## The one pending record of this scenario, once it exists.
rigPendingId(){
	local pendingFile
	for pendingFile in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
		[ -f "$pendingFile" ] || continue
		pendingFile="${pendingFile##*/}"
		printf '%s' "${pendingFile%.md}"
		return 0
	done
}
## A permission escalation addressed to a member with no Slack account, left waiting
## in the background; it can only end through the team operation.
rigAskPid=""
rigAskMember(){ ## session id, refusal id, addressee member
	rm -f "$rigScenarioDir/posts"
	set -m
	rigTool "$1" RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"$3\",\"refusal_id\":\"$2\",\"reason\":\"the task report goes there\",\"task_ref\":\"dispatch-rig\"}" &
	rigAskPid=$!
	set +m
	## A bound on a loaded machine, left the moment the record is there.
	local waitLeft=120
	while [ -z "$( rigPendingId )" ] && [ "$waitLeft" -gt 0 ] ; do sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
}
## The holder with a live run in the asking session: one spawn of rig-session it owns, written by the
## spawn store's own writer, and a line of the rig's process list that runs as that spawn's id. The route
## leaves a question with a member only where it holds the refused call and runs in the session.
rigHolderLive(){
	printf -- '---\nsession-id: rig-session\nspawn-id: rig-live-holder\nhost: %s\nowner: %s\nstatus: spawn-started\n---\n\n# Spawn session\n' \
		"$( hostname -s 2>/dev/null || echo unknown )" "$rigGranter" | rigOwnerWs="$rigScenarioDir/ws" rigOwnerSpawnPut rig-live-holder \
		|| rigRefuse "the holder's live spawn could not be written, so no question could stay with it"
	LC_ALL=C grep -q -F -e '--session-id rig-live-holder' "$rigTmp/ps.list" || printf '900002 rig-run --session-id rig-live-holder\n' >> "$rigTmp/ps.list"
}

## ---------------------------------------------------------------------------
## 17. SYNC: an escalation goes to the member that holds a standing permission for the call and runs in
##     the session. Asked of the coordinator, which holds no write, it goes to that holder. The call
##     waits until the holder answers through the team operation; that same session resumes and the
##     grant is used.
## ---------------------------------------------------------------------------
rigStart answer-by-holder no
rigHolderLive
rigTarget="$rigScenarioDir/ws/OUT/c.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdC="$( rigRefusalId )"
rigAskMember rig-session "$rigIdC" magic-coordinator
rigPending="$( rigPendingId )"
sleep 3
rigAssert "before the answer, the call has not returned"   "$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned )" waiting
rigAssert "and its record is open"                         "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" reply-pending
rigAssert "asked of the coordinator, it goes to the holder of the standing permission" "$( LC_ALL=C awk -F': ' '$1 == "address-to" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" "$rigGranter"
rigAssert "it names the member it asks among its addressees, by its member name" "$( LC_ALL=C awk -F': ' '$1 == "addressees" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" "$rigGranter"
rigOp --answer-escalation --team-member magic-developer "$rigPending" allow-once
rigAssert "a member it is not addressed to cannot answer"  "$( rigHolds "$rigScenarioDir/op.err" 'cannot answer it' )" yes
## The holder answers from its own session, with its own form.
RIG_OP_AGENT="$rigGranter" ; RIG_OP_SESSION="rig-holder-session"
rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" allow-forever
rigAssert "a verdict outside the kind is refused"          "$( rigHolds "$rigScenarioDir/op.err" 'is not a verdict of this permission' )" yes
RIG_OP_SESSION="" ; rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" allow-once ; RIG_OP_SESSION="rig-holder-session"
rigAssert "an answer from a caller with no session id is refused" "$( rigHolds "$rigScenarioDir/op.err" 'carries no session id' )" yes
RIG_OP_SESSION="rig-session" ; rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" allow-once ; RIG_OP_SESSION="rig-holder-session"
rigAssert "an answer from the asking session itself is refused" "$( rigHolds "$rigScenarioDir/op.err" 'asked from this same session' )" yes
RIG_OP_AGENT=magic-tester ; rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" allow-once ; RIG_OP_AGENT="$rigGranter"
rigAssert "another member's session answering as the holder is refused" "$( rigHolds "$rigScenarioDir/op.err" "this session acts as magic-tester, so it cannot act as $rigGranter" )" yes
rigAssert "the record is still open"                       "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" reply-pending
rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" allow-once
## An answered record is retired to pending/closed/ (retention), so the answered one is read where it now stands.
rigAssert "the answering session is recorded"      "$( LC_ALL=C awk -F': ' '$1 == "answered-session" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/closed/$rigPending.md" "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" 2> /dev/null )" rig-holder-session
rigAssert "the holder's answer is applied"                 "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending answered" )" yes
rigAssert "and the grant is written from the record"       "$( rigHolds "$rigScenarioDir/op.out" "GRANT: once $rigIdC" )" yes
rigAssert "the waiting call ended on the answer"           "$( rigAskFinish 90 )" yes
## This scenario gives the question no thread to read, so what ended the call is the record
## the team operation closed, and nothing a thread held.
rigAssert "with its thread unreadable all along: the answer came by the record alone" "$( rigHolds "$rigScenarioDir/err" 'rig_no_replies' )" yes
rigAssert "it returned RECEIVED"                           "$( rigFirstLine "$rigScenarioDir/out" )" "ASK-RESULT: RECEIVED"
rigAssert "with the verdict"                               "$( rigLineOf 'VERDICT: ' )" "VERDICT: allow-once"
rigAssert "and who gave it"                                "$( rigLineOf 'ANSWERED-BY: ' )" "ANSWERED-BY: $rigGranter"
rigAssert "the same session's exact retry passes"          "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" deny
rigAssert "an answered escalation takes no second answer"  "$( rigHolds "$rigScenarioDir/op.err" 'is not open' )" yes
RIG_OP_AGENT="" ; RIG_OP_SESSION="rig-coordinator-session"
rigOp --read-escalation --team-member magic-tester "$rigPending"
rigAssert "read returns the recorded verdict"              "$( rigHolds "$rigScenarioDir/op.out" 'VERDICT: allow-once' )" yes
rigVerdict "sync escalation -- it goes to the holder, waits for its answer, resumes the same session, uses the grant"

## ---------------------------------------------------------------------------
## 17b. The same with the question's thread readable and quiet. The member's name among the
##      addressees has the thread read for its own reply; the answer given through the team
##      operation is in no thread, and still ends the waiting call when it is given: within
##      the call's round, a minute long, never at the end of it.
## ---------------------------------------------------------------------------
rigStart answer-by-holder-thread no
rigHolderLive
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"question"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTarget="$rigScenarioDir/ws/OUT/t.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdT="$( rigRefusalId )"
rigAskMember rig-session "$rigIdT" "$rigGranter"
rigPending="$( rigPendingId )"
sleep 3
rigAssert "control: the call waits, and its record names the member among its addressees" \
	"$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned ):$( LC_ALL=C awk -F': ' '$1 == "addressees" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" "waiting:$rigGranter"
RIG_OP_AGENT="$rigGranter" ; RIG_OP_SESSION="rig-holder-session"
rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" allow-once
RIG_OP_AGENT="" ; RIG_OP_SESSION="rig-coordinator-session"
rigAssert "the waiting call ended on the answer given through the operation, within its round" "$( rigAskFinish 45 )" yes
rigAssert "its thread was read for the member's own reply, and no read of it failed" "$( [ "$( rigCalls conversations.replies )" -gt 0 ] && printf read || printf unread ):$( rigHolds "$rigScenarioDir/err" 'rig_no_replies' )" "read:no"
rigAssert "it returned RECEIVED, with the verdict and who gave it" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigLineOf 'VERDICT: ' ):$( rigLineOf 'ANSWERED-BY: ' )" "ASK-RESULT: RECEIVED:VERDICT: allow-once:ANSWERED-BY: $rigGranter"
rigAssert "the same session's exact retry passes"          "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigVerdict "sync escalation, its thread readable -- the holder's answer through the operation ends the waiting call within its round"

## 17c. An asking call cut short leaves its ask open; answered through the team operation
##      after that, the answer is returned to the requester by a later Wait on the ask.
rigStart answer-later-wait no
rigHolderLive
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"question"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTarget="$rigScenarioDir/ws/OUT/l.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigAskMember rig-session "$( rigRefusalId )" "$rigGranter"
rigPending="$( rigPendingId )"
sleep 3
rigAskFinish 0 > /dev/null
rigAssert "an asking call cut short leaves its ask open"   "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" 2>/dev/null )" reply-pending
RIG_OP_AGENT="$rigGranter" ; RIG_OP_SESSION="rig-holder-session"
rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" allow-session
RIG_OP_AGENT="" ; RIG_OP_SESSION="rig-coordinator-session"
rigTool rig-session Wait "{\"sources\":\"ask:$rigPending\",\"timeout\":\"30\"}"
rigAssert "a later Wait returns the answer to the requester" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigHolds "$rigScenarioDir/out" 'ASK-RESULT: RECEIVED' ):$( rigLineOf 'VERDICT: ' )" "WAIT-RESULT: RECEIVED:yes:VERDICT: allow-session"
rigVerdict "a call cut short -- a later Wait returns the holder's answer given through the operation"

## ---------------------------------------------------------------------------
## 18. The asking member cannot answer its own escalation through the operation.
## ---------------------------------------------------------------------------
rigStart answer-by-asker no
rigHolderLive
rigTarget="$rigScenarioDir/ws/OUT/a.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
## A question is never left with its own asker when it is asked: the route sends it to one who
## holds the refused call. So it is asked of the holder, and its record is then addressed to the
## asker itself, as a record from before the route may be.
rigAskMember rig-session "$( rigRefusalId )" "$rigGranter"
rigPending="$( rigPendingId )"
LC_ALL=C sed "s/^address-to: .*\$/address-to: $rigMember/" "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" > "$rigScenarioDir/record.rig" \
	&& mv -f "$rigScenarioDir/record.rig" "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
rigAssert "control: the record is addressed to its own asker" "$( LC_ALL=C awk -F': ' '$1 == "address-to" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" "$rigMember"
rigOp --answer-escalation --team-member "$rigMember" "$rigPending" allow-session
rigAssert "the asker's own answer is refused"              "$( rigHolds "$rigScenarioDir/op.err" 'cannot answer it' )" yes
rigAssert "the call is still waiting"                      "$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned )" waiting
rigAskFinish 0 > /dev/null
rigVerdict "no self-answer through the operation"

## ---------------------------------------------------------------------------
## 18b. The coordinator answers a question addressed to another member, on its behalf, with
##      --answer-escalation, only where it holds the authority over the run that asked. It holds
##      no write, so its allow grants nothing: the call waits on.
## ---------------------------------------------------------------------------
rigStart answer-on-behalf no
## The route leaves a question with a member only where it holds the refused call and has a
## live run in the asker's session: the developer holds the rig workspace by a standing row,
## and one spawn of the asking session is its run, a line of the rig's process list that runs as its id.
printf 'magic-developer:ws:workspace:Edit(/%s/**)\n' "$rigScenarioDir/ws" >> "$rigScenarioDir/ws/.local/agents/permissions.registry"
rigLiveSpawn="rig-live-developer-$$"
mkdir -p "$rigScenarioDir/ws/.local/agents/spawned/rig-session"
printf -- '---\nsession-id: rig-session\nspawn-id: %s\nhost: %s\nowner: magic-developer\nstatus: spawn-started\n---\n\n# Spawn session\n' \
	"$rigLiveSpawn" "$( hostname -s 2>/dev/null || echo unknown )" > "$rigScenarioDir/ws/.local/agents/spawned/rig-session/$rigLiveSpawn.spawn.md"
printf '900001 rig-run --session-id %s\n' "$rigLiveSpawn" >> "$rigTmp/ps.list"
rigTarget="$rigScenarioDir/ws/OUT/b.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdB="$( rigRefusalId )"
rigAskMember rig-session "$rigIdB" magic-developer
rigPending="$( rigPendingId )"
rigAssert "control: the question stays with the member named, who holds the call and runs in the session" "$( LC_ALL=C awk -F': ' '$1 == "address-to" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" magic-developer
## The asking run reports to another member first, so the coordinator holds no authority over it.
printf -- '---\nsession-id: rig-session\nspawn-id: rig-session\nhost: %s\nowner: %s\nreports-to: magic-architect\nstatus: spawn-started\n---\n\n# Spawn session\n' \
	"$( hostname -s 2>/dev/null || echo unknown )" "$rigMember" | rigOwnerWs="$rigScenarioDir/ws" rigOwnerSpawnPut rig-session \
	|| rigRefuse "the asking run's record could not be written, so the authority over it would not be measured"
RIG_OP_AGENT=magic-coordinator
rigOp --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "the coordinator, not the addressee, answers only where it holds the authority over the run that asked: before that, the authority is asked for and nothing is done" "$( rigHolds "$rigScenarioDir/op.err" 'which magic-coordinator does not hold, so nothing was done' )" yes
## The asking run reports to the coordinator, which so holds the authority to answer its
## questions on another's behalf (F6.10, AgentsTools.Authority.include).
printf -- '---\nsession-id: rig-session\nspawn-id: rig-session\nhost: %s\nowner: %s\nreports-to: magic-coordinator\nstatus: spawn-started\n---\n\n# Spawn session\n' \
	"$( hostname -s 2>/dev/null || echo unknown )" "$rigMember" > "$rigScenarioDir/ws/.local/agents/spawned/rig-session/rig-session.spawn.md"
rigOp --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
RIG_OP_AGENT=""
rigAssert "with the authority, its allow on the addressee's behalf grants nothing: the coordinator holds no write" \
	"$( rigHolds "$rigScenarioDir/op.out" "GRANT: once $rigIdB" ):$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants" ] && printf granted || printf none )" "no:none"
rigAssert "and it is not applied as the coordinator's answer, but goes up" "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending answered" ):$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending rerouted" )" "no:yes"
rigAssert "the call is still waiting"                      "$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned )" waiting
rigAskFinish 0 > /dev/null
: > "$rigTmp/ps.list"
rigVerdict "answer on behalf -- only with the authority over the run that asked, and the coordinator's allow grants nothing"

## ---------------------------------------------------------------------------
## 18c. No approving what you don't hold: the holder's allow for a target it no longer holds
##      is not applied; the ask goes up to the human-owner through the forward, and the call
##      waits on.
## ---------------------------------------------------------------------------
rigStart answer-not-held no
rigHolderLive
mkdir -p "$rigScenarioDir/outside"
rigTarget="$rigScenarioDir/outside/n.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdN="$( rigRefusalId )"
## Asked while the holder holds the target, so the question is its to answer: the route asks
## only one who holds the call. By the time it answers, it holds the target no longer.
cp "$rigScenarioDir/ws/.local/agents/permissions.registry" "$rigScenarioDir/registry.before"
printf '%s:ws:workspace:Edit(/%s/outside/**)\n' "$rigGranter" "$rigScenarioDir" >> "$rigScenarioDir/ws/.local/agents/permissions.registry"
rigAskMember rig-session "$rigIdN" "$rigGranter"
rigPending="$( rigPendingId )"
cat "$rigScenarioDir/registry.before" > "$rigScenarioDir/ws/.local/agents/permissions.registry"
rigAssert "control: it was asked of the holder, while it held the target" "$( LC_ALL=C awk -F': ' '$1 == "address-to" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" "$rigGranter"
RIG_OP_AGENT="$rigGranter" ; RIG_OP_SESSION="rig-holder-session"
rigOp --answer-escalation --team-member "$rigGranter" "$rigPending" allow-session
RIG_OP_AGENT="" ; RIG_OP_SESSION="rig-coordinator-session"
rigAssert "the allow is not applied, it is rerouted"      "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending rerouted" )" yes
rigAssert "up to the human-owner"                          "$( rigHolds "$rigScenarioDir/op.out" 'ADDRESS-TO: human-owner' )" yes
rigAssert "through the forward"                            "$( [ -n "$( LC_ALL=C awk -F': ' '$1 == "forward-ts" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" ] && printf yes || printf no )" yes
rigAssert "no grant was written"                           "$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants" ] && printf yes || printf no )" no
rigAssert "the call is still waiting"                      "$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned )" waiting
rigAskFinish 0 > /dev/null
rigVerdict "an allow from an approver who does not hold it goes up the chain"

## ---------------------------------------------------------------------------
## 18d. An ask addressed to a routine: recorded for the routine's executors and posted
##      nowhere, listed by the routine's input scan with the holder of the call, answered by
##      an executor only; the executor holds no write, so its deny is applied and its allow is
##      not. The asking call's own wait ends on the answer, and so does a later Wait. A rig
##      HOME, so no other workspace of this machine is scanned.
## ---------------------------------------------------------------------------
rigStart ask-routine no
rigHolderLive
rigPendingIdOf(){ ## refusal id -- the pending record asking for it
	local pendingFile
	for pendingFile in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
		[ -f "$pendingFile" ] && LC_ALL=C grep -q -x -F "refusal-id: $1" "$pendingFile" || continue
		pendingFile="${pendingFile##*/}"
		printf '%s' "${pendingFile%.md}"
		return 0
	done
}
rigAskRoutine(){ ## session id, refusal id, question
	set -m
	rigTool "$1" RequestPermission "{\"to\":\"permission-escalation.routine\",\"question\":\"$3\",\"refusal_id\":\"$2\",\"reason\":\"the task report goes there\",\"task_ref\":\"dispatch-rig\"}" &
	rigAskPid=$!
	set +m
	## A bound on a loaded machine, left the moment the record is there.
	local waitLeft=120
	while [ -z "$( rigPendingIdOf "$2" )" ] && [ "$waitLeft" -gt 0 ] ; do sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
}
rigScanAsk(){ ## pending id -- its block's member, tool and target lines, joined
	LC_ALL=C awk -v id="$1" '$0 == "## permission ask " id { on = 1 ; next ; } /^## / { on = 0 ; } on && /^(member|tool|target): / { printf "%s|", $0 ; }' "$rigScenarioDir/op.out"
}
rigTargetE="$rigScenarioDir/ws/OUT/e.txt"
rigWriteCall rig-session "$rigTargetE" > /dev/null
rigIdE="$( rigRefusalId )"
rigAskRoutine rig-session "$rigIdE" "May this task write the refused report?"
rigPendingE="$( rigPendingIdOf "$rigIdE" )"
[ -n "$rigPendingE" ] || rigRefuse "no pending record was written for the ask addressed to the routine, so nothing below would be measured"
rigRecordE="$rigScenarioDir/ws/.local/agents/pending/$rigPendingE.md"
rigAssert "the ask is recorded, addressed to the routine"  "$( LC_ALL=C awk -F': ' '$1 == "address-to" { print $2 ; exit ; }' "$rigRecordE" )" permission-escalation.routine
rigAssert "with no thread and no addressee account: the routine's name stands as the addressee the wait reads"        "$( LC_ALL=C grep -c -E '^(channel|question-ts|thread-ts): ' "$rigRecordE" ):$( LC_ALL=C awk -F': ' '$1 == "addressees" { print $2 ; exit ; }' "$rigRecordE" )" "0:permission-escalation.routine"
rigAssert "and nothing was sent anywhere: no DM to a person" "$( LC_ALL=C awk 'END { print NR ; }' "$RIG_CURL_LOG" )" 0
sleep 2
rigAssert "the asking call waits"                          "$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned )" waiting
RIG_OP_AGENT=magic-coordinator
rigOp --intern-op-permission-escalation-input-scan magic-coordinator
rigAssert "the input scan lists it"                        "$( rigHolds "$rigScenarioDir/op.out" "## permission ask $rigPendingE" )" yes
rigAssert "with the asking member, the tool and the target" "$( rigScanAsk "$rigPendingE" )" "member: $rigMember|tool: Write|target: $rigTargetE|"
rigAssert "with its reason and its task"                   "$( rigHolds "$rigScenarioDir/op.out" 'reason: the task report goes there' ):$( rigHolds "$rigScenarioDir/op.out" 'task-ref: dispatch-rig' )" "yes:yes"
rigAssert "with who holds it: the holder of the standing row and the human-owner, never the coordinator" \
	"$( LC_ALL=C sed -n 's/^holders: //p' "$rigScenarioDir/op.out" | head -1 | LC_ALL=C awk -v holder="$rigGranter" '( " " $0 " " ) ~ ( " " holder " " ) && / human-owner human-owner$/ && ! /magic-coordinator/ { print "holder-listed" ; next ; } { print ; }' )" holder-listed
RIG_OP_AGENT=magic-developer ; RIG_OP_SESSION=rig-developer-session
rigOp --answer-escalation --team-member magic-developer "$rigPendingE" deny
rigAssert "a non-executor cannot answer it"                "$( rigHolds "$rigScenarioDir/op.err" 'cannot answer it' ):$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigRecordE" )" "yes:reply-pending"
RIG_OP_AGENT=magic-coordinator ; RIG_OP_SESSION=rig-coordinator-session
rigOp --answer-escalation --team-member magic-coordinator "$rigPendingE" deny
rigAssert "the coordinator, as its executor, answers it with a deny" "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPendingE answered" ):$( rigHolds "$rigScenarioDir/op.out" 'GRANT: ' )" "yes:no"
rigAssert "the asking call's own wait ended on the answer" "$( rigAskFinish 75 )" yes
rigAssert "with the verdict and who gave it"               "$( rigLineOf 'VERDICT: ' ):$( rigLineOf 'ANSWERED-BY: ' )" "VERDICT: deny:ANSWERED-BY: magic-coordinator"
rigAssert "the retry is still refused"                     "$( rigWriteCall rig-session "$rigTargetE" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTargetE"
rigTargetW="$rigScenarioDir/ws/OUT/w2.txt"
rigWriteCall rig-session "$rigTargetW" > /dev/null
rigIdW="$( rigRefusalId )"
rigAskRoutine rig-session "$rigIdW" "May this task also write the second refused report?"
rigPendingW="$( rigPendingIdOf "$rigIdW" )"
rigAskFinish 0 > /dev/null
rigAssert "an asking call cut short leaves its ask open"   "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPendingW.md" 2>/dev/null )" reply-pending
rigOp --answer-escalation --team-member magic-coordinator "$rigPendingW" deny
rigTool rig-session Wait "{\"sources\":\"ask:$rigPendingW\",\"timeout\":\"30\"}"
rigAssert "a later Wait returns the answer to the requester" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigHolds "$rigScenarioDir/out" 'ASK-RESULT: RECEIVED' ):$( rigLineOf 'VERDICT: ' )" "WAIT-RESULT: RECEIVED:yes:VERDICT: deny"
rigOp --intern-op-permission-escalation-input-scan magic-coordinator
rigAssert "answered, neither is listed any more"           "$( LC_ALL=C grep -c '^## permission ask ' "$rigScenarioDir/op.out" ):$( rigHolds "$rigScenarioDir/op.out" '(none)' )" "0:yes"
## The ask's wait is the session's Wait and reads the session's own sources (the owner DM among them), so reads are made; a post never is.
rigAssert "and no message was posted at all"               "$( LC_ALL=C grep -c -x 'chat.postMessage' "$RIG_CURL_LOG" )" 0
## A third ask, answered with an allow by the executor, which holds no write: it grants nothing.
rigTargetX="$rigScenarioDir/ws/OUT/x3.txt"
rigWriteCall rig-session "$rigTargetX" > /dev/null
rigIdX="$( rigRefusalId )"
rigAskRoutine rig-session "$rigIdX" "May this task write the third refused report?"
rigPendingX="$( rigPendingIdOf "$rigIdX" )"
rigOp --answer-escalation --team-member magic-coordinator "$rigPendingX" allow-once
rigAssert "the executor's allow grants nothing: the coordinator holds no write" \
	"$( rigHolds "$rigScenarioDir/op.out" "GRANT: once $rigIdX" ):$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants" ] && printf granted || printf none )" "no:none"
rigAssert "and the call it would admit is still refused"    "$( rigWriteCall rig-session "$rigTargetX" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTargetX"
rigAskFinish 0 > /dev/null
RIG_OP_AGENT=""
rigVerdict "an ask to a routine -- recorded with no DM, scanned with its holder, answered by its executor only, whose allow grants nothing"

## ---------------------------------------------------------------------------
## 20. Forward: the holder forwards to the human-owner, and the human-owner's reply in the
##     forward's thread is the verdict for the original request.
## ---------------------------------------------------------------------------
rigStart forward no
rigHolderLive
printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
rigTarget="$rigScenarioDir/ws/OUT/f.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdF="$( rigRefusalId )"
rigAskMember rig-session "$rigIdF" "$rigGranter"
rigPending="$( rigPendingId )"
rigOp --forward-escalation --team-member magic-developer "$rigPending"
rigAssert "only the addressee forwards"                    "$( rigHolds "$rigScenarioDir/op.err" 'cannot forward it' )" yes
rigOp --forward-escalation --team-member "$rigGranter" "$rigPending"
rigAssert "the forward is posted and recorded"             "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending forwarded" )" yes
rigForwardTs="$( LC_ALL=C awk -F': ' '$1 == "forward-ts" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )"
rigAssert "the record names the forward's thread"          "$( [ -n "$rigForwardTs" ] && printf yes || printf no )" yes
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"forwarded"},{"ts":"1700000009.000900","user":"URIGOWNER","text":"allow-session","thread_ts":"%s"}],"has_more":false}\n' "$rigForwardTs" "$rigForwardTs" > "$rigScenarioDir/replies.json"
rigAssert "the waiting call ended on the human-owner's answer" "$( rigAskFinish 90 )" yes
rigAssert "with the verdict"                               "$( rigLineOf 'VERDICT: ' )" "VERDICT: allow-session"
rigAssert "given by the human-owner's account"             "$( rigLineOf 'ANSWERED-BY: ' )" "ANSWERED-BY: URIGOWNER"
rigAssert "the grant is for the original refusal"          "$( rigLineOf 'GRANT: ' )" "GRANT: session $rigIdF"
rigAssert "the same session's retry passes"                "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigVerdict "forward -- the holder escalates, and the human-owner's answer resolves the original request"

## 19b. With both threads unanswered, the reason read out is the forward thread's own.
rigStart forward-reason no
rigHolderLive
printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
rigTarget="$rigScenarioDir/ws/OUT/r.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigAskMember rig-session "$( rigRefusalId )" "$rigGranter"
rigPending="$( rigPendingId )"
rigRecord="$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
rigPendingField(){ ## field -- one value of the pending record
	LC_ALL=C awk -F': ' -v wantField="$1" '$1 == wantField { print substr( $0, length( wantField ) + 3 ) ; exit ; }' "$rigRecord"
}
rigAsker="$( rigPendingField asking-accounts | LC_ALL=C awk '{ print $1 ; }' )"
[ -n "$rigAsker" ] || rigRefuse "the record names no asking account, so the question thread's own reason cannot be produced"
## An addressee the question thread is read for: the asking account, whose answer is refused with a reason.
LC_ALL=C awk -v who="$rigAsker" '{ print ; } $0 ~ /^address-to: / { print "addressees: " who ; }' "$rigRecord" > "$rigRecord.rig" && mv -f "$rigRecord.rig" "$rigRecord"
## The reading member holds its own token, so the question thread is read under its own identity.
printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigScenarioDir/ws/.local/.agents/magic-tester.agent.env"
## The question thread holds only the asking account's own answer, which is refused with a reason.
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"question"},{"ts":"1700000009.000500","user":"%s","text":"allow-session","thread_ts":"%s"}],"has_more":false}\n' \
	"$( rigPendingField question-ts )" "$rigAsker" "$( rigPendingField thread-ts )" > "$rigScenarioDir/replies.$( rigPendingField thread-ts ).json"
rigOp --read-escalation --team-member magic-tester "$rigPending"
rigAssert "control: the question thread alone gives its own reason" "$( rigHolds "$rigScenarioDir/op.out" 'VERDICT-REASON: the answer came from the account that asked' )" yes
rigOp --forward-escalation --team-member "$rigGranter" "$rigPending"
rigForwardTs="$( rigPendingField forward-ts )"
[ -n "$rigForwardTs" ] || rigRefuse "the forward was not recorded, so its thread was never read"
## The forward thread holds a reply naming no answer, which carries no reason of its own.
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"forwarded"},{"ts":"1700000009.000900","user":"URIGOWNER","text":"maybe later","thread_ts":"%s"}],"has_more":false}\n' \
	"$rigForwardTs" "$rigForwardTs" > "$rigScenarioDir/replies.$rigForwardTs.json"
rigOp --read-escalation --team-member magic-tester "$rigPending"
rigAssert "control: the read is still open and returned"   "$( rigHolds "$rigScenarioDir/op.out" 'VERDICT: RETURNED' )" yes
rigAssert "the reason shown is not the question thread's" "$( rigHolds "$rigScenarioDir/op.out" 'VERDICT-REASON: the answer came from the account that asked' )" no
rigAskFinish 0 > /dev/null
rigVerdict "forward -- the reason read out belongs to the forward thread"


## ---------------------------------------------------------------------------
## 22. The native PermissionRequest hook: silent in an interactive session, and in an
##     unattended one the same refusal, grant and target the harness gate uses.
## ---------------------------------------------------------------------------
rigHook="$rigHere/client-hooks/permission-request-escalation.sh"
[ -f "$rigHook" ] || rigRefuse "the PermissionRequest hook is missing from the package: $rigHook"
rigHookCall(){ ## unattended (true|empty), session id, hook input JSON
	( cd "$rigScenarioDir/ws" && printf '%s' "$3" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
		${1:+MDAT_SESSION_UNATTENDED="$1"} ${2:+MDAT_SPAWN_SESSION_ID="$2"} ${RIG_ENTRYPOINT:+CLAUDE_CODE_ENTRYPOINT="$RIG_ENTRYPOINT"} MDAT_SPAWN_AGENT="$rigMember" MMDAPP="$rigScenarioDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash "$rigHook" ) > "$rigScenarioDir/hook.out" 2> "$rigScenarioDir/hook.err"
}
rigHookBehavior(){
	LC_ALL=C sed -n 's/.*"behavior":"\([a-z]*\)".*/\1/p' "$rigScenarioDir/hook.out" | head -1
}
rigHookId(){
	LC_ALL=C sed -n 's/.*REFUSAL-ID: \(refusal-[0-9a-f-]*\)\..*/\1/p' "$rigScenarioDir/hook.out" | head -1
}
rigStart hook no
## The holder holds Bash in the rig workspace by a standing row too, so it grants a refused command.
printf '%s:ws:tool:Bash\n' "$rigGranter" >> "$rigScenarioDir/ws/.local/agents/permissions.registry"
rigTarget="$rigScenarioDir/ws/OUT/k.txt"
rigHookInput="{\"session_id\":\"cli-own-id\",\"hook_event_name\":\"PermissionRequest\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$rigTarget\",\"content\":\"x\"}}"
RIG_ENTRYPOINT=cli rigHookCall "" "" "$rigHookInput"
rigAssert "an interactive session gets no decision, so Claude Code prompts as usual" "$( cat "$rigScenarioDir/hook.out" )" ""
rigHookCall "" "" "$rigHookInput"
rigAssert "a launch with no entrypoint and no marker is unattended, and decided" "$( rigHookBehavior )" deny
rigHookCall true rig-session "$rigHookInput"
rigAssert "an unattended call with no grant is denied"     "$( rigHookBehavior )" deny
rigHookIdK="$( rigHookId )"
rigAssert "with a recorded refusal id"                     "$( rigRecordField "$rigHookIdK" tool )" Write
rigAssert "keyed to the same resolved target the harness uses" "$( rigRecordField "$rigHookIdK" target )" "$rigTarget"
rigAssert "the message points to the escalation"           "$( rigHolds "$rigScenarioDir/hook.out" "RequestPermission refusal_id=$rigHookIdK" )" yes
rigGrant "$rigGranter" rig-session "$rigHookIdK" once > /dev/null
rigHookCall true rig-session "$rigHookInput"
rigAssert "an Allow once is allowed by the hook"           "$( rigHookBehavior )" allow
rigHookCall true rig-session "$rigHookInput"
rigAssert "and used up"                                    "$( rigHookBehavior )" deny
rigHookCall true rig-other "$rigHookInput"
rigAssert "another session is denied"                      "$( rigHookBehavior )" deny
rigCommandInput='{"session_id":"x","tool_name":"Bash","tool_input":{"command":"rm -rf /tmp/rig  x"}}'
rigHookCall true rig-session "$rigCommandInput"
rigHookIdC="$( rigHookId )"
rigAssert "a command is recorded by its exact text"        "$( rigRecordField "$rigHookIdC" target )" "rm -rf /tmp/rig  x"
rigGrant "$rigGranter" rig-session "$rigHookIdC" session > /dev/null
rigHookCall true rig-session "$rigCommandInput"
rigAssert "a session grant allows the exact command"       "$( rigHookBehavior )" allow
rigHookCall true rig-session '{"session_id":"x","tool_name":"Bash","tool_input":{"command":"rm -rf /tmp/rig x"}}'
rigAssert "a reworded command is a new refusal"            "$( rigHookBehavior )" deny
( cd "$rigScenarioDir/ws" && printf '%s' "$rigHookInput" | env MDAT_SESSION_UNATTENDED=true MDAT_SPAWN_SESSION_ID=rig-session MMDAPP="$rigScenarioDir/ws" MDLT_ORIGIN=/nonexistent bash "$rigHook" ) > "$rigScenarioDir/hook.out" 2>/dev/null
rigAssert "with the tooling unreachable it still denies, saying why" "$( rigHolds "$rigScenarioDir/hook.out" 'could not be reached' )" yes
rigVerdict "PermissionRequest hook -- silent when attended, the gate's own refusal and grant when unattended"


rigUnknown="$( cat "$rigTmp"/*/curl.log 2>/dev/null | LC_ALL=C awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' )"
rigAssert "no request went anywhere but a Slack method"    "$rigUnknown" 0
rigVerdict "offline -- every request was answered by the fake"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_PERMISSION: OK (%d scenarios, %d assertions, offline)\n' "$rigScenarioCount" "$rigPassCount"
