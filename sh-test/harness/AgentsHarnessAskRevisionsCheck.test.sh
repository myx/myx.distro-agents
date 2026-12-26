#!/usr/bin/env bash
## Behavioural check on the tools that ask, run through --intern-tool as the MCP serves them: a question asked again inside
## another thread, and discarded questions. Offline, rig tree only. Posts and answer forms are AgentsHarnessAskFormsCheck,
## permissions and event-track AgentsHarnessAskGrantsCheck, beside this.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.rig.include.sh" AgentsHarnessAskRevisionsCheck || exit 1

echo "-- asked again inside another thread: a new reply each time, the one before marked and closed --"
rigStart revise-threaded
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001"},{"ts":"1700000001.000150","user":"URIGOWNER","text":"which is fastest?","thread_ts":"1700000001.000001"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 60 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions}"
rigAssert "the first reply returns the question"       "$( rigVerdictLine )" "VERDICT: RETURNED"
rigThreadId="$( rigRecordId )"
rigThreadTag="$( rigRecordField question-tag )"
rigThreadPosts(){ ## the question's posts in the thread so far, as ts suffixes, with the reply of the person that stands after the first of them
	local postsOut="" postsTs
	for postsTs in "$@" ; do
		postsOut="$postsOut,{\"ts\":\"1700000001.$postsTs\",\"user\":\"URIGSELF1\",\"text\":\"a version\",\"thread_ts\":\"1700000001.000001\"}"
	done
	printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000150","user":"URIGOWNER","text":"which is fastest?","thread_ts":"1700000001.000001"}%s],"has_more":false}\n' "$postsOut" > "$rigScenarioDir/replies.json"
}
rigThreadPosts 000101 000201
rigCall 60 AskQuestion "{\"pending_id\":\"$rigThreadId\",\"revise\":true,\"context\":\"alpha takes a minute\"}" from-read ; rigKilled=$?
rigAssert "the first update is posted and waits"       "$rigKilled" 1
rigAssert "it is a new reply in the same thread"       "$( LC_ALL=C sed -n '/.*"thread_ts":"\([0-9.]*\)".*/{s//\1/p;q;}' "$rigScenarioDir/post.2" )" "1700000001.000001"
rigAssert "the version before it is marked"            "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "recycle" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 1
rigAssert "and loses the answer emoji"                 "$( rigReacted reactions.removed 000101 )" "one two three"
rigAssert "and is edited"                              "$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/edited" )" "1700000001.000101 "
rigAssert "the edit is a whole message, as the send builds one: it names that post, has blocks, no How to answer" \
	"$( rigEditShape "$rigScenarioDir/edit.1700000001.000101" 1700000001.000101 )" "1:1:0"
rigAssert "its text is what the post was sent with, author line and all, less How to answer" \
	"$( rigTextOf "$rigScenarioDir/edit.1700000001.000101" )" "$( rigClosedOf "$rigScenarioDir/post.1" )"
rigAssert "which is the template's own text for a post that takes no answer" \
	"$( rigHolds "$rigScenarioDir/edit.1700000001.000101" "# ❓ Question $rigThreadTag"'\n\nWhich check first?\n\n**📋 Options**\n- 1️⃣ alpha -- the unit checks\n- 2️⃣ beta -- the lint\n- 3️⃣ gamma -- the smoke run"' )" yes
