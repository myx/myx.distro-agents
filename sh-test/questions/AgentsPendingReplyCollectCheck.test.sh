#!/usr/bin/env bash
## Check of --intern-op-pending-reply-collect, the collector of answers nobody waits on, offline, no model. See MAGIC.md.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
## The name of the address field, read where it is held, so a rename is one line there.
rigReportsTo="$( sed -n 's/^agentsRunRouteField="\(.*\)"$/\1/p' "$rigHere/member/AgentsTools.RunRoute.decl.include" )"
[ -n "$rigReportsTo" ] || { echo "⛔ ERROR: the package names no field for where a run reports to (agentsRunRouteField) -- nothing is read from a record without its own header name" >&2 ; exit 1 ; }
rigMember="magic-tester"

. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-copy.include.sh" || rigRefuse "the rig's copy helper is missing from the package: sh-test/check-fixtures/rig-copy.include.sh"
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to read under"
rigTmp="$( mkdir -p "$MMDAPP/.local/temp" && mktemp -d "$MMDAPP/.local/temp/AgentsPendingReplyCollectCheck.XXXXXX" )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/tmp"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
## A model call anywhere would reach one of these first, and it only logs.
for rigModel in claude codex ; do
	printf '#!/bin/sh\necho "%s $*" >> "%s/model-calls"\nexit 1\n' "$rigModel" "$rigTmp" > "$rigTmp/bin/$rigModel"
done
chmod +x "$rigTmp/bin/"*
## the rig's ps answers the host listing from its own list, one `<pid> <command line>` a line
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
## the parent's run is alive by a listed line with its --session-id; a session route goes to a member running there
printf '1 rig-run --session-id rig-parent-id\n' > "$rigTmp/ps.list"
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
PATH="$rigTmp/bin:/usr/bin:/bin"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH, so this check would read the host's process list"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHolds(){ ## file, fixed string
	grep -q -F -- "$2" "$1" 2>/dev/null && printf yes || printf no
}

rigScenarioDir=""
rigStart(){ ## scenario directory name
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/.local/agents/pending" "$rigScenarioDir/data"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigScenarioDir/ws/.local/.agents/$rigMember.agent.env"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
}
rigRecord(){ ## id, question ts, tag, session, kind (empty for a plain question), thread ts (default: the shared thread below)
	{
		printf -- '---\nstatus: reply-pending\nowner: %s\nhost: rig\n' "$rigMember"
		printf 'communication-channel-id: slack:human-owner\nblocked-on: reply from human-owner\nsession-id: %s\n' "$4"
		[ -z "$5" ] || printf 'kind: %s\n' "$5"
		printf 'address-to: human-owner\nchannel: CRIG00001\nquestion-ts: %s\nthread-ts: %s\n' "$2" "${6:-1700000001.000101}"
		printf 'addressees: URIGOWNER\nasking-accounts: URIGSELF1\nquestion-tag: %s\nasked-at: 2026-09-29 12:00 +0300\n---\n\n' "$3"
		printf '# Question asked\n\n# ❓ Question %s\n\nMay the rig keep report %s?\n' "$3" "$3"
	} > "$rigScenarioDir/ws/.local/agents/pending/$1.md"
}
## A question posted as the root of its own thread, then the scenario's later messages.
rigOwnReplies(){ ## later messages
	printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"Q1"}%s],"has_more":false}\n' "$1" > "$rigScenarioDir/replies.json"
}
## A thread from before questions were their own roots: opener, Q1, Q2, then the scenario's later messages.
rigReplies(){ ## later messages
	printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"opener"},{"ts":"1700000001.000102","user":"URIGSELF1","text":"Q1","thread_ts":"1700000001.000101"},{"ts":"1700000001.000103","user":"URIGSELF1","text":"Q2","thread_ts":"1700000001.000101"}%s],"has_more":false}\n' "$1" > "$rigScenarioDir/replies.json"
}
## A thread is not kept between two reads here: no reader refreshes it in a check, and one pass must see what the pass before it could not.
rigEnv(){ ## command... -- run under the scenario's workspace, with no model key and (as the runner gives every test) no background reader or collect thread of its own, which would take the same reply beside the collect this check counts
	( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u ANTHROPIC_API_KEY -u OPENAI_API_KEY \
		RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig MDAT_COLLECT_THREAD=off MDAT_COMMS_READER=off MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 \
		MDAT_DATA_ROOT="$rigScenarioDir/data" "$@" )
}
rigCollect(){ ## output name, collect arguments...
	local collectOut="$1" ; shift
	rigEnv bash "$rigTool" --intern-op-pending-reply-collect "$@" > "$rigScenarioDir/$collectOut" 2> "$rigScenarioDir/$collectOut.err"
}
## A record closed here lives in pending/closed/ : the helpers read either store.
rigRecordFile(){ ## id
	local rigRec="$rigScenarioDir/ws/.local/agents/pending/$1.md"
	[ -f "$rigRec" ] || rigRec="$rigScenarioDir/ws/.local/agents/pending/closed/$1.md"
	printf '%s' "$rigRec"
}
rigStatus(){ ## id
	awk -F': ' '$1 == "status" { print $2 ; exit ; }' "$( rigRecordFile "$1" )"
}
rigField(){ ## id, field
	LC_ALL=C awk -v keyName="$2" 'index($0, keyName ": ") == 1 { print substr($0, length(keyName) + 3) ; exit ; }' "$( rigRecordFile "$1" )"
}
rigReacted(){ ## "<ts> <name>" -- how many times that reaction was asked for
	grep -c -x -F -- "$1" "$rigScenarioDir/reactions" 2>/dev/null || :
}
rigQ1=22222222-0000-0000-0000-000000000001
rigQ2=22222222-0000-0000-0000-000000000002

