#!/usr/bin/env bash
## Behavioural check on the tools that ask (AskQuestion, ConfirmReadback, EscalateDecision, RequestPermission), run through
## --intern-tool as the MCP serves them: posts, answer forms, revisions, withdrawals, permissions and event-track. Offline, rig tree only.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
rigMember="magic-tester"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
ls "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh > /dev/null 2>&1 || rigRefuse "no harness at the origin this workspace resolves: $MDLT_ORIGIN"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to send under"

mkdir -p "$MMDAPP/.local/temp" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
## A kept process is signalled through the rig's one helper, sourced before the fake curl goes on PATH.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package"
rigTmp="$( rigTempDir AgentsHarnessAskFormsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigTempRemove "$rigTmp"' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-copy.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
mkdir -p "$rigTmp/bin"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"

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
	case "$( < "$1" )" in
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
rigVerdictLine(){
	awk '/^VERDICT: / { print ; verdictSeen = 1 ; exit ; } END { if ( ! verdictSeen ) { print "no-verdict-line" ; } ; }' "$rigScenarioDir/out"
}
rigRecordFile(){
	local recordFile
	for recordFile in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
		[ ! -f "$recordFile" ] || { printf '%s' "$recordFile" ; return 0 ; }
	done
	printf '%s' "$rigScenarioDir/no-record"
}
rigRecordCount(){
	local recordCount=0 recordFile
	for recordFile in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
		[ ! -f "$recordFile" ] || recordCount=$(( recordCount + 1 ))
	done
	printf '%s' "$recordCount"
}
rigRecordField(){ ## field
	LC_ALL=C awk -v wantKey="$1" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskRecordField.awk" "$( rigRecordFile )" 2>/dev/null || printf 'no-record'
}
rigRefusal(){ ## output file -> the refusal id it printed
	LC_ALL=C sed -n '/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/{s//\1/p;q;}' "$1"
}
rigRecordId(){
	local recordId
	recordId="$( rigRecordFile )" ; recordId="${recordId##*/}"
	printf '%s' "${recordId%.md}"
}
## The emoji placed on, or taken off, one post, in the order asked for.
rigReacted(){ ## reactions|reactions.removed, ts suffix
	awk -v wantTs="1700000001.$2" '$1 == wantTs { reactNames = reactNames ( reactNames == "" ? "" : " " ) $2 ; } END { print reactNames ; }' "$rigScenarioDir/$1" 2>/dev/null
}

## The text a post or an edit carries, as sent.
rigTextOf(){ ## body file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskTextOf.awk" "$1"
}
## What an edit must carry: the post's text less How to answer; a permission's refusal line stays.
rigClosedOf(){ ## the body file of the post
	rigTextOf "$1" | sed -e 's/\\n\\n\*\*✅ How to answer\*\*.*\(\\n\\n_Refusal:_ .*\)$/\1/' -e 's/\\n\\n\*\*✅ How to answer\*\*.*$//'
}
## An edit as the send builds one: <names the post>:<has blocks>:<has How to answer>.
rigEditShape(){ ## edit body file, ts of the post
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	awk -v wantFirst="\"ts\":\"$2\"" -v wantSecond='"blocks":[' -v wantThird="How to answer" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskLineCounts.awk" "$1"
}

rigScenarioDir=""
rigScenarioName=""
rigStart(){ ## scenario directory name
	rigScenarioName="$1"
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/.local/agents" "$rigScenarioDir/ws/IN" "$rigScenarioDir/ws/OUT"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' \
		> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigScenarioDir/ws/.local/.agents/$rigMember.agent.env"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
}

