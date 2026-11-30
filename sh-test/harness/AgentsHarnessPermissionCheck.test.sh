#!/usr/bin/env bash
## Behavioural check on permission refusals and grants in the harness write gate, run
## through --intern-tool, the path the myx.distro MCP stub uses. A refusal is a
## recorded fact with an id, posted to the session's event-track thread, and never a
## verdict. Offline: a Slack-shaped fake curl is first on PATH, a ps that lists the rig's
## own runs only is beside it, and every scenario runs in its own workspace under this
## check's temp tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigMember="magic-tester"
## The member that grants a refused call directly (--intern-op-permission-grant-open). The coordinator holds no write anywhere: the
## package declares deny-write and deny-tool Bash for it in every workspace (project.inf), and a member grants only what it holds. So a
## member that holds the rig workspace by a standing row grants it here.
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
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/IN" "$rigScenarioDir/ws/OUT"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	[ "$2" != "yes" ] || printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	## No approving what you don't hold: the answering URIGOWNER is the human-owner's
	## account, and the granting coordinator holds the rig workspace and Bash by standing rows.
	printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigScenarioDir/ws/.local/agents"
	printf 'magic-coordinator:ws:workspace:Edit(/%s/**)\nmagic-coordinator:ws:tool:Bash\n%s:ws:workspace:Edit(/%s/**)\n' "$rigScenarioDir/ws" "$rigGranter" "$rigScenarioDir/ws" > "$rigScenarioDir/ws/.local/agents/permissions.registry"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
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
printf 'orig' > "$rigScenarioDir/ws/OUT/b.txt"
rigTool rig-session Edit "{\"path\":\"$rigScenarioDir/ws/OUT/b.txt\",\"old_text\":\"orig\",\"new_text\":\"x\"}"
rigIdB="$( rigRefusalId )"
rigAssert "two posts were made"                            "$( rigCalls chat.postMessage )" 2
rigAssert "the first post names the first id"              "$( rigHolds "$rigScenarioDir/post.1" "$rigIdA" )" yes
rigAssert "the first post opens a thread"                  "$( rigHolds "$rigScenarioDir/post.1" 'thread_ts' )" no
rigAssert "the second post names the second id"            "$( rigHolds "$rigScenarioDir/post.2" "$rigIdB" )" yes
rigAssert "the second post is in the first one's thread"   "$( rigHolds "$rigScenarioDir/post.2" '"thread_ts":"1700000001.000101"' )" yes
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

## A permission question for one refusal, answered in its thread by the addressee.
rigAskPermission(){ ## session id, refusal id, reply text
	printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGBOT01","text":"question"},{"ts":"1700000001.000200","user":"URIGOWNER","text":"%s","thread_ts":"1700000001.000101"}],"has_more":false}\n' "$3" > "$rigScenarioDir/replies.json"
	rm -f "$rigScenarioDir/posts"
	rigTool "$1" RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"URIGOWNER\",\"refusal_id\":\"$2\",\"reason\":\"the task report goes there\",\"task_ref\":\"dispatch-rig\"}"
}
rigLineOf(){ ## prefix
	LC_ALL=C awk -v wantPrefix="$1" 'index( $0, wantPrefix ) == 1 { print ; found = 1 ; exit ; } END { if ( ! found ) { print "no-" wantPrefix "line" ; } ; }' "$rigScenarioDir/out"
}

