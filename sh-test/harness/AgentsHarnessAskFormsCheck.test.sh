#!/usr/bin/env bash
## Behavioural check on the tools that ask (AskQuestion, ConfirmReadback, EscalateDecision, RequestPermission), run through
## --intern-tool as the MCP serves them: posts, answer forms, returned questions and a question asked again in its own thread.
## Offline, rig tree only. Beside this: AgentsHarnessAskRevisionsCheck (asked again in another thread, discarded questions)
## and AgentsHarnessAskGrantsCheck (permissions, event-track, outcomes, the plain-language floor).
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.rig.include.sh" AgentsHarnessAskFormsCheck || exit 1

echo "-- each tool's post, from its own template --"
rigAssert "a free-text question: no emoji line, plain options, the rest as before" \
	"$( ASKP_F_question='Which way?' ASKP_OPTIONS=$'alpha -- a\n- beta -- b' ASKP_F_context='ctx' rigFill post ask-question.post.format.md text )" \
	$'# ❓ Question\n\nWhich way?\n\n**📋 Options**\n- alpha -- a\n- beta -- b\n\n**⚙ Context**\nctx\n\n**✅ How to answer**\n- reply in this thread'
rigAssert "a readback: the same body as before" \
	"$( ASKP_F_tag=Q2 ASKP_F_question='Right?' ASKP_F_understood=U ASKP_F_source=S ASKP_F_will_do=W rigFill post confirm-readback.post.format.md confirm )" \
	$'# 🔁 Readback Q2\n\nRight?\n\n**📥 What I understood**\nU\n\n**📎 Where it came from**\nS\n\n**▶️ What I will do if confirmed**\nW\n\n**✅ How to answer**\n- click 👍 to confirm or ❌ to stop\n- or reply `yes` (or `ok`, `agreed`, `confirm`), `no`, or `edit:` followed by your own wording\n- the word first; a comment after a comma, or on the next lines'
rigAssert "a decision: its options numbered, the recommended line kept" \
	"$( ASKP_F_question='Pick' ASKP_OPTIONS=$'alpha -- a\nbeta -- b (recommended)' rigFill post escalate-decision.post.format.md one )" \
	$'# 🧭 Decision\n\nPick\n\n**📋 Options**\n- 1️⃣ alpha -- a\n- 2️⃣ beta -- b (recommended)\n\n**✅ How to answer**\n- click the number of your choice\n- or reply with its number, or with the first word of the option\n- the word first; a comment after a comma, or on the next lines\n- or reply `ok` (or add 👍) to take the recommended option'
rigAssert "a permission: its first line made from the refused call, the asker's words under the reason, the clicks named first, and last the refusal by its id, each said once" \
	"$( ASKP_F_question='May I?' ASKP_F_refused_tool=Write ASKP_F_refused_target=/x ASKP_F_refused_for=me ASKP_F_refusal_id=refusal-1 ASKP_F_reason=why ASKP_F_task=t rigFill post request-permission.post.format.md grant )" \
	$'# 🔐 Permission\n\nAllow **Write** on `/x` for **me**? An allow grants exactly that, and nothing wider.\n\n**💡 Why this task needs it**\nMay I?\nwhy\n\n**🗂 Task**\nt\n\n**✅ How to answer**\n- click ❌ to deny, 1️⃣ to allow once, or 🔁 to allow for this session\n- or reply `deny`, `allow-once` or `allow-session`\n- the word first; a comment after a comma, or on the next lines\n\n_Refusal:_ `refusal-1`'
rigAssert "yes-no: its two answers" \
	"$( ASKP_F_question='Go?' rigFill post ask-question.post.format.md yes-no | tail -n 4 )" \
	$'**✅ How to answer**\n- click 👍 for yes or ❌ for no\n- or reply `yes` or `no`\n- the word first; a comment after a comma, or on the next lines'
rigAssert "one: its options numbered, how to choose one" \
	"$( ASKP_F_question='Which?' ASKP_OPTIONS=$'a\nb' rigFill post ask-question.post.format.md one | tail -n 7 )" \
	$'- 1️⃣ a\n- 2️⃣ b\n\n**✅ How to answer**\n- click the number of your choice\n- or reply with its number, or with the first word of the option\n- the word first; a comment after a comma, or on the next lines'