rigAssert "the live version carries the answer emoji"  "$( rigReacted reactions 000201 )" "one two three"
rigThreadPosts 000101 000201 000301
rigCall 60 AskQuestion "{\"pending_id\":\"$rigThreadId\",\"revise\":true,\"context\":\"alpha takes a minute, beta two\"}" from-read ; rigKilled=$?
rigAssert "the second update is posted and waits"      "$rigKilled" 1
rigAssert "a post for each version of the question, and nothing deleted" "$( rigCalls chat.postMessage ):$( rigCalls chat.delete )" "3:0"
rigAssert "the second version is marked too"           "$( rigReacted reactions 000201 | awk -v RS=' ' '$1 == "recycle" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 1
rigAssert "and loses the answer emoji"                 "$( rigReacted reactions.removed 000201 )" "one two three"
rigAssert "and is edited the same way"                 "$( rigEditShape "$rigScenarioDir/edit.1700000001.000201" 1700000001.000201 )" "1:1:0"
rigAssert "to its own text, updated title and context kept, less How to answer" \
	"$( rigTextOf "$rigScenarioDir/edit.1700000001.000201" ):$( rigHolds "$rigScenarioDir/edit.1700000001.000201" '✏️ updated\n\nWhich check first?' )" "$( rigClosedOf "$rigScenarioDir/post.2" ):yes"
rigAssert "the same record, id and number"             "$( rigRecordCount ):$( rigRecordId ):$( rigRecordField question-tag )" "1:$rigThreadId:$rigThreadTag"
rigAssert "which lists the versions it left behind"    "$( rigRecordField superseded )" "1700000001.000101, 1700000001.000201"
## A click on a version left behind is read no more: only the live one counts.
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001","reactions":[{"name":"one","count":1,"users":["URIGOWNER"]}]},{"ts":"1700000001.000301","user":"URIGSELF1","text":"live","thread_ts":"1700000001.000001","reactions":[{"name":"three","count":2,"users":[%s]}]}],"has_more":false}\n' "$rigBoth" > "$rigScenarioDir/replies.json"
rigCall 150 AskQuestion "{\"pending_id\":\"$rigThreadId\"}"
rigAssert "the click on the live version is the answer" "$( rigVerdictLine )" "VERDICT: gamma"

echo "-- asked again in a thread that other numbered questions share: its number still routes its replies --"
rigWaitId(){ ## -> the pending id the last call left to wait on
	sed -n '/^WAIT-ID: ask:/{s///p;q;}' "$rigScenarioDir/out"
}
rigFieldOf(){ ## pending id, field
	LC_ALL=C awk -v wantKey="$2" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskRecordField.awk" \
		"$( [ -f "$rigScenarioDir/ws/.local/agents/pending/$1.md" ] && printf '%s' "$rigScenarioDir/ws/.local/agents/pending/$1.md" || printf '%s' "$rigScenarioDir/ws/.local/agents/pending/closed/$1.md" )" 2> /dev/null || printf 'no-record'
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
## In a thread two open questions share, a reply with no number answers neither: the changed question is posted and waits.
rigCall 8 AskQuestion "{\"pending_id\":\"$rigSharedFirst\",\"revise\":true,\"context\":\"alpha takes a minute\"}" from-read ; rigKilled=$?
rigAssert "a reply with no number answers neither question while two stand open: the live version still waits" "$rigKilled:$( rigFieldOf "$rigSharedFirst" verdict ):$( rigFieldOf "$rigSharedFirst" status )" "1:none:reply-pending"
rigCall 6 AskQuestion "{\"pending_id\":\"$rigSharedSecond\"}" from-read ; rigKilled=$?
rigAssert "the question above the live version does not take that reply: it is still waiting" "$rigKilled:$( rigFieldOf "$rigSharedSecond" status )" "1:reply-pending"

echo "-- a discarded question nobody engaged with: its post deleted, nothing posted, its asker told in its own chat --"
rigStart discard-unengaged
rigThread 000101 "" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "it is withdrawn, its post deleted, and nothing posted or edited" \
	"$( rigFirstLine "$rigScenarioDir/out" ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" ):$( rigCalls chat.postMessage ):$( [ -f "$rigScenarioDir/edit.1700000001.000101" ] && echo edited || echo not-edited )" \
	"ASK-RESULT: WITHDRAWN:1700000001.000101 :1:not-edited"
rigAssert "the result says what became of the post: deleted" "$( rigHolds "$rigScenarioDir/out" 'Its post is deleted' )" yes