echo "-- a question nobody waited on is answered: its session's collect closes it --"
rigStart answered
rigRecord "$rigQ1" 1700000001.000101 Q1 rig-sess-a "" 1700000001.000101
rigOwnReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes, keep it","thread_ts":"1700000001.000101"}'
rigCollect out --session-id rig-sess-a
rigHolds "$rigScenarioDir/out" 'COLLECT: ' | grep -q yes || rigRefuse "the collect never answered: $( grep -m1 ERROR "$rigScenarioDir/out.err" )"
rigAssert "it says answered, with the answer"             "$( rigHolds "$rigScenarioDir/out" "ANSWERED $rigQ1 Q1 | May the rig keep report Q1? | yes, keep it" )" yes
rigAssert "the record is closed as received"              "$( rigStatus "$rigQ1" )" reply-received
rigAssert "with the answer as its verdict"                "$( rigField "$rigQ1" verdict )" "yes, keep it"
rigAssert "answered by the addressee"                     "$( rigField "$rigQ1" answered-by )" URIGOWNER
rigAssert ":eyes: on the reply taken"                     "$( rigReacted '1700000001.000200 eyes' )" 1
rigAssert ":white_check_mark: once on the question, its own thread root" "$( rigReacted '1700000001.000101 white_check_mark' )" 1

## a typed question's read acknowledges the person's own message (ANSWER-TS), by the asking member's account
echo "-- a typed question answered in its thread: the read acknowledges HIS message --"
rigStart readback-ack
rigRecord "$rigQ1" 1700000001.000101 Q1 rig-sess-rb readback 1700000001.000101
rigOwnReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes","thread_ts":"1700000001.000101"}'
rigCollect readback --ended
rigAssert "the readback is answered and closed"            "$( rigStatus "$rigQ1" )" reply-received
rigAssert ":eyes: on the reply he sent, not on the question" "$( rigReacted '1700000001.000200 eyes' ):$( rigReacted '1700000001.000101 eyes' )" "1:0"
rigAssert ":white_check_mark: on the question, once"       "$( rigReacted '1700000001.000101 white_check_mark' )" 1
rigAssert "the acknowledgement is placed by his own member's account, not the bot's" \
	"$( grep -c -x -F '1700000001.000200 eyes rig-user-token-TESTER' "$rigScenarioDir/reactions.account" )" 1

echo "-- a thread from before questions were their own roots: one answered and one open --"
rigStart ended
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-sess-b ""
rigRecord "$rigQ2" 1700000001.000103 Q2 rig-sess-b ""
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"Q1 yes","thread_ts":"1700000001.000101"}'
rigCollect out --session-id rig-sess-b --mark-ended
rigAssert "Q1 is answered"                                "$( rigStatus "$rigQ1" )" reply-received
rigAssert "Q2 is still open"                              "$( rigStatus "$rigQ2" )" reply-pending
rigAssert "and reported open"                             "$( rigHolds "$rigScenarioDir/out" "OPEN $rigQ2 Q2" )" yes
rigAssert "Q2 is marked for the main loop"                "$( rigField "$rigQ2" collect )" ended
rigAssert "the opener is left alone while Q2 is open"     "$( rigReacted '1700000001.000101 white_check_mark' )" 0
rigAssert "the count line says so"                        "$( tail -1 "$rigScenarioDir/out" )" "COLLECT: answered=1 unmatched=0 open=1 unreadable=0"

echo "-- the main loop's pass: a later answer closes Q2 and reaches the asker's inbox --"
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"Q1 yes","thread_ts":"1700000001.000101"},{"ts":"1700000001.000300","user":"URIGOWNER","text":"go ahead","thread_ts":"1700000001.000101"}'
rigCollect ended --ended
rigAssert "Q2 is answered"                                "$( rigStatus "$rigQ2" )" reply-received
rigAssert "with the later reply"                          "$( rigField "$rigQ2" verdict )" "go ahead"
rigAssert "an inquiry is in the inbox of the asker, which holds a duty" "$( ls "$rigScenarioDir/data/inboxes/$rigMember/incoming/" 2>/dev/null | LC_ALL=C grep -c -E '^inquiry-[0-9]{8}T[0-9]{4}Z-answer-22222222\.md$' )" 1
rigAssert "carrying the answer"                           "$( cat "$rigScenarioDir/data/inboxes/$rigMember/incoming/"inquiry-*-answer-*.md 2>/dev/null | grep -c -F 'go ahead' )" 1
rigAssert "and now the opener is marked"                  "$( rigReacted '1700000001.000101 white_check_mark' )" 1


echo "-- the main loop's pass also reads a stale ask no spawn close ever marked, a typed one included --"
rigStart stale
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-native-sess ""
rigRecord "$rigQ2" "$( date +%s ).000103" Q2 rig-native-sess ""
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"Q1 yes, keep it","thread_ts":"1700000001.000101"}'
rigCollect out --ended
rigAssert "the unmarked stale ask is answered"            "$( rigStatus "$rigQ1" )" reply-received
rigAssert "a fresh unmarked ask is left to its session"   "$( rigStatus "$rigQ2" )$( rigHolds "$rigScenarioDir/out" "$rigQ2" )" reply-pendingno
rigAssert "its answer is an inquiry in the inbox of the asker, which holds a duty, carrying the answer" "$( ls "$rigScenarioDir/data/inboxes/$rigMember/incoming/" 2>/dev/null | LC_ALL=C grep -c -E '^inquiry-[0-9]{8}T[0-9]{4}Z-answer-22222222\.md$' ):$( cat "$rigScenarioDir/data/inboxes/$rigMember/incoming/"inquiry-*-answer-*.md 2>/dev/null | grep -c -F 'keep it' ):$( ls "$rigScenarioDir/data/inboxes/$rigMember/incoming/" 2>/dev/null | LC_ALL=C grep -c -E '^note-' || : )" "1:1:0"
rigCollect again --ended
rigAssert "a second pass adds none"                       "$( ls "$rigScenarioDir/data/inboxes/$rigMember/incoming/" 2>/dev/null | LC_ALL=C grep -c -E '^inquiry-' )" 1

