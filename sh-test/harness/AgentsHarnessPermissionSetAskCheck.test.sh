#!/usr/bin/env bash
## Behavioural check on asking for what a task needs in one Permission set, through --intern-tool as the MCP does: one post,
## one click, corrections, task or session scope, the stop on repeated single asks, and the hint of a refused call.
## Offline: a Slack-shaped fake curl and an empty ps are first on PATH; every scenario has its own workspace.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$( printf '%s' "$rigHere"/*/AgentsUniversalHarness.sh )"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="magic-tester"

## The store-write helper is sourced at the top: the checks use it whether or not setup ever refused.
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to send under"

mkdir -p "$MMDAPP/.local/temp" || exit 1
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/AgentsHarnessPermissionSetAskCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/tmp"
cp "$rigTest/check-fixtures/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl.fixture" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl.fixture"
## The owner answers later: once the file replies.later.when names exists, the thread kept aside is served. Never by a clock.
RIG_CURL_FIXTURE="$rigTmp/bin/curl.fixture"
export RIG_CURL_FIXTURE
cp "$rigTest/check-fixtures/permission-set-ask.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the later-answering curl is missing from the package: sh-test/check-fixtures/permission-set-ask.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
## The rig's ps answers the whole-host listing with nothing, so no process of this host is taken for a run of the rig.
RIG_PS_REAL="$( command -v ps )" || rigRefuse "no ps on PATH to hand the other calls to"
export RIG_PS_REAL
cat > "$rigTmp/bin/ps" <<'RIGPS'
#!/bin/sh
case " $* " in
	*" -A "*) exit 0 ;;
esac
exec "$RIG_PS_REAL" "$@"
RIGPS
chmod +x "$rigTmp/bin/ps"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH, so this check would read the host's process list"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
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
	awk 'NR == 1 { firstLine = $0 ; } END { if ( NR == 0 ) { firstLine = "empty-output" ; } print firstLine ; }' "$1"
}
rigCalls(){ ## method
	awk -v wantMethod="$1" '$0 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG" 2>/dev/null || printf 'no-such-log'
}
## How many lines of a file are one text exactly.
rigLines(){ ## file, line
	awk -v wantLine="$2" '$0 == wantLine { hitCount++ ; } END { print hitCount + 0 ; }' "$1" 2>/dev/null || printf 'no-such-file'
}
## How many lines of a file start with one text.
rigStarts(){ ## file, line start
	awk -v wantHead="$2" 'index( $0, wantHead ) == 1 { hitCount++ ; } END { print hitCount + 0 ; }' "$1" 2>/dev/null || printf 'no-such-file'
}
rigVerdictLine(){
	awk '/^VERDICT: / { print ; hasVerdict = 1 ; exit ; } END { if ( ! hasVerdict ) { print "no-verdict-line" ; } ; }' "$rigScenarioDir/out"
}
rigRefusal(){ ## output file -> the refusal id it printed
	LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$1" | sed -n 1p
}
## The pending-reply records of the scenario, oldest first by the post they stand at.
rigRecordFiles(){
	local recordFile
	for recordFile in "$rigWs/.local/agents/pending"/*.md "$rigWs/.local/agents/pending/closed"/*.md ; do
		[ -f "$recordFile" ] || continue
		printf '%s\t%s\n' "$( sed -n 's/^question-ts: //p' "$recordFile" | sed -n 1p )" "$recordFile"
	done | LC_ALL=C sort | cut -f2-
}
rigRecordCount(){
	rigRecordFiles | awk 'END { print NR + 0 ; }'
}
rigRecordFile(){ ## which, counting from 1
	rigRecordFiles | LC_ALL=C sed -n "${1:-1}p"
}
rigRecordField(){ ## field, which record (default the first)
	LC_ALL=C awk -v wantKey="$1" '$0 == "---" { if ( ++dashCount == 2 ) { exit ; } next ; } dashCount == 1 && index( $0, wantKey ": " ) == 1 { print substr( $0, length( wantKey ) + 3 ) ; hasKey = 1 ; exit ; } END { if ( ! hasKey ) { print "none" ; } ; }' "$( rigRecordFile "${2:-1}" )" 2>/dev/null || printf 'no-record'
}
rigRecordId(){ ## which record (default the first)
	local recordId
	recordId="$( rigRecordFile "${1:-1}" )" ; recordId="${recordId##*/}"
	printf '%s' "${recordId%.md}"
}
rigSetFile(){ ## which record (default the first)
	local setFile
	setFile="$( rigRecordFile "${1:-1}" )"
	printf '%s' "${setFile%.md}.set"
}
## The text a post, or an edit of one, carries: the JSON string of its body, as sent.
rigTextOf(){ ## body file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk -f "$rigTest/harness/AgentsHarnessPermissionSetAskText.awk" "$1"
}
## Whether that text holds one line exactly: the line stands between two line breaks of it.
rigTextLine(){ ## body file, line
	case "\\n$( rigTextOf "$1" )\\n" in
		*"\\n$2\\n"*) printf 'yes' ;;
		*) printf 'no' ;;
	esac
}
## How often that text holds one piece of text.
rigTextCount(){ ## body file, text
	rigTextOf "$1" | LC_ALL=C awk -v wantText="$2" -f "$rigTest/harness/AgentsHarnessPermissionSetAskCount.awk"
}