## ---------------------------------------------------------------------------
## 12. A permission verdict: allow-once becomes a grant written by the tooling from
##     the record, and the exact retry is admitted once.
## ---------------------------------------------------------------------------
rigStart verdict-allow-once no
rigTarget="$rigScenarioDir/ws/OUT/p.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdP="$( rigRefusalId )"
rigAskPermission rig-session "$rigIdP" "allow-once"
rigAssert "the answer arrived"                             "$( rigFirstLine "$rigScenarioDir/out" )" "ASK-RESULT: RECEIVED"
rigAssert "the verdict is allow-once"                      "$( rigLineOf 'VERDICT: ' )" "VERDICT: allow-once"
rigAssert "the tooling wrote the grant"                    "$( rigLineOf 'GRANT: ' )" "GRANT: once $rigIdP"
## A post shows a target under the place that holds it, where one does (AgentsToolsPermissionShownTarget): this rig
## lies in the workspace, a place, so the path is matched from the rig's own folder on, which both forms hold.
rigAssert "the post shows the refused call from the record" "$( rigHolds "$rigScenarioDir/post.1" "${rigTarget#"${rigTmp%/*}/"}" )" yes
rigAssert "the grant is signed by the addressee"           "$( rigHolds "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants" ':URIGOWNER:' )" yes
rigAssert "the exact retry is admitted"                    "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigAssert "the next one is refused"                        "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigVerdict "permission allow-once -- the tooling grants from the record, the retry passes once"

## ---------------------------------------------------------------------------
## 13. deny and an unclassifiable answer both write no grant.
## ---------------------------------------------------------------------------
rigStart verdict-deny no
rigTarget="$rigScenarioDir/ws/OUT/q.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigAskPermission rig-session "$( rigRefusalId )" "deny"
rigAssert "the verdict is deny"                            "$( rigLineOf 'VERDICT: ' )" "VERDICT: deny"
rigAssert "no grant is written"                            "$( rigLineOf 'GRANT: ' )" "no-GRANT: line"
rigAssert "the retry is refused"                           "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
## Another refused call than the denied one above. A permission is known by its call --
## session, member, tool and target -- never by its words: the same call asked again,
## however it is worded, gets that deny back unasked (Asked once, in MAGIC.md).
rigWriteCall rig-session "$rigScenarioDir/ws/OUT/q-later.txt" > /dev/null
rigIdLater="$( rigRefusalId )"
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGBOT01","text":"question"},{"ts":"1700000001.000200","user":"URIGOWNER","text":"maybe later","thread_ts":"1700000001.000101"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rm -f "$rigScenarioDir/posts"
rigTool rig-session RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task now write the refused file after all?\",\"address_to\":\"URIGOWNER\",\"refusal_id\":\"$rigIdLater\",\"reason\":\"r\",\"task_ref\":\"t\"}"
rigAssert "an answer naming no option is RETURNED"         "$( rigLineOf 'VERDICT: ' )" "VERDICT: RETURNED"
rigAssert "and nothing is posted for it"                   "$( cat "$rigScenarioDir/posts" )" 1
rigAssert "and no grants file exists"                      "$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants" ] && printf yes || printf no )" no
rigRewaitId="$( LC_ALL=C sed -n 's/^RequestPermission pending_id=//p' "$rigScenarioDir/out" | tail -1 )"
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGBOT01","text":"question"},{"ts":"1700000001.000200","user":"URIGOWNER","text":"maybe later","thread_ts":"1700000001.000101"},{"ts":"1700000001.000300","user":"URIGOWNER","text":"deny","thread_ts":"1700000001.000101"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTool rig-session RequestPermission "{\"pending_id\":\"$rigRewaitId\"}"
rigAssert "a re-wait on its id finds the valid answer"     "$( rigLineOf 'VERDICT: ' )" "VERDICT: deny"
rigAssert "and still no grant"                             "$( rigLineOf 'GRANT: ' )" "no-GRANT: line"
rigAssert "and the re-wait posts nothing itself: its one post is the confirmation reply of the deny it applied" \
	"$( cat "$rigScenarioDir/posts" ):$( rigHolds "$rigScenarioDir/post.2" '❌ Read: `deny` by' ):$( rigHolds "$rigScenarioDir/post.2" 'How to answer' )" "2:yes:no"
rigTool other-session RequestPermission "{\"pending_id\":\"$rigRewaitId\"}"
rigAssert "another session may not re-wait on it"          "$( rigHolds "$rigScenarioDir/out" 'belongs to session rig-session' )" yes
rigVerdict "permission deny, or an unrecognised answer -- nothing is granted, and a re-wait finds the real answer"

## ---------------------------------------------------------------------------
## 14. allow-session: every exact retry in the session, and another member in the
##     same session is not covered by it.
## ---------------------------------------------------------------------------
rigStart verdict-allow-session no
rigTarget="$rigScenarioDir/ws/OUT/r.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdS="$( rigRefusalId )"
rigAskPermission rig-session "$rigIdS" "allow-session"
rigAssert "the tooling wrote a session grant"              "$( rigLineOf 'GRANT: ' )" "GRANT: session $rigIdS"
rigAssert "the first retry is admitted"                    "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigAssert "the second retry is admitted"                   "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigAssert "another member in the same session is not"      "$( ( cd "$rigScenarioDir/ws" && printf '{"path":"%s","content":"x"}' "$rigTarget" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID MDAT_SPAWN_SESSION_ID=rig-session RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT=magic-developer bash "$rigHarness" --intern-tool Write --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws/IN" 2>/dev/null | head -1 ) )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigVerdict "permission allow-session -- the session's member only, every exact retry"