echo "-- the same answer of an asker that holds no duty: the inquiry goes to magic-coordinator's inbox, once --"
rigDutyless=partner-rig
rigStart stale-noduty
## The workspace's members hold no partner, so the rig brings one of its own: an identity under a skillset root of its own.
mkdir -p "$rigScenarioDir/skills/$rigDutyless" "$rigScenarioDir/skills/human-owner"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigScenarioDir/skills/$rigDutyless/$rigDutyless.basic.md"
printf 'SLACK_USER_TOKEN=rig-user-token-PARTNER\n' > "$rigScenarioDir/ws/.local/.agents/$rigDutyless.agent.env"
rigMember=$rigDutyless ; rigRecord "$rigQ1" 1700000001.000102 Q1 rig-native-sess "" ; rigMember=magic-tester
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"Q1 yes, keep it","thread_ts":"1700000001.000101"}'
rigEnv env MDAT_SKILLSET_ROOT="$rigScenarioDir/skills" bash "$rigTool" --intern-op-pending-reply-collect --ended > "$rigScenarioDir/noduty" 2> "$rigScenarioDir/noduty.err"
rigAssert "the unmarked stale ask is answered"            "$( rigStatus "$rigQ1" )" reply-received
rigAssert "one inquiry is in the coordinator's inbox, carrying the answer" "$( ls "$rigScenarioDir/data/inboxes/magic-coordinator/incoming/" 2>/dev/null | LC_ALL=C grep -c -E '^inquiry-[0-9]{8}T[0-9]{4}Z-answer-22222222\.md$' ):$( cat "$rigScenarioDir/data/inboxes/magic-coordinator/incoming/"inquiry-*-answer-*.md 2>/dev/null | grep -c -F 'keep it' )" "1:1"
rigAssert "and none in the asker's own"                   "$( ls "$rigScenarioDir/data/inboxes/$rigDutyless/incoming/" 2>/dev/null | LC_ALL=C grep -c -E '^(inquiry|note)-' || : )" 0
rigEnv env MDAT_SKILLSET_ROOT="$rigScenarioDir/skills" bash "$rigTool" --intern-op-pending-reply-collect --ended > "$rigScenarioDir/noduty2" 2> "$rigScenarioDir/noduty2.err"
rigAssert "a second pass adds none"                       "$( ls "$rigScenarioDir/data/inboxes/magic-coordinator/incoming/" 2>/dev/null | LC_ALL=C grep -c -E '^inquiry-' )" 1
rigStart staleTyped
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-native-sess readback
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes","thread_ts":"1700000001.000101"}'
rigCollect out --ended
rigAssert "a stale readback gets its verdict applied"     "$( rigStatus "$rigQ1" )/$( rigField "$rigQ1" verdict )" reply-received/yes
rigAssert "and is reported answered"                      "$( rigHolds "$rigScenarioDir/out" "ANSWERED $rigQ1 Q1" )" yes

echo "-- an unreadable thread stays open --"
rigStart unreadable
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-sess-c ""
rigCollect out --session-id rig-sess-c
rigAssert "it says unreadable"                            "$( rigHolds "$rigScenarioDir/out" "UNREADABLE $rigQ1" )" yes
rigAssert "and the record stays open"                     "$( rigStatus "$rigQ1" )" reply-pending

echo "-- a readback is never collected --"
rigStart readback
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-sess-d readback
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes","thread_ts":"1700000001.000101"}'
rigCollect out --session-id rig-sess-d
rigAssert "nothing is reported for it"                    "$( rigHolds "$rigScenarioDir/out" "$rigQ1" )" no
rigAssert "it stays open"                                 "$( rigStatus "$rigQ1" )" reply-pending
rigAssert "and no reaction goes out"                      "$( cat "$rigScenarioDir/reactions" 2>/dev/null | wc -l | tr -d ' ' )" 0

echo "-- a collect racing a settle closes the record once --"
rigStart race
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-sess-e ""
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes","thread_ts":"1700000001.000101"}'
( rigCollect raceCollect --session-id rig-sess-e ) &
( rigEnv env MDAT_SKILLSET_ROOT="$MDAT_SKILLSET_ROOT" bash "$rigTool" --settle-pending-reply --team-member "$rigMember" "$rigQ1" --reason "settled in the race" > "$rigScenarioDir/raceSettle" 2>&1 ) &
wait
rigAssert "one closer closed it"                          "$( cat "$rigScenarioDir/raceCollect" "$rigScenarioDir/raceSettle" | LC_ALL=C grep -c -E "^(ANSWERED $rigQ1|SETTLED $rigQ1)" )" 1
rigAssert "the other found it closed"                     "$( cat "$rigScenarioDir/raceCollect" "$rigScenarioDir/raceSettle" | LC_ALL=C grep -c "^ALREADY-CLOSED $rigQ1" )" 1

