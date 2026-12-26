#!/usr/bin/env bash
## Behavioural check on the tools that ask, run through --intern-tool as the MCP serves them: permissions, returned answers,
## event-track, wait outcomes and the plain-language floor. Offline, rig tree only. Posts and answer forms are
## AgentsHarnessAskFormsCheck, revisions and discards AgentsHarnessAskRevisionsCheck, beside this.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.rig.include.sh" AgentsHarnessAskGrantsCheck || exit 1

echo "-- a permission: by click, and a thumbs up granting nothing --"
rigStart permission-click
rigCall 60 Write "{\"path\":\"/dev/null/rig-forms/p\",\"content\":\"x\"}"
rigPermissionRefusal="$( rigRefusal "$rigScenarioDir/out" )"
[ -n "$rigPermissionRefusal" ] || rigRefuse "the rig produced no refusal to ask permission for"
rigAssert "the refusal names the tool to ask with"     "$( rigHolds "$rigScenarioDir/out" "Ask for it with RequestPermission refusal_id=$rigPermissionRefusal" )" yes
rigThread 000101 "$( rigReactions "$rigBoth" +1 )" ""
rigCall 8 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$rigPermissionRefusal\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}" from-read
rigAssert "a thumbs up is no answer to a permission"   "$( rigVerdictLine )" "VERDICT: RETURNED"
rigAssert "and grants nothing"                         "$( [ -s "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-permission-click/grants" ] && printf granted || printf none )" none
rigAssert "the cross, the one and the repeat sign were placed, and the folder, which this request offers" "$( rigReacted reactions 000101 )" "x one repeat file_folder"
rigAssert "the post names the clicks"                  "$( rigHolds "$rigScenarioDir/post.1" 'click ❌ to deny, 1️⃣ to allow once, or 🔁 to allow for this session' )" yes
rigThread 000101 "$( rigReactions "$rigBoth" one )" ""
rigCall 60 RequestPermission "{\"pending_id\":\"$( rigRecordId )\"}"
rigAssert "a click on the one allows once"             "$( rigVerdictLine )" "VERDICT: allow-once"
rigAssert "signed by whoever clicked"                  "$( sed -n '/^ANSWERED-BY: /{s///p;q;}' "$rigScenarioDir/out" )" "URIGOWNER"
rigAssert "and the grant is written as a typed allow-once is" "$( grep -c '^GRANT: ' "$rigScenarioDir/out" )" 1
rigStart permission-deny
rigCall 60 Write "{\"path\":\"/dev/null/rig-forms/q\",\"content\":\"x\"}"
rigThread 000101 "$( rigReactions "$rigBoth" one x )" ""
rigCall 60 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$( rigRefusal "$rigScenarioDir/out" )\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}"
rigAssert "a cross beside an allow denies"             "$( rigVerdictLine )" "VERDICT: deny"

echo "-- a permission asked of the human-owner: the team bot posts it, in its own conversation with the owner --"
rigBotToken="rig-bot-token-TEAM"
rigOwnToken="rig-user-token-TESTER"
rigCoordinatorToken="rig-user-token-COORD"
## How many calls of one method went out under one token: the fake curl keeps each call with its token.
rigCallsAs(){ ## method, token, optional rest of the line (a reaction's "<ts> <name>")
	awk -v wantCall="$1 $2${3:+ $3}" '$0 == wantCall { hitCount++ ; } END { print hitCount + 0 ; }' "$rigScenarioDir/calls" 2> /dev/null || printf 'no-such-log'
}
## The answer emoji of a permission on one post, as placed under one token: "<x>:<one>:<repeat>".
rigSeededAs(){ ## token, ts suffix
	printf '%s:%s:%s' "$( rigCallsAs reactions.add "$1" "1700000001.$2 x" )" "$( rigCallsAs reactions.add "$1" "1700000001.$2 one" )" "$( rigCallsAs reactions.add "$1" "1700000001.$2 repeat" )"
}
## A refused write, then its permission asked of whoever the fields name; the thread is scripted by the caller.
rigPermissionAsk(){ ## the path of the refused write, the call's to and its other fields, the task it is for (default dispatch-rig)
	rigCall 60 Write "{\"path\":\"$1\",\"content\":\"x\"}"
	rigCall 60 RequestPermission "{$2,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$( rigRefusal "$rigScenarioDir/out" )\",\"reason\":\"the rig needs it\",\"task_ref\":\"${3:-dispatch-rig}\"}"
}
## How many records of the scenario say one identity asked.
rigRecordsAskedAs(){ ## bot|member
	grep -l -x -F "ask-identity: $1" "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md 2> /dev/null | awk 'END { print NR + 0 ; }'
}
## The token one post of the scenario went out under: the fake curl keeps it beside the post.
rigPostedAs(){ ## post number
	local postedAs=no-such-post
	{ IFS= read -r postedAs < "$rigScenarioDir/posted-as.$1" || : ; } 2> /dev/null
	printf '%s' "$postedAs"
}
## The number the scenario's next post gets from the fake curl, whose ts is then 1700000001.000<n>01.
rigNextPost(){
	local postCount=0
	{ IFS= read -r postCount < "$rigScenarioDir/posts" || : ; } 2> /dev/null
	printf '%s' "$(( postCount + 1 ))"
}
rigStart owner-permission
rigThread 000101 "$( rigReactions "$rigBoth" one )" ""
rigPermissionAsk /dev/null/rig-forms/owner-permission '"to":"human-owner","as_bot":false' ; rigKilled=$?
rigAssert "asked of the human-owner, whatever as_bot says: its post goes out under the team bot's token, and none under the member's own" \
	"$( rigPostedAs 1 ):$( rigCallsAs chat.postMessage "$rigOwnToken" )" "$rigBotToken:0"