rigBotToken="rig-bot-token-TEAM"
rigOwnToken="rig-user-token-TESTER"
rigScenarioDir=""
rigSession=""
rigWs=""
## Where the refused calls point: under no folder of this machine, so no grant reaches them and nothing is written.
rigOut="/dev/null/rig-setask/out"
rigFar="/dev/null/rig-setask/far"
## The task of the scenarios that have one: an item of the board, named as the tooling names one.
rigItem="dispatch-20261012T1200Z-rig"
rigTaskRef=""
rigReason="the rig reworks its report files"
rigStart(){ ## scenario directory name, optional `task`: the board holds the item of the task
	rigScenarioDir="$rigTmp/$1"
	rigSession="rig-setask-$1"
	rigWs="$rigScenarioDir/ws"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigWs/IN"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=%s\n' "$rigBotToken" \
		> "$rigWs/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=%s\n' "$rigOwnToken" > "$rigWs/.local/.agents/$rigMember.agent.env"
	## Places by name: the workspace itself, and two folders outside it.
	printf '%s\t%s\t%s\t%s\t%s\n' rig-ws workspace read-write "$rigWs" workspace rig-out directory read-write "$rigOut" owner rig-far directory read-write "$rigFar" owner \
		> "$rigWs/.local/agents/directories.registry"
	rigTaskRef="the report rework"
	if [ "${2:-}" = "task" ] ; then
		printf -- '---\nstatus: dispatch-started\nowner: %s\nsession-id: %s\n---\n\n# Rework the report files\n\n## Brief\n\nThe rig rewrites its report files.\n' "$rigMember" "$rigSession" \
			| rigOwnerData="$rigScenarioDir/data" rigOwnerBoardPut running "$rigItem.md"
		rigTaskRef="the report rework, $rigItem"
	fi
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
	rigThreadNow 1 ""
}
## The ts the fake Slack gives the n-th post of a scenario.
rigPostTs(){ ## n
	printf '1700000001.000%s01' "$1"
}
## The thread of one post as conversations.replies returns it, with the owner's click or nothing.
rigThreadJson(){ ## which post, the owner's reaction name or empty
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"first"%s}],"has_more":false}\n' "$( rigPostTs "$1" )" \
		"${2:+,\"reactions\":[{\"name\":\"$2\",\"count\":2,\"users\":[\"URIGSELF1\",\"URIGOWNER\"]}]}"
}
rigThreadNow(){ ## which post, the owner's reaction name or empty
	rm -f "$rigScenarioDir/replies.later.json" "$rigScenarioDir/replies.later.when"
	rigThreadJson "$1" "$2" > "$rigScenarioDir/replies.json"
}
## The owner clicks once a file exists: the thread with his click is kept aside until then.
rigThreadLater(){ ## which post, the owner's reaction name, the file (a glob) his click waits for
	rigThreadJson "$1" "$2" > "$rigScenarioDir/replies.later.json"
	printf '%s\n' "$3" > "$rigScenarioDir/replies.later.when"
}

## How many calls that change something in Slack the scenario has made: a post, an edit, an emoji.
rigWrites(){
	awk '$0 == "chat.postMessage" || $0 == "chat.update" || $0 == "reactions.add" || $0 == "reactions.remove" { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG" 2>/dev/null
}
## One served call; an unanswered ask is re-waited without end, so a guard ends it: with settle, a quiet time after its last write.
rigKilled=""
rigCall(){ ## guard seconds, tool, argument object, optional settle
	local callPid callLeft callStartLeft=120 callReads callWrites callNow
	## A native root session (rigNative) carries no spawn identity: its session is the client's CLAUDE_CODE_SESSION_ID, and its member is served only while rigNativeMember names one.
	local callIdentity=( MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_SPAWN_AGENT="$rigMember" )
	[ -z "${rigNative:-}" ] || callIdentity=( CLAUDE_CODE_SESSION_ID="$rigSession" ${rigNativeMember:+MDAT_TEAM_MEMBER="$rigNativeMember"} )
	rigKilled="no"
	callReads="$( rigCalls conversations.replies )"
	callWrites="$( rigWrites )"
	set -m
	( cd "$rigWs" && printf '%s' "$3" | env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_THREAD -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u MDAT_TEAM_MEMBER \
		MDAT_DATA_ROOT="$rigScenarioDir/data" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigWs" "${callIdentity[@]}" MDAT_HARNESS_WAIT_TIMEOUT=1 MDAT_WAIT_REMIND=off \
		bash "$rigHarness" --intern-tool "$2" --access-read-root "$rigWs" --access-write-root "$rigWs/IN" ) > "$rigScenarioDir/out" 2> "$rigScenarioDir/err" &
	callPid=$!
	set +m
	callLeft="$1"
	while kill -0 "$callPid" 2>/dev/null && [ "$callLeft" -gt 0 ] ; do
		sleep 1
		if [ "${4:-}" = "settle" ] ; then
			if [ "$callStartLeft" -gt 0 ] && [ "$( rigCalls conversations.replies )" = "$callReads" ] ; then
				callStartLeft=$(( callStartLeft - 1 ))
				continue
			fi
			callNow="$( rigWrites )"
			if [ "$callNow" != "$callWrites" ] ; then
				callWrites="$callNow" ; callLeft="$1"
				continue
			fi
		fi
		callLeft=$(( callLeft - 1 ))
	done
	if kill -0 "$callPid" 2>/dev/null ; then
		{ kill -TERM -- "-$callPid" ; sleep 1 ; kill -KILL -- "-$callPid" ; wait "$callPid" ; } 2>/dev/null
	fi
	wait "$callPid" 2>/dev/null || :
	## Still waiting is read from what it said, never from a clock: a returned call says ASK-RESULT or CORRECTION.
	case "$( cat "$rigScenarioDir/out" 2> /dev/null )" in
		*'ASK-RESULT:'*|*'CORRECTION:'*) rigKilled="no" ;;
		*) rigKilled="yes" ;;
	esac
}
## One team operation in the scenario's workspace, as no session; out and err in op.out and op.err, rc in rigOpRc.
rigOpRc=0
rigOp(){ ## operation and its arguments
	rigOpRc=0
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
		MDAT_DATA_ROOT="$rigScenarioDir/data" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigWs" bash "$rigTools" "$@" ) > "$rigScenarioDir/op.out" 2> "$rigScenarioDir/op.err" || rigOpRc=$?
}
## A write the harness refuses: prints its refusal id. What the call printed is kept as refused.out.
rigRefused(){ ## path
	rigCall 60 Write "{\"path\":\"$1\",\"content\":\"x\"}"
	cp "$rigScenarioDir/out" "$rigScenarioDir/refused.out"
	rigRefusal "$rigScenarioDir/out"
}
## One ask with entries (a JSON list); with a quiet time nobody answers and the rig ends it once it only waits.
rigAskSet(){ ## refusal id, the entries as a JSON value, optional quiet seconds
	if [ -n "${3:-}" ] ; then
		rigCall "$3" RequestPermission "{\"refusal_id\":\"$1\",\"reason\":\"$rigReason\",\"task_ref\":\"$rigTaskRef\",\"entries\":$2}" settle
	else
		rigCall 120 RequestPermission "{\"refusal_id\":\"$1\",\"reason\":\"$rigReason\",\"task_ref\":\"$rigTaskRef\",\"entries\":$2}"
	fi
}
## One refused call asked alone, of the human-owner.
rigAskOne(){ ## refusal id, optional quiet seconds
	if [ -n "${2:-}" ] ; then
		rigCall "$2" RequestPermission "{\"to\":\"human-owner\",\"refusal_id\":\"$1\",\"reason\":\"$rigReason\",\"task_ref\":\"$rigTaskRef\"}" settle
	else
		rigCall 120 RequestPermission "{\"to\":\"human-owner\",\"refusal_id\":\"$1\",\"reason\":\"$rigReason\",\"task_ref\":\"$rigTaskRef\"}"
	fi
}
## Whether the session holds a grant for one call: the first word after GRANT:, or none.
rigGranted(){ ## tool, path
	rigOp --intern-op-permission-grant-read "$rigMember" --session-id "$rigSession" --tool "$1" --target "$2"
	LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*$/\1/p' "$rigScenarioDir/op.out" | sed -n 1p | awk '{ print ; hasGrant = 1 ; } END { if ( ! hasGrant ) { print "none" ; } ; }'
}
## The emoji of the tooling's own on one post: "<placed, in order>|<taken off, in order>".
rigEmoji(){ ## which post
	printf '%s|%s' "$( awk -v wantTs="$( rigPostTs "$1" )" '$1 == wantTs { emojiList = emojiList ( emojiList == "" ? "" : " " ) $2 ; } END { print emojiList ; }' "$rigScenarioDir/reactions" 2>/dev/null )" \
		"$( awk -v wantTs="$( rigPostTs "$1" )" '$1 == wantTs { emojiList = emojiList ( emojiList == "" ? "" : " " ) $2 ; } END { print emojiList ; }' "$rigScenarioDir/reactions.removed" 2>/dev/null )"
}