rigAssert "many: past the tenth an option has a plain number" \
	"$( ASKP_F_question='Which?' ASKP_OPTIONS=$'a\nb\nc\nd\ne\nf\ng\nh\ni\nj\nk' rigFill post ask-question.post.format.md many | sed -n '15,20p' )" \
	$'- 🔟 j\n- 11. k\n\n**✅ How to answer**\n- click each number you choose, then 🆗 to send\n- or reply with the numbers or first words, separated by spaces or commas, for example `1 3`'
rigAssert "many: the emoji placed stop at the tenth, then the OK mark that sends" \
	"$( ASKP_OPTIONS=$'a\nb\nc\nd\ne\nf\ng\nh\ni\nj\nk' rigFill reactions ask-question.post.format.md many | tr '\n' ' ' )" \
	"one two three four five six seven eight nine keycap_ten ok "
rigAssert "many: its post names no check mark, the mark of an answered question" \
	"$( ASKP_F_question='Which?' ASKP_OPTIONS=$'a\nb' rigFill post ask-question.post.format.md many | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskAnswerSectionMarks.awk" )" "1:0"
rigAssert "an optional field with no value leaves its heading out" \
	"$( ASKP_F_question='Go?' rigFill post ask-question.post.format.md text | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskOptionalHeadings.awk" )" "1:0"
rigAssert "a required slot with no value refuses the fill" \
	"$( ASKP_F_question='Right?' ASKP_F_understood=U ASKP_F_source=S rigFill post confirm-readback.post.format.md confirm )" \
	"AgentsAskPostFill.awk: the slot {{will-do}} is required and has no value"
rigAssert "a post that takes no answer any more: the same text without How to answer" \
	"$( ASKP_F_question='Which way?' ASKP_OPTIONS=$'alpha -- a\nbeta -- b' ASKP_F_context='ctx' rigFill closed ask-question.post.format.md one )" \
	$'# ❓ Question\n\nWhich way?\n\n**📋 Options**\n- 1️⃣ alpha -- a\n- 2️⃣ beta -- b\n\n**⚙ Context**\nctx'

echo "-- refused before anything is sent --"
rigStart refusals
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Which check?\",\"select\":\"one\"}"
rigAssert "select one with no options is refused"      "$( rigHolds "$rigScenarioDir/out" 'ERROR: AskQuestion: select one needs options' )" yes
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Go on?\",\"select\":\"yes-no\",$rigOptions}"
rigAssert "select yes-no with options is refused"      "$( rigHolds "$rigScenarioDir/out" 'ERROR: AskQuestion: select yes-no takes no options' )" yes
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Go on?\",\"select\":\"poll\"}"
rigAssert "an unknown select is refused"               "$( rigHolds "$rigScenarioDir/out" 'select must be yes-no, one or many' )" yes
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Go on?\",\"refusal_id\":\"refusal-0\"}"
rigAssert "AskQuestion refuses a permission's own parameter" "$( rigHolds "$rigScenarioDir/out" 'ERROR: AskQuestion: refusal_id is not a parameter of AskQuestion' )" yes
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Go on?\",\"kind\":\"decision\"}"
rigAssert "AskQuestion takes no kind: its name sets it" "$( rigHolds "$rigScenarioDir/out" 'ERROR: AskQuestion: kind is not a parameter of AskQuestion' )" yes
rigCall 30 ConfirmReadback "{$rigAsk,\"question\":\"Right?\",\"understood\":\"u\",\"source\":\"s\",\"will_do\":\"w\",$rigOptions}"
rigAssert "ConfirmReadback refuses options"            "$( rigHolds "$rigScenarioDir/out" 'ERROR: ConfirmReadback: options is not a parameter of ConfirmReadback' )" yes
rigCall 30 ConfirmReadback "{$rigAsk,\"question\":\"Right?\",\"understood\":\"u\",\"source\":\"s\"}"
rigAssert "ConfirmReadback needs each of its fields"   "$( rigHolds "$rigScenarioDir/out" 'ERROR: ConfirmReadback: kind readback needs understood, source and will_do' )" yes
rigCall 30 EscalateDecision "{$rigAsk,\"question\":\"Which?\",$rigOptions,\"select\":\"many\"}"
rigAssert "EscalateDecision refuses select"            "$( rigHolds "$rigScenarioDir/out" 'ERROR: EscalateDecision: select is not a parameter of EscalateDecision' )" yes
rigCall 30 EscalateDecision "{$rigAsk,\"question\":\"Which?\"}"
rigAssert "EscalateDecision needs options"             "$( rigHolds "$rigScenarioDir/out" 'ERROR: EscalateDecision: kind decision needs options' )" yes
rigCall 30 RequestPermission "{$rigAsk,\"question\":\"May I?\",\"refusal_id\":\"refusal-0\",\"reason\":\"r\",\"task_ref\":\"t\",\"understood\":\"u\"}"
rigAssert "RequestPermission refuses a readback's own parameter" "$( rigHolds "$rigScenarioDir/out" 'ERROR: RequestPermission: understood is not a parameter of RequestPermission' )" yes
rigCall 30 RequestPermission "{$rigAsk,\"question\":\"May I?\",\"refusal_id\":\"refusal-0\",\"reason\":\"r\",\"task_ref\":\"t\"}"
rigAssert "RequestPermission needs a recorded refusal" "$( rigHolds "$rigScenarioDir/out" 'ERROR: RequestPermission: no refusal refusal-0 is recorded' )" yes
rigAssert "none of them posted anything"               "$( rigCalls chat.postMessage )" 0
rigAssert "and none left a record"                     "$( rigRecordCount )" 0