rigAssert "to the human-owner conversation, which under the bot's token is the bot's own with the owner" "$( rigHolds "$rigScenarioDir/post.1" '"channel":"URIGOWNER"' )" yes
rigAssert "its record says the bot asked, and names the human-owner as asked" "$( rigRecordField ask-identity ):$( rigRecordField address-to )" "bot:human-owner"
rigAssert "the cross, the one and the repeat sign are placed under the bot's token, none under the member's own" \
	"$( rigSeededAs "$rigBotToken" 000101 ) $( rigSeededAs "$rigOwnToken" 000101 )" "1:1:1 0:0:0"
rigAssert "the asking call's own wait reads its thread as the bot, and sees the owner's click" \
	"$rigKilled:$( rigVerdictLine ):$( [ "$( rigCallsAs conversations.replies "$rigBotToken" )" -gt 0 ] && printf bot-read || printf no-bot-read ):$( rigCallsAs conversations.replies "$rigOwnToken" )" "0:VERDICT: allow-once:bot-read:0"
rigAssert "and the grant is written"                   "$( grep -c '^GRANT: ' "$rigScenarioDir/out" )" 1
## A member with no account of its own asks the owner under the bot, never under the coordinator's account.
rigStart owner-permission-no-account
rm -f "$rigScenarioDir/ws/.local/.agents/$rigMember.agent.env"
printf 'SLACK_USER_TOKEN=%s\n' "$rigCoordinatorToken" > "$rigScenarioDir/ws/.local/.agents/magic-coordinator.agent.env"
rigThread 000101 "$( rigReactions "$rigBoth" repeat )" ""
rigPermissionAsk /dev/null/rig-forms/owner-permission-no-account '"to":"human-owner"' ; rigKilled=$?
rigAssert "a member with no account of its own: its post goes out under the bot's token, and none under the coordinator's" \
	"$( rigPostedAs 1 ):$( rigCallsAs chat.postMessage "$rigCoordinatorToken" )" "$rigBotToken:0"
rigAssert "its record says the bot asked, and its answer emoji are placed under the bot's token" "$( rigRecordField ask-identity ) $( rigSeededAs "$rigBotToken" 000101 )" "bot 1:1:1"
rigAssert "and the owner's click is the answer"        "$rigKilled:$( rigVerdictLine )" "0:VERDICT: allow-session"
## Controls: a permission asked of a member who holds the call, one addressed elsewhere, and a plain question.
rigStart member-permission
printf 'SLACK_USER_TOKEN=%s\n' "$rigCoordinatorToken" > "$rigScenarioDir/ws/.local/.agents/magic-coordinator.agent.env"
printf 'URIGCOORD' > "$rigScenarioDir/account.$rigCoordinatorToken"
printf 'magic-coordinator:ws:workspace:Edit(//dev/null/rig-forms/**)\n' > "$rigScenarioDir/ws/.local/agents/permissions.registry"
rigThread 000101 "$( rigReactions '"URIGSELF1","URIGCOORD"' x )" ""
rigPermissionAsk /dev/null/rig-forms/member-permission '"to":"magic-coordinator"' ; rigKilled=$?
rigAssert "asked of a team member who holds the call: its post goes out under the member's own token, to that member, as before" \
	"$( rigPostedAs 1 ):$( rigCallsAs chat.postMessage "$rigBotToken" ):$( rigHolds "$rigScenarioDir/post.1" '"channel":"URIGCOORD"' )" "$rigOwnToken:0:yes"
rigAssert "it is asked of who was named, so the result carries no NOTE line" "$( grep -c '^NOTE: addressed to ' "$rigScenarioDir/out" )" 0
rigAssert "its record says the member asked, and its emoji are placed under the member's own token" \
	"$( rigRecordField ask-identity ) $( rigSeededAs "$rigOwnToken" 000101 ) $( rigSeededAs "$rigBotToken" 000101 )" "member 1:1:1 0:0:0"
rigAssert "and that member's click is the answer"      "$rigKilled:$( rigVerdictLine )" "0:VERDICT: deny"
rigStart owner-permission-elsewhere
rigThread 000101 "$( rigReactions "$rigBoth" one )" ""
rigPermissionAsk /dev/null/rig-forms/owner-permission-elsewhere '"to":"magic-team","address_to":"human-owner"'
rigAssert "addressed to the owner from another conversation: still the bot's post, in its own conversation with him" \
	"$( rigPostedAs 1 ):$( rigRecordField ask-identity ):$( rigHolds "$rigScenarioDir/post.1" '"channel":"CRIG00001"' ):$( rigVerdictLine )" "$rigBotToken:bot:no:VERDICT: allow-once"
rigStart owner-question
rigCall 30 AskQuestion '{"to":"human-owner","level":"scope","question":"Should the rig go on?","select":"yes-no","wait":false}'
rigAssert "a plain question to the human-owner is the team bot's too: its post, record and emoji, none under the member's own token" \
	"$( rigPostedAs 1 ):$( rigCallsAs chat.postMessage "$rigOwnToken" ):$( rigRecordField ask-identity ):$( rigCallsAs reactions.add "$rigBotToken" '1700000001.000101 +1' ):$( rigCallsAs reactions.add "$rigOwnToken" '1700000001.000101 +1' )" "$rigBotToken:0:bot:1:0"