echo "-- a refused reaction leaves the close intact --"
rigStart refused
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-sess-f ""
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes","thread_ts":"1700000001.000101"}'
touch "$rigScenarioDir/react-refuse"
rigCollect out --session-id rig-sess-f
rigAssert "the record is closed"                          "$( rigStatus "$rigQ1" )" reply-received
rigAssert "and says answered"                             "$( rigHolds "$rigScenarioDir/out" "ANSWERED $rigQ1" )" yes

echo "-- a handback carries what the tooling collected --"
rigStart handback
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-sess-h ""
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes, keep it","thread_ts":"1700000001.000101"}'
## The run reports to the team channel: a handback's route is the address on its own run record, never a word of the call.
mkdir -p "$rigScenarioDir/ws/.local/agents/spawned/rig-sess-h-folder" || rigRefuse "cannot make the run record's folder"
printf -- '---\nspawn-id: rig-sess-h\nparent-spawn-id: none\n%s: magic-team\n---\n' "$rigReportsTo" > "$rigScenarioDir/ws/.local/agents/spawned/rig-sess-h-folder/rig-sess-h.spawn.md"
printf '%s' '{"outcome":"rig done"}' | rigEnv env MDAT_SPAWN_SESSION_ID=rig-sess-h MDAT_SPAWN_AGENT="$rigMember" MDAT_SKILLSET_ROOT="$MDAT_SKILLSET_ROOT" \
	bash "$rigHarness" --intern-tool PostHandback > "$rigScenarioDir/handback" 2> "$rigScenarioDir/handback.err"
rigAssert "the handback is posted"                        "$( ls "$rigScenarioDir"/post.* 2>/dev/null | wc -l | tr -d ' ' )" 1
rigAssert "with the collected field"                      "$( rigHolds "$rigScenarioDir/post.1" '**📬 Answers collected, and questions still open**' )" yes
rigAssert "carrying the answer"                           "$( rigHolds "$rigScenarioDir/post.1" 'yes, keep it' )" yes
rigAssert "and the record is closed"                      "$( rigStatus "$rigQ1" )" reply-received
rigAssert "control: the body names its channel as this check reads it" "$( rigHolds "$rigScenarioDir/post.1" '"channel":"CRIG00001"' )" yes

## The addressee of a handback, and of the tools that share its send path. The child's record
## sits in a folder named for neither id, so only a lookup by record name can find it.
rigSpawnRecords(){ ## parent id for the child record, the parent's thread (empty for none), the address the child reports to (optional)
	local spawnDir="$rigScenarioDir/ws/.local/agents/spawned"
	mkdir -p "$spawnDir/child-folder" "$spawnDir/parent-folder" "$spawnDir/prefix-folder"
	## The parent's id names its run and the session it founded alike.
	local childLines=""
	[ "$1" = none ] || childLines="parent-session-id: $1"$'\n'
	[ -z "${3:-}" ] || childLines="$childLines$rigReportsTo: $3"$'\n'
	printf -- '---\nspawn-id: rig-child-id\nparent-spawn-id: %s\n%s---\n' "$1" "$childLines" > "$spawnDir/child-folder/rig-child-id.spawn.md"
	printf '%s\n' 'CCHILD01:1700000002.000202' > "$spawnDir/child-folder/session.thread"
	printf -- '---\nsession-id: rig-parent-id\nspawn-id: rig-parent-id\nparent-spawn-id: none\nowner: magic-coordinator\nstatus: spawn-started\n%s---\n' "${2:+session-thread: $2
}" > "$spawnDir/parent-folder/rig-parent-id.spawn.md"
	printf '%s\n' 'CWRONG01:1.1' > "$spawnDir/parent-folder/session.thread"
	printf -- '---\nspawn-id: rig-parent-id-extra\nparent-spawn-id: none\nsession-thread: CWRONG01:1.1\n---\n' > "$spawnDir/prefix-folder/rig-parent-id-extra.spawn.md"
}
rigCall(){ ## tool name, arguments JSON
	printf '%s' "$2" | rigEnv env -u MDAT_SESSION_THREAD MDAT_SPAWN_SESSION_ID=rig-child-id MDAT_SPAWN_AGENT="$rigMember" MDAT_SKILLSET_ROOT="$MDAT_SKILLSET_ROOT" \
		bash "$rigHarness" --intern-tool "$1" > "$rigScenarioDir/tool.out" 2> "$rigScenarioDir/tool.err"
}
rigPosts(){
	ls "$rigScenarioDir"/post.* 2>/dev/null | wc -l | tr -d ' '
}
rigFirstIs(){ ## prefix of the result's first line
	awk -v wantText="$1" 'NR == 1 { print ( index($0, wantText) == 1 ? "yes" : "no" ) ; exit ; }' "$rigScenarioDir/tool.out"
}
rigPostedTo(){ ## channel, thread ts (empty for none)
	[ "$( rigHolds "$rigScenarioDir/post.1" "\"channel\":\"$1\"" )" = yes ] && { [ -z "$2" ] || [ "$( rigHolds "$rigScenarioDir/post.1" "\"thread_ts\":\"$2\"" )" = yes ] ; } && printf yes || printf no
}
rigInbox(){ ## member -> how many inquiry items it holds
	ls "$rigScenarioDir/data/inboxes/$1/incoming/" 2>/dev/null | LC_ALL=C grep -c -E '^inquiry-[0-9]{8}T[0-9]{4}Z-' || :
}