## The one number a stream of single requests is held to, from the model's own home.
rigLimit="$( MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.PermissionHolds.decl.include ; printf "%s" "${agentsPermissionSingleAsks:-}"' 2>/dev/null )"
rigAssert "the number of single requests the human-owner answers for one session and one task is one number, held in one place" \
	"$rigLimit:$( grep -c '^agentsPermissionSingleAsks=' "$rigHere"/*/*.include "$rigHere"/*/*.sh 2>/dev/null | awk -F: '{ countSum += $NF ; } END { print countSum + 0 ; }' )" "1:1"

echo "-- a member asks for what its task needs in one ask: one post, and one click grants all of it --"
rigStart asked-set task
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
[ -n "$rigFirst" ] || rigRefuse "the rig produced no refusal to ask permission for"
## His click lands once the set is written beside its record.
rigThreadLater 1 unlock "$rigWs/.local/agents/pending/*.set"
rigAskSet "$rigFirst" '["Read,Write:@rig-out:reports/**","purpose: write the report files there","Read,Grep,Glob:@rig-far:docs/**","Read:@.skillset-.local:magic-tester/**","WebSearch"]'
rigAssert "the ask comes back answered: allow-set, with the grant of the whole set" \
	"$( rigFirstLine "$rigScenarioDir/out" ):$( rigVerdictLine ):$( rigLines "$rigScenarioDir/out" "GRANT: set 6 entries for $rigMember" )" \
	"ASK-RESULT: RECEIVED:VERDICT: allow-set:1"
rigSetId="$( rigRecordId )"
rigAssert "and says it was asked as one set, for whom and for which task, and what one answer does" \
	"$( rigLines "$rigScenarioDir/out" "NOTE: asked as one Permission set, pending reply $rigSetId: 6 entries for $rigMember, for the task $rigItem. One answer of the human-owner covers them all: allow-set grants every entry, deny grants none, and edit returns the set to you with the change to make." )" 1
rigAssert "one post to the human-owner, the team bot's, a message of its own, and one record: a permission set of the asking member" \
	"$( cat "$rigScenarioDir/posted-as.1" 2>/dev/null ):$( rigHolds "$rigScenarioDir/post.1" '"thread_ts"' ):$( rigRecordCount ):$( rigRecordField kind ):$( rigRecordField owner ):$( rigRecordField address-to ):$( rigRecordField ask-identity ):$( rigRecordField item )" \
	"$rigBotToken:no:1:permission-set:$rigMember:human-owner:bot:$rigItem"