## One thread as conversations.replies returns it: the first message with what the scenario puts on it, then later ones.
rigThread(){ ## first message ts suffix, its extra fields (may be empty), later messages (may be empty)
	printf '{"ok":true,"messages":[{"ts":"1700000001.%s","user":"URIGSELF1","text":"first"%s}%s],"has_more":false}\n' \
		"$1" "$2" "$3" > "$rigScenarioDir/replies.json"
}
rigBoth='"URIGSELF1","URIGOWNER"'
rigSelf='"URIGSELF1"'
rigReactions(){ ## users (a JSON list body), reaction names...
	local reactUsers="$1" reactOut="" reactName
	shift
	for reactName in "$@" ; do
		reactOut="$reactOut${reactOut:+,}{\"name\":\"$reactName\",\"count\":2,\"users\":[$reactUsers]}"
	done
	printf ',"reactions":[%s]' "$reactOut"
}
rigMessage(){ ## ts suffix, user, text, optional extra fields
	printf ',{"ts":"1700000001.%s","user":"%s","text":"%s","thread_ts":"1700000001.000101"%s}' "$1" "$2" "$3" "${4:-}"
}

## One served call. An unanswered ask re-waits for ever, so the guard bounds it; from-read counts from the first thread read.
rigCall(){ ## guard seconds, tool, argument object, optional from-read -- rc 1 where the guard had to end it
	local callPid callLeft callStartLeft=120 callReads callArgs="{\"sync\":true,${3#\{}"
	## Every call runs to its own end: a harness call returns early as a task once its window passes, and the guard here is the bound.
	[ "$3" != '{}' ] || callArgs='{"sync":true}'
	## Wait takes no sync: it is the one tool that always runs to its own end.
	[ "$2" != Wait ] || callArgs="$3"
	callReads="$( rigCalls conversations.replies )"
	set -m
	( cd "$rigScenarioDir/ws" && printf '%s' "$callArgs" | env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
		MDAT_SPAWN_SESSION_ID="rig-forms-$rigScenarioName" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT="$rigMember" MDAT_HARNESS_WAIT_TIMEOUT=1 \
		bash "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh --intern-tool "$2" --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws/IN" ) > "$rigScenarioDir/out" 2> "$rigScenarioDir/err" &
	callPid=$!
	set +m
	rigProcNote "$callPid"
	callLeft="$1"
	while kill -0 "$callPid" 2>/dev/null && [ "$callLeft" -gt 0 ] ; do
		sleep 1
		if [ "${4:-}" = "from-read" ] && [ "$callStartLeft" -gt 0 ] && [ "$( rigCalls conversations.replies )" = "$callReads" ] ; then
			callStartLeft=$(( callStartLeft - 1 ))
			continue
		fi
		callLeft=$(( callLeft - 1 ))
	done
	if kill -0 "$callPid" 2>/dev/null ; then
		{ rigProcGroupSignal TERM "$callPid" || : ; sleep 1 ; rigProcGroupSignal KILL "$callPid" || : ; wait "$callPid" || : ; } 2>/dev/null
		return 1
	fi
	wait "$callPid" 2>/dev/null || :
	! grep -q -E 'WARNING|could not|ERROR' "$rigScenarioDir/err" "$rigScenarioDir/out" 2>/dev/null || echo "TEMP-DIAG $rigScenarioName $2: $( grep -h -E 'WARNING|could not|ERROR' "$rigScenarioDir/out" "$rigScenarioDir/err" | cut -c1-300 | head -4 | tr '\n' '~' )"
}

## One post filled straight from its template, as the tool fills it.
rigFill(){ ## want, template, form -- the slots come from the caller's environment
	ASKP_WANT="$1" ASKP_FORM="$3" LC_ALL=C awk -f "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsToolingTemplateFill.awk -f "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsAskPostFill.awk "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/"$2" 2>&1
}

rigAsk='"to":"magic-team","address_to":"URIGOWNER"'
rigOptions='"options":"alpha -- the unit checks\nbeta -- the lint\ngamma -- the smoke run"'