echo "-- a handback with no addressee goes to the parent session's thread --"
rigStart hbDefault
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
rigCall PostHandback '{"outcome":"rig done"}'
rigAssert "one post"                                      "$( rigPosts )" 1
rigAssert "in the parent's channel and thread"            "$( rigPostedTo CPARENT1 1700000001.000101 )" yes
rigAssert "as a handback"                                 "$( rigHolds "$rigScenarioDir/post.1" 'Handback' )" yes
rigAssert "and the result's first line names the route"   "$( rigFirstIs 'Sent to CPARENT1:1700000001.000101 (the thread of parent session rig-parent-id) as magic-tester.' )" yes
rigAssert "the child's own thread was not used"           "$( rigHolds "$rigScenarioDir/post.1" 'CCHILD01' )" no
rigAssert "nor the thread of a longer parent id"          "$( rigHolds "$rigScenarioDir/post.1" 'CWRONG01' )" no

echo "-- session-parent, named or empty, is the same route --"
rigStart hbNamed
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
rigCall PostHandback '{"outcome":"x"}'
rigAssert "named: posted to the parent"                   "$( rigPostedTo CPARENT1 1700000001.000101 )" yes
rigStart hbEmpty
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
rigCall PostHandback '{"outcome":"x"}'
rigAssert "empty: posted to the parent"                   "$( rigPostedTo CPARENT1 1700000001.000101 )" yes

echo "-- no parent session and no address: the coordinator's inbox, never the human-owner's conversation --"
rigStart hbNoParent
rigSpawnRecords none CPARENT1:1700000001.000101
rigCall PostHandback '{"outcome":"x"}'
rigAssert "no post, and the first line names the coordinator's inbox" "$( rigPosts ):$( rigFirstIs 'Sent to the inbox of magic-coordinator as inquiry-' )" "0:yes"
rigAssert "one inquiry in the coordinator's inbox"        "$( rigInbox magic-coordinator )" 1

echo "-- the address the run reports to decides where its handback goes --"
rigStart hbReportsPerson
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101 user-rig
rigCall PostHandback '{"outcome":"x"}'
rigAssert "a person: the coordinator's inbox, never his conversation nor the parent session's thread" "$( rigPosts ):$( rigInbox magic-coordinator )" "0:1"
rigStart hbReportsSession
rigSpawnRecords none "" rig-parent-id:keeper-myx
## The address names a member, and a live run of that member in the session takes the matter (AgentsToolsRunRouteAvailable): the session's run is keeper-myx's here.
## Were it another member's, the address would fall through and the handback would go to the coordinator.
printf -- '---\nsession-id: rig-parent-id\nspawn-id: rig-parent-id\nparent-spawn-id: none\nowner: keeper-myx\nstatus: spawn-started\nsession-thread: CPARENT1:1700000001.000101\n---\n' > "$rigScenarioDir/ws/.local/agents/spawned/parent-folder/rig-parent-id.spawn.md"
rigCall PostHandback '{"outcome":"x"}'
rigAssert "a session: its thread, with no parent session recorded" "$( rigPosts ):$( rigPostedTo CPARENT1 1700000001.000101 )" "1:yes"
rigStart hbReportsMember
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101 keeper-myx
rigCall PostHandback '{"outcome":"x"}'
rigAssert "a member: its own conversation, here its inbox, never the parent session's thread" "$( rigFirstIs 'Sent to the inbox of keeper-myx' ):$( rigPosts )" "yes:0"

echo "-- a parent with no thread: the coordinator's inbox, never the child's own thread --"
rigStart hbNoThread
rigSpawnRecords rig-parent-id ""
rigCall PostHandback '{"outcome":"x"}'
rigAssert "no post"                                       "$( rigPosts )" 0
rigAssert "it goes to the coordinator's inbox"            "$( rigFirstIs 'Sent to the inbox of magic-coordinator as inquiry-' ):$( rigInbox magic-coordinator )" "yes:1"

echo "-- no record at all: the coordinator's inbox --"
rigStart hbNoRecord
rigCall PostHandback '{"outcome":"x"}'
rigAssert "no post"                                       "$( rigPosts )" 0
rigAssert "it goes to the coordinator's inbox"            "$( rigFirstIs 'Sent to the inbox of magic-coordinator as inquiry-' ):$( rigInbox magic-coordinator )" "yes:1"

## A handback takes no address of the run's own: where it goes is the run record's, so a `to` the run gives is refused and nothing is sent.
echo "-- a to the run gives is refused: a thread, a member, a name that is no member, the human-owner --"
for rigPair in 'hbGivenThread=CEXPL001:1700000009.000009' 'hbGivenMember=magic-tester' 'hbGivenBare=magic-librarian' 'hbGivenUnknown=no-such-member' 'hbGivenOwner=human-owner' ; do
	rigStart "${rigPair%%=*}"
	rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
	rigCall PostHandback "{\"to\":\"${rigPair#*=}\",\"outcome\":\"rig done\"}"
	rigAssert "to ${rigPair#*=}: no post, and the answer says to is no parameter" "$( rigPosts ):$( rigFirstIs 'ERROR: PostHandback: to is not a parameter of PostHandback.' )" "0:yes"
	rigAssert "to ${rigPair#*=}: nothing reaches an inbox, and none is made" "$( rigInbox magic-tester )$( rigInbox magic-librarian ):$( ls "$rigScenarioDir/data/inboxes" 2>/dev/null | grep -c -x 'no-such-member' || : )" "00:0"
done

## A handback the run record sends to a member reaches that member's inbox as an inquiry that carries it.
echo "-- a member the run reports to: one inquiry in its inbox, carrying the handback --"
rigStart hbMemberInbox
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101 magic-librarian
rigCall PostHandback '{"outcome":"rig done"}'
rigAssert "no post"                                       "$( rigPosts )" 0
rigAssert "one inquiry in its inbox"                      "$( rigInbox magic-librarian )" 1
rigAssert "of type inquiry"                               "$( cat "$rigScenarioDir/data/inboxes/magic-librarian/incoming/"inquiry-*.md 2>/dev/null | grep -c -x 'type: inquiry' )" 1
rigAssert "carrying the handback"                         "$( cat "$rigScenarioDir/data/inboxes/magic-librarian/incoming/"inquiry-*.md 2>/dev/null | grep -c -F 'rig done' )" 1
rigAssert "and the first line names the inbox route"      "$( rigFirstIs 'Sent to the inbox of magic-librarian as inquiry-' )" yes