## ---------------------------------------------------------------------------
## 15. The asking account never answers its own permission: addressed to itself
##     and answered by itself, nothing is granted.
## ---------------------------------------------------------------------------
rigStart self-answer no
rigTarget="$rigScenarioDir/ws/OUT/w.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdW="$( rigRefusalId )"
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"question"},{"ts":"1700000001.000200","user":"URIGSELF1","text":"allow-once","thread_ts":"1700000001.000101"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTool rig-session RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"URIGSELF1\",\"refusal_id\":\"$rigIdW\",\"reason\":\"r\",\"task_ref\":\"t\"}"
rigAssert "a self-answer is not a verdict"                 "$( rigLineOf 'VERDICT: ' )" "VERDICT: RETURNED"
rigAssert "and says why"                                   "$( rigHolds "$rigScenarioDir/out" 'the answer came from the account that asked' )" yes
rigAssert "no grant is written"                            "$( rigLineOf 'GRANT: ' )" "no-GRANT: line"
rigAssert "the retry is still refused"                     "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigVerdict "no self-approval -- the asking account's own answer grants nothing"

rigStart self-answer-nested no
: > "$rigScenarioDir/post-nested"
rigTarget="$rigScenarioDir/ws/OUT/w.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdW="$( rigRefusalId )"
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"question"},{"ts":"1700000001.000200","user":"URIGSELF1","text":"allow-once","thread_ts":"1700000001.000101"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTool rig-session RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"URIGSELF1\",\"refusal_id\":\"$rigIdW\",\"reason\":\"r\",\"task_ref\":\"t\"}"
rigAssert "a nested user ahead of the sender does not hide the sender" "$( rigLineOf 'VERDICT: ' )" "VERDICT: RETURNED"
rigAssert "no grant is written"                            "$( rigLineOf 'GRANT: ' )" "no-GRANT: line"
rigStart self-unknown no
: > "$rigScenarioDir/post-nouser"
rigTarget="$rigScenarioDir/ws/OUT/w.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdW="$( rigRefusalId )"
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGBOT01","text":"question"},{"ts":"1700000001.000200","user":"URIGOWNER","text":"allow-once","thread_ts":"1700000001.000101"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTool rig-session RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"URIGOWNER\",\"refusal_id\":\"$rigIdW\",\"reason\":\"r\",\"task_ref\":\"t\"}"
rigAssert "an unknown asking account takes no answer"      "$( rigLineOf 'VERDICT: ' )" "VERDICT: RETURNED"
rigAssert "and says why"                                   "$( rigHolds "$rigScenarioDir/out" 'the asking account could not be established' )" yes
rigAssert "no grant is written"                            "$( rigLineOf 'GRANT: ' )" "no-GRANT: line"
rigVerdict "the asking account is read from the send itself, and unknown means no verdict"

## ---------------------------------------------------------------------------
## 16. A reply whose head carries annotations still reads its first word.
## ---------------------------------------------------------------------------
rigStart annotated-reply no
rigTarget="$rigScenarioDir/ws/OUT/n.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdN="$( rigRefusalId )"
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGBOT01","text":"question"},{"ts":"1700000001.000200","user":"URIGOWNER","text":"allow-once","thread_ts":"1700000001.000101","reactions":[{"name":"eyes","count":1,"users":["URIGOTHER"]}]}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTool rig-session RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"URIGOWNER\",\"refusal_id\":\"$rigIdN\",\"reason\":\"r\",\"task_ref\":\"t\"}"
rigAssert "the annotated reply is still the verdict"      "$( rigLineOf 'VERDICT: ' )" "VERDICT: allow-once"
rigVerdict "an annotated reply head is skipped to its first word"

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
	local waitLeft=20
	while [ -z "$( rigPendingId )" ] && [ "$waitLeft" -gt 0 ] ; do sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
}

## ---------------------------------------------------------------------------
## 17. SYNC: an escalation to the coordinator waits until the coordinator answers
##     through the team operation; that same session resumes and the grant is used.
## ---------------------------------------------------------------------------
rigStart answer-by-coordinator no
rigTarget="$rigScenarioDir/ws/OUT/c.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdC="$( rigRefusalId )"
rigAskMember rig-session "$rigIdC" magic-coordinator
rigPending="$( rigPendingId )"
sleep 3
rigAssert "before the answer, the call has not returned"   "$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned )" waiting
rigAssert "and its record is open"                         "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" reply-pending
rigAssert "it names the member it asks among its addressees, by its member name" "$( LC_ALL=C awk -F': ' '$1 == "addressees" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" magic-coordinator
rigOp --answer-escalation magic-developer "$rigPending" allow-once
rigAssert "a member it is not addressed to cannot answer"  "$( rigHolds "$rigScenarioDir/op.err" 'cannot answer it' )" yes
## The coordinator answers from its own session, with the coordinator's form.
RIG_OP_AGENT=magic-coordinator
rigOp --answer-escalation magic-coordinator "$rigPending" allow-forever
rigAssert "a verdict outside the kind is refused"          "$( rigHolds "$rigScenarioDir/op.err" 'is not a verdict of this permission' )" yes
RIG_OP_SESSION="" ; rigOp --answer-escalation magic-coordinator "$rigPending" allow-once ; RIG_OP_SESSION="rig-coordinator-session"
rigAssert "an answer from a caller with no session id is refused" "$( rigHolds "$rigScenarioDir/op.err" 'carries no session id' )" yes
RIG_OP_SESSION="rig-session" ; rigOp --answer-escalation magic-coordinator "$rigPending" allow-once ; RIG_OP_SESSION="rig-coordinator-session"
rigAssert "an answer from the asking session itself is refused" "$( rigHolds "$rigScenarioDir/op.err" 'asked from this same session' )" yes
RIG_OP_AGENT=magic-tester ; rigOp --answer-escalation magic-coordinator "$rigPending" allow-once ; RIG_OP_AGENT=magic-coordinator
rigAssert "another member's session answering as the coordinator is refused" "$( rigHolds "$rigScenarioDir/op.err" 'this session acts as magic-tester, so it cannot act as magic-coordinator' )" yes
rigAssert "the record is still open"                       "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" reply-pending
rigOp --answer-escalation magic-coordinator "$rigPending" allow-once
## An answered record is retired to pending/closed/ (retention), so the answered one is read where it now stands.
rigAssert "the answering session is recorded"      "$( LC_ALL=C awk -F': ' '$1 == "answered-session" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/closed/$rigPending.md" "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" 2> /dev/null )" rig-coordinator-session
rigAssert "the coordinator's answer is applied"            "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending answered" )" yes
rigAssert "and the grant is written from the record"       "$( rigHolds "$rigScenarioDir/op.out" "GRANT: once $rigIdC" )" yes
rigAssert "the waiting call ended on the answer"           "$( rigAskFinish 45 )" yes
## This scenario gives the question no thread to read, so what ended the call is the record
## the team operation closed, and nothing a thread held.
rigAssert "with its thread unreadable all along: the answer came by the record alone" "$( rigHolds "$rigScenarioDir/err" 'rig_no_replies' )" yes
rigAssert "it returned RECEIVED"                           "$( rigFirstLine "$rigScenarioDir/out" )" "ASK-RESULT: RECEIVED"
rigAssert "with the verdict"                               "$( rigLineOf 'VERDICT: ' )" "VERDICT: allow-once"
rigAssert "and who gave it"                                "$( rigLineOf 'ANSWERED-BY: ' )" "ANSWERED-BY: magic-coordinator"
rigAssert "the same session's exact retry passes"          "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigOp --answer-escalation magic-coordinator "$rigPending" deny
rigAssert "an answered escalation takes no second answer"  "$( rigHolds "$rigScenarioDir/op.err" 'is not open' )" yes
RIG_OP_AGENT=""
rigOp --read-escalation magic-tester "$rigPending"
rigAssert "read returns the recorded verdict"              "$( rigHolds "$rigScenarioDir/op.out" 'VERDICT: allow-once' )" yes
rigVerdict "sync escalation -- waits for the coordinator's answer, resumes the same session, uses the grant"