## Asked again, a permission is known by its refused call; each allow-once is used up, then another task asks again.
rigAgainFile="/dev/null/rig-forms/owner-permission-again"
rigStart owner-permission-again
rigThread 000101 "$( rigReactions "$rigBoth" one )" ""
rigPermissionAsk "$rigAgainFile" '"to":"human-owner"'
rigAgainPost="$( rigNextPost )"
rigThread 000101 "$( rigReactions "$rigBoth" one )" "$( rigMessage "000${rigAgainPost}01" URIGSELF1 'asked again' "$( rigReactions "$rigBoth" one )" )"
rigCall 60 Write "{\"path\":\"$rigAgainFile\",\"content\":\"x\"}"
rigPermissionAsk "$rigAgainFile" '"to":"human-owner"' 'the second task of the rig'
rigAssert "asked again after the bot asked it: the bot's reply in that question's own thread" \
	"$( rigPostedAs "$rigAgainPost" ):$( rigHolds "$rigScenarioDir/post.$rigAgainPost" '"thread_ts":"1700000001.000101"' ):$( rigSeededAs "$rigBotToken" "000${rigAgainPost}01" ):$( rigRecordsAskedAs bot )" "$rigBotToken:yes:1:1:1:2"
## As records from before read: asked under the member's own account.
for rigAgainRecord in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
	sed 's/^ask-identity: bot$/ask-identity: member/' "$rigAgainRecord" > "$rigAgainRecord.rig" && mv -f "$rigAgainRecord.rig" "$rigAgainRecord"
done
rigCall 60 Write "{\"path\":\"$rigAgainFile\",\"content\":\"x\"}"
rigAgainPost="$( rigNextPost )"
rigThread "000${rigAgainPost}01" "$( rigReactions "$rigBoth" one )" ""
rigPermissionAsk "$rigAgainFile" '"to":"human-owner"' 'the third task of the rig'
rigAssert "asked again after a member's own post of it: a new message of the bot's, never a reply in that thread" \
	"$( rigPostedAs "$rigAgainPost" ):$( rigCallsAs chat.postMessage "$rigOwnToken" ):$( grep -c -F '"thread_ts"' "$rigScenarioDir/post.$rigAgainPost" 2> /dev/null ):$( rigSeededAs "$rigBotToken" "000${rigAgainPost}01" )" "$rigBotToken:0:0:1:1:1"
rigAssert "and its record says the bot asked"          "$( rigRecordsAskedAs bot ):$( rigRecordsAskedAs member )" "1:2"

echo "-- who a permission goes to is settled as it is asked: a member who does not hold the call is not asked --"
## Named a member that holds nothing of the call, with no running holder: it goes to the human-owner, and says so.
rigStart permission-routed
rigThread 000101 "$( rigReactions "$rigBoth" one )" ""
rigPermissionAsk /dev/null/rig-forms/permission-routed '"to":"CRIG00001:1700000001.000001","address_to":"magic-coordinator"' ; rigKilled=$?
rigAssert "the result says who it went to instead of the one named, and why, in one NOTE line" \
	"$( grep -c -x -F 'NOTE: addressed to human-owner, not magic-coordinator: magic-coordinator does not hold Write /dev/null/rig-forms/permission-routed, and nobody running in this session holds it' "$rigScenarioDir/out" ):$( grep -c '^NOTE: addressed to ' "$rigScenarioDir/out" )" "1:1"
rigAssert "it goes to the human-owner as the team bot's post, in the bot's conversation with the owner, not in the thread named" \
	"$( rigPostedAs 1 ):$( rigHolds "$rigScenarioDir/post.1" '"channel":"URIGOWNER"' ):$( grep -c -F '"thread_ts"' "$rigScenarioDir/post.1" 2> /dev/null )" "$rigBotToken:yes:0"
rigAssert "its record says the bot asked the human-owner, and its emoji are placed under the bot's token" \
	"$( rigRecordField ask-identity ):$( rigRecordField address-to ) $( rigSeededAs "$rigBotToken" 000101 )" "bot:human-owner 1:1:1"
rigAssert "and the owner's click is the answer"        "$rigKilled:$( rigVerdictLine )" "0:VERDICT: allow-once"

echo "-- a refusal names an ask already open that would allow the call --"
## The line of a refusal that follows its REFUSAL-ID line.
rigAfterRefusalId(){
	awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskLineAfterRefusalId.awk" "$rigScenarioDir/out" 2> /dev/null
}
rigStart refusal-open-ask
rigOpenPath="/dev/null/rig-forms/refusal-open-ask"
rigCall 60 Write "{\"path\":\"$rigOpenPath\",\"content\":\"x\"}"
rigOpenRefusal="$( rigRefusal "$rigScenarioDir/out" )"
[ -n "$rigOpenRefusal" ] || rigRefuse "the rig produced no refusal to ask permission for"
rigAssert "with no ask open, a refusal names none: the way to ask follows its id, as before" \
	"$( grep -c 'is already open' "$rigScenarioDir/out" ):$( rigAfterRefusalId | cut -c1-33 )" "0:This is a refusal, not a verdict."
rigThread 000101 "" ""
rigCall 8 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$rigOpenRefusal\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}" from-read ; rigKilled=$?
rigOpenId="$( rigRecordId )"
rigAssert "control: its permission is asked, and nobody has answered" "$rigKilled:$( rigRecordField status )" "1:reply-pending"
rigCall 60 Write "{\"path\":\"$rigOpenPath\",\"content\":\"x\"}"
rigAssert "refused again while that ask is open: the refusal names it, right after its id" \
	"$( rigAfterRefusalId )" "An ask that would allow this call is already open: $rigOpenId (a permission, waiting on URIGOWNER). Do not ask again: wait for its answer with Wait sources=ask:$rigOpenId, then retry the call."