echo "-- yes-no: the emoji placed, a click, a reply, and the placed emoji never an answer --"
rigStart yes-no-click
rigThread 000101 "$( rigReactions "$rigBoth" +1 )" ""
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\"}" ; rigKilled=$?
rigAssert "it ran to completion"                       "$rigKilled" 0
rigAssert "the result opens with RECEIVED"             "$( rigFirstLine "$rigScenarioDir/out" )" "ASK-RESULT: RECEIVED"
rigAssert "the click is the verdict"                   "$( rigVerdictLine )" "VERDICT: yes"
rigAssert "the thumbs up and the cross were placed under the question first" "$( rigReacted reactions 000101 | cut -d' ' -f1-2 )" "+1 x"
rigAssert "the post says how to answer yes or no"      "$( rigHolds "$rigScenarioDir/post.1" 'click 👍 for yes or ❌ for no' )" yes
rigAssert "the record keeps the form"                  "$( rigRecordField select )" yes-no
rigAssert "and closes with the verdict"                "$( rigRecordField verdict )" yes
rigStart yes-no-seeded-only
rigThread 000101 "$( rigReactions "$rigSelf" +1 x )" ""
rigCall 6 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\"}" from-read ; rigKilled=$?
rigAssert "the placed emoji alone answer nothing: it is still waiting" "$rigKilled" 1
rigAssert "the thread was read, so it was the wait"    "$( [ "$( rigCalls conversations.replies )" -ge 1 ] && printf yes || printf no )" yes
rigAssert "and the record stays open"                  "$( rigRecordField status )" reply-pending
rigStart yes-no-reply
rigThread 000101 "$( rigReactions "$rigSelf" +1 x )" "$( rigMessage 000200 URIGOWNER 'No, not yet.' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\"}"
rigAssert "a reply of no is the verdict"               "$( rigVerdictLine )" "VERDICT: no"
rigStart reaction-refused
: > "$rigScenarioDir/react-refuse"
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'ok' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\"}"
rigAssert "a refused reaction never fails the ask"     "$( rigVerdictLine )" "VERDICT: yes"
rigAssert "and it is logged"                           "$( grep -c 'could not be added on CRIG00001:1700000001.000101' "$rigScenarioDir/err" )" 2

rigStart yes-no-by-wait
rigThread 000101 "$( rigReactions "$rigBoth" x )" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Should the rig go on?\",\"select\":\"yes-no\",\"wait\":false}"
rigAssert "posted with no wait, the form is on its record" "$( rigFirstLine "$rigScenarioDir/out" ):$( rigRecordField select )" "ASK-RESULT: POSTED:yes-no"
rigCall 60 Wait "{\"sources\":\"ask:$( rigRecordId )\",\"timeout\":5}"
rigAssert "a Wait on its ask source takes the click as the asking call would" "$( rigVerdictLine ):$( rigRecordField verdict )" "VERDICT: no:no"