## ---------------------------------------------------------------------------
## 17b. The same with the question's thread readable and quiet. The member's name among the
##      addressees has the thread read for its own reply; the answer given through the team
##      operation is in no thread, and still ends the waiting call when it is given: within
##      the call's round, a minute long, never at the end of it.
## ---------------------------------------------------------------------------
rigStart answer-by-coordinator-thread no
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"question"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTarget="$rigScenarioDir/ws/OUT/t.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdT="$( rigRefusalId )"
rigAskMember rig-session "$rigIdT" magic-coordinator
rigPending="$( rigPendingId )"
sleep 3
rigAssert "control: the call waits, and its record names the member among its addressees" \
	"$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned ):$( LC_ALL=C awk -F': ' '$1 == "addressees" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" "waiting:magic-coordinator"
RIG_OP_AGENT=magic-coordinator
rigOp --answer-escalation magic-coordinator "$rigPending" allow-once
RIG_OP_AGENT=""
rigAssert "the waiting call ended on the answer given through the operation, within its round" "$( rigAskFinish 45 )" yes
rigAssert "its thread was read for the member's own reply, and no read of it failed" "$( [ "$( rigCalls conversations.replies )" -gt 0 ] && printf read || printf unread ):$( rigHolds "$rigScenarioDir/err" 'rig_no_replies' )" "read:no"
rigAssert "it returned RECEIVED, with the verdict and who gave it" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigLineOf 'VERDICT: ' ):$( rigLineOf 'ANSWERED-BY: ' )" "ASK-RESULT: RECEIVED:VERDICT: allow-once:ANSWERED-BY: magic-coordinator"
rigAssert "the same session's exact retry passes"          "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigVerdict "sync escalation, its thread readable -- the answer through the operation ends the waiting call within its round"

## 17c. An asking call cut short leaves its ask open; answered through the team operation
##      after that, the answer is returned to the requester by a later Wait on the ask.
rigStart answer-later-wait no
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"question"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigTarget="$rigScenarioDir/ws/OUT/l.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigAskMember rig-session "$( rigRefusalId )" magic-coordinator
rigPending="$( rigPendingId )"
sleep 3
rigAskFinish 0 > /dev/null
rigAssert "an asking call cut short leaves its ask open"   "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" 2>/dev/null )" reply-pending
RIG_OP_AGENT=magic-coordinator
rigOp --answer-escalation magic-coordinator "$rigPending" allow-session
RIG_OP_AGENT=""
rigTool rig-session Wait "{\"sources\":\"ask:$rigPending\",\"timeout\":\"30\"}"
rigAssert "a later Wait returns the answer to the requester" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigHolds "$rigScenarioDir/out" 'ASK-RESULT: RECEIVED' ):$( rigLineOf 'VERDICT: ' )" "WAIT-RESULT: RECEIVED:yes:VERDICT: allow-session"
rigVerdict "a call cut short -- a later Wait returns the answer given through the operation"