rigAssert "its set is for the task, this session and this member alone, and keeps every entry as one tool and its exact target" \
	"$( rigLines "$( rigSetFile )" 'scope: task' ):$( rigLines "$( rigSetFile )" "item: $rigItem" ):$( rigLines "$( rigSetFile )" "session-id: $rigSession" ):$( rigLines "$( rigSetFile )" "participants: $rigMember" ):$( rigStarts "$( rigSetFile )" 'entry: ' ):$( rigLines "$( rigSetFile )" "entry: Write:$rigOut/reports/**" ):$( rigLines "$( rigSetFile )" "entry: Glob:$rigFar/docs/**" ):$( rigLines "$( rigSetFile )" 'entry: WebSearch' )" \
	"1:1:1:1:6:1:1:1"
rigAssert "the post says it is a permission set for this task, and how one answer covers it" \
	"$( rigTextLine "$rigScenarioDir/post.1" '# 🔐 Permission set' ):$( rigTextLine "$rigScenarioDir/post.1" 'May the participants have these, for this task only?' ):$( rigHolds "$rigScenarioDir/post.1" 'allow-set' ):$( rigTextLine "$rigScenarioDir/post.1" "- $rigMember" )" \
	"yes:yes:yes:yes"
rigAssert "a place asked by its name is shown by that name, with every tool asked for it: two folders, each by the name of its place" \
	"$( rigTextLine "$rigScenarioDir/post.1" '- `rig-out:reports/**` — Read, Write' ):$( rigTextLine "$rigScenarioDir/post.1" '- `rig-far:docs/**` — Read, Grep, Glob' )" "yes:yes"
rigAssert "an entry the member's own floor already covers is not asked: the post carries no place for it, and no held group to show it" \
	"$( rigTextCount "$rigScenarioDir/post.1" '.skillset-.local:magic-tester/**' ):$( rigTextCount "$rigScenarioDir/post.1" 'Already held' )" "0:0"
rigAssert "a tool asked with no place is shown as a tool, for any target" "$( rigTextLine "$rigScenarioDir/post.1" '- WebSearch — any target' )" "yes"
rigAssert "what a place is for stands under it, and what the whole access is for stands once, both in the member's words" \
	"$( rigTextLine "$rigScenarioDir/post.1" '  - write the report files there' ):$( rigTextLine "$rigScenarioDir/post.1" '**💡 What it is for**' ):$( rigTextLine "$rigScenarioDir/post.1" "$rigReason" ):$( rigTextCount "$rigScenarioDir/post.1" "$rigReason" )" \
	"yes:yes:yes:1"
rigAssert "every place stands once, and no path of this machine is shown" \
	"$( rigTextCount "$rigScenarioDir/post.1" 'rig-out:reports/**' ):$( rigTextCount "$rigScenarioDir/post.1" 'rig-far:docs/**' ):$( rigTextCount "$rigScenarioDir/post.1" '.skillset-.local:magic-tester/**' ):$( rigTextCount "$rigScenarioDir/post.1" 'WebSearch' ):$( rigTextCount "$rigScenarioDir/post.1" '/dev/null' ):$( rigTextCount "$rigScenarioDir/post.1" '`/' )" \
	"1:1:0:1:0:0"
rigAssert "the set's own answer emoji are placed under it by the bot; answered, it gets the answered mark, and the bot takes its own answer emoji off it but for the chosen one, which stays so the answer still shows" "$( rigEmoji 1 )" "x unlock white_check_mark|x"
rigAssert "the answer is confirmed once, in the thread of the post, by the bot: the one other post" \
	"$( rigCalls chat.postMessage ):$( cat "$rigScenarioDir/posted-as.2" 2>/dev/null ):$( rigHolds "$rigScenarioDir/post.2" "\"thread_ts\":\"$( rigPostTs 1 )\"" ):$( rigHolds "$rigScenarioDir/post.2" "Read: \`allow-set\` by human-owner. Granted: 6 permission(s) to $rigMember, for this task only." )" \
	"2:$rigBotToken:yes:yes"
rigAssert "its record is closed with that verdict" "$( rigRecordField status ):$( rigRecordField verdict )" "reply-received:allow-set"
rigAssert "every entry is granted for the task: the refused call, the rest of its folder, the other place by the tools asked there, and nothing that was not asked" \
	"$( rigGranted Write "$rigOut/reports/one.txt" ):$( rigGranted Read "$rigOut/reports/deep/two.txt" ):$( rigGranted Grep "$rigFar/docs/a.md" ):$( rigGranted Write "$rigFar/docs/a.md" ):$( rigGranted Write "$rigOut/else/x.txt" )" \
	"task:task:task:none:none"

echo "-- a set is no single request: the first call asked alone after it is still posted --"
rigOther="$( rigRefused "$rigFar/docs/new.md" )"
rigThreadNow 3 ""
rigAskOne "$rigOther" 8
rigAssert "a call the set did not ask for, asked alone: a prompt of its own, a single permission, open" \
	"$( rigCalls chat.postMessage ):$( rigRecordCount ):$( rigRecordField kind 2 ):$( rigRecordField refusal-id 2 ):$( rigRecordField status 2 )" \
	"3:2:permission:$rigOther:reply-pending"

echo "-- entries that do not cover the refused call: a correction, and nothing is posted --"
rigStart not-covered task
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
rigAskSet "$rigFirst" '["Read,Grep:@rig-out:reports/**","Read,Write:@rig-far:docs/**"]'
rigAssert "the tool of the refused call is not asked for its place: a correction that names the call, nothing posted, nothing recorded" \
	"$rigKilled:$( rigStarts "$rigScenarioDir/out" 'CORRECTION: RequestPermission: nothing was asked. The entries do not cover the call that was refused: Write on rig-out:reports/one.txt.' ):$( rigCalls chat.postMessage ):$( rigRecordCount )" \
	"no:1:0:0"
rigAskSet "$rigFirst" '["Raed,Write:@rig-out:reports/**"]'
rigAssert "an entry that names no tool the permission model knows: a correction that names the entry, nothing posted" \
	"$rigKilled:$( rigStarts "$rigScenarioDir/out" 'CORRECTION: RequestPermission: nothing was asked.' ):$( rigHolds "$rigScenarioDir/out" "names a tool the permission model does not know: 'Raed'" ):$( rigCalls chat.postMessage ):$( rigRecordCount )" \
	"no:1:yes:0:0"
rigAskSet "$rigFirst" '["Read,Write:@rig-nowhere:OUT/**"]'
rigAssert "an entry that names no known place: a correction, nothing posted" \
	"$rigKilled:$( rigStarts "$rigScenarioDir/out" 'CORRECTION: RequestPermission: nothing was asked' ):$( rigHolds "$rigScenarioDir/out" 'Read:@rig-nowhere:OUT/**' ):$( rigCalls chat.postMessage ):$( rigRecordCount )" \
	"no:1:yes:0:0"
rigAskSet "$rigFirst" '["Write:@rig-out:reports/one.txt"]' 8
rigAssert "control: an entry for exactly the refused call covers it, and the set is posted" \
	"$rigKilled:$( rigCalls chat.postMessage ):$( rigRecordCount ):$( rigRecordField kind ):$( rigLines "$( rigSetFile )" "entry: Write:$rigOut/reports/one.txt" )" "yes:1:1:permission-set:1"

echo "-- a second call asked alone of the human-owner for the same task is not posted; a set after it is --"
rigStart stream task
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
rigThreadNow 1 one
rigAskOne "$rigFirst"
rigAssert "control: the first call asked alone is posted to him, and his allow-once is applied and confirmed" \
	"$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigVerdictLine ):$( rigCalls chat.postMessage ):$( rigRecordCount ):$( rigRecordField kind ):$( rigRecordField status )" \
	"no:ASK-RESULT: RECEIVED:VERDICT: allow-once:2:1:permission:reply-received"
rigStreamId="$( rigRecordId )"
rigSecond="$( rigRefused "$rigOut/reports/two.txt" )"
rigThreadNow 3 ""
rigAskOne "$rigSecond"
rigAssert "the second call asked alone comes back as a correction that names the answered request and the rule" \
	"$rigKilled:$( rigLines "$rigScenarioDir/out" "CORRECTION: RequestPermission: nothing was posted. A session asks the human-owner for one call alone at most $rigLimit time(s) for a task, and he has already answered that many of this session for this task: pending reply $rigStreamId. Ask once for what the rest of the task needs: call RequestPermission again with this refusal_id and entries, one entry for each place, written Tool,Tool:<folder>/**, with every tool you will use there, in every workspace the task touches, and say what the access is for. The entries must cover the refused call." )" \
	"no:1"
rigAssert "nothing was posted, edited or recorded for it" \
	"$( rigCalls chat.postMessage ):$( rigCalls chat.update ):$( rigRecordCount ):$( rigGranted Write "$rigOut/reports/two.txt" )" "2:0:1:none"
rigThreadLater 3 x "$rigWs/.local/agents/pending/*.set"
rigAskSet "$rigSecond" '["Read,Write:@rig-out:reports/**"]'
rigAssert "the same refusal asked with entries is posted: a set never triggers the rule, and his cross on it is a deny for all of it" \
	"$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigVerdictLine ):$( rigRecordCount ):$( rigRecordField kind 2 ):$( rigRecordField verdict 2 ):$( rigCalls chat.postMessage ):$( rigHolds "$rigScenarioDir/post.4" "Read: \`deny\` by human-owner. Nothing is granted to $rigMember." ):$( rigGranted Write "$rigOut/reports/two.txt" )" \
	"no:ASK-RESULT: RECEIVED:VERDICT: deny:2:permission-set:deny:4:yes:none"

echo "-- with no board item for the task the set is for the session; open, it is not asked twice; it is withdrawn as a set is --"
rigStart session-scope
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
## The entries as one text, an entry a line, are taken as the list is.
rigAskSet "$rigFirst" '"Read,Write:@rig-out:reports/**\nRead:@rig-far"' 8
rigAssert "posted and open: a set of scope session that names no item, shown as for this session only" \
	"$( rigCalls chat.postMessage ):$( rigRecordCount ):$( rigRecordField kind ):$( rigRecordField status ):$( rigLines "$( rigSetFile )" 'scope: session' ):$( rigLines "$( rigSetFile )" 'item: ' ):$( rigStarts "$( rigSetFile )" 'entry: ' ):$( rigTextLine "$rigScenarioDir/post.1" 'May the participants have these, for this session only?' ):$( rigTextLine "$rigScenarioDir/post.1" '- `rig-far:**` — Read' )" \
	"1:1:permission-set:reply-pending:1:1:3:yes:yes"
rigAssert "nothing is granted while he has not answered" "$( rigGranted Write "$rigOut/reports/one.txt" )" "none"
rigAskSet "$rigFirst" '["Read,Write:@rig-out:reports/**"]'
rigAssert "asked again while it is open: already open, nothing posted, nothing recorded" \
	"$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigCalls chat.postMessage ):$( rigRecordCount )" "no:ASK-RESULT: ALREADY-OPEN:1:1"
rigCall 60 RequestPermission "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig no longer needs the folder\"}"
rigAssert "withdrawn by its asker: closed with no verdict, nothing granted, its post, which nobody replied to or reacted on, deleted and never edited" \
	"$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigRecordField status ):$( rigRecordField verdict ):$( rigGranted Write "$rigOut/reports/one.txt" ):$( cat "$rigScenarioDir/deleted" 2>/dev/null | LC_ALL=C tr '\n' ' ' ):$( [ -e "$rigScenarioDir/edited" ] && printf edited || printf not-edited )" \
	"no:ASK-RESULT: WITHDRAWN:withdrawn:none:none:$( rigPostTs 1 ) :not-edited"

## A run of the item as the spawn store holds it; `spawns:` names the item, and its end is the spawn proxy's own close of its asks.
rigRunRecord(){ ## run, optional item the run works
	local runSpawns=""
	[ -z "${2:-}" ] || runSpawns="spawns: $2"$'\n'
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: trk-%s\nhost: %s\nowner: %s\nstatus: spawn-started\n%s---\n\n# rig run\n' \
		"$1" "$1" "$1" "$( hostname -s 2> /dev/null )" "$rigMember" "$runSpawns" | rigOwnerData="$rigScenarioDir/data" rigOwnerSpawnPut "$1" \
		|| rigRefuse "the record of run $1 could not be written"
}
rigEndRun(){ ## run
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID MDAT_DATA_ROOT="$rigScenarioDir/data" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigWs" MDAT_SPAWN_AGENT="$rigMember" \
		bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionStore.decl.include ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnProxyClose.decl.include ; AgentsToolsSessionStoreSessionRunRecordInto endRecord "$1" && AgentsToolsSpawnProxyWithdrawAsks "$endRecord"' _ "$1" ) > "$rigScenarioDir/end.out" 2> "$rigScenarioDir/end.err" || :
}
## A refusal of the run's own, made by the refusal record's own operation, as a refused call of a later run would make it: prints its id.
rigRefusedOp(){ ## path
	rigOp --intern-op-permission-refusal-log "$rigMember" --session-id "$rigSession" --tool Write --target "$1" --reason 'a write the rig made up'
	rigFirstLine "$rigScenarioDir/op.out"
}
echo "-- a set that names a board item outlives the run that asked it: a later run of the item is given the open ask, and what was answered after the first run ended --"
rigStart outlives task
rigRunOne="$rigSession"
rigRunRecord "$rigRunOne" "$rigItem"
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
rigAskSet "$rigFirst" '["Read,Write:@rig-out:reports/**"]' 8
rigAssert "control: the set of the task is posted and open" \
	"$rigKilled:$( rigCalls chat.postMessage ):$( rigRecordCount ):$( rigRecordField status ):$( rigRecordField item )" "yes:1:1:reply-pending:$rigItem"
rigOpenId="$( rigRecordId )"
rigEndRun "$rigRunOne"
rigAssert "the run that asked ends: its open set of the item is not withdrawn, and its post is left as it was" \
	"$( rigRecordField status ):$( rigRecordField verdict ):$( rigCalls chat.update )" "reply-pending:none:0"
rigSession="$rigRunOne-again"
rigRunRecord "$rigSession" "$rigItem"
rigSecond="$( rigRefusedOp "$rigOut/reports/one.txt" )"
rigAskSet "$rigSecond" '["Read,Write:@rig-out:reports/**"]'
rigAssert "a later run of the same item asks the same set: the open ask is named and nothing is posted or recorded" \
	"$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigHolds "$rigScenarioDir/out" "pending reply $rigOpenId" ):$( rigCalls chat.postMessage ):$( rigRecordCount )" "no:ASK-RESULT: ALREADY-OPEN:yes:1:1"
rigThreadNow 1 unlock
rigAssert "his allow, given after the first run ended, is held by the later run, and the record closes with it" \
	"$( rigGranted Write "$rigOut/reports/one.txt" ):$( rigGranted Read "$rigOut/reports/deep/two.txt" ):$( rigGranted Write "$rigOut/else/x.txt" ):$( rigRecordCount ):$( rigRecordField status ):$( rigRecordField verdict )" \
	"planned:planned:none:1:reply-received:allow-set"

echo "-- a deny on record for the same set and item is the answer of a later run, and no new ask --"
rigStart denied task
rigRunOne="$rigSession"
rigRunRecord "$rigRunOne" "$rigItem"
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
rigThreadNow 1 x
rigAskSet "$rigFirst" '["Read,Write:@rig-out:reports/**"]'
rigAssert "control: his cross on the set is a deny for all of it" \
	"$rigKilled:$( rigVerdictLine ):$( rigRecordCount ):$( rigRecordField verdict ):$( rigCalls chat.postMessage ):$( rigGranted Write "$rigOut/reports/one.txt" )" "no:VERDICT: deny:1:deny:2:none"
rigEndRun "$rigRunOne"
rigSession="$rigRunOne-again"
rigRunRecord "$rigSession" "$rigItem"
rigSecond="$( rigRefusedOp "$rigOut/reports/one.txt" )"
rigAskSet "$rigSecond" '["Read,Write:@rig-out:reports/**"]'
rigAssert "a later run asks the same set for the same item: the verdict on record comes back, nothing is posted or recorded" \
	"$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigVerdictLine ):$( rigCalls chat.postMessage ):$( rigRecordCount )" "no:ASK-RESULT: RECEIVED:VERDICT: deny:2:1"
rigThreadNow 3 ""
rigAskSet "$rigSecond" '["Read,Write:@rig-out:reports/**","Read:@rig-far:docs/**"]' 8
rigAssert "control: another set for the same item is asked as before" \
	"$rigKilled:$( rigCalls chat.postMessage ):$( rigRecordCount ):$( rigRecordField status 2 ):$( rigRecordField kind 2 )" "yes:3:2:reply-pending:permission-set"
rigCall 60 RequestPermission "{\"pending_id\":\"$( rigRecordId 2 )\",\"withdraw\":\"the rig is done with this set\"}"

echo "-- a deny holds for the members its set was for, and a later allow of the same set lifts it --"
rigStart narrowed task
rigRunRecord "$rigSession" "$rigItem"
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
rigThreadNow 1 x
rigAskSet "$rigFirst" '["Read,Write:@rig-out:reports/**"]'
rigEntries="$( LC_ALL=C sed -n 's/^entry: //p' "$( rigSetFile )" )"
rigDenyFor(){ ## the members a set would be for -> the verdict on record, or none
	rigOp --intern-op-pending-reply-earlier "$rigMember" --session-id "$rigSession" --kind permission-set --item "$rigItem" --set-entries "$rigEntries" --set-participants "$1" < /dev/null
	[ "$rigOpRc" = 0 ] || rigRefuse "the earlier-answer finder failed: $( cat "$rigScenarioDir/op.err" )"
	awk '$1 == "EARLIER-RECORD" { print $4 ; hasRow = 1 ; } END { if ( ! hasRow ) { print "none" ; } ; }' "$rigScenarioDir/op.out"
}
rigAssert "a deny is given back for the member its set was for, not for another nor for a set of both" \
	"$( rigDenyFor "$rigMember" ):$( rigDenyFor magic-devops ):$( rigDenyFor "$rigMember magic-devops" )" "deny:none:none"
sleep 1
rigOp --request-permission-set --team-member magic-coordinator "$rigItem" --session-id "$rigSession" --entry "Read,Write:$rigOut/reports/**" --participant "$rigMember" --participant magic-devops
rigThreadNow 3 unlock
rigCall 60 RequestPermission "{\"pending_id\":\"$( rigRecordId 2 )\"}"
rigAssert "a later allow of the same set, for members it covers, lifts the deny" \
	"$( rigRecordCount ):$( rigRecordField verdict 2 ):$( rigDenyFor "$rigMember" )" "2:allow-set:none"

echo "-- a set that names no item stays with its run: it is withdrawn when the run ends, and a later run asks again --"
rigStart noitem
rigRunOne="$rigSession"
rigRunRecord "$rigRunOne"
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
rigAskSet "$rigFirst" '["Read,Write:@rig-out:reports/**"]' 8
rigAssert "control: the set of the session names no item, and is open" \
	"$rigKilled:$( rigRecordCount ):$( rigRecordField status ):$( rigLines "$( rigSetFile )" 'scope: session' )" "yes:1:reply-pending:1"
rigEndRun "$rigRunOne"
rigAssert "the run that asked ends: its set is withdrawn, as before" "$( rigRecordField status )" "withdrawn"
rigSession="$rigRunOne-again"
rigRunRecord "$rigSession"
rigSecond="$( rigRefusedOp "$rigOut/reports/one.txt" )"
rigAskSet "$rigSecond" '["Read,Write:@rig-out:reports/**"]' 8
rigAssert "a later run asks the same set: it is asked again, a record of its own, open" \
	"$rigKilled:$( rigRecordCount ):$( rigRecordField status 2 ):$( rigRecordField kind 2 )" "yes:2:reply-pending:permission-set"

echo "-- his newest message is in a thread of the team channel: a permission ask is still posted to his conversation with the bot, as the root of a thread of its own --"
rigStart ownerthread task
## The newest message he wrote that this member owes a reply to, in a thread of the team channel about another matter (the member's owed-reply store).
mkdir -p "$rigWs/.local/agents/schedule/owed"
## A reply posted into his thread clears what is owed there and records the address as dismissed, so each post below that must answer in it is given the line again and the record is dropped.
rigOwed(){
	## The row names the member by its handle: in a channel, only such a row is one the member owes a reply to.
	printf '%s\tslack:CRIG00001:1699999999.000100\tURIGOWNER\t@%s a question about another project\n' "$( date +%s )" "$rigMember" > "$rigWs/.local/agents/schedule/owed/$rigMember"
	rm -f "$rigWs/.local/agents/schedule/owed/$rigMember.dismissed"
}
rigOwed
## That thread of his is a real one in the fake Slack: its thread holds his message and the post a reply would be, so a post sent into it is accepted.
rigOwnerThread(){ ## optional: the ts of the post that stands beside his message
	local threadBeside=""
	[ -z "${1:-}" ] || threadBeside=",{\"ts\":\"$1\",\"user\":\"URIGSELF1\",\"text\":\"first\"}"
	printf '{"ok":true,"messages":[{"ts":"1699999999.000100","user":"URIGOWNER","text":"a question about another project"}%s],"has_more":false}\n' \
		"$threadBeside" > "$rigScenarioDir/replies.json"
}
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
rigOwnerThread "$( rigPostTs 1 )"
rigThreadLater 1 unlock "$rigWs/.local/agents/pending/*.set"
rigAskSet "$rigFirst" '["Read,Write:@rig-out:reports/**"]'
rigAssert "a set is posted as a message of its own in his conversation with the bot: no thread of the team channel, no channel of the team, the bot's, and its text as it is" \
	"$rigKilled:$( cat "$rigScenarioDir/posted-as.1" 2>/dev/null ):$( rigHolds "$rigScenarioDir/post.1" '"thread_ts"' ):$( rigHolds "$rigScenarioDir/post.1" 'CRIG00001' ):$( rigHolds "$rigScenarioDir/post.1" '1699999999.000100' ):$( rigTextLine "$rigScenarioDir/post.1" '# 🔐 Permission set' )" \
	"no:$rigBotToken:no:no:no:yes"
rigAssert "its record names the post as the root of its own thread: its question ts and its thread ts are that post's" \
	"$( rigRecordField question-ts ):$( rigRecordField thread-ts ):$( rigRecordField kind )" "$( rigPostTs 1 ):$( rigPostTs 1 ):permission-set"
rigOther="$( rigRefused "$rigFar/docs/new.md" )"
rigThreadNow 3 ""
rigAskOne "$rigOther" 8
rigAssert "a call asked alone is posted the same way: a message of its own in his conversation, no thread of the team channel, the bot's" \
	"$( cat "$rigScenarioDir/posted-as.3" 2>/dev/null ):$( rigHolds "$rigScenarioDir/post.3" '"thread_ts"' ):$( rigHolds "$rigScenarioDir/post.3" 'CRIG00001' ):$( rigHolds "$rigScenarioDir/post.3" '1699999999.000100' )" "$rigBotToken:no:no:no"
rigAssert "and its record names that post as the root of its own thread" \
	"$( rigRecordField question-ts 2 ):$( rigRecordField thread-ts 2 ):$( rigRecordField kind 2 )" "$( rigPostTs 3 ):$( rigPostTs 3 ):permission"
rigOwnerThread
rigOp --slack-send-message --team-member "$rigMember" human-owner "A plain note from the member, not an ask."
rigAssert "control: the member's own plain message to him still answers in the thread he is owed a reply in" \
	"$rigOpRc:$( rigHolds "$rigScenarioDir/op.err" 'the human-owner asked in the thread CRIG00001:1699999999.000100' ):$( rigHolds "$rigScenarioDir/post.4" '"thread_ts":"1699999999.000100"' )" "0:yes:yes"
rigOwed
rigCall 20 AskQuestion '{"to":"human-owner","level":"scope","question":"Should the rig proceed with the second scenario now?"}' settle
rigAssert "control: a plain question to him is posted into the thread he is owed a reply in, as the send does" \
	"$( rigHolds "$rigScenarioDir/post.5" '"thread_ts":"1699999999.000100"' ):$( rigHolds "$rigScenarioDir/post.5" 'CRIG00001' )" "yes:yes"
rigOwed
rigCall 20 ConfirmReadback '{"to":"human-owner","level":"scope","question":"Is this what the rig is to do next?","understood":"the rig runs the second scenario","source":"the rig brief","will_do":"run the second scenario"}' settle
rigAssert "control: a readback to him is posted into the thread he is owed a reply in, as the send does" \
	"$( rigHolds "$rigScenarioDir/post.6" '"thread_ts":"1699999999.000100"' ):$( rigHolds "$rigScenarioDir/post.6" 'CRIG00001' )" "yes:yes"

echo "-- what counts as a call asked alone and answered by the human-owner, as the operation reads it --"
rigStart counted task
rigOwnerData="$rigScenarioDir/data" rigOwnerBoardWrite running "dispatch-20261012T1300Z-other.md" -- '---\nstatus: dispatch-started\nowner: %s\n---\n\n# Another task\n' "$rigMember"
mkdir -p "$rigWs/.local/agents/pending"
rigRecord(){ ## id, status, owner, session, kind, item (or -), task ref, verdict (or -), answered by (or -)
	{
		printf -- '---\nstatus: %s\nowner: %s\nsession-id: %s\nkind: %s\naddress-to: human-owner\n' "$2" "$3" "$4" "$5"
		[ "$6" = "-" ] || printf 'item: %s\n' "$6"
		printf 'task-ref: %s\n' "$7"
		[ "$8" = "-" ] || printf 'verdict: %s\n' "$8"
		[ "$9" = "-" ] || printf 'answered-by: %s\n' "$9"
		printf -- '---\n\n# Question asked\n\nrig\n'
	} > "$rigWs/.local/agents/pending/$1.md"
}
rigSingles(){ ## member, session, task ref -> the first line of what the operation prints
	rigOp --intern-op-permission-single-asks "$1" --session-id "$2" --task-ref "$3"
	rigFirstLine "$rigScenarioDir/op.out"
}
rigRecord rec-owner reply-received "$rigMember" sess-1 permission "$rigItem" "the rework, $rigItem" allow-once URIGOWNER
rigAssert "a single permission he answered, of this member, this session and this task: counted, and the next is stopped" \
	"$( rigSingles "$rigMember" sess-1 "more of the rework, $rigItem" ):$( rigLines "$rigScenarioDir/op.out" 'ANSWERED: rec-owner' )" "SINGLE-ASKS: stop 1 $rigLimit:1"
rigAssert "another session, another member, another task: none counted" \
	"$( rigSingles "$rigMember" sess-2 "the rework, $rigItem" )|$( rigSingles magic-developer sess-1 "the rework, $rigItem" )|$( rigSingles "$rigMember" sess-1 'dispatch-20261012T1300Z-other' )" \
	"SINGLE-ASKS: go 0 $rigLimit|SINGLE-ASKS: go 0 $rigLimit|SINGLE-ASKS: go 0 $rigLimit"
rigRecord rec-denied reply-received "$rigMember" sess-3 permission "$rigItem" "$rigItem" deny human-owner
rigAssert "his deny is an answer too, and so is one recorded under his name" "$( rigSingles "$rigMember" sess-3 "$rigItem" )" "SINGLE-ASKS: stop 1 $rigLimit"
rigRecord rec-member reply-received "$rigMember" sess-4 permission "$rigItem" "$rigItem" allow-session magic-coordinator
rigAssert "a call a member or the coordinator answered never reached him: not counted" "$( rigSingles "$rigMember" sess-4 "$rigItem" )" "SINGLE-ASKS: go 0 $rigLimit"
rigRecord rec-withdrawn withdrawn "$rigMember" sess-5 permission "$rigItem" "$rigItem" - -
rigRecord rec-open reply-pending "$rigMember" sess-5 permission "$rigItem" "$rigItem" - -
rigAssert "one withdrawn and one still open are no answers of his: not counted" "$( rigSingles "$rigMember" sess-5 "$rigItem" )" "SINGLE-ASKS: go 0 $rigLimit"
rigRecord rec-set reply-received "$rigMember" sess-6 permission-set "$rigItem" "$rigItem" allow-set URIGOWNER
printf 'scope: task\nitem: %s\nsession-id: sess-6\nparticipants: %s\nentry: Read:/nowhere/rig/**\n' "$rigItem" "$rigMember" > "$rigWs/.local/agents/pending/rec-set.set"
rigAssert "a set asked as a set never counts" "$( rigSingles "$rigMember" sess-6 "$rigItem" )" "SINGLE-ASKS: go 0 $rigLimit"
rigRecord rec-joined reply-received "$rigMember" sess-7 permission-set "$rigItem" "$rigItem" allow-set URIGOWNER
printf 'scope: session\nitem: %s\nsession-id: sess-7\nparticipants: %s\nentry: Write:/nowhere/rig/one\nentry: Write:/nowhere/rig/two\nrefusal: refusal-a\tWrite:/nowhere/rig/one\nrefusal: refusal-b\tWrite:/nowhere/rig/two\n' "$rigItem" "$rigMember" \
	> "$rigWs/.local/agents/pending/rec-joined.set"
rigAssert "a prompt that single calls were added to, answered by him, is single calls that reached him: counted" "$( rigSingles "$rigMember" sess-7 "$rigItem" )" "SINGLE-ASKS: stop 1 $rigLimit"
rigRecord rec-words reply-received "$rigMember" sess-8 permission - 'Tidy the notes' allow-once URIGOWNER
rigAssert "with no board item the task is the one the member names, however it spaces or cases the words" \
	"$( rigSingles "$rigMember" sess-8 'tidy  the   NOTES' )|$( rigSingles "$rigMember" sess-8 'another job' )" "SINGLE-ASKS: stop 1 $rigLimit|SINGLE-ASKS: go 0 $rigLimit"

echo "-- the hint of a refused call carries the practice of the RequestPermission declaration, word for word --"
rigStart hint
rigFirst="$( rigRefused "$rigOut/reports/one.txt" )"
rigHint="$rigScenarioDir/refused.out"
rigAssert "the line after the refusal id says it is no verdict, and names the tool and the id to ask with" \
	"$( LC_ALL=C awk 'seenId { print substr( $0, 1, 33 ) ; exit ; } /^REFUSAL-ID: / { seenId = 1 ; }' "$rigHint" ):$( rigHolds "$rigHint" "Ask for it with RequestPermission refusal_id=$rigFirst, a reason and a task_ref." )" \
	"This is a refusal, not a verdict.:yes"
## The practice as the declaration carries it: from its first numbered line to the sentence that ends it.
rigPractice="$( LC_ALL=C awk -f "$rigTest/harness/AgentsHarnessPermissionSetAskPractice.awk" "$rigHere"/*/AgentsHarnessTools.json )"
rigPracticeLines="$( printf '%s\n' "$rigPractice" | grep -c . )"
rigAssert "the declaration carries the practice, in at most five lines, each numbered" \
	"$( [ "$rigPracticeLines" -ge 3 ] && [ "$rigPracticeLines" -le 5 ] && printf in-five || printf "$rigPracticeLines" ):$( printf '%s\n' "$rigPractice" | LC_ALL=C grep -c -v '^([1-5]) ' )" "in-five:0"