echo "-- one: a number click, a number reply, the first word --"
rigStart one-click
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","reactions":[{"name":"one","count":1,"users":[%s]},{"name":"two","count":2,"users":[%s]},{"name":"three","count":1,"users":[%s]}]}],"has_more":false}\n' "$rigSelf" "$rigBoth" "$rigSelf" > "$rigScenarioDir/replies.json"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions}"
rigAssert "the number clicked is the option"           "$( rigVerdictLine )" "VERDICT: beta"
rigAssert "every option number was placed under it"    "$( rigReacted reactions 000101 | cut -d' ' -f1-3 )" "one two three"
rigAssert "the post numbers its options"               "$( rigHolds "$rigScenarioDir/post.1" '- 2️⃣ beta -- the lint' )" yes
rigStart one-number-reply
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER '3.' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions}"
rigAssert "a number replied is the option"             "$( rigVerdictLine )" "VERDICT: gamma"
rigStart one-word-reply
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'Alpha, please' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions}"
rigAssert "the first word replied is the option"       "$( rigVerdictLine )" "VERDICT: alpha"

echo "-- many: sent by the OK mark, or by a reply --"
rigStart many-not-sent
rigThread 000101 "$( rigReactions "$rigBoth" one three )" ""
rigCall 6 AskQuestion "{$rigAsk,\"question\":\"Which checks?\",\"select\":\"many\",$rigOptions}" from-read ; rigKilled=$?
rigAssert "numbers with no OK mark are not sent: it is still waiting" "$rigKilled" 1
rigAssert "no result line was produced"                "$( rigHolds "$rigScenarioDir/out" 'ASK-RESULT:' )" no
rigAssert "the record stays open"                      "$( rigRecordField status )" reply-pending
rigStart many-check-alone
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","reactions":[{"name":"one","count":1,"users":[%s]},{"name":"ok","count":2,"users":[%s]}]}],"has_more":false}\n' "$rigSelf" "$rigBoth" > "$rigScenarioDir/replies.json"
rigCall 6 AskQuestion "{$rigAsk,\"question\":\"Which checks?\",\"select\":\"many\",$rigOptions}" from-read ; rigKilled=$?
rigAssert "an OK mark with no number is no answer"     "$rigKilled" 1
rigAssert "the record stays open"                      "$( rigRecordField status )" reply-pending
rigStart many-sent
rigThread 000101 "$( rigReactions "$rigBoth" three one ok )" ""
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which checks?\",\"select\":\"many\",$rigOptions}"
rigAssert "the numbers held with the OK mark, in option order" "$( rigVerdictLine )" "VERDICT: alpha gamma"
rigAssert "the numbers and the OK mark were placed, and no check mark" "$( rigReacted reactions 000101 | cut -d' ' -f1-4 )" "one two three ok"
rigStart many-sent-before
rigThread 000101 "$( rigReactions "$rigBoth" two white_check_mark )" ""
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which checks?\",\"select\":\"many\",$rigOptions}"
rigAssert "a question posted with the check mark as its send is still sent by it" "$( rigVerdictLine )" "VERDICT: beta"
rigStart many-reply
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'gamma, 1' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which checks?\",\"select\":\"many\",$rigOptions}"
rigAssert "numbers and words replied, in option order" "$( rigVerdictLine )" "VERDICT: alpha gamma"

echo "-- a reply that names none of the answers: RETURNED, the ways on, then explain and answer --"
rigStart returned
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'What does beta cover?' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions}" ; rigKilled=$?
rigReturnedId="$( rigRecordId )"
rigAssert "it ran to completion"                       "$rigKilled" 0
rigAssert "the verdict is RETURNED"                    "$( rigVerdictLine )" "VERDICT: RETURNED"
rigAssert "the record stays open"                      "$( rigRecordField status )" reply-pending
rigAssert "the reply text comes back"                  "$( rigHolds "$rigScenarioDir/out" 'What does beta cover?' )" yes
rigAssert "it says this may be a communication"        "$( rigHolds "$rigScenarioDir/out" 'This may be a communication and not a rejection: a request to explain, a correction, or an instruction.' )" yes
rigAssert "explain, with its call"                     "$( rigHolds "$rigScenarioDir/out" '- explain: SendMessage to=CRIG00001:1700000001.000101 message=<your explanation>, then Wait mode=continue.' )" yes
rigAssert "update, with its call"                      "$( rigHolds "$rigScenarioDir/out" "- update: AskQuestion pending_id=$rigReturnedId revise=true with the fields you change." )" yes
rigAssert "discard, with its call"                     "$( rigHolds "$rigScenarioDir/out" "- discard: AskQuestion pending_id=$rigReturnedId withdraw=<why>." )" yes
rigAssert "take it as the answer, with its call"       "$( rigHolds "$rigScenarioDir/out" "- take it as the answer: AskQuestion pending_id=$rigReturnedId readback=<the answer you take the reply to mean> understood=<why>." )" yes
rigAssert "the last line is the re-wait call"          "$( awk 'END { print ; }' "$rigScenarioDir/out" )" "AskQuestion pending_id=$rigReturnedId"
rigAssert "the reply is kept on the record"            "$( rigHolds "$( rigRecordFile )" 'What does beta cover?' )" yes
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'What does beta cover?' )$( rigMessage 000300 URIGSELF1 'beta is the lint.' )$( rigMessage 000400 URIGOWNER 'beta' )"
rigPosts="$( rigCalls chat.postMessage )"
rigCall 60 AskQuestion "{\"pending_id\":\"$rigReturnedId\"}"
rigAssert "after the explanation, the next reply is the answer" "$( rigVerdictLine )" "VERDICT: beta"
rigAssert "the re-wait posts nothing itself: its one post is the confirmation reply of the answer it applied, made once" \
	"$(( $( rigCalls chat.postMessage ) - rigPosts )):$( rigHolds "$rigScenarioDir/post.$( < "$rigScenarioDir/posts" )" '✅ Read: `beta` by' ):$( LC_ALL=C grep -l -F -- '✅ Read: `beta` by' "$rigScenarioDir"/post.[0-9]* 2> /dev/null | awk 'END { print NR + 0 ; }' )" "1:yes:1"
