#!/usr/bin/env bash
## Behavioural check on a permission question answered in its thread: the verdict word of the addressee
## becomes a grant the tooling writes from the refusal record, a deny or an unclassifiable answer grants
## nothing, the asking account never answers itself, and a call a running participant already holds is not
## asked. Run through --intern-tool, the path the myx.distro MCP stub uses. Offline: a Slack-shaped fake curl
## is first on PATH, a ps that lists the rig's own runs only is beside it, and every scenario runs in its own
## workspace under this check's temp tree.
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
rigTmp="$( rigTempDir AgentsHarnessPermissionVerdictCheck )" || exit 1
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

## A permission question for one refusal, answered in its thread by the addressee.
rigAskPermission(){ ## session id, refusal id, reply text
	printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGBOT01","text":"question"},{"ts":"1700000001.000200","user":"URIGOWNER","text":"%s","thread_ts":"1700000001.000101"}],"has_more":false}\n' "$3" > "$rigScenarioDir/replies.json"
	rm -f "$rigScenarioDir/posts"
	rigTool "$1" RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"URIGOWNER\",\"refusal_id\":\"$2\",\"reason\":\"the task report goes there\",\"task_ref\":\"dispatch-rig\"}"
}
## A reply in a question's thread is queued in that thread's comms-cache outbox, one line a post, for the comms
## loop to push (AgentsTools.CommsCache.include); the rig runs no comms loop, so a reply is read where it is queued.
rigOutboxLines(){
	cat "$rigScenarioDir"/ws/.local/cache/comms/slack/*/outbox.messages.txt 2> /dev/null || :
}
## The asking member's own Slack account, as its sends keep it (AgentsToolsCommsCacheSlackAccount): one of the
## team's own accounts, so the outbound contact gate lets a question be addressed to it.
rigOwnAccount(){ ## user id
	mkdir -p "$rigScenarioDir/ws/.local/cache/comms/slack"
	printf '%s %s\n' "$( date +%s )" "$1" > "$rigScenarioDir/ws/.local/cache/comms/slack/.user-id-$rigMember.txt"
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
## The deny it applied is confirmed by the answered mark on the question, a reaction: no reply is posted or queued for it.
rigAssert "and the re-wait posts nothing itself, and marks the question answered" \
	"$( cat "$rigScenarioDir/posts" ):$( rigOutboxLines | LC_ALL=C grep -c 'chat.postMessage' ):$( rigHolds "$rigScenarioDir/reactions" '1700000001.000101 white_check_mark' )" "1:0:yes"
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
rigOwnAccount URIGSELF1
rigTarget="$rigScenarioDir/ws/OUT/w.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdW="$( rigRefusalId )"
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"question"},{"ts":"1700000001.000200","user":"URIGSELF1","text":"allow-once","thread_ts":"1700000001.000101"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
## A reply by the question's own poster is no answer (AgentsSlackThreadAnswers.awk), so the ask stays open: its wait
## round, a workspace setting, is short.
printf 'WAIT_ROUND_SECONDS=20\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
rigTool rig-session RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"URIGSELF1\",\"refusal_id\":\"$rigIdW\",\"reason\":\"r\",\"task_ref\":\"t\"}"
rigAssert "a self-answer is not a verdict: the ask waits on" "$( rigFirstLine "$rigScenarioDir/out" | cut -c1-19 ):$( rigLineOf 'VERDICT: ' )" "ASK-RESULT: TIMEOUT:no-VERDICT: line"
rigAssert "and its record is still open"                   "$( LC_ALL=C awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending"/*.md 2> /dev/null )" reply-pending
rigAssert "no grant is written"                            "$( rigLineOf 'GRANT: ' )" "no-GRANT: line"
rigAssert "the retry is still refused"                     "$( rigWriteCall rig-session "$rigTarget" )" "ERROR: path not in the allowed write-root set -- it may still be readable: $rigTarget"
rigVerdict "no self-approval -- the asking account's own answer grants nothing"

rigStart self-answer-nested no
rigOwnAccount URIGSELF1
: > "$rigScenarioDir/post-nested"
rigTarget="$rigScenarioDir/ws/OUT/w.txt"
rigWriteCall rig-session "$rigTarget" > /dev/null
rigIdW="$( rigRefusalId )"
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"question"},{"ts":"1700000001.000200","user":"URIGSELF1","text":"allow-once","thread_ts":"1700000001.000101"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
## A reply by the question's own poster is no answer (AgentsSlackThreadAnswers.awk), so the ask stays open: its wait
## round, a workspace setting, is short.
printf 'WAIT_ROUND_SECONDS=20\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
rigTool rig-session RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file?\",\"address_to\":\"URIGSELF1\",\"refusal_id\":\"$rigIdW\",\"reason\":\"r\",\"task_ref\":\"t\"}"
rigAssert "a nested user ahead of the sender does not hide the sender" "$( rigFirstLine "$rigScenarioDir/out" | cut -c1-19 ):$( rigLineOf 'VERDICT: ' )" "ASK-RESULT: TIMEOUT:no-VERDICT: line"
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

## ---------------------------------------------------------------------------
## 19. RequestPermission for one call alone: what another participant running in the session
##     holds is refused with a comment naming them, and the explicit escalate asks it as it is.
## ---------------------------------------------------------------------------
rigStart held-by-participant no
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


rigUnknown="$( cat "$rigTmp"/*/curl.log 2>/dev/null | LC_ALL=C awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' )"
rigAssert "no request went anywhere but a Slack method"    "$rigUnknown" 0
rigVerdict "offline -- every request was answered by the fake"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_PERMISSION: OK (%d scenarios, %d assertions, offline)\n' "$rigScenarioCount" "$rigPassCount"
