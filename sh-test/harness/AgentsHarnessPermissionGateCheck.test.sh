#!/usr/bin/env bash
## Behavioural check on the permission gate of the harness, run through --intern-tool, the path the
## myx.distro MCP stub uses: a refused write or read is a recorded fact with an id, posted to the session's
## event-track thread and never a verdict; a grant the holder opens admits only its exact call; a planned
## allow, the PermissionRequest hook's key and the outbound contact gate. Escalations and their answers are
## in AgentsHarnessPermissionVerdictCheck and AgentsHarnessPermissionCheck beside it. Offline: a Slack-shaped
## fake curl is first on PATH, a ps that lists the rig's own runs only is beside it, and every scenario runs
## in its own workspace under this check's temp tree.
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
rigTmp="$( rigTempDir AgentsHarnessPermissionGateCheck )" || exit 1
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

## THE TWO WAYS A REFUSAL POST LEAVES (AgentsTools.InternOpEventTrackPost.include), each from a job of its own after the
## call returns: a root post, whose ts opens the session's thread, is sent; a post into that thread is queued in the
## thread's comms-cache outbox, one line a post, for the comms loop to push. The rig runs no comms loop, so a post in
## the thread is read where it is queued.
rigOutboxLines(){
	cat "$rigScenarioDir"/ws/.local/cache/comms/slack/*/outbox.messages.txt 2> /dev/null || :
}
rigAllPosts(){ ## -> how many posts left, either way
	printf '%s' "$(( $( rigCalls chat.postMessage ) + $( rigOutboxLines | LC_ALL=C grep -c 'chat.postMessage' ) ))"
}
## Waits until that many posts have left, either way, for the guard at most.
rigPostsLanded(){ ## post count, guard seconds
	local landedLeft="$2"
	while [ "$( rigAllPosts )" -lt "$1" ] && [ "$landedLeft" -gt 0 ] ; do sleep 1 ; landedLeft=$(( landedLeft - 1 )) ; done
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

## ---------------------------------------------------------------------------
## 1. A refused Write with no event-track configured: the original ERROR stands,
##    a refusal is recorded locally with its tool and resolved target, and the
##    result names its id. Nothing is posted.
## ---------------------------------------------------------------------------
rigStart local-only no
rigTool rig-session Write "{\"path\":\"$rigScenarioDir/ws/OUT/x.txt\",\"content\":\"x\"}"
rigId="$( rigRefusalId )"
rigAssert "the original ERROR line opens the result"      "$( rigFirstLine "$rigScenarioDir/out" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigScenarioDir/ws/OUT/x.txt"
rigAssert "a refusal id is named"                          "$( [ -n "$rigId" ] && printf yes || printf no )" yes
rigAssert "the record is in the session's own store"       "$( rigRecordField "$rigId" status )" refused
rigAssert "it carries the tool"                            "$( rigRecordField "$rigId" tool )" Write
rigAssert "it carries the resolved target"                 "$( rigRecordField "$rigId" target )" "$rigScenarioDir/ws/OUT/x.txt"
rigAssert "it carries the session"                         "$( rigRecordField "$rigId" session-id )" rig-session
rigAssert "the result says it is not a verdict"            "$( rigHolds "$rigScenarioDir/out" 'This is a refusal, not a verdict' )" yes
rigAssert "the result names how to ask"                    "$( rigHolds "$rigScenarioDir/out" "RequestPermission refusal_id=$rigId" )" yes
## A Write refused before it named a path (no path key at all)
## is still recorded, with an id to escalate by, never "REFUSAL-ID: none".
rigTool rig-session Write '{"content":"x"}'
rigId="$( rigRefusalId )"
rigAssert "a refusal with no path still gets an id"        "$( [ -n "$rigId" ] && printf yes || printf no )" yes
rigAssert "its record says no target was given"            "$( rigRecordField "$rigId" target )" "(no target given)"
rigAssert "nothing was written outside"                    "$( [ -e "$rigScenarioDir/ws/OUT/x.txt" ] && printf yes || printf no )" no
rigAssert "nothing was posted"                             "$( rigCalls chat.postMessage )" 0
rigVerdict "a refusal with no event-track -- recorded locally, id returned, nothing posted"

## ---------------------------------------------------------------------------
## 2. With event-track configured: the first refusal opens the session's thread
##    and names its id, the second threads into it. Edit is refused the same way.
## ---------------------------------------------------------------------------
rigStart event-track yes
rigTool rig-session Write "{\"path\":\"$rigScenarioDir/ws/OUT/a.txt\",\"content\":\"x\"}"
rigIdA="$( rigRefusalId )"
rigPostsLanded 1 120
printf 'orig' > "$rigScenarioDir/ws/OUT/b.txt"
rigTool rig-session Edit "{\"path\":\"$rigScenarioDir/ws/OUT/b.txt\",\"old_text\":\"orig\",\"new_text\":\"x\"}"
rigIdB="$( rigRefusalId )"
rigPostsLanded 2 120
rigAssert "two posts were made, the first sent and the second queued" "$( rigCalls chat.postMessage ):$( rigAllPosts )" 1:2
rigAssert "the first post names the first id"              "$( rigHolds "$rigScenarioDir/post.1" "$rigIdA" )" yes
rigAssert "the first post opens a thread"                  "$( rigHolds "$rigScenarioDir/post.1" 'thread_ts' )" no
rigAssert "the second post names the second id"            "$( rigOutboxLines | LC_ALL=C grep -c -F -- "$rigIdB" )" 1
rigAssert "the second post is in the first one's thread"   "$( rigOutboxLines | LC_ALL=C grep -c -F -- '"thread_ts":"1700000001.000101"' )" 1
rigAssert "the ids differ"                                 "$( [ "$rigIdA" != "$rigIdB" ] && printf yes || printf no )" yes
rigAssert "the Edit refusal records its tool"              "$( rigRecordField "$rigIdB" tool )" Edit
rigAssert "and the outside file is unchanged"              "$( cat "$rigScenarioDir/ws/OUT/b.txt" )" orig
rigAssert "two records"                                    "$( rigRecordCount )" 2
rigVerdict "event-track -- the first refusal opens the session thread, the next one threads into it"

## ---------------------------------------------------------------------------
## 3. No session id at all: still a refusal, stated as unrecorded, with no id.
## ---------------------------------------------------------------------------
rigStart no-session no
rigTool "" Write "{\"path\":\"$rigScenarioDir/ws/OUT/x.txt\",\"content\":\"x\"}"
rigAssert "the original ERROR line opens the result"      "$( rigFirstLine "$rigScenarioDir/out" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigScenarioDir/ws/OUT/x.txt"
rigAssert "it says no id exists"                           "$( rigHolds "$rigScenarioDir/out" 'REFUSAL-ID: none' )" yes
rigAssert "no record was written"                          "$( rigRecordCount )" 0
rigVerdict "no session id -- refused, stated as unrecorded, no id issued"

## ---------------------------------------------------------------------------
## 4. The record cannot be written: still a refusal, and no id is issued for a
##    record that does not exist.
## ---------------------------------------------------------------------------
rigStart store-unwritable no
mkdir -p "$rigScenarioDir/ws/.local/agents/sessions"
chmod 500 "$rigScenarioDir/ws/.local/agents/sessions"
rigTool rig-session Write "{\"path\":\"$rigScenarioDir/ws/OUT/x.txt\",\"content\":\"x\"}"
chmod 700 "$rigScenarioDir/ws/.local/agents/sessions"
rigAssert "the original ERROR line opens the result"      "$( rigFirstLine "$rigScenarioDir/out" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigScenarioDir/ws/OUT/x.txt"
rigAssert "it says recording failed and no id exists"      "$( rigHolds "$rigScenarioDir/out" 'REFUSAL-ID: none -- recording the refusal failed' )" yes
rigAssert "no record was written"                          "$( rigRecordCount )" 0
rigVerdict "an unwritable store -- refused, and no id is issued"

## ---------------------------------------------------------------------------
## 5. A path always refused (relative) is recorded as given; an allowed write is
##    not a refusal and records nothing (the control).
## ---------------------------------------------------------------------------
rigStart relative-and-control no
rigTool rig-session Write '{"path":"OUT/x.txt","content":"x"}'
rigIdR="$( rigRefusalId )"
rigAssert "a relative path is refused and recorded as given" "$( rigRecordField "$rigIdR" target )" "OUT/x.txt"
rigTool rig-session Write "{\"path\":\"$rigScenarioDir/ws/IN/ok.txt\",\"content\":\"x\"}"
rigAssert "an allowed write succeeds"                      "$( rigFirstLine "$rigScenarioDir/out" )" "OK: wrote $rigScenarioDir/ws/IN/ok.txt"
rigAssert "and names no refusal"                           "$( rigHolds "$rigScenarioDir/out" 'REFUSAL-ID' )" no
rigAssert "one record only, the relative one"              "$( rigRecordCount )" 1
rigVerdict "a relative path is recorded as given, and an allowed write records nothing"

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

## ---------------------------------------------------------------------------
## 6. Deny writes nothing: the retry is refused again, under a new refusal id.
## ---------------------------------------------------------------------------
rigStart deny no
rigTarget="$rigScenarioDir/ws/OUT/d.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdFirst="$( rigRefusalId )"
rigAssert "the retry is refused again"                     "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigAssert "under a new refusal id"                         "$( rigIdNew="$( rigRefusalId )" ; [ -n "$rigIdNew" ] && [ "$rigIdNew" != "$rigIdFirst" ] && printf yes || printf no )" yes
rigAssert "and no grants file exists"                      "$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants" ] && printf yes || printf no )" no
rigVerdict "deny -- nothing is written, and a retry is a new refusal"

## ---------------------------------------------------------------------------
## 7. Allow once: the exact retry is admitted once, the next one is refused anew.
## ---------------------------------------------------------------------------
rigStart allow-once no
rigTarget="$rigScenarioDir/ws/OUT/o.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdOnce="$( rigRefusalId )"
rigAssert "the grant is opened from the record"            "$( rigGrant "$rigGranter" rig-session "$rigIdOnce" once )" "GRANT: once $rigIdOnce"
rigAssert "another session cannot use it"                  "$( rigWriteCall rig-other "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigAssert "Edit on the same target is a different call"    "$( printf 'orig' > "$rigTarget.e" ; rigTool rig-session Edit "{\"path\":\"$rigTarget\",\"old_text\":\"orig\",\"new_text\":\"x\"}" ; rigFirstLine "$rigScenarioDir/out" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigAssert "the exact retry is admitted"                    "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigAssert "and the file was written"                       "$( cat "$rigTarget" 2>/dev/null )" x
rigAssert "the next identical call is refused"             "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigAssert "under a new refusal id"                         "$( rigIdNext="$( rigRefusalId )" ; [ -n "$rigIdNext" ] && [ "$rigIdNext" != "$rigIdOnce" ] && printf yes || printf no )" yes
rigVerdict "allow once -- admitted exactly once, only in its session, only for its tool"

## ---------------------------------------------------------------------------
## 8. An Allow once that cannot be used up is not used at all.
## ---------------------------------------------------------------------------
rigStart once-unconsumable no
rigTarget="$rigScenarioDir/ws/OUT/u.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigGrant "$rigGranter" rig-session "$( rigRefusalId )" once > /dev/null
mkdir -p "$rigScenarioDir/ws/.local/agents/sessions/rig-session/consumed"
chmod 500 "$rigScenarioDir/ws/.local/agents/sessions/rig-session/consumed"
rigAssert "the retry is refused when the grant cannot be consumed" "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
chmod 700 "$rigScenarioDir/ws/.local/agents/sessions/rig-session/consumed"
rigAssert "and nothing was written"                        "$( [ -e "$rigTarget" ] && printf yes || printf no )" no
rigAssert "control: once consumable, the same retry passes" "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigVerdict "allow once fails closed when it cannot be used up"

## ---------------------------------------------------------------------------
## 9. Allow in this session: every exact retry in the session, and nothing wider.
## ---------------------------------------------------------------------------
rigStart allow-session no
rigTarget="$rigScenarioDir/ws/OUT/foo"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigGrant "$rigGranter" rig-session "$( rigRefusalId )" session > /dev/null
rigAssert "the first retry is admitted"                    "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigAssert "the second retry is admitted too"               "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigAssert "a similar path is not admitted"                 "$( rigWriteCall rig-session "${rigTarget}bar" )" "ERROR: path not in the allowed write-root set -- it may still be readable: ${rigTarget}bar"
rigAssert "a path under it is not admitted"                "$( rigWriteCall rig-session "$rigTarget.d/x" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget.d/x"
rigAssert "a dotdot spelling of it is not admitted"        "$( rigWriteCall rig-session "$rigScenarioDir/ws/OUT/../OUT/foo" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigScenarioDir/ws/OUT/../OUT/foo"
rigAssert "another session is not admitted"                "$( rigWriteCall rig-other "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigAssert "no session id is not admitted"                  "$( rigWriteCall "" "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
mkdir -p "$rigScenarioDir/ws/ELSEWHERE"
printf 'orig' > "$rigScenarioDir/ws/ELSEWHERE/z"
rm -f "$rigTarget" ; ln -s "$rigScenarioDir/ws/ELSEWHERE/z" "$rigTarget"
rigAssert "the granted path swapped for a link out is not admitted" "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigAssert "and the link's target is unchanged"             "$( cat "$rigScenarioDir/ws/ELSEWHERE/z" )" orig
rigVerdict "allow in this session -- exact target, this session only, never wider"

## ---------------------------------------------------------------------------
## 10. Nobody grants to itself, and a grant is only ever for a recorded refusal.
## ---------------------------------------------------------------------------
rigStart self-grant no
rigTarget="$rigScenarioDir/ws/OUT/s.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdSelf="$( rigRefusalId )"
rigAssert "the asking member cannot grant itself"          "$( rigGrant "$rigMember" rig-session "$rigIdSelf" session )" ""
rigAssert "an unrecorded refusal id grants nothing"        "$( rigGrant "$rigGranter" rig-session refusal-00000000-0000-0000-0000-000000000000 session )" ""
printf 'session:Write:%s:%s:20260101T0000Z:%s\n' "$rigTarget" "$rigMember" "$rigIdSelf" >> "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants"
printf 'session:Write:%s::20260101T0000Z:%s\n' "$rigTarget" "$rigIdSelf" >> "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants"
rigAssert "a hand-written self-grant and an unsigned one admit nothing" "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigVerdict "no self-grant, and no grant without a recorded refusal"

## ---------------------------------------------------------------------------
## 11. A grant never reaches into a team store an unattended session is kept out of.
## ---------------------------------------------------------------------------
rigStart grant-vs-store no
mkdir -p "$rigScenarioDir/ws/DATA/board"
RIG_DATA_ROOT="$rigScenarioDir/ws/DATA"
rigTarget="$rigScenarioDir/ws/DATA/board/x.md"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigGrant "$rigGranter" rig-session "$( rigRefusalId )" session > /dev/null
rigAssert "the granted retry is still refused by the store rule" "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path is in a team store that an unattended session never writes with Write or Edit -- use the team tooling operation for it: $rigTarget"
rigAssert "and nothing was written"                        "$( [ -e "$rigTarget" ] && printf yes || printf no )" no
RIG_DATA_ROOT=""
rigVerdict "a grant does not override the team-store rule"

## ---------------------------------------------------------------------------
## 11a. A session's own output/ is its sandbox: written there, and nowhere else in the sessions store.
## ---------------------------------------------------------------------------
rigStart own-output no
rigOwnOut="$rigScenarioDir/ws/.local/agents/sessions/rig-session/output"
mkdir -p "$rigOwnOut" "$rigScenarioDir/ws/.local/agents/sessions/rig-other/output" "$rigScenarioDir/OUTSIDE"
rigWsWrite(){ ## session id, path -- a Write whose write root is the whole rig workspace, so only the store rule can refuse it
	( cd "$rigScenarioDir/ws" && printf '{"path":"%s","content":"x"}' "$2" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		MDAT_SPAWN_SESSION_ID="$1" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT="$rigMember" \
		bash "$rigHarness" --intern-tool Write --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws" ) \
		> "$rigScenarioDir/out" 2> "$rigScenarioDir/err"
	rigFirstLine "$rigScenarioDir/out"
}
rigAssert "a session writes into its own output/"             "$( rigWsWrite rig-session "$rigOwnOut/f.txt" )" "$( rigOkLine "$rigOwnOut/f.txt" )"
rigAssert "and the file is there"                             "$( cat "$rigOwnOut/f.txt" 2> /dev/null )" x
rigAssert "another session's output/ stays out of reach"      "$( rigWsWrite rig-session "$rigScenarioDir/ws/.local/agents/sessions/rig-other/output/f.txt" | cut -c1-62 )" "ERROR: path is in a team store that an unattended session neve"
rigAssert "its own session folder outside output/ stays out of reach" "$( rigWsWrite rig-session "$rigScenarioDir/ws/.local/agents/sessions/rig-session/f.txt" | cut -c1-62 )" "ERROR: path is in a team store that an unattended session neve"
## The link leads out of every write root: the sandbox is never a way past them.
rm -rf -- "$rigOwnOut" ; ln -s "$rigScenarioDir/OUTSIDE" "$rigOwnOut"
rigAssert "an output/ that is a link is no sandbox"           "$( rigWsWrite rig-session "$rigOwnOut/g.txt" | cut -c1-6 )" "ERROR:"
rigAssert "and nothing reached the link's far end"            "$( [ -e "$rigScenarioDir/OUTSIDE/g.txt" ] && printf yes || printf no )" no
rigVerdict "a session's own output/ is its sandbox, and only that"

## One team operation, run as a given member in the scenario workspace.
rigOp(){ ## operation and its arguments; the caller's session is RIG_OP_SESSION, or none, acting as RIG_OP_AGENT, or none
	( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT ${RIG_OP_SESSION:+MDAT_SPAWN_SESSION_ID="$RIG_OP_SESSION"} \
		${RIG_OP_AGENT:+MDAT_SPAWN_AGENT="$RIG_OP_AGENT"} MMDAPP="$rigScenarioDir/ws" RIG_SCENARIO="$rigScenarioDir" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ) > "$rigScenarioDir/op.out" 2> "$rigScenarioDir/op.err"
}

## ---------------------------------------------------------------------------
## 21. Planned allows: written on the session's dispatch item, or on the one item it
##     tracks, at planning time; honoured with no refusal and no escalation.
## ---------------------------------------------------------------------------
rigStart planned no
:  ## the store folders are made by the write that fills them
rigPlanA="$rigScenarioDir/ws/OUT/planned-a.txt"
rigPlanB="$rigScenarioDir/ws/OUT/planned-b.txt"
rigPlanSelf="$rigScenarioDir/ws/OUT/planned-self.txt"
rigPlanOnce="$rigScenarioDir/ws/OUT/planned-once.txt"
rigPlanCoord="$rigScenarioDir/ws/OUT/planned-coord.txt"
## Each allow is signed by the holder of the rig workspace, but the one signed by the coordinator, which holds no write.
printf -- '---\nstatus: dispatch-started\nowner: %s\nsession-id: rig-session\ntracks: task-rig.md\naccess-control: participants:allow-write:%s:%s:20260928T2200Z,participants:allow-write:%s:%s:20260928T2200Z,participants:allow-once:%s:%s:20260928T2200Z,participants:allow-write:%s:magic-coordinator:20260928T2200Z\n---\n\n# Dispatch\n' \
	"$rigMember" "$rigPlanA" "$rigGranter" "$rigPlanSelf" "$rigMember" "$rigPlanOnce" "$rigGranter" "$rigPlanCoord" | rigOwnerData="$rigScenarioDir/ws/DATA" rigOwnerBoardPut running "dispatch-rig.md"
rigOwnerData="$rigScenarioDir/ws/DATA" rigOwnerBoardWrite pending "task-rig.md" -- '---\nstatus: task\nowner: %s\naccess-control: participants:allow-write:%s:%s:20260928T2200Z\n---\n\n# Task\n' "$rigMember" "$rigPlanB" "$rigGranter"
RIG_DATA_ROOT="$rigScenarioDir/ws/DATA"
rigAssert "a planned allow on the dispatch admits its exact call" "$( rigWriteCall rig-session "$rigPlanA" )" "$( rigOkLine "$rigPlanA" )"
rigAssert "a planned allow on the tracked item admits too" "$( rigWriteCall rig-session "$rigPlanB" )" "$( rigOkLine "$rigPlanB" )"
rigAssert "an allow the member planned for itself admits nothing" "$( rigWriteCall rig-session "$rigPlanSelf" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanSelf"
rigAssert "an allow planned by the coordinator, which holds no write, admits nothing" "$( rigWriteCall rig-session "$rigPlanCoord" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanCoord"
rigAssert "a planned entry that is not session-wide admits nothing" "$( rigWriteCall rig-session "$rigPlanOnce" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanOnce"
rigAssert "another session does not get the plan"          "$( rigWriteCall rig-other "$rigPlanA" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanA"
RIG_DATA_ROOT=""
rigAssert "with no team data store, no planned allow is read" "$( rigWriteCall rig-session "$rigPlanA.2" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanA.2"
RIG_DATA_ROOT="$rigScenarioDir/ws/DATA"
rigAssert "control: the planned path under the store is readable again" "$( rigWriteCall rig-session "$rigPlanA" )" "$( rigOkLine "$rigPlanA" )"
RIG_DATA_ROOT=""
rigVerdict "planned allows -- dispatch and tracked item, session-wide, signed by a holder, never self-planned"

## The native PermissionRequest hook, read beside the harness gate for the target it keys a call to.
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

## ---------------------------------------------------------------------------
## 23. Harness and hook key the same call to the same target: a plain path, a
##     symlinked parent, a missing parent.
## ---------------------------------------------------------------------------
rigStart equivalence no
mkdir -p "$rigScenarioDir/ws/REAL"
ln -s "$rigScenarioDir/ws/REAL" "$rigScenarioDir/ws/LINKED"
for rigEqPath in "$rigScenarioDir/ws/OUT/plain.txt" "$rigScenarioDir/ws/LINKED/via-link.txt" "$rigScenarioDir/ws/NOPE/missing.txt" ; do
	rigWriteCall rig-session "$rigEqPath" > /dev/null
	rigEqHarness="$( rigRecordField "$( rigRefusalId )" target )"
	rigHookCall true rig-session "{\"session_id\":\"x\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$rigEqPath\",\"content\":\"x\"}}"
	rigEqHook="$( rigRecordField "$( rigHookId )" target )"
	rigAssert "harness and hook agree on ${rigEqPath##*/}"   "$rigEqHook" "$rigEqHarness"
	[ "${rigEqPath##*/}" != "via-link.txt" ] || rigEqLinked="$rigEqHarness"