echo "-- a discarded question somebody reacted to: its post marked, without its answer emoji and its How to answer --"
rigStart discard-root
rigThread 000101 "$( rigReactions "$rigBoth" eyes )" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigAssert "posted, not waited on"                      "$( rigFirstLine "$rigScenarioDir/out" )" "ASK-RESULT: POSTED"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "it is withdrawn"                            "$( rigFirstLine "$rigScenarioDir/out" )" "ASK-RESULT: WITHDRAWN"
rigAssert "the root gets the cancelled mark"           "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "no_entry_sign" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 1
rigAssert "and loses the answer emoji"                 "$( rigReacted reactions.removed 000101 )" "+1 x"
rigAssert "and is edited, as a whole message"          "$( rigEditShape "$rigScenarioDir/edit.1700000001.000101" 1700000001.000101 )" "1:1:0"
rigAssert "to the text it was sent with, less How to answer" "$( rigTextOf "$rigScenarioDir/edit.1700000001.000101" )" "$( rigClosedOf "$rigScenarioDir/post.1" )"
rigAssert "which ends with the question itself"        "$( rigTextOf "$rigScenarioDir/edit.1700000001.000101" | sed 's/^.*# ❓ Question/# ❓ Question/' )" '# ❓ Question\n\nShould the rig go on?'
rigAssert "the result says what became of the post: it stays, noted, because of the talk on it" "$( rigHolds "$rigScenarioDir/out" 'Its post stays' ):$( rigHolds "$rigScenarioDir/out" 'somebody replied or reacted there' )" yes:yes
## Asked again, changed, then discarded: the root is edited to its own first text, and the update loses its emoji.
rigStart discard-root-updated
rigThread 000101 "" "$( rigMessage 000150 URIGOWNER 'what is alpha?' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions}"
rigThread 000101 "" "$( rigMessage 000150 URIGOWNER 'what is alpha?' )$( rigMessage 000201 URIGSELF1 'the live update' )"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"revise\":true,\"question\":\"Run every check?\",\"select\":\"yes-no\"}" from-read ; rigKilled=$?
rigAssert "the update is posted and waits"             "$rigKilled" 1
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"no longer needed\"}"
rigAssert "it is withdrawn"                            "$( rigFirstLine "$rigScenarioDir/out" )" "ASK-RESULT: WITHDRAWN"
rigAssert "the root is edited, and only the root"      "$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/edited" ):$( rigEditShape "$rigScenarioDir/edit.1700000001.000101" 1700000001.000101 )" "1700000001.000101 :1:1:0"
rigAssert "to its own first text, not the update's"    "$( rigTextOf "$rigScenarioDir/edit.1700000001.000101" ):$( rigHolds "$rigScenarioDir/edit.1700000001.000101" 'Run every check?' )" "$( rigClosedOf "$rigScenarioDir/post.1" ):no"
rigAssert "the root gets the cancelled mark"           "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "no_entry_sign" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 1
rigAssert "and the update under it loses its answer emoji" "$( rigReacted reactions.removed 000201 )" "+1 x"

echo "-- a discarded question nobody engaged with, the tooling's own reminder under it: both deleted, nothing posted --"
rigStart discard-reminded
rigThread 000101 "" "$( rigMessage 000150 URIGSELF1 'a reminder' )"
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "the reminder goes first, then the root, and nothing is posted or edited" \
	"$( rigFirstLine "$rigScenarioDir/out" ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" ):$( rigCalls chat.postMessage ):$( [ -f "$rigScenarioDir/edited" ] && echo edited || echo not-edited )" \
	"ASK-RESULT: WITHDRAWN:1700000001.000150 1700000001.000101 :1:not-edited"
rigAssert "the result says what became of the post: deleted" "$( rigHolds "$rigScenarioDir/out" 'Its post is deleted' )" yes