echo "-- asked again in a thread that other numbered questions share: its number still routes its replies --"
rigWaitId(){ ## -> the pending id the last call left to wait on
	sed -n '/^WAIT-ID: ask:/{s///p;q;}' "$rigScenarioDir/out"
}
rigFieldOf(){ ## pending id, field
	LC_ALL=C awk -v wantKey="$2" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskRecordField.awk" \
		"$( [ -f "$rigScenarioDir/ws/.local/agents/pending/$1.md" ] && printf '%s' "$rigScenarioDir/ws/.local/agents/pending/$1.md" || printf '%s' "$rigScenarioDir/ws/.local/agents/pending/closed/$1.md" )" 2>/dev/null || printf 'no-record'
}
## The shared thread with both questions and the update, then the person's replies, each "<ts suffix>|<text>".
rigSharedThread(){
	local sharedOut="" sharedTs sharedReply
	for sharedTs in 000101 000201 000301 ; do
		sharedOut="$sharedOut,{\"ts\":\"1700000001.$sharedTs\",\"user\":\"URIGSELF1\",\"text\":\"a question\",\"thread_ts\":\"1700000001.000001\"}"
	done
	for sharedReply in "$@" ; do
		sharedOut="$sharedOut,{\"ts\":\"1700000001.${sharedReply%%|*}\",\"user\":\"URIGOWNER\",\"text\":\"${sharedReply#*|}\",\"thread_ts\":\"1700000001.000001\"}"
	done
	printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"}%s],"has_more":false}\n' "$sharedOut" > "$rigScenarioDir/replies.json"
}
## Two questions asked into one thread, neither waited on: the first is then asked again, changed.
rigSharedStart(){ ## scenario name, variables to fill with the pending ids of the two questions
	local sharedFirstId sharedSecondId
	rigStart "$1"
	rigThreadPosts 000101
	rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions,\"wait\":false}"
	sharedFirstId="$( rigWaitId )"
	rigThreadPosts 000101 000201
	rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Which check last?\",\"select\":\"one\",$rigOptions,\"wait\":false}"
	sharedSecondId="$( rigWaitId )"
	[ -n "$sharedFirstId" ] && [ -n "$sharedSecondId" ] && [ "$sharedFirstId" != "$sharedSecondId" ] || rigRefuse "the rig did not leave two questions in one thread"
	printf -v "$2" '%s' "$sharedFirstId" ; printf -v "$3" '%s' "$sharedSecondId"
}
rigSharedStart revise-shared-numbered rigSharedFirst rigSharedSecond
rigAssert "two questions in one thread, each under its own number" "$( rigFieldOf "$rigSharedFirst" question-tag ):$( rigFieldOf "$rigSharedSecond" question-tag )" "Q1:Q2"
rigSharedThread '000400|Q2 gamma' '000500|Q1 beta'
rigCall 60 AskQuestion "{\"pending_id\":\"$rigSharedFirst\",\"revise\":true,\"context\":\"alpha takes a minute\"}" ; rigKilled=$?
rigAssert "the update ran to its answer"               "$rigKilled" 0
rigAssert "the update is posted under the same number" "$( rigHolds "$rigScenarioDir/post.3" '# ❓ Question Q1 ✏️ updated' ):$( rigFieldOf "$rigSharedFirst" revision-ts )" "yes:1700000001.000301"
rigAssert "the reply numbered for it answers its live version, the one numbered for the other does not" "$( rigVerdictLine )" "VERDICT: beta"
## The same wait takes the reply numbered for the other question too, said as what else arrived.
rigAssert "its record closes with it" "$( rigFieldOf "$rigSharedFirst" verdict ):$( rigFieldOf "$rigSharedFirst" status )" "beta:reply-received"
rigAssert "the other question takes the reply numbered for it, in the same wait" \
	"$( rigHolds "$rigScenarioDir/out" 'ALSO-ARRIVED: ' ):$( rigHolds "$rigScenarioDir/out" "# --- pending reply $rigSharedSecond, as the asking call would take it ---" ):$( rigFieldOf "$rigSharedSecond" status ):$( rigFieldOf "$rigSharedSecond" verdict )" "yes:yes:reply-received:gamma"