## ---------------------------------------------------------------------------
## 18. The asking member cannot answer its own escalation through the operation.
## ---------------------------------------------------------------------------
rigStart answer-by-asker no
rigTarget="$rigScenarioDir/ws/OUT/a.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
## A question is never left with its own asker when it is asked: the route sends it to one who
## holds the refused call. So it is asked of the coordinator, who holds the target, and its
## record is then addressed to the asker itself, as a record from before the route may be.
rigAskMember rig-session "$( rigRefusalId )" magic-coordinator
rigPending="$( rigPendingId )"
LC_ALL=C sed "s/^address-to: .*\$/address-to: $rigMember/" "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" > "$rigScenarioDir/record.rig" \
	&& mv -f "$rigScenarioDir/record.rig" "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
rigAssert "control: the record is addressed to its own asker" "$( LC_ALL=C awk -F': ' '$1 == "address-to" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" "$rigMember"
rigOp --answer-escalation "$rigMember" "$rigPending" allow-session
rigAssert "the asker's own answer is refused"              "$( rigHolds "$rigScenarioDir/op.err" 'cannot answer it' )" yes
rigAssert "the call is still waiting"                      "$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned )" waiting
rigAskFinish 0 > /dev/null
rigVerdict "no self-answer through the operation"

## ---------------------------------------------------------------------------
## 18b. The coordinator answers a question addressed to another member, on its
##      behalf, with --answer-escalation; the member form stays the addressee's.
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
RIG_OP_AGENT=magic-coordinator
rigOp --answer-escalation magic-coordinator "$rigPending" allow-once
rigAssert "the coordinator, not the addressee, answers only where it holds the authority over the run that asked: before that, the authority is asked for and nothing is done" "$( rigHolds "$rigScenarioDir/op.err" 'which magic-coordinator does not hold, so nothing was done' )" yes
## The asking run reports to the coordinator, which so holds the authority to answer its
## questions on another's behalf (F6.10, AgentsTools.Authority.include).
printf -- '---\nsession-id: rig-session\nspawn-id: rig-session\nhost: %s\nowner: %s\nreports-to: magic-coordinator\nstatus: spawn-started\n---\n\n# Spawn session\n' \
	"$( hostname -s 2>/dev/null || echo unknown )" "$rigMember" > "$rigScenarioDir/ws/.local/agents/spawned/rig-session/rig-session.spawn.md"
rigOp --answer-escalation magic-coordinator "$rigPending" allow-once
rigAssert "its own form answers on the addressee's behalf" "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending answered" )" yes
rigAssert "signed by the coordinator, with the grant"      "$( rigHolds "$rigScenarioDir/op.out" 'ANSWERED-BY: magic-coordinator' ):$( rigHolds "$rigScenarioDir/op.out" "GRANT: once $rigIdB" )" "yes:yes"
RIG_OP_AGENT=""
rigAssert "the waiting call ended on the answer"           "$( rigAskFinish 45 )" yes
rigAssert "with who gave it"                               "$( rigLineOf 'ANSWERED-BY: ' )" "ANSWERED-BY: magic-coordinator"
: > "$rigTmp/ps.list"
rigVerdict "answer on behalf -- the coordinator, not the addressee, answers where it holds the authority"

## ---------------------------------------------------------------------------
## 18c. No approving what you don't hold: the coordinator's allow for a target outside
##      everything it holds is not applied; the ask goes up to the human-owner through
##      the forward, and the call waits on.
## ---------------------------------------------------------------------------
rigStart answer-not-held no
mkdir -p "$rigScenarioDir/outside"
rigTarget="$rigScenarioDir/outside/n.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdN="$( rigRefusalId )"
## Asked while the coordinator holds the target, so the question is its to answer: the route
## asks only one who holds the call. By the time it answers, it holds the target no longer.
cp "$rigScenarioDir/ws/.local/agents/permissions.registry" "$rigScenarioDir/registry.before"
printf 'magic-coordinator:ws:workspace:Edit(/%s/outside/**)\n' "$rigScenarioDir" >> "$rigScenarioDir/ws/.local/agents/permissions.registry"
rigAskMember rig-session "$rigIdN" magic-coordinator
rigPending="$( rigPendingId )"
cat "$rigScenarioDir/registry.before" > "$rigScenarioDir/ws/.local/agents/permissions.registry"
rigAssert "control: it was asked of the coordinator, while the coordinator held the target" "$( LC_ALL=C awk -F': ' '$1 == "address-to" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" magic-coordinator
RIG_OP_AGENT=magic-coordinator
rigOp --answer-escalation magic-coordinator "$rigPending" allow-session
RIG_OP_AGENT=""
rigAssert "the allow is not applied, it is rerouted"      "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending rerouted" )" yes
rigAssert "up to the human-owner"                          "$( rigHolds "$rigScenarioDir/op.out" 'ADDRESS-TO: human-owner' )" yes
rigAssert "through the forward"                            "$( [ -n "$( LC_ALL=C awk -F': ' '$1 == "forward-ts" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )" ] && printf yes || printf no )" yes
rigAssert "no grant was written"                           "$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-session/grants" ] && printf yes || printf no )" no
rigAssert "the call is still waiting"                      "$( kill -0 "$rigAskPid" 2>/dev/null && printf waiting || printf returned )" waiting
rigAskFinish 0 > /dev/null
rigVerdict "an allow from an approver who does not hold it goes up the chain"