echo "-- a discarded question inside another thread, nobody engaged with it: only its own post deleted, the talk before it never counts --"
rigStart discard-threaded-unengaged
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread","reactions":[{"name":"eyes","count":1,"users":["URIGOWNER"]}]},{"ts":"1700000001.000050","user":"URIGOWNER","text":"before the question","thread_ts":"1700000001.000001"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "its post is deleted, the thread root is left, and nothing is posted or edited" \
	"$( rigFirstLine "$rigScenarioDir/out" ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" ):$( rigCalls chat.postMessage ):$( [ -f "$rigScenarioDir/edited" ] && echo edited || echo not-edited )" \
	"ASK-RESULT: WITHDRAWN:1700000001.000101 :1:not-edited"
rigAssert "the result says what became of the post: deleted" "$( rigHolds "$rigScenarioDir/out" 'Its post is deleted' )" yes

echo "-- a discarded question inside another thread, somebody replied after it: a note in the thread, the post marked and edited, nothing deleted --"
rigStart discard-threaded-replied
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001"},{"ts":"1700000001.000150","user":"URIGOWNER","text":"which is fastest?","thread_ts":"1700000001.000001"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "the note is posted in the thread, the post is edited, and nothing is deleted" \
	"$( rigFirstLine "$rigScenarioDir/out" ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" ):$( rigCalls chat.postMessage ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/edited" )" \
	"ASK-RESULT: WITHDRAWN::2:1700000001.000101 "
rigAssert "the result says what became of the post: it stays, noted, because of the talk on it" "$( rigHolds "$rigScenarioDir/out" 'Its post stays' ):$( rigHolds "$rigScenarioDir/out" 'somebody replied or reacted there' )" yes:yes
echo "-- a discarded question inside another thread, somebody reacted on it: the same --"
rigStart discard-threaded-reacted
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001","reactions":[{"name":"eyes","count":1,"users":["URIGOWNER"]}]}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "the note is posted in the thread, the post is edited, and nothing is deleted" \
	"$( rigFirstLine "$rigScenarioDir/out" ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" ):$( rigCalls chat.postMessage ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/edited" )" \
	"ASK-RESULT: WITHDRAWN::2:1700000001.000101 "

echo "-- asked again inside another thread nobody engaged with: its post is edited in place, nothing new is posted --"
rigStart revise-threaded-unengaged
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions,\"wait\":false}"
rigCall 90 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"revise\":true,\"context\":\"alpha takes a minute\"}" from-read
rigAssert "the post is edited, nothing is posted or deleted, and the record names it as its live version" \
	"$( rigCalls chat.postMessage ):$( rigCalls chat.update ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" ):$( rigRecordField revision-ts ):$( rigRecordField revisions ):$( rigRecordField superseded )" \
	"1:1::1700000001.000101:1:none"
rigAssert "the edit carries the change" "$( rigHolds "$rigScenarioDir/edit.1700000001.000101" 'alpha takes a minute' )" yes
rigAssert "and the post is not marked as left behind" "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "recycle" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 0

## The floor holds the asker's own words only: a line the tooling adds, over every limit, holds nothing back.
rigStart discard-below-floor
rigThread 000101 "$( rigReactions "$rigBoth" eyes )" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on now; or wait for the next run?\",\"select\":\"yes-no\",\"wait\":false}"
rigAssert "a question over the plain-language floor is not posted: it comes back as a correction" \
	"$( rigFirstLine "$rigScenarioDir/out" | cut -c1-12 ):$( rigCalls chat.postMessage ):$( rigRecordCount )" "CORRECTION: :0:0"
rigCall 60 Write "{\"path\":\"/dev/null/rig-forms/a path of many words one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty; and a semicolon\",\"content\":\"x\"}"
rigFloorRefusal="$( rigRefusal "$rigScenarioDir/out" )"
[ -n "$rigFloorRefusal" ] || rigRefuse "the rig produced no refusal to ask permission for"
rigCall 8 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$rigFloorRefusal\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}" from-read ; rigKilled=$?
rigAssert "a line the tooling adds, over every limit, does not hold the question back: it is posted, and the click that names no answer returns it" \
	"$rigKilled:$( rigCalls chat.postMessage ):$( rigHolds "$rigScenarioDir/post.1" 'nineteen twenty; and a semicolon' )" "0:1:yes"