## Whether a text says one piece of text: y, or the piece it lacks.
rigSaid(){ ## text, piece
	case "$1" in
		*"$2"*) printf 'y' ;;
		*) printf '[%s]' "$2" ;;
	esac
}
rigHintHeld=0
while IFS= read -r rigPracticeLine ; do
	[ -n "$rigPracticeLine" ] || continue
	[ "$( rigLines "$rigHint" "$rigPracticeLine" )" = "1" ] || rigHintHeld=$(( rigHintHeld + 1 ))
done <<< "$rigPractice"
rigAssert "the hint holds every line of it once, word for word" "$rigHintHeld" 0
rigAssert "the practice says each thing the task is asked by: what the task needs, once, places as folders, every tool, every workspace, what for, and one call alone only for a single case" \
	"$( for rigWord in 'work out what the task needs' 'Ask once' '/**' 'every tool' 'every workspace' 'what the access is for' 'one call alone' ; do rigSaid "$rigPractice" "$rigWord" ; done )" "yyyyyyy"
rigOp --intern-op-permission-refusal-log "$rigMember" --session-id "$rigSession" --tool Read --target /nowhere/rig/hint --reason 'a read the rig made up'
rigAssert "the refusal record's own operation gives the hint, so a native client's refusal says the same" \
	"$( rigStarts "$rigScenarioDir/op.out" 'refusal-' ):$( rigStarts "$rigScenarioDir/op.out" 'HINT: This is a refusal, not a verdict.' ):$( rigStarts "$rigScenarioDir/op.out" 'HINT: (1) ' )" "1:1:1"