rigAssert "once, and the way to ask still follows"     "$( grep -c 'is already open' "$rigScenarioDir/out" ):$( rigHolds "$rigScenarioDir/out" 'This is a refusal, not a verdict.' )" "1:yes"
rigCall 60 Write "{\"path\":\"$rigOpenPath-other\",\"content\":\"x\"}"
rigAssert "the refusal of another call names no ask"   "$( grep -c 'is already open' "$rigScenarioDir/out" ):$( rigAfterRefusalId | cut -c1-33 )" "0:This is a refusal, not a verdict."

echo "-- returned, then the answer: the next reply or click that names one is the answer --"
## A refused write, then its permission asked of the owner; the thread is scripted by the caller.
rigReturnedAsk(){ ## scenario name
	rigStart "$1"
	rigCall 60 Write "{\"path\":\"/dev/null/rig-forms/$1\",\"content\":\"x\"}"
	[ -n "$( rigRefusal "$rigScenarioDir/out" )" ] || rigRefuse "the rig produced no refusal to ask permission for"
}
rigReturnedCall(){ ## the first ask
	rigCall 60 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$( rigRefusal "$rigScenarioDir/out" )\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}"
}
rigReturnedAgain(){ ## the wait on the same question again
	rigCall 60 RequestPermission "{\"pending_id\":\"$( rigRecordId )\"}"
}
rigReturnedGrants(){
	awk 'END { print NR + 0 ; }' "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/grants" 2> /dev/null || printf 0
}
rigAskedWhy="$( rigMessage 000200 URIGOWNER 'What is the file for?' )"
rigReturnedAsk returned-then-reply
rigThread 000101 "" "$rigAskedWhy"
rigReturnedCall
rigAssert "a reply that names no answer returns the permission, still open, nothing granted" "$( rigVerdictLine ):$( rigRecordField status ):$( rigReturnedGrants )" "VERDICT: RETURNED:reply-pending:0"
rigThread 000101 "" "$rigAskedWhy$( rigMessage 000300 URIGOWNER 'allow-once' )"
rigReturnedAgain
rigAssert "returned, then an answer by reply: it is the answer, with its grant" "$( rigVerdictLine ):$( rigRecordField status ):$( rigReturnedGrants )" "VERDICT: allow-once:reply-received:1"
rigReturnedAsk returned-then-click
rigThread 000101 "" "$rigAskedWhy"
rigReturnedCall
rigAssert "control: returned first"                    "$( rigVerdictLine )" "VERDICT: RETURNED"
rigThread 000101 "$( rigReactions "$rigBoth" repeat )" "$rigAskedWhy"
rigReturnedAgain
rigAssert "returned, then an answer by click: it is the answer, with its grant" "$( rigVerdictLine ):$( rigRecordField status ):$( rigReturnedGrants )" "VERDICT: allow-session:reply-received:1"
rigReturnedAsk returned-twice
rigThread 000101 "" "$rigAskedWhy"
rigReturnedCall
rigThread 000101 "" "$rigAskedWhy$( rigMessage 000300 URIGOWNER 'And who asked for it?' )"
rigReturnedAgain
rigAssert "a second reply that names no answer returns it again, still open" "$( rigVerdictLine ):$( rigRecordField status )" "VERDICT: RETURNED:reply-pending"
rigThread 000101 "" "$rigAskedWhy$( rigMessage 000300 URIGOWNER 'And who asked for it?' )$( rigMessage 000400 URIGOWNER 'deny' )"
rigReturnedAgain
rigAssert "returned twice, then an answer: it is the answer, and nothing is granted" "$( rigVerdictLine ):$( rigRecordField status ):$( rigReturnedGrants )" "VERDICT: deny:reply-received:0"
## A member's reply starts with the send header, which must not be read as the answer's first word.
rigHeader=':mouse: *_magic-coordinator_* @dispatchr → <@URIGSELF1>.'
rigReturnedAsk returned-then-member
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER "$rigHeader this is not decided yet. Do not wait on it." )"
rigReturnedCall
rigAssert "a member's reply that names no answer returns it" "$( rigVerdictLine )" "VERDICT: RETURNED"
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER "$rigHeader this is not decided yet. Do not wait on it." )$( rigMessage 000300 URIGOWNER "$rigHeader allow-once. The owner decided: yes, for this one write." )"
rigReturnedAgain
rigAssert "then the same member's reply naming an answer after its send header is the answer" "$( rigVerdictLine ):$( rigRecordField status ):$( rigReturnedGrants )" "VERDICT: allow-once:reply-received:1"

## A refused target inside a registered place is shown as <place>:<relative path>, with no absolute path.
rigStart permission-place
printf '%s\t%s\t%s\t%s\t%s\n' rig-ws workspace read-write "$rigScenarioDir/ws" workspace > "$rigScenarioDir/ws/.local/agents/directories.registry"
## The member's home workspace is the rig's, in a home of the rig's own: a target is named by the place of the asking member's own workspace.
rigHome="$rigTmp/home"
mkdir -p "$rigHome/.agents/magic-team" || rigRefuse "cannot make the rig's home"
printf '%s\t%s\n' "$rigMember" "$rigScenarioDir/ws" > "$rigHome/.agents/magic-team/member-homes.registry"
rigPlaceId="$( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT HOME="$rigHome" MDAT_SPAWN_SESSION_ID="rig-forms-$rigScenarioName" MDAT_SPAWN_AGENT="$rigMember" \
	RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" \
	--intern-op-permission-refusal-log "$rigMember" --session-id "rig-forms-$rigScenarioName" --tool Write --target "$rigScenarioDir/ws/OUT/place.txt" --reason rig 2> /dev/null | LC_ALL=C awk '/^refusal-[0-9a-f-]*$/ && ! seenCount++' )"