rigCall 60 RequestPermission "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "and it is still edited when discarded"      "$( rigEditShape "$rigScenarioDir/edit.1700000001.000101" 1700000001.000101 ):$( rigTextOf "$rigScenarioDir/edit.1700000001.000101" )" "1:1:0:$( rigClosedOf "$rigScenarioDir/post.1" )"
## A refused edit never fails the discard: asked once, its answer final.
rigStart discard-edit-refused
: > "$rigScenarioDir/edit-refuse"
rigThread 000101 "$( rigReactions "$rigBoth" eyes )" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigCall 30 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}" ; rigKilled=$?
rigAssert "a refused edit never fails the discard"     "$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigRecordField status )" "0:ASK-RESULT: WITHDRAWN:withdrawn"
rigAssert "the edit is asked for once, never again, and nothing is edited" "$( rigCalls chat.update ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/edit-refused" ):$( [ -e "$rigScenarioDir/edited" ] && printf edited || printf none )" "1:1700000001.000101 :none"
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
	awk -F'\t' '{ lastLine = $6 " " $7 ; } END { print lastLine ; }' "$rigScenarioDir/ws/.local/agents"/comms-slack-send.*.log 2> /dev/null
}
rigUpdates="$( rigCalls chat.update )"
rigAssert "the send fails an edit Slack refuses, asking once" "$( rigSendUpdate ):$(( $( rigCalls chat.update ) - rigUpdates ))" "1:1"
rigAssert "it says the message stands as it was, with nothing queued or emailed" \
	"$( grep -c -F 'the message CRIG00001:1700000001.000101 was NOT edited -- Slack answered and did not edit it. It stands as it was: an edit is not queued, and no email is sent.' "$rigScenarioDir/send.err" ):$( grep -c -e 'notifying by email' -e 'nothing was posted' "$rigScenarioDir/send.err" )" "1:0"
rigAssert "and it is logged as an edit that did not happen" "$( rigSendLogged )" "failed not edited: Slack answered and did not edit it error=cant_update_message"
rm -f "$rigScenarioDir/edit-refuse"
rigAssert "an edit Slack makes is logged as an edit, never as a post" "$( rigSendUpdate ):$( rigSendLogged )" "0:ok edited ts=1700000001.000101"
## Somebody replied after the question: its post is marked and edited, not deleted.
rigStart discard-threaded
printf '{"ok":true,"messages":[{"ts":"1700000001.000001","user":"URIGOWNER","text":"the thread"},{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","thread_ts":"1700000001.000001"},{"ts":"1700000001.000150","user":"URIGOWNER","text":"which is fastest?","thread_ts":"1700000001.000001"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 AskQuestion "{\"to\":\"CRIG00001:1700000001.000001\",\"address_to\":\"URIGOWNER\",\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions,\"wait\":false}"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"no longer needed\"}"
rigAssert "a threaded question: its post gets the cancelled mark" "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "no_entry_sign" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 1
rigAssert "and loses the answer emoji"                 "$( rigReacted reactions.removed 000101 )" "one two three"
rigAssert "and is edited, as a whole message"          "$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/edited" ):$( rigEditShape "$rigScenarioDir/edit.1700000001.000101" 1700000001.000101 )" "1700000001.000101 :1:1:0"
rigAssert "to the text it was sent with, less How to answer" "$( rigTextOf "$rigScenarioDir/edit.1700000001.000101" )" "$( rigClosedOf "$rigScenarioDir/post.1" )"
rigStart answered-unedited
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'yes' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\"}"
rigAssert "control: an answered question is edited once, to drop its How to answer part" "$( rigVerdictLine ):$( rigCalls chat.update )" "VERDICT: yes:1"

rigAssert "no request went anywhere but a Slack method" "$( awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp"/*/curl.log )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ASK REVISIONS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_ASK_REVISIONS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