rigAssert "the record closes with it"                  "$( rigRecordField status )" reply-received

rigStart returned-readback
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'the lint one I think' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions}"
rigAssert "the verdict is RETURNED"                    "$( rigVerdictLine )" "VERDICT: RETURNED"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"readback\":\"beta\",\"understood\":\"the lint is beta\"}"
rigAssert "a readback closes a question with an answer form" "$( rigVerdictLine )" "VERDICT: beta"
rigAssert "it is marked as closed by readback"         "$( rigHolds "$rigScenarioDir/out" 'CLOSED-BY: readback' )" yes
rigAssert "the readback is said in the thread"         "$( rigHolds "$rigScenarioDir/post.2" 'I take your reply to mean' )" yes
rigAssert "the record closes with it"                  "$( rigRecordField verdict )" beta

echo "-- the typed kinds return the same way, under their own names --"
rigStart readback-returned
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'hold on, which tag?' )"
rigCall 60 ConfirmReadback "{$rigAsk,\"question\":\"Did I read it right?\",\"understood\":\"tag v1\",\"source\":\"the brief\",\"will_do\":\"tag it\"}"
rigAssert "a readback: RETURNED"                       "$( rigVerdictLine )" "VERDICT: RETURNED"
rigAssert "its ways name ConfirmReadback"              "$( rigHolds "$rigScenarioDir/out" "- update: ConfirmReadback pending_id=$( rigRecordId ) revise=true" )" yes
rigAssert "and offer no readback of a readback"        "$( rigHolds "$rigScenarioDir/out" 'take it as the answer' )" no
rigAssert "the thumbs up and the cross were placed"    "$( rigReacted reactions 000101 )" "+1 x"
rigStart readback-click
rigThread 000101 "$( rigReactions "$rigBoth" +1 )" ""
rigCall 60 ConfirmReadback "{$rigAsk,\"question\":\"Did I read it right?\",\"understood\":\"tag v1\",\"source\":\"the brief\",\"will_do\":\"tag it\"}"
rigAssert "a readback by click"                        "$( rigVerdictLine )" "VERDICT: yes"
rigStart decision-click
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","reactions":[{"name":"one","count":1,"users":[%s]},{"name":"two","count":1,"users":[%s]},{"name":"three","count":2,"users":[%s]}]}],"has_more":false}\n' "$rigSelf" "$rigSelf" "$rigBoth" > "$rigScenarioDir/replies.json"
rigCall 60 EscalateDecision "{$rigAsk,\"question\":\"Which check first?\",$rigOptions}"
rigAssert "a decision by number click"                 "$( rigVerdictLine )" "VERDICT: gamma"
rigAssert "its options are numbered in the post"       "$( rigHolds "$rigScenarioDir/post.1" '- 3️⃣ gamma -- the smoke run' )" yes
rigAssert "the record is a decision"                   "$( rigRecordField kind )" decision
rigStart decision-number-reply
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER '2' )"
rigCall 60 EscalateDecision "{$rigAsk,\"question\":\"Which check first?\",$rigOptions}"
rigAssert "a decision by number reply"                 "$( rigVerdictLine )" "VERDICT: beta"
rigStart decision-returned
rigThread 000101 "" "$( rigMessage 000200 URIGOWNER 'none of these' )"
rigCall 60 EscalateDecision "{$rigAsk,\"question\":\"Which check first?\",$rigOptions}"
rigAssert "a decision: RETURNED"                       "$( rigVerdictLine )" "VERDICT: RETURNED"
rigAssert "its readback way names EscalateDecision"    "$( rigHolds "$rigScenarioDir/out" "- take it as the answer: EscalateDecision pending_id=$( rigRecordId ) readback=" )" yes
rigStart tool-own-fields
rigThread 000101 "" ""
rigCall 30 EscalateDecision "{$rigAsk,\"question\":\"Which check first?\",$rigOptions,\"task_ref\":\"dispatch-rig\"}"
rigAssert "control: the tool of that kind takes its own fields only" "$( rigHolds "$rigScenarioDir/out" 'ERROR: EscalateDecision: task_ref is not a parameter of EscalateDecision' )" yes