## ---------------------------------------------------------------------------
## 18d. An ask addressed to a routine: recorded for the routine's executors and posted
##      nowhere, listed by the routine's input scan, answered by an executor only; the
##      asking call's own wait ends on the answer, and so does a later Wait. A rig HOME,
##      so no other workspace of this machine is scanned.
## ---------------------------------------------------------------------------
rigStart ask-routine no
rigRealHome="$HOME"
export HOME="$rigScenarioDir/home"
mkdir -p "$HOME"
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
	local waitLeft=20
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
rigAssert "with who holds it, the executor first"          "$( LC_ALL=C sed -n 's/^holders: //p' "$rigScenarioDir/op.out" | head -1 | LC_ALL=C awk '/^magic-coordinator [a-z]/ && / human-owner human-owner$/ { print "executor-first" ; next ; } { print ; }' )" executor-first
RIG_OP_AGENT=magic-developer ; RIG_OP_SESSION=rig-developer-session
rigOp --answer-escalation magic-developer "$rigPendingE" allow-once
rigAssert "a non-executor cannot answer it"                "$( rigHolds "$rigScenarioDir/op.err" 'cannot answer it' ):$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigRecordE" )" "yes:reply-pending"
RIG_OP_AGENT=magic-coordinator ; RIG_OP_SESSION=rig-coordinator-session
rigOp --answer-escalation magic-coordinator "$rigPendingE" allow-once
rigAssert "the coordinator, as its executor, answers it"   "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPendingE answered" ):$( rigHolds "$rigScenarioDir/op.out" "GRANT: once $rigIdE" )" "yes:yes"
rigAssert "the asking call's own wait ended on the answer" "$( rigAskFinish 75 )" yes
rigAssert "with the verdict and who gave it"               "$( rigLineOf 'VERDICT: ' ):$( rigLineOf 'ANSWERED-BY: ' )" "VERDICT: allow-once:ANSWERED-BY: magic-coordinator"
rigAssert "the exact retry passes"                         "$( rigWriteCall rig-session "$rigTargetE" )" "$( rigOkLine "$rigTargetE" )"
rigTargetW="$rigScenarioDir/ws/OUT/w2.txt"
rigWriteCall rig-session "$rigTargetW" > /dev/null
rigIdW="$( rigRefusalId )"
rigAskRoutine rig-session "$rigIdW" "May this task also write the second refused report?"
rigPendingW="$( rigPendingIdOf "$rigIdW" )"
rigAskFinish 0 > /dev/null
rigAssert "an asking call cut short leaves its ask open"   "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPendingW.md" 2>/dev/null )" reply-pending
rigOp --answer-escalation magic-coordinator "$rigPendingW" allow-session
rigTool rig-session Wait "{\"sources\":\"ask:$rigPendingW\",\"timeout\":\"30\"}"
rigAssert "a later Wait returns the answer to the requester" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigHolds "$rigScenarioDir/out" 'ASK-RESULT: RECEIVED' ):$( rigLineOf 'VERDICT: ' )" "WAIT-RESULT: RECEIVED:yes:VERDICT: allow-session"
rigOp --intern-op-permission-escalation-input-scan magic-coordinator
rigAssert "answered, neither is listed any more"           "$( LC_ALL=C grep -c '^## permission ask ' "$rigScenarioDir/op.out" ):$( rigHolds "$rigScenarioDir/op.out" '(none)' )" "0:yes"
## The ask's wait is the session's Wait and reads the session's own sources (the owner DM among them), so reads are made; a post never is.
rigAssert "and no message was posted at all"               "$( LC_ALL=C grep -c -x 'chat.postMessage' "$RIG_CURL_LOG" )" 0
RIG_OP_AGENT=""
export HOME="$rigRealHome"
rigVerdict "an ask to a routine -- recorded with no DM, scanned, answered by its executor only, returned by the wait"