done
rigAssert "the symlinked parent was resolved"              "$rigEqLinked" "$rigScenarioDir/ws/REAL/via-link.txt"
rigAssert "a missing parent is compared as given"          "$rigEqHarness" "$rigScenarioDir/ws/NOPE/missing.txt"
rigVerdict "the harness gate and the hook resolve one call to one target"

## ---------------------------------------------------------------------------
## 24. The outbound contact gate knows the team's own configured addresses: the
##     human-owner's EMAIL_USER in any case, and a member's own EMAIL_USER for a
##     member the member index lists. An unknown address is still refused, and its
##     record and event-track post say the host and the workspace by name, no path.
## ---------------------------------------------------------------------------
rigStart contact-gate yes
printf 'EMAIL_USER=Owner@Rig.Example\n' > "$rigScenarioDir/ws/.local/.agents/human-owner.agent.env"
printf 'EMAIL_USER=keeper@rig.example\n' > "$rigScenarioDir/ws/.local/.agents/keeper-myx.agent.env"
mkdir -p "$rigScenarioDir/ws/.local/agents"
printf 'keeper-myx\t%s\t%s\tsource-symlink\n' "$rigScenarioDir/ws/keeper-myx" "$rigScenarioDir/ws" > "$rigScenarioDir/ws/.local/agents/members.index"
rigGateCall(){ ## recipient; prints the exit status
	local gateRc=0
	## The gate is an in-context helper with no operation: it runs inside the tool's own set-up context.
	export RIG_GATE_TARGET="$1"
	printf '%s\n' 'type AgentsToolsContactAssertKnown > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.InternContact.include"' \
		'AgentsToolsContactAssertKnown magic-coordinator --tool email-send --target "$RIG_GATE_TARGET" --message "rig message"' \
		| RIG_OP_SESSION=rig-session rigOp --intern-mcp-execute || gateRc=$?
	printf '%s' "$gateRc"
}
rigAssert "the human-owner's own address passes"           "$( rigGateCall 'Owner@Rig.Example' )" 0
rigAssert "in another case too"                            "$( rigGateCall 'owner@RIG.example' )" 0
rigAssert "a member's own address passes"                  "$( rigGateCall 'Keeper@Rig.Example' )" 0
rigAssert "none of them is recorded as a refusal"          "$( rigRecordCount )" 0
rigAssert "an unknown address is refused"                  "$( rigGateCall 'stranger@rig.example' )" 1
rigIdG="$( LC_ALL=C sed -n 's/.*REFUSAL-ID: \(refusal-[0-9a-f-]*\)\..*/\1/p' "$rigScenarioDir/op.err" | head -1 )"
rigAssert "the ERROR names the own-address check"          "$( rigHolds "$rigScenarioDir/op.err" "not one of the team's own configured addresses (human-owner or member)" )" yes
rigAssert "with a refusal id"                              "$( [ -n "$rigIdG" ] && printf yes || printf no )" yes
rigAssert "the record names the reason the same way"       "$( rigHolds "$rigScenarioDir/ws/.local/agents/sessions/rig-session/$rigIdG.md" "not one of the team's own configured addresses (human-owner or member)" )" yes
rigAssert "the record carries the host"                    "$( rigRecordField "$rigIdG" host )" "$( hostname -s )"
rigAssert "the record carries the workspace by name"       "$( rigRecordField "$rigIdG" workspace )" ws
rigAssert "the record carries no path of this check"       "$( rigHolds "$rigScenarioDir/ws/.local/agents/sessions/rig-session/$rigIdG.md" "${rigTmp##*/}" )" no
rigPostsLanded 1 120
rigAssert "one post was made"                              "$( rigCalls chat.postMessage )" 1
rigAssert "the post has host and workspace after the id"   "$( rigHolds "$rigScenarioDir/post.1" "refusal-id: \`$rigIdG\` · 🖥 $( hostname -s ) / ws" )" yes
rigAssert "the post carries no path of this check"         "$( rigHolds "$rigScenarioDir/post.1" "${rigTmp##*/}" )" no
rigVerdict "the contact gate -- own configured addresses known, a refusal says where by name"

## ---------------------------------------------------------------------------
## 25. Reads are gated as writes are: a read outside the read roots is refused and
##     recorded with an id, a Grep and a Glob over that root the same way; an
##     allow-once admits its exact retry once, and one left unused lapses after its TTL.
## ---------------------------------------------------------------------------
rigStart read-gate no
mkdir -p "$rigScenarioDir/outside"
printf 'rig-read-seed\n' > "$rigScenarioDir/outside/r.txt"
printf 'rig-read-seed\n' > "$rigScenarioDir/outside/t.txt"
printf 'rig-read-seed\n' > "$rigScenarioDir/ws/in.txt"
rigReadCall(){ ## session id, path
	rigTool "$1" Read "{\"file_path\":\"$2\"}"
	printf '%s:%s' "$( rigHolds "$rigScenarioDir/out" 'rig-read-seed' )" "$( rigHolds "$rigScenarioDir/out" 'REFUSAL-ID: refusal-' )"
}
rigAssert "a read inside the read roots is allowed, unrecorded" "$( rigReadCall rig-session "$rigScenarioDir/ws/in.txt" )" "yes:no"
rigAssert "a read outside them is refused and recorded"   "$( rigReadCall rig-session "$rigScenarioDir/outside/r.txt" )" "no:yes"
rigIdRead="$( rigRefusalId )"
rigAssert "the original ERROR line opens the result"      "$( rigFirstLine "$rigScenarioDir/out" )" "ERROR: path not in the allowed access-root set: $rigScenarioDir/outside/r.txt"
rigAssert "the record carries the tool and resolved target" "$( rigRecordField "$rigIdRead" status ):$( rigRecordField "$rigIdRead" tool ):$( rigRecordField "$rigIdRead" target )" "refused:Read:$rigScenarioDir/outside/r.txt"
rigAssert "the result names how to ask"                    "$( rigHolds "$rigScenarioDir/out" "RequestPermission refusal_id=$rigIdRead" )" yes
rigTool rig-session Grep "{\"pattern\":\"rig-read-seed\",\"path\":\"$rigScenarioDir/outside\"}"
rigIdGrep="$( rigRefusalId )"
rigAssert "a Grep over that root is refused and recorded" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigRecordField "$rigIdGrep" tool ):$( rigRecordField "$rigIdGrep" target )" "ERROR: path not in the allowed access-root set: $rigScenarioDir/outside:Grep:$rigScenarioDir/outside"
rigAssert "and matched nothing there"                      "$( rigHolds "$rigScenarioDir/out" 'r.txt' )" no
rigTool rig-session Glob "{\"pattern\":\"*\",\"path\":\"$rigScenarioDir/outside\"}"
rigIdGlob="$( rigRefusalId )"
rigAssert "a Glob over that root is refused and recorded" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigRecordField "$rigIdGlob" tool ):$( rigRecordField "$rigIdGlob" target )" "ERROR: path not in the allowed access-root set: $rigScenarioDir/outside:Glob:$rigScenarioDir/outside"
rigAssert "and listed nothing there"                       "$( rigHolds "$rigScenarioDir/out" 'r.txt' )" no
rigAssert "three ids, one per refused call"                "$( rigRecordCount ):$( [ "$rigIdRead" != "$rigIdGrep" ] && [ "$rigIdGrep" != "$rigIdGlob" ] && printf distinct || printf same )" "3:distinct"
rigAssert "an allow-once is opened for the refused read"   "$( rigGrant human-owner rig-session "$rigIdRead" once )" "GRANT: once $rigIdRead"
rigAssert "another session cannot use it"                  "$( rigReadCall rig-other "$rigScenarioDir/outside/r.txt" )" "no:yes"
rigAssert "the exact retry is admitted"                    "$( rigReadCall rig-session "$rigScenarioDir/outside/r.txt" )" "yes:no"
rigAssert "and the allow-once is spent: the next is a new refusal" "$( rigReadCall rig-session "$rigScenarioDir/outside/r.txt" ):$( rigIdNext="$( rigRefusalId )" ; [ -n "$rigIdNext" ] && [ "$rigIdNext" != "$rigIdRead" ] && printf new || printf same )" "no:yes:new"
rigReadCall rig-session "$rigScenarioDir/outside/t.txt" > /dev/null
rigIdTtl="$( rigRefusalId )"
rigAssert "an allow-once is opened for another read"       "$( rigGrant human-owner rig-session "$rigIdTtl" once )" "GRANT: once $rigIdTtl"
sleep 3
export MDAT_PERMISSION_ONCE_TTL=2
rigAssert "left unused past its TTL, it is absent"         "$( rigReadCall rig-session "$rigScenarioDir/outside/t.txt" )" "no:yes"
export MDAT_PERMISSION_ONCE_TTL=300
rigAssert "control: unspent, it still admits inside a longer TTL" "$( rigReadCall rig-session "$rigScenarioDir/outside/t.txt" )" "yes:no"
unset MDAT_PERMISSION_ONCE_TTL
rigVerdict "the read gate -- refused and recorded like a write, allow-once used once, an unused one lapses"


rigUnknown="$( cat "$rigTmp"/*/curl.log 2>/dev/null | LC_ALL=C awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' )"
rigAssert "no request went anywhere but a Slack method"    "$rigUnknown" 0
rigVerdict "offline -- every request was answered by the fake"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_PERMISSION: OK (%d scenarios, %d assertions, offline)\n' "$rigScenarioCount" "$rigPassCount"