rigDeclared="$( LC_ALL=C grep -F '"name":"RequestPermission"' "$rigHere"/*/AgentsHarnessTools.json )"
rigAssert "the declaration takes entries, a list, and holds no apostrophe" \
	"$( rigSaid "$rigDeclared" '"entries":{"type":"array","items":{"type":"string"}' ):$(( $( printf '%s' "$rigDeclared" | LC_ALL=C tr -c -d "'" | wc -c ) ))" "y:0"

rigUnknown="$( cat "$rigTmp"/*/curl.log 2>/dev/null | awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' )"
rigAssert "no request went anywhere but a Slack method" "$rigUnknown" 0

echo "-- a native root session asks for its set as the member its own CheckList names --"
## No spawn identity: the harness and every check it calls must name the session by the one rule, the sole member whose CheckList its store keeps.
rigStart native-set
rigNative=yes rigNativeMember="$rigMember"
rigCall 60 CheckList '{"todos":[{"content":"rig native work","status":"in_progress","activeForm":"rig native working"}]}'
rigNativeMember=""
rigNativeFirst="$( rigRefused "$rigOut/reports/native.txt" )"
[ -n "$rigNativeFirst" ] || rigRefuse "the native session produced no refusal to ask permission for; the Write returned: $( head -c 600 "$rigScenarioDir/refused.out" ) $( head -c 600 "$rigScenarioDir/err" )"
rigAskSet "$rigNativeFirst" '["Read,Write:@rig-out:reports/**"]' 20
rigAssert "control: the native session holds one CheckList, the member's" "$( ls "$rigWs/.local/agents/sessions/$rigSession/" 2> /dev/null | grep -c '\.checklist\.md$' )" "1"
rigAssert "the set is asked as that member, and not refused for the identity of the session" "$( rigLines "$rigScenarioDir/out" "this session acts as" ):$( rigLines "$rigScenarioDir/out" "is recorded for session" ):$( rigRecordField owner )" "0:0:$rigMember"
rigNative=""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION SET ASK CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_PERMISSION_SET_ASK: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