rigSharedStart revise-shared-plain rigSharedFirst rigSharedSecond
rigSharedThread '000400|beta'
rigCall 60 AskQuestion "{\"pending_id\":\"$rigSharedFirst\",\"revise\":true,\"context\":\"alpha takes a minute\"}"
rigAssert "a reply with no number answers the question posted last above it: the live version" "$( rigVerdictLine ):$( rigFieldOf "$rigSharedFirst" verdict )" "VERDICT: beta:beta"
echo "PROBE shared: out: $( head -4 "$rigScenarioDir/out" | cut -c1-260 | tr "\n" "~" ) | err: $( grep -E "WARNING|TOOL |ERROR" "$rigScenarioDir/err" | cut -c1-260 | tail -3 | tr "\n" "~" )"
rigCall 6 AskQuestion "{\"pending_id\":\"$rigSharedSecond\"}" from-read ; rigKilled=$?
rigAssert "the question above the live version does not take that reply: it is still waiting" "$rigKilled:$( rigFieldOf "$rigSharedSecond" status )" "1:reply-pending"

echo "-- asked again inside another thread nobody engaged with: its post is edited in place, nothing new is posted --"
rigStart revise-threaded-unengaged
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions,\"wait\":false}"
rigCall 90 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"revise\":true,\"context\":\"alpha takes a minute\"}" from-read
rigAssert "the post is edited, nothing is posted or deleted, and the record names it as its live version" \
	"$( rigCalls chat.postMessage ):$( rigCalls chat.update ):$( tr '\n' ' ' 2>/dev/null < "$rigScenarioDir/deleted" ):$( rigRecordField revision-ts ):$( rigRecordField revisions ):$( rigRecordField superseded )" \
	"1:1::1700000001.000101:1:none"
rigAssert "the edit carries the change" "$( rigHolds "$rigScenarioDir/edit.1700000001.000101" 'alpha takes a minute' )" yes
rigAssert "and the post is not marked as left behind" "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "recycle" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 0

## The floor holds the asker's own words only: a line the tooling adds, over every limit, holds nothing back.
echo "PROBE floor: out: $( head -5 "$rigScenarioDir/out" | cut -c1-300 | tr "\n" "~" )"
rigStart discard-below-floor
rigThread 000101 "$( rigReactions "$rigBoth" eyes )" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on now; or wait for the next run?\",\"select\":\"yes-no\",\"wait\":false}"
rigAssert "a question over the plain-language floor is not posted: it comes back as a correction" \
	"$( rigFirstLine "$rigScenarioDir/out" | cut -c1-12 ):$( rigCalls chat.postMessage ):$( rigRecordCount )" "CORRECTION: :0:0"
rigCall 60 Write "{\"path\":\"/dev/null/rig-forms/a path of many words one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty; and a semicolon\",\"content\":\"x\"}"
rigFloorRefusal="$( rigRefusal "$rigScenarioDir/out" )"
[ -n "$rigFloorRefusal" ] || rigRefuse "the rig produced no refusal to ask permission for"
rigCall 8 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$rigFloorRefusal\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}" from-read ; rigKilled=$?
rigAssert "a line the tooling adds, over every limit, does not hold the question back: it is posted and waits" \
echo "PROBE floor: out: $( head -5 "$rigScenarioDir/out" | cut -c1-300 | tr "\n" "~" )"
	"$rigKilled:$( rigCalls chat.postMessage ):$( rigHolds "$rigScenarioDir/post.1" 'nineteen twenty; and a semicolon' )" "1:1:yes"