echo "-- asked again, changed, in its own thread: the root stays the place to answer --"
rigStart revise-root
rigThread 000101 "" "$( rigMessage 000150 URIGOWNER 'add the docs build please' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which checks?\",\"select\":\"many\",$rigOptions}"
rigAssert "the first reply returns the question"       "$( rigVerdictLine )" "VERDICT: RETURNED"
rigRootId="$( rigRecordId )"
## The thread as it will read once the update is in it: the update is the second post.
rigThread 000101 "" "$( rigMessage 000150 URIGOWNER 'add the docs build please' )$( rigMessage 000201 URIGSELF1 'the live update' )"
rigCall 60 AskQuestion "{\"pending_id\":\"$rigRootId\",\"revise\":true,\"options\":\"alpha -- the unit checks\\nbeta -- the lint\\ngamma -- the smoke run\\ndelta -- the docs build\"}" from-read ; rigKilled=$?
rigAssert "the first update is posted and waits"       "$rigKilled" 1
rigAssert "it is a reply in the thread of the question" "$( LC_ALL=C sed -n '/.*"thread_ts":"\([0-9.]*\)".*/{s//\1/p;q;}' "$rigScenarioDir/post.2" )" "1700000001.000101"
rigAssert "its title says it is updated"               "$( rigHolds "$rigScenarioDir/post.2" 'Question ✏️ updated' )" yes
rigAssert "it shows the changed options"               "$( rigHolds "$rigScenarioDir/post.2" '- 4️⃣ delta -- the docs build' )" yes
rigAssert "the same record"                            "$( rigRecordCount ):$( rigRecordId )" "1:$rigRootId"
rigAssert "which knows its live version"               "$( rigRecordField revision-ts )" "1700000001.000201"
rigAssert "and that it is its first revision"          "$( rigRecordField revisions )" 1
rigAssert "the root is marked once, and gains the new number" "$( rigReacted reactions 000101 | cut -d' ' -f5- )" "recycle four"
rigAssert "the live update carries the answer emoji"   "$( rigReacted reactions 000201 )" "one two three four ok"
rigAssert "nothing is deleted yet"                     "$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" )" ""
rigAssert "and the root is never edited"               "$( rigCalls chat.update )" 0
## The second update changes the form, and the person then clicks on the root.
rigThread 000101 "$( rigReactions "$rigBoth" +1 )" "$( rigMessage 000150 URIGOWNER 'add the docs build please' )$( rigMessage 000201 URIGSELF1 'the live update' )$( rigMessage 000301 URIGSELF1 'the live update' )"
rigCall 150 AskQuestion "{\"pending_id\":\"$rigRootId\",\"revise\":true,\"question\":\"Run every check?\",\"select\":\"yes-no\"}" ; rigKilled=$?
rigAssert "the second update ran to its answer"        "$rigKilled" 0
rigAssert "the update before it is removed"            "$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" )" "1700000001.000201 "
rigAssert "the root is still marked once"              "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "recycle" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 1
## The chosen answer's emoji stays on the root; a name taken off twice is one name here.
rigAssert "the emoji that no longer answer leave the root, and of the live form the one not chosen" "$( rigReacted reactions.removed 000101 | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskNamesUnique.awk" )" "one two three four ok x"
rigAssert "and the missing ones are placed on it"      "$( rigReacted reactions 000101 | awk -v RS=' ' '$1 == "+1" || $1 == "x" { hitCount++ ; } END { printf "%d", hitCount ; }' )" 2
rigAssert "a click on the root answers the live version" "$( rigVerdictLine )" "VERDICT: yes"
rigAssert "the same record and id throughout"          "$( rigRecordCount ):$( rigRecordId )" "1:$rigRootId"
rigAssert "now at its second revision"                 "$( rigRecordField revisions )" 2
rigAssert "the record keeps both revisions"            "$( grep -c '^## Revision ' "$( rigRecordFile )" )" 2