echo "-- each tool keeps its own rules that are not about the addressee --"
rigStart sharedRefused
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
rigCall ReportFindings '{"subject":"s","findings":"f"}'
rigAssert "ReportFindings with no to goes where the run reports" "$( rigFirstIs 'Sent to CPARENT1:1700000001.000101' )" yes
rigCall PushNotification '{"severity":"info","headline":"h"}'
rigAssert "PushNotification with no to"                   "$( rigFirstIs 'ERROR: PushNotification: to is required' )" yes
rigCall Artifact '{"url":"https://x/y"}'
rigAssert "Artifact with no to"                           "$( rigFirstIs 'ERROR: Artifact: to is required' )" yes
rigCall Artifact '{"to":"magic-librarian","url":"not-a-url"}'
rigAssert "Artifact still checks its url first"           "$( rigFirstIs 'ERROR: Artifact: url must be' )" yes
rigCall ReportFindings '{"to":"session-parent","subject":"s"}'
rigAssert "ReportFindings still needs its findings"       "$( rigFirstIs 'ERROR: ReportFindings: both subject and findings are required' )" yes
rigCall PostHandback '{"findings":"f"}'
rigAssert "a handback with no outcome and no to"          "$( rigFirstIs 'ERROR: PostHandback: outcome is required' )" yes
rigAssert "the report alone posted, and nothing reached an inbox" "$( rigPosts )$( rigInbox magic-librarian )" 10

rigRow(){ ## scenario name, tool, arguments JSON
	rigStart "$1"
	rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
	rigCall "$2" "$3"
}
echo "-- the same addressee values work in all six tools --"
rigRow allParentSend SendMessage '{"to":"session-parent","message":"m"}'
rigAssert "SendMessage to session-parent"                 "$( rigPosts )$( rigPostedTo CPARENT1 1700000001.000101 )" 1yes
rigRow allParentReport ReportFindings '{"to":"session-parent","subject":"s","findings":"f"}'
rigAssert "ReportFindings to session-parent"              "$( rigPosts )$( rigPostedTo CPARENT1 1700000001.000101 )" 1yes
rigRow allParentPush PushNotification '{"to":"session-parent","severity":"info","headline":"h"}'
rigAssert "PushNotification to session-parent"            "$( rigPosts )$( rigPostedTo CPARENT1 1700000001.000101 )" 1yes
rigRow allParentArtifact Artifact '{"to":"session-parent","url":"https://x/y"}'
rigAssert "Artifact to session-parent"                    "$( rigPosts )$( rigPostedTo CPARENT1 1700000001.000101 )" 1yes
rigRow allParentAsk AskQuestion '{"to":"session-parent","address_to":"human-owner","level":"scope","question":"May the rig go on?","wait":false}'
rigAssert "AskQuestion to session-parent, for the human-owner: his own conversation" "$( rigPosts )$( rigPostedTo URIGOWNER "" )" 1yes
rigRow allParentAskBare AskQuestion '{"to":"session-parent","question":"May the rig go on?","wait":false}'
rigAssert "AskQuestion there needs address_to, as for any thread" "$( rigPosts )$( rigFirstIs 'ERROR: AskQuestion:' )" 0yes
## A member reaches a member with no live session by an inquiry, never by its DM, which is the human-owner's own channel with it.
## The inquiry to a member that is no domain owner goes to the coordinator, and the answer names that inbox.
for rigPair in 'SendMessage={"to":"magic-tester","message":"m"}' 'PushNotification={"to":"magic-tester","severity":"info","headline":"h"}' 'Artifact={"to":"magic-tester","url":"https://x/y"}' ; do
	rigRow "allDm${rigPair%%=*}" "${rigPair%%=*}" "${rigPair#*=}"
	rigAssert "${rigPair%%=*} to a member with an account: the coordinator's inbox, named in the answer, never a DM" "$( rigPosts )$( rigInbox magic-coordinator )$( rigInbox magic-tester )$( rigFirstIs 'Sent to the inbox of magic-coordinator as inquiry-' )$( rigHolds "$rigScenarioDir/tool.out" ', for magic-tester: ' )" 010yesyes
done
for rigPair in 'SendMessage={"to":"magic-librarian","message":"m"}' 'PushNotification={"to":"magic-librarian","severity":"info","headline":"h"}' 'Artifact={"to":"magic-librarian","url":"https://x/y"}' ; do
	rigRow "allInbox${rigPair%%=*}" "${rigPair%%=*}" "${rigPair#*=}"
	rigAssert "${rigPair%%=*} to a member with none: its inbox"     "$( rigPosts )$( rigInbox magic-librarian )$( rigFirstIs 'Sent to the inbox of magic-librarian' )" 01yes