## ---------------------------------------------------------------------------
## 19. RequestPermission for one call alone: what another participant running in the session
##     holds is refused with a comment naming them, and the explicit escalate asks it as it is.
## ---------------------------------------------------------------------------
rigStart held-by-participant no
printf 'magic-coordinator:ws:workspace:Write(/%s/**)\n' "$rigScenarioDir/ws" >> "$rigScenarioDir/ws/.local/agents/permissions.registry"
## The session's two spawn records: the asker's, and a colleague's, both of the one coworking
## session rig-cow. The colleague runs, and holds a session grant on the call asked for.
rigHeldTarget="$rigScenarioDir/ws/OUT/held.txt"
rigSpawnRecord(){ ## directory, spawn id, owner
	mkdir -p "$rigScenarioDir/ws/.local/agents/spawned/$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nstatus: spawn-started\nowner: %s\n---\n\n# Spawn session\n' "$1" "$2" "$( hostname -s 2>/dev/null || printf rig-host )" "$3" \
		> "$rigScenarioDir/ws/.local/agents/spawned/$1/$2.spawn.md"
}
rigSpawnRecord rig-cow rig-session magic-tester
rigSpawnRecord rig-cow rig-dev magic-developer
printf '%s rig-run --session-id rig-dev\n' 900111 >> "$rigTmp/ps.list"
## The colleague's own refusal and its session grant, in the store of the session they share.
( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT MMDAPP="$rigScenarioDir/ws" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-refusal-log magic-developer \
	--session-id rig-cow --tool Write --target "$rigHeldTarget" --reason rig ) > "$rigScenarioDir/op.out" 2> "$rigScenarioDir/op.err"
rigHeldRefusal="$( LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/op.out" | head -1 )"
rigAssert "control: the colleague's refusal is recorded in the session they share" "$( [ -n "$rigHeldRefusal" ] && printf yes || printf no )" yes
( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT MMDAPP="$rigScenarioDir/ws" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-open human-owner \
	--session-id rig-cow --refusal-id "$rigHeldRefusal" --kind session ) > "$rigScenarioDir/grant.out" 2> "$rigScenarioDir/grant.err"
rigAssert "control: the human-owner opens the colleague's session grant on that call" \
	"$( LC_ALL=C sed -n 's/^\(GRANT: .*\)$/\1/p' "$rigScenarioDir/grant.out" | head -1 )" "GRANT: session $rigHeldRefusal"
## The asker's own refusal of the very same call, then the ask for one call alone.
rigTool rig-session Write "{\"path\":\"$rigHeldTarget\",\"content\":\"x\"}"
rigAskId="$( rigRefusalId )"
rigAskPosts="$( rigCalls chat.postMessage )"
rigTool rig-session RequestPermission "{\"to\":\"human-owner\",\"question\":\"May this task write the refused file?\",\"address_to\":\"human-owner\",\"refusal_id\":\"$rigAskId\",\"reason\":\"the task report goes there\",\"task_ref\":\"dispatch-rig\"}"
rigAssert "a call a running participant holds: nothing was asked, and the correction names them" \
	"$( LC_ALL=C grep -c '^CORRECTION: RequestPermission: nothing was asked\. A participant who is running in this session already holds what you ask for: Write on ' "$rigScenarioDir/out" ):$( rigHolds "$rigScenarioDir/out" 'held by magic-developer' ):$(( $( rigCalls chat.postMessage ) - rigAskPosts ))" \
	"1:yes:0"
rigAssert "and it names the explicit parameter" "$( rigHolds "$rigScenarioDir/out" 'escalate true' )" yes
## The same call with escalate: asked as it stands, answered as any permission question is.
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGBOT01","text":"question"},{"ts":"1700000001.000200","user":"URIGOWNER","text":"allow-once","thread_ts":"1700000001.000101"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigAskPosts="$( rigCalls chat.postMessage )"
rigTool rig-session RequestPermission "{\"to\":\"human-owner\",\"question\":\"May this task write the refused file?\",\"address_to\":\"human-owner\",\"refusal_id\":\"$rigAskId\",\"reason\":\"the task report goes there\",\"task_ref\":\"dispatch-rig\",\"escalate\":true}"
rigAssert "with escalate true the same call is asked as it stands, and posted" \
	"$( rigFirstLine "$rigScenarioDir/out" ):$( [ $(( $( rigCalls chat.postMessage ) - rigAskPosts )) -ge 1 ] && printf posted || printf silent ):$( rigHolds "$rigScenarioDir/out" 'held by magic-developer' )" \
	"ASK-RESULT: RECEIVED:posted:no"
rigVerdict "one call asked alone -- held by a running participant it is refused, and escalate asks it"

## 20. Forward: the coordinator forwards to the human-owner, and the human-owner's
##     reply in the forward's thread is the verdict for the original request.
## ---------------------------------------------------------------------------
rigStart forward no
printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
rigTarget="$rigScenarioDir/ws/OUT/f.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdF="$( rigRefusalId )"
rigAskMember rig-session "$rigIdF" magic-coordinator
rigPending="$( rigPendingId )"
rigOp --forward-escalation magic-developer "$rigPending"
rigAssert "only the addressee forwards"                    "$( rigHolds "$rigScenarioDir/op.err" 'cannot forward it' )" yes
rigOp --forward-escalation magic-coordinator "$rigPending"
rigAssert "the forward is posted and recorded"             "$( rigHolds "$rigScenarioDir/op.out" "ESCALATION: $rigPending forwarded" )" yes
rigForwardTs="$( LC_ALL=C awk -F': ' '$1 == "forward-ts" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" )"
rigAssert "the record names the forward's thread"          "$( [ -n "$rigForwardTs" ] && printf yes || printf no )" yes
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"forwarded"},{"ts":"1700000009.000900","user":"URIGOWNER","text":"allow-session","thread_ts":"%s"}],"has_more":false}\n' "$rigForwardTs" "$rigForwardTs" > "$rigScenarioDir/replies.json"
rigAssert "the waiting call ended on the human-owner's answer" "$( rigAskFinish 90 )" yes
rigAssert "with the verdict"                               "$( rigLineOf 'VERDICT: ' )" "VERDICT: allow-session"
rigAssert "given by the human-owner's account"             "$( rigLineOf 'ANSWERED-BY: ' )" "ANSWERED-BY: URIGOWNER"
rigAssert "the grant is for the original refusal"          "$( rigLineOf 'GRANT: ' )" "GRANT: session $rigIdF"
rigAssert "the same session's retry passes"                "$( rigWriteCall rig-session "$rigTarget" )" "$( rigOkLine "$rigTarget" )"
rigVerdict "forward -- the human-owner's answer resolves the original request"