rigStart revise-root-live-click
rigThread 000101 "" "$( rigMessage 000150 URIGOWNER 'which ones are fast?' )"
rigCall 60 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions}"
rigThread 000101 "$( rigReactions "$rigSelf" one two three )" "$( rigMessage 000150 URIGOWNER 'which ones are fast?' )$( rigMessage 000201 URIGSELF1 'the live update' "$( rigReactions "$rigBoth" two )" )"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"revise\":true,\"context\":\"alpha and beta take a minute each\"}"
rigAssert "a click on the live update answers too"     "$( rigVerdictLine )" "VERDICT: beta"
rigAssert "the earlier reply is not read again"        "$( rigHolds "$rigScenarioDir/out" 'VERDICT: RETURNED' )" no

echo "-- asked again, changed, in its own thread nobody engaged with: the root is edited in place, nothing new is posted --"
rigStart revise-root-unengaged
rigThread 000101 "" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions,\"wait\":false}"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"revise\":true,\"context\":\"alpha takes a minute\"}" from-read
rigAssert "the root is edited, nothing is posted or deleted, and the record names the root as its live version" \
	"$( rigCalls chat.postMessage ):$( rigCalls chat.update ):$( tr '\n' ' ' 2> /dev/null < "$rigScenarioDir/deleted" ):$( rigRecordField revision-ts ):$( rigRecordField revisions )" \
	"1:1::1700000001.000101:1"
rigAssert "the edit carries the change"               "$( rigHolds "$rigScenarioDir/edit.1700000001.000101" 'alpha takes a minute' )" yes

echo "-- the same, once the question was reminded: the root is edited, and the change is also posted in its thread --"
rigStart revise-root-unengaged-reminded
rigThread 000101 "" ""
rigCall 30 AskQuestion "{$rigAsk,\"question\":\"Which check first?\",\"select\":\"one\",$rigOptions,\"wait\":false}"
## The first reminder went: the record carries its stamp, written by the stamp's own writer.
( export MMDAPP="$rigScenarioDir/ws" ; mkdir -p "$MMDAPP/.local/temp" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.PendingReplyRemind.decl.include" \
	&& AgentsToolsPendingReplyRemindStamp "$( rigRecordId )" "$( rigRecordFile )" 30m 1 "2026-10-07 10:00 +0000" "" ) || rigRefuse "the record of the reminded question could not be stamped"
rigAssert "control, before the change: reminded once, no reassessment, one post and no edit so far" "$( rigRecordField reminder-30m ):$( rigRecordField reassessed-at ):$( rigCalls chat.postMessage ):$( rigCalls chat.update )" "2026-10-07 10:00 +0000:none:1:0"
rigCall 60 AskQuestion "{\"pending_id\":\"$( rigRecordId )\",\"revise\":true,\"context\":\"alpha takes a minute\"}" from-read
rigAssert "the root is edited, and one more post is made" "$( rigCalls chat.postMessage ):$( rigCalls chat.update )" "2:1"
rigAssert "that post is a reply in the thread of the question, and carries the change" "$( LC_ALL=C sed -n '/.*"thread_ts":"\([0-9.]*\)".*/{s//\1/p;q;}' "$rigScenarioDir/post.2" ):$( rigHolds "$rigScenarioDir/post.2" 'alpha takes a minute' )" "1700000001.000101:yes"
rigAssert "the record is reassessed by the change, and its changed post is the next reminder" "$( rigRecordField reassessed-at | LC_ALL=C grep -c -E '^[0-9]+$' ):$( rigRecordField reminder-short | LC_ALL=C grep -c -E '^[0-9]+$' )" "1:1"

rigAssert "no request went anywhere but a Slack method" "$( awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp"/*/curl.log )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ASK FORMS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_ASK_FORMS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