[ -n "$rigPlaceId" ] || rigRefuse "the rig recorded no refusal in its registered place"
rigThread 000101 "$( rigReactions "$rigBoth" one )" ""
rigCall 60 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$rigPlaceId\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}"
rigAssert "the refused target is shown by its place, and no absolute path is in the post" \
	"$( rigHolds "$rigScenarioDir/post.1" ' on `rig-ws:OUT/place.txt` for ' ):$( grep -c -F "$rigScenarioDir/ws/OUT" "$rigScenarioDir/post.1" )" "yes:0"
rigAssert "the grant is still written for the exact path the record keeps" \
	"$( rigVerdictLine ):$( grep -c -F "$rigScenarioDir/ws/OUT/place.txt" "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/$rigPlaceId.md" )" "VERDICT: allow-once:1"

rigHome=""
echo "-- what became of a refusal is posted to event-track: a grant where it is written, a denial where it is applied --"
## Posts that hold one text, sent or queued for the comms reader (a reply into a tracking thread is queued), and whether one of them sits in a thread.
rigPostsWith(){ ## fixed text
	LC_ALL=C grep -h -F -- "$1" "$rigScenarioDir"/post.[0-9]* "$rigScenarioDir"/ws/.local/cache/comms/slack/*/outbox.messages.txt 2> /dev/null | awk 'END { print NR + 0 ; }'
}
rigPostWith(){ ## fixed text -> the first post file, or outbox file, holding it
	LC_ALL=C grep -l -F -- "$1" "$rigScenarioDir"/post.[0-9]* "$rigScenarioDir"/ws/.local/cache/comms/slack/*/outbox.messages.txt 2> /dev/null | awk 'NR == 1 { firstFile = $0 ; } END { print ( NR ? firstFile : "no-such-post" ) ; }'
}
rigRefusalsIn(){ ## thread ts -> how many refusal posts, sent or queued, sit in that thread
	cat "$rigScenarioDir"/post.[0-9]* "$rigScenarioDir"/ws/.local/cache/comms/slack/*/outbox.messages.txt 2> /dev/null | LC_ALL=C awk -v wantThread="\"thread_ts\":\"$1\"" 'index( $0, "refusal: Permission refused" ) && index( $0, wantThread ) { hitCount++ ; } END { print hitCount + 0 ; }'
}
## What became of a refusal is posted by a job of its own, after the call returned: the counts wait for it, half a minute at most.
rigAnswerPosted(){
	local postedLeft=30
	while [ "$postedLeft" -gt 0 ] && [ "$( rigPostsWith 'permission granted' )$( rigPostsWith 'permission denied' )" = 00 ] ; do
		sleep 1 ; postedLeft=$(( postedLeft - 1 ))
	done
}
rigTrackSent(){ ## -> the tracking posts so far, sent and queued, as one count
	cat "$rigScenarioDir"/post.[0-9]* "$rigScenarioDir"/ws/.local/cache/comms/slack/*/outbox.messages.txt 2> /dev/null | awk 'END { print NR + 0 ; }'
}
## A refusal's tracking post is made by a job of its own, after the refused call returned: the next step waits until it went, a minute at most.
rigWriteTracked(){ ## the last part of the path under /dev/null/rig-forms
	local trackedBefore trackedLeft=60
	trackedBefore="$( rigTrackSent )"
	rigCall 60 Write "{\"path\":\"/dev/null/rig-forms/$1\",\"content\":\"x\"}"
	while [ "$trackedLeft" -gt 0 ] && [ "$( rigTrackSent )" = "$trackedBefore" ] ; do
		sleep 1 ; trackedLeft=$(( trackedLeft - 1 ))
	done
}
## With event-track on, the refusal opens the session's tracking thread; the question is the second post.
rigTracked(){ ## scenario name, the emoji the owner clicks, ...
	local trackedName="$1"
	shift
	rigStart "$trackedName"
	printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	rigWriteTracked "$trackedName"
	rigThread 000201 "$( rigReactions "$rigBoth" "$@" )" ""
	rigCall 60 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$( rigRefusal "$rigScenarioDir/out" )\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}"
	rigAnswerPosted
}
rigTracked track-allow-once one
rigAssert "the refusal post names the member whose call it was" "$( rigHolds "$rigScenarioDir/post.1" '👤 magic-tester' )" yes
rigAssert "allow-once by click"                        "$( rigVerdictLine )" "VERDICT: allow-once"
rigAssert "exactly one grant post"                     "$( rigPostsWith '✅ permission granted' )" 1
rigAssert "it sits in the session's tracking-thread, where the refusal is" "$( rigHolds "$( rigPostWith '✅ permission granted' )" '"thread_ts":"1700000001.000101"' )" yes
rigAssert "it names the call"                          "$( rigHolds "$( rigPostWith '✅ permission granted' )" "→ \`/dev/null/rig-forms/track-allow-once\`" )" yes
rigAssert "who granted it, by name, whose call it was, and its scope" "$( rigHolds "$( rigPostWith '✅ permission granted' )" 'granted by: human-owner · 👤 magic-tester · scope: once' )" yes
rigAssert "nobody is named as asked when the one asked answered" "$( rigHolds "$( rigPostWith '✅ permission granted' )" 'asked:' )" no
rigAssert "and no denial post"                         "$( rigPostsWith '❌ permission denied' )" 0
rigTracked track-allow-session repeat
rigAssert "allow-session by click"                     "$( rigVerdictLine )" "VERDICT: allow-session"
rigAssert "exactly one grant post"                     "$( rigPostsWith '✅ permission granted' )" 1
rigAssert "its scope is this session"                  "$( rigHolds "$( rigPostWith '✅ permission granted' )" 'granted by: human-owner · 👤 magic-tester · scope: this session' )" yes
rigTracked track-deny x
rigAssert "deny by click"                              "$( rigVerdictLine )" "VERDICT: deny"
rigAssert "exactly one denial post"                    "$( rigPostsWith '❌ permission denied' )" 1
rigAssert "in the session's tracking-thread"           "$( rigHolds "$( rigPostWith '❌ permission denied' )" '"thread_ts":"1700000001.000101"' )" yes
rigAssert "who denied it and whose call it was, with no scope" "$( rigHolds "$( rigPostWith '❌ permission denied' )" 'denied by: human-owner · 👤 magic-tester' ):$( rigHolds "$( rigPostWith '❌ permission denied' )" 'scope:' )" "yes:no"
rigAssert "and no grant post, and no grant"            "$( rigPostsWith '✅ permission granted' ):$( [ -s "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-track-deny/grants" ] && printf granted || printf none )" "0:none"
rigStart track-post-fails
printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
printf 'permission granted\n' > "$rigScenarioDir/post-refuse-matching"
rigWriteTracked track-post-fails
rigThread 000201 "$( rigReactions "$rigBoth" one )" ""
rigCall 60 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$( rigRefusal "$rigScenarioDir/out" )\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}"
rigAssert "a grant post that fails leaves the verdict applied" "$( rigVerdictLine )" "VERDICT: allow-once"
rigAssert "and the grant written"                      "$( grep -c '^GRANT: once ' "$rigScenarioDir/out" )" 1
rigAssert "with no grant post sent"                    "$( LC_ALL=C grep -l -F -- '✅ permission granted' "$rigScenarioDir"/post.[0-9]* 2> /dev/null | awk 'END { print NR + 0 ; }' )" 0

echo "-- one event-track thread per session, in one record; its feed switched by its own marker --"
rigTrackStart(){ ## scenario name
	rigStart "$1"
	printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
}
## A session started under the rule: its start post recorded the thread, and switched its feed on.
rigTrackStart track-after-start
( . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.EventTrackThread.decl.include ; AgentsToolsEventTrackThreadRecord rigRecorded "rig-forms-$rigScenarioName" "$rigScenarioDir/ws" CRIGTRACK:1700000001.000050 ; AgentsToolsEventTrackFeedSwitchOn "rig-forms-$rigScenarioName" "$rigScenarioDir/ws" )
rigWriteTracked track-after-start
rigAssert "a refusal after a start post is a reply in the start post's thread" "$( rigRefusalsIn 1700000001.000050 )" 1
## The refusal is a reply queued for the comms reader, so the question is the first post sent.
rigThread 000101 "$( rigReactions "$rigBoth" one )" ""
rigCall 60 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$( rigRefusal "$rigScenarioDir/out" )\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}"
rigAnswerPosted
rigAssert "the grant lands in that same thread"        "$( rigHolds "$( rigPostWith '✅ permission granted' )" '"thread_ts":"1700000001.000050"' )" yes
rigAssert "the record still names that one thread"     "$( < "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track.thread" )" "CRIGTRACK:1700000001.000050"
rigFeedSwitch(){ ## -> on|off, as every writer of the feed asks
	( . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.EventTrackThread.decl.include ; AgentsEventTrackFeedOn "rig-forms-$rigScenarioName" "$rigScenarioDir/ws" && printf on || printf off )
}
rigAssert "its feed is on by its own marker, and nothing writes the old file" "$( rigFeedSwitch ):$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track" ] && printf old-file || printf none )" "on:none"
## A session running since before the rule: one file was both its thread and its feed switch.
rigTrackStart track-from-before
mkdir -p "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName"
printf 'CRIGTRACK:1700000001.000060\n' > "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track"
rigWriteTracked track-from-before
rigAssert "a session from before the rule: the refusal is a reply in its start post's thread" "$( rigRefusalsIn 1700000001.000060 )" 1
rigAssert "nothing it holds is rewritten: its file stays, and no record is written beside it" "$( < "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track" ):$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track.thread" ] && printf written || printf none )" "CRIGTRACK:1700000001.000060:none"
rigAssert "and its feed is still on, by the file that switched it then" "$( rigFeedSwitch )" on
## The same, where a refusal had already opened a second thread beside it: the start post's wins.
rigTrackStart track-two-before
( . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.EventTrackThread.decl.include ; AgentsToolsEventTrackThreadRecord rigRecorded "rig-forms-$rigScenarioName" "$rigScenarioDir/ws" CRIGTRACK:1700000001.000070 )
printf 'CRIGTRACK:1700000001.000060\n' > "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track"
rigWriteTracked track-two-before
rigAssert "two threads from before the rule: the start post's is the session's, and neither file is rewritten" "$( rigRefusalsIn 1700000001.000060 ):$( < "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track" ):$( < "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track.thread" )" "1:CRIGTRACK:1700000001.000060:CRIGTRACK:1700000001.000070"
## The first record stands, whoever asks to record a second one: no path opens a second thread.
rigAssert "a thread recorded for a session that has one changes nothing, and the one it has is given back" \
	"$( . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.EventTrackThread.decl.include ; AgentsToolsEventTrackThreadRecord rigRecorded "rig-forms-$rigScenarioName" "$rigScenarioDir/ws" 'CRIGTRACK:1700000001.000999' ; printf '%s' "$rigRecorded" ):$( < "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track.thread" )" \
	"CRIGTRACK:1700000001.000060:CRIGTRACK:1700000001.000070"
## A session spawned before the rule with no feed has its thread in its spawn record alone, and its refusal goes there.
rigTrackStart track-from-spawn-record
printf -- '---\nsession-id: rig-box\nspawn-id: rig-forms-track-from-spawn-record\nowner: %s\nstatus: spawn-started\nagent-log-thread: CRIGTRACK:1700000001.000080\n---\n\n# Spawn session\n' "$rigMember" \
	| rigOwnerWs="$rigScenarioDir/ws" rigOwnerStore AgentsSpawnRecordWrite rig-forms-track-from-spawn-record rig-box || rigRefuse "no spawn record could be written"
rigWriteTracked track-from-spawn-record
rigAssert "a session with its thread in its spawn record alone: the refusal is a reply in that thread" "$( rigRefusalsIn 1700000001.000080 )" 1
rigWriteTracked track-from-spawn-record-b
rigAssert "and so is the next one: nothing is written into its store, and no feed is switched on" \
	"$( rigRefusalsIn 1700000001.000080 ):$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/event-track.thread" ] && printf written || printf none ):$( rigFeedSwitch )" "2:none:off"
rigStart track-no-start
printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
rigWriteTracked track-no-start-a
rigWriteTracked track-no-start-b
rigAssert "with no start post, the first refusal opens the session's thread" "$( grep -c -F '"thread_ts"' "$rigScenarioDir/post.1" )" 0
rigAssert "and the second refusal is a reply in it"    "$( rigRefusalsIn 1700000001.000101 )" 1
rigAssert "it is recorded once, as the session's thread" "$( < "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-track-no-start/event-track.thread" )" "CRIGTRACK:1700000001.000101"
rigAssert "and it switches no feed on: nothing is kept for a poster that is not there" \
	"$( rigFeedSwitch ):$( [ -e "$rigScenarioDir/ws/.local/agents/sessions/rig-forms-$rigScenarioName/feed" ] && printf kept || printf none )" "off:none"
rigThread 000201 "$( rigReactions "$rigBoth" one )" ""
rigCall 60 RequestPermission "{$rigAsk,\"question\":\"May the rig write this file?\",\"refusal_id\":\"$( rigRefusal "$rigScenarioDir/out" )\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\"}"
rigAnswerPosted
rigAssert "a later grant lands in that same thread"    "$( rigHolds "$( rigPostWith '✅ permission granted' )" '"thread_ts":"1700000001.000101"' )" yes

echo "-- records and lines from before still read --"
rigAssert "a transcript line of the second name renders by its kind" \
	"$( LC_ALL=C awk -f "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsSessionTranscriptFormat.awk -f /dev/stdin <<< 'BEGIN { print stlAskTool( "AskUserQuestion", "permission" ) " " stlAskTool( "AskUserQuestion", "" ) " " stlAskTool( "EscalateDecision", "" ) " [" stlAskTool( "Read", "" ) "]" ; }' )" \
	"RequestPermission AskQuestion EscalateDecision []"
rigAssert "the verdict reader says RETURNED where a reply names none of the answers" \
	"$( printf '1700000001.000200 | URIGOWNER | maybe\n' | MDAT_VERDICT_KIND=decision MDAT_VERDICT_OPTIONS=$'alpha\nbeta' MDAT_VERDICT_AUTHORS=URIGOWNER LC_ALL=C awk -f "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsEscalationVerdict.awk | cut -f1 )" "RETURNED"
## A read still answering UNCLASSIFIED is taken as RETURNED: the real read, through an origin whose one file says the old word.
rigOldOrigin="$rigTmp/origin-old-word"
mkdir -p "$rigOldOrigin/myx" || rigRefuse "the rig origin could not be made"
for rigOldEntry in "$MDLT_ORIGIN/myx"/myx.* ; do
	rigCopyTree "$rigOldEntry" "$rigOldOrigin/myx/${rigOldEntry##*/}" || rigRefuse "the rig origin could not copy ${rigOldEntry##*/}"
done
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.old-word.stub.sh" "$rigOldOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" || rigRefuse "the old-word stub could not be installed"
export RIG_REAL_ORIGIN="$MDLT_ORIGIN"
chmod +x "$rigOldOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigStart old-word-read
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'none of these' )"
MDLT_ORIGIN="$rigOldOrigin" rigCall 60 EscalateDecision "{$rigAsk,\"question\":\"Which check first?\",$rigOptions}"
rigAssert "the read answered with the word before it"  "$( rigHolds "$rigScenarioDir/old-word-reads" "$rigMember" )" yes
rigAssert "and the harness gives it back as RETURNED, the old word nowhere in its result" "$( rigVerdictLine ):$( rigHolds "$rigScenarioDir/out" UNCLASSIFIED )" "VERDICT: RETURNED:no"
rigAssert "with the ways on, and the record open"      "$( rigHolds "$rigScenarioDir/out" "- update: EscalateDecision pending_id=$( rigRecordId ) revise=true" ):$( rigRecordField status )" "yes:reply-pending"

echo "-- every outcome of the wait is reported as itself, and none is named UNCLASSIFIED --"
## A dismissal of the asker, where its answer was waited for: an outcome of its own.
rigStart outcome-dismissed
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER "DISMISSED $rigMember" )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\"}" ; rigKilled=$?
rigAssert "a dismissal where the answer was waited for is ASK-RESULT: DISMISSED" "$rigKilled:$( rigFirstLine "$rigScenarioDir/out" )" "0:ASK-RESULT: DISMISSED"
rigAssert "it says no answer was collected, that the question stays open, and how to discard it" \
	"$( rigHolds "$rigScenarioDir/out" "You were dismissed where this answer was waited for, so none was collected here. Pending reply $( rigRecordId ) stays open, and is answered or withdrawn as any other: AskQuestion pending_id=$( rigRecordId ) withdraw=<why> discards it where it is no longer needed." ):$( rigRecordField status )" "yes:reply-pending"
rigAssert "its last line is the dismissal's own next step" "$( LC_ALL=C awk 'END { print ; }' "$rigScenarioDir/out" )" "NEXT: you are dismissed -- give your handback if you have not, then end your run"
rigAssert "and it names who dismissed it, as the wait said" "$( grep -c '^WAIT-DISMISSED-BY: 1700000001.000200 | URIGOWNER' "$rigScenarioDir/out" )" 1
## An unknown first line is an ERROR that quotes it, the question left open.
rigStart outcome-unknown
: > "$rigScenarioDir/odd-wait"
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'yes, go on' )"
MDLT_ORIGIN="$rigOldOrigin" rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\"}" ; rigKilled=$?
rigAssert "a first line the tool does not know is an ERROR that quotes it" \
	"$rigKilled:$( rigFirstLine "$rigScenarioDir/out" )" \
	"0:ERROR: AskQuestion: the wait on pending reply $( rigRecordId ) returned a first line this tool does not know, so NOTHING is known about whether it was answered, and its record is left as it was. That line: \"WAIT-RESULT: REWOUND\""
rigAssert "the record is left open, and the result names the way to wait for the answer" \
	"$( rigRecordField status ):$( grep -c -x -F "WAIT-ID: ask:$( rigRecordId )" "$rigScenarioDir/out" ):$( grep -c '^NEXT: ' "$rigScenarioDir/out" )" "reply-pending:1:1"
rigAssert "no result of this check names an outcome UNCLASSIFIED" "$( awk '/UNCLASSIFIED/ { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp"/*/out )" 0
rigAssert "and the tool description names every outcome it can give" \
	"$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskOutcomeNames.awk" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsHarnessTools.json ):$( grep -c 'UNCLASSIFIED' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsHarnessTools.json )" ":0"

echo "-- the plain-language floor: a correction to make, never a refusal or a denial --"
rigLong='one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty twentyone twentytwo twentythree twentyfour twentyfive twentysix.'
rigFloorSend(){ ## message, as a JSON string body
	rigCall 30 SendMessage "{\"to\":\"magic-team\",\"message\":\"$1\"}"
}
rigStart floor-send
rigFloorSend "$rigLong And a second fault; here."
rigAssert "a message over a limit is not sent, and the result opens with the word CORRECTION" "$( rigFirstLine "$rigScenarioDir/out" | cut -c1-12 ):$( rigCalls chat.postMessage )" "CORRECTION: :0"
rigAssert "its first line says it was not sent and must be corrected and sent again" "$( rigHolds "$rigScenarioDir/out" 'CORRECTION: the message was NOT sent and must be corrected and sent again.' )" yes
rigAssert "then one line for each fault: the limit, and the sentence it fired on" \
	"$( grep -c '^- word-cap: 26 words against a cap of 25: one two three' "$rigScenarioDir/out" ):$( grep -c -x -F -- '- semicolon: a semicolon, which this floor does not allow: And a second fault; here' "$rigScenarioDir/out" ):$( grep -c '^- ' "$rigScenarioDir/out" )" "1:1:2"
rigAssert "then a NEXT line, the last"                 "$( awk 'END { print ; }' "$rigScenarioDir/out" )" "NEXT: rewrite these and send again"
rigAssert "it is worded as no refusal, no denial and no error" "$( LC_ALL=C grep -c -i -e '^ERROR' -e 'refused' -e 'denied' "$rigScenarioDir/out" )" 0
rigFloorThird="" ; rigFloorTenth=""
for rigAttempt in 2 3 4 5 6 7 8 9 10 ; do
	rigFloorSend "$rigLong And a second fault; here."
	[ "$rigAttempt" != 3 ] || rigFloorThird="$( < "$rigScenarioDir/out" )"
	[ "$rigAttempt" != 10 ] || rigFloorTenth="$( < "$rigScenarioDir/out" )"
done
rigAssert "the same message comes back the same on the third and the tenth attempt, and is never sent" \
	"${rigFloorThird:0:12}:$( [ "$rigFloorThird" = "$rigFloorTenth" ] && printf same || printf differs ):$( printf '%s\n' "$rigFloorTenth" | grep -c '^- ' ):$( rigCalls chat.postMessage )" "CORRECTION: :same:2:0"
rigFloorSend "One short sentence. And a second one, with no fault here."
rigAssert "corrected, the message is sent"             "$( rigHolds "$rigScenarioDir/out" 'SENT_MESSAGE_TS=' ):$( rigCalls chat.postMessage )" "yes:1"
rigStart floor-own-words
rigFloorSend "The plan says this.\\n> $rigLong And; more.\\n\\n\`\`\`\\n$rigLong ; x\\n\`\`\`\\n- /a/path;with/a/semicolon\\n\\nA short end."
rigAssert "a quoted line, a code block and a bare path over the limits do not hold a message back: it is sent, with no correction" "$( rigFirstLine "$rigScenarioDir/out" | cut -c1-8 ):$( grep -c '^CORRECTION: ' "$rigScenarioDir/out" ):$( rigCalls chat.postMessage )" "Sent to :0:1"
rigFloorSend "The plan says this.\\n> a quote\\n\\n$rigLong"
rigAssert "the sender's own sentence beside a quote is still measured" "$( rigFirstLine "$rigScenarioDir/out" | cut -c1-12 ):$( grep -c '^- ' "$rigScenarioDir/out" ):$( rigCalls chat.postMessage )" "CORRECTION: :1:1"
rigAssert "the descriptions of the sending tools say correction, and none says a message is refused" \
	"$( awk -v wantFirst="starts with CORRECTION" -v wantSecond="The send is refused" -v wantThird="a refusal or failure returns ERROR" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskLineCounts.awk" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsHarnessTools.json )" "2:0:0"

rigAssert "no request went anywhere but a Slack method" "$( awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp"/*/curl.log )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ASK GRANTS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_ASK_GRANTS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