done
## A report goes where its run reports, whatever member the run names.
for rigPair in 'allDmReportFindings=magic-tester' 'allInboxReportFindings=magic-librarian' ; do
	rigRow "${rigPair%%=*}" ReportFindings "{\"to\":\"${rigPair#*=}\",\"subject\":\"s\",\"findings\":\"f\"}"
	rigAssert "ReportFindings to ${rigPair#*=}: the parent's thread, the to not used" "$( rigPosts )$( rigPostedTo CPARENT1 1700000001.000101 )$( rigInbox "${rigPair#*=}" )$( rigHolds "$rigScenarioDir/tool.out" 'was not used' )" 1yes0yes
done
rigRow allAskDm AskQuestion '{"to":"magic-tester","question":"May the rig go on?","wait":false}'
rigAssert "AskQuestion to a member with an account: its DM" "$( rigPostedTo URIGSELF1 "" )" yes
rigRow allAskInbox AskQuestion '{"to":"magic-librarian","question":"May the rig go on?","wait":false}'
rigAssert "AskQuestion to a member with none is refused, as an inbox cannot answer" "$( rigPosts )$( rigInbox magic-librarian )$( rigHolds "$rigScenarioDir/tool.out" 'cannot carry a question' )" 00yes

echo "-- PushNotification to a team member: an inbox, never a DM --"
rigStart pushOwner
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
rigCall PushNotification '{"to":"human-owner","severity":"info","headline":"h"}'
rigAssert "to human-owner: one post, in its conversation" "$( rigPosts )$( rigPostedTo URIGOWNER "" )" 1yes
rigStart pushMember
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
rigCall PushNotification '{"to":"magic-tester","severity":"warn","headline":"h"}'
rigAssert "to a member with an account: the coordinator's inbox, no post" "$( rigPosts )$( rigInbox magic-coordinator )" 01
rigStart pushInbox
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
rigCall PushNotification '{"to":"magic-librarian","severity":"alert","headline":"h"}'
rigAssert "to a member with none: its inbox, no post"     "$( rigPosts )$( rigInbox magic-librarian )" 01
rigStart pushBogus
rigSpawnRecords rig-parent-id CPARENT1:1700000001.000101
rigCall PushNotification '{"to":"human-owner","severity":"bogus","headline":"h"}'
rigAssert "control: a bad severity is refused, no post"   "$( rigPosts )$( rigFirstIs 'ERROR: PushNotification: severity must be' )" 0yes

## A stale ask linked to a board item whose condition names it; its session's spawn record
## says running (a line of the rig's process list runs as its spawn id) or succeeded.
rigLiveItem="task-20261008T1500Z-rig-live"
rigLinked(){ ## id, question ts, tag, session
	rigRecord "$1" "$2" "$3" "$4" ""
	awk -v itemName="$rigLiveItem" '{ print ; } $0 == "host: rig" { print "item: " itemName ; }' "$rigScenarioDir/ws/.local/agents/pending/$1.md" > "$rigScenarioDir/linked.tmp" \
		&& mv -f "$rigScenarioDir/linked.tmp" "$rigScenarioDir/ws/.local/agents/pending/$1.md"
	:  ## the store folders are made by the write that fills them
	rigOwnerData="$rigScenarioDir/data" rigOwnerBoardWrite blocked "$rigLiveItem.md" -- '---\ntype: task\nowner: %s\ncondition: has the human-owner answered pending reply %s?\n---\n\n# Rig live task\n' "$rigMember" "$1"
}
rigSpawnSession(){ ## session, status, spawn id
	mkdir -p "$rigScenarioDir/ws/.local/agents/spawned/$1"
	printf -- '---\nsession-id: %s\nparent-spawn-id: none\nhost: %s\nowner: %s\nstatus: %s\nspawn-id: %s\n---\n' "$1" "$( hostname -s )" "$rigMember" "$2" "$3" \
		> "$rigScenarioDir/ws/.local/agents/spawned/$1/$3.spawn.md"
}
rigDecisionLines(){
	awk '/^## Decisions[ \t]*$/ { sectionOn = 1 ; next ; } sectionOn && /^##? / { sectionOn = 0 ; } sectionOn && /^- / { rowCount++ ; } END { print rowCount + 0 ; }' "$rigScenarioDir/data/board/blocked/$rigLiveItem.md"
}
rigNotes(){ ## the answer inquiries in the asker's inbox: the answer of an asker that is gone arrives as an inquiry for its duty
	ls "$rigScenarioDir/data/inboxes/$rigMember/incoming/" 2>/dev/null | grep -c -E '^inquiry-.*-answer-' || :
}
rigLiveSpawn="rig-live-spawn-$$-$RANDOM"
printf '900001 rig-run --session-id %s\n' "$rigLiveSpawn" > "$rigTmp/ps.list"

echo "-- the stale pass, session still running: closed silently --"
rigStart staleLive
rigLinked "$rigQ1" 1700000001.000102 Q1 rig-live-sess
rigSpawnSession rig-live-sess spawn-started "$rigLiveSpawn"
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes, keep it live","thread_ts":"1700000001.000101"}'
rigCollect out --ended
rigAssert "the live session's ask is answered"            "$( rigStatus "$rigQ1" )/$( rigField "$rigQ1" verdict )" "reply-received/yes, keep it live"
rigAssert "its Decisions line is recorded"                "$( rigDecisionLines )" 1
rigAssert "the condition naming it is cleared"            "$( grep -c '^condition: ' "$rigScenarioDir/data/board/blocked/$rigLiveItem.md" )" 0
rigAssert "no answer inquiry for a run that lives"         "$( rigNotes )" 0
rigAssert "and no closing reaction"                       "$( cat "$rigScenarioDir/reactions" 2>/dev/null | wc -l | tr -d ' ' )" 0
rigCollect again --ended
rigAssert "a second pass: nothing reported for it"        "$( rigHolds "$rigScenarioDir/again" "$rigQ1" )" no
rigAssert "no second Decisions line, no answer inquiry"   "$( rigDecisionLines )/$( rigNotes )" 1/0

echo "-- the stale pass, session really ended: note and reactions --"
rigStart staleEnded
rigLinked "$rigQ1" 1700000001.000102 Q1 rig-gone-sess
rigSpawnSession rig-gone-sess spawn-succeeded rig-gone-spawn-never-running
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes, keep it","thread_ts":"1700000001.000101"}'
rigCollect out --ended
rigAssert "the ended session's ask is answered"           "$( rigStatus "$rigQ1" )" reply-received
rigAssert "one answer inquiry in the asker's inbox"       "$( rigNotes )" 1
rigAssert ":white_check_mark: on the question"            "$( rigReacted '1700000001.000102 white_check_mark' )" 1
rigAssert "its Decisions line is recorded"                "$( rigDecisionLines )" 1
rigCollect again --ended
rigAssert "a second pass adds no line, inquiry or reaction" "$( rigDecisionLines )/$( rigNotes )/$( rigReacted '1700000001.000102 white_check_mark' )" 1/1/1

## A coworking session: its founder, whose spawn id is the session's id, is gone and closed. An ask
## carries the id of the run that asked, so the ask of a member that joined is no session's id:
## whether its asker lives is told of that run itself, by the one rule a run is recognised by.
rigJoinedLive="rig-joined-live-$$-$RANDOM"
printf '900002 rig-run --add-dir /rig/.local/agents/spawned/rig-cow-sess/input --session-id %s\n' "$rigJoinedLive" >> "$rigTmp/ps.list"

echo "-- the stale pass, the ask of a member that joined a session and lives: closed silently --"
rigStart staleJoinedLive
rigLinked "$rigQ1" 1700000001.000102 Q1 "$rigJoinedLive"
rigSpawnSession rig-cow-sess spawn-succeeded rig-cow-sess
rigSpawnSession rig-cow-sess spawn-started "$rigJoinedLive"
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes, keep it joined","thread_ts":"1700000001.000101"}'
rigCollect out --ended
rigAssert "the live joined member's ask is answered"      "$( rigStatus "$rigQ1" )/$( rigField "$rigQ1" verdict )" "reply-received/yes, keep it joined"
rigAssert "its Decisions line is recorded, its condition cleared" "$( rigDecisionLines )/$( grep -c '^condition: ' "$rigScenarioDir/data/board/blocked/$rigLiveItem.md" )" 1/0
rigAssert "no answer inquiry: its asker lives" "$( rigNotes )" 0
rigAssert "and no closing reaction"                       "$( cat "$rigScenarioDir/reactions" 2>/dev/null | wc -l | tr -d ' ' )" 0

echo "-- the stale pass, the ask of a member that joined a session and whose run has ended: note and reactions, as before --"
rigStart staleJoinedGone
rigLinked "$rigQ1" 1700000001.000102 Q1 rig-joined-gone
rigSpawnSession rig-cow-sess spawn-succeeded rig-cow-sess
rigSpawnSession rig-cow-sess spawn-succeeded rig-joined-gone
## a member of that session still lives: the ask is its asker's, and its asker is gone
rigSpawnSession rig-cow-sess spawn-started "$rigJoinedLive"
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes, keep it","thread_ts":"1700000001.000101"}'
rigCollect out --ended
rigAssert "the ended member's ask is answered"            "$( rigStatus "$rigQ1" )" reply-received
rigAssert "one answer inquiry in the asker's inbox, though a member of its session lives" "$( rigNotes ):$( grep -c -F -- "--session-id $rigJoinedLive" "$rigTmp/ps.list" )" 1:1
rigAssert ":white_check_mark: on the question"            "$( rigReacted '1700000001.000102 white_check_mark' )" 1
rigAssert "its Decisions line is recorded"                "$( rigDecisionLines )" 1

echo "-- the stale pass, an unclosed member that joined and has no process: ended, note and reactions --"
rigStart staleJoinedUnclosed
rigLinked "$rigQ1" 1700000001.000102 Q1 rig-joined-unclosed
rigSpawnSession rig-cow-sess spawn-succeeded rig-cow-sess
rigSpawnSession rig-cow-sess spawn-started rig-joined-unclosed
rigReplies ',{"ts":"1700000001.000200","user":"URIGOWNER","text":"yes, keep it","thread_ts":"1700000001.000101"}'
rigCollect out --ended
rigAssert "a record still open is no live asker: answer inquiry and reaction" "$( rigStatus "$rigQ1" )/$( rigNotes )/$( rigReacted '1700000001.000102 white_check_mark' )" reply-received/1/1

echo "-- the stale pass is capped --"
rigStart staleCap
rigRecord "$rigQ1" 1700000001.000102 Q1 rig-cap-sess ""
rigRecord "$rigQ2" 1700000001.000103 Q2 rig-cap-sess ""
rigRecord 22222222-0000-0000-0000-000000000003 1700000001.000104 Q3 rig-cap-sess ""
MDAT_PENDING_COLLECT_STALE_MAX=2 rigCollect out --ended
rigAssert "at most MDAT_PENDING_COLLECT_STALE_MAX examined" "$( grep -c -E '^(ANSWERED|UNMATCHED|OPEN|UNREADABLE) ' "$rigScenarioDir/out" )" 2
rigAssert "oldest first: the newest is left"              "$( rigHolds "$rigScenarioDir/out" 22222222-0000-0000-0000-000000000003 )" no
: > "$rigTmp/ps.list"

echo "-- no model was called anywhere --"
rigAssert "no claude or codex call"                       "$( cat "$rigTmp/model-calls" 2>/dev/null | wc -l | tr -d ' ' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PENDING REPLY COLLECT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PENDING_REPLY_COLLECT: OK (%d assertions, offline, no model)\n' "$rigPassCount"