rigCall 60 RequestPermission "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "and it is still edited when discarded"      "$( rigEditShape "$rigScenarioDir/edit.1700000001.000101" 1700000001.000101 ):$( rigTextOf "$rigScenarioDir/edit.1700000001.000101" )" "1:1:0:$( rigClosedOf "$rigScenarioDir/post.1" )"
## A refused edit never fails the discard: asked once, its answer final.
rigStart discard-edit-refused
: > "$rigScenarioDir/edit-refuse"
rigThread 000101 "$( rigReactions "$rigBoth" eyes )" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigCall 30 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}" ; rigKilled=$?
rigAssert "a refused edit never fails the discard"     "$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigRecordField status )" "0:ASK-RESULT: WITHDRAWN:withdrawn"
rigAssert "the edit is asked for once, never again, and nothing is edited" "$( rigCalls chat.update ):$( tr '\n' ' ' 2>/dev/null < "$rigScenarioDir/edit-refused" ):$( [ -e "$rigScenarioDir/edited" ] && printf edited || printf none )" "1:1700000001.000101 :none"
rigAssert "the post still gets the cancelled mark and loses the answer emoji" "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "no_entry_sign" { hitCount++ ; } END { printf "%d", hitCount ; }' ):$( rigReacted reactions.removed 000101 )" "1:+1 x"
rigAssert "and it is logged, not dropped"              "$( grep -c -F 'the post CRIG00001:1700000001.000101 could not be edited to drop its How to answer part' "$rigScenarioDir/err" )" 1
## The edit asked of the send (--update-ts): Slack's answer is final, nothing queued or emailed, logged as an edit.
rigSendUpdate(){ ## -> the rc of one edit of the question's post, its output kept
	local updateRc=0
	( cd "$rigScenarioDir/ws" && printf 'the changed text' | env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
		MDAT_SPAWN_SESSION_ID="rig-forms-$rigScenarioName" MDAT_SPAWN_AGENT="$rigMember" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-comms-slack-send-message "$rigMember" CRIG00001 --update-ts 1700000001.000101 --from-stdin \
	) > "$rigScenarioDir/send.out" 2> "$rigScenarioDir/send.err" || updateRc=$?
	printf '%s' "$updateRc"
}
rigSendLogged(){ ## -> the outcome and reason of the newest line of the send log
	awk -F'\t' '{ lastLine = $6 " " $7 ; } END { print lastLine ; }' "$rigScenarioDir/ws/.local/agents"/comms-slack-send.*.log 2>/dev/null
}
rigUpdates="$( rigCalls chat.update )"
rigAssert "the send fails an edit Slack refuses, asking once" "$( rigSendUpdate ):$(( $( rigCalls chat.update ) - rigUpdates ))" "1:1"
rigAssert "it says the message stands as it was, with nothing queued or emailed" \
	"$( grep -c -F 'the message CRIG00001:1700000001.000101 was NOT edited -- Slack answered and did not edit it. It stands as it was: an edit is not queued, and no email is sent.' "$rigScenarioDir/send.err" ):$( grep -c -e 'notifying by email' -e 'nothing was posted' "$rigScenarioDir/send.err" )" "1:0"
rigAssert "and it is logged as an edit that did not happen" "$( rigSendLogged )" "failed not edited: Slack answered and did not edit it error=cant_update_message"
rm -f "$rigScenarioDir/edit-refuse"
rigAssert "an edit Slack makes is logged as an edit, never as a post" "$( rigSendUpdate ):$( rigSendLogged )" "0:ok edited ts=1700000001.000101"
echo "PROBE edit: err: $( grep -v "^SystemContext" "$rigScenarioDir/send.err" | cut -c1-330 | tail -4 | tr "\n" "~" ) | out: $( head -3 "$rigScenarioDir/send.out" | cut -c1-200 | tr "\n" "~" )"
## Somebody replied after the question: its post is marked and edited, not deleted.
rigStart discard-threaded
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001"},{"ts":"1700000001.000150","user":"URIGOWNER","text":"which is fastest?","thread_ts":"1700000001.000001"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions,\"wait\":false}"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"no longer needed\"}"
rigAssert "a threaded question: its post gets the cancelled mark" "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "no_entry_sign" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 1
rigAssert "and loses the answer emoji"                 "$( rigReacted reactions.removed 000101 )" "one two three"
rigAssert "and is edited, as a whole message"          "$( tr '\n' ' ' 2>/dev/null < "$rigScenarioDir/edited" ):$( rigEditShape "$rigScenarioDir/edit.1700000001.000101" 1700000001.000101 )" "1700000001.000101 :1:1:0"
rigAssert "to the text it was sent with, less How to answer" "$( rigTextOf "$rigScenarioDir/edit.1700000001.000101" )" "$( rigClosedOf "$rigScenarioDir/post.1" )"
rigStart answered-unedited
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'yes' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\"}"
rigAssert "control: an answered question is never edited" "$( rigVerdictLine ):$( rigCalls chat.update )" "VERDICT: yes:0"

echo "ASK_FORMS_PROBE: $rigPassCount pass, $rigFailCount fail"