## 19b. With both threads unanswered, the reason read out is the forward thread's own.
rigStart forward-reason no
printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
rigTarget="$rigScenarioDir/ws/OUT/r.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigAskMember rig-session "$( rigRefusalId )" magic-coordinator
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
rigOp --read-escalation magic-tester "$rigPending"
rigAssert "control: the question thread alone gives its own reason" "$( rigHolds "$rigScenarioDir/op.out" 'VERDICT-REASON: the answer came from the account that asked' )" yes
rigOp --forward-escalation magic-coordinator "$rigPending"
rigForwardTs="$( rigPendingField forward-ts )"
[ -n "$rigForwardTs" ] || rigRefuse "the forward was not recorded, so its thread was never read"
## The forward thread holds a reply naming no answer, which carries no reason of its own.
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"forwarded"},{"ts":"1700000009.000900","user":"URIGOWNER","text":"maybe later","thread_ts":"%s"}],"has_more":false}\n' \
	"$rigForwardTs" "$rigForwardTs" > "$rigScenarioDir/replies.$rigForwardTs.json"
rigOp --read-escalation magic-tester "$rigPending"
rigAssert "control: the read is still open and returned"   "$( rigHolds "$rigScenarioDir/op.out" 'VERDICT: RETURNED' )" yes
rigAssert "the reason shown is not the question thread's" "$( rigHolds "$rigScenarioDir/op.out" 'VERDICT-REASON: the answer came from the account that asked' )" no
rigAskFinish 0 > /dev/null
rigVerdict "forward -- the reason read out belongs to the forward thread"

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
printf -- '---\nstatus: dispatch-started\nowner: %s\nsession-id: rig-session\ntracks: task-rig.md\naccess-control: participants:allow-write:%s:magic-coordinator:20260928T2200Z,participants:allow-write:%s:%s:20260928T2200Z,participants:allow-once:%s:magic-coordinator:20260928T2200Z\n---\n\n# Dispatch\n' \
	"$rigMember" "$rigPlanA" "$rigPlanSelf" "$rigMember" "$rigPlanOnce" | rigOwnerData="$rigScenarioDir/ws/DATA" rigOwnerBoardPut running "dispatch-rig.md"
rigOwnerData="$rigScenarioDir/ws/DATA" rigOwnerBoardWrite pending "task-rig.md" -- '---\nstatus: task\nowner: %s\naccess-control: participants:allow-write:%s:magic-coordinator:20260928T2200Z\n---\n\n# Task\n' "$rigMember" "$rigPlanB"
RIG_DATA_ROOT="$rigScenarioDir/ws/DATA"
rigAssert "a planned allow on the dispatch admits its exact call" "$( rigWriteCall rig-session "$rigPlanA" )" "$( rigOkLine "$rigPlanA" )"
rigAssert "a planned allow on the tracked item admits too" "$( rigWriteCall rig-session "$rigPlanB" )" "$( rigOkLine "$rigPlanB" )"
rigAssert "an allow the member planned for itself admits nothing" "$( rigWriteCall rig-session "$rigPlanSelf" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanSelf"
rigAssert "a planned entry that is not session-wide admits nothing" "$( rigWriteCall rig-session "$rigPlanOnce" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanOnce"
rigAssert "another session does not get the plan"          "$( rigWriteCall rig-other "$rigPlanA" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanA"
RIG_DATA_ROOT=""
rigAssert "with no team data store, no planned allow is read" "$( rigWriteCall rig-session "$rigPlanA.2" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigPlanA.2"
RIG_DATA_ROOT="$rigScenarioDir/ws/DATA"
rigAssert "control: the planned path under the store is readable again" "$( rigWriteCall rig-session "$rigPlanA" )" "$( rigOkLine "$rigPlanA" )"
RIG_DATA_ROOT=""
rigVerdict "planned allows -- dispatch and tracked item, session-wide, never self-planned"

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
rigAssert "one post was made"                              "$( rigCalls chat.postMessage )" 1
rigAssert "the post has host and workspace after the id"   "$( rigHolds "$rigScenarioDir/post.1" "refusal-id: \`$rigIdG\` · where: $( hostname -s ) / ws" )" yes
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
