#!/usr/bin/env bash
## Offline check of the answer to a permission asked for a contact (`contact:<id>`), run through --intern-tool: the post, the click on 👤, the word,
## who may answer, and the verdict reader. A Slack-shaped fake curl and a ps that lists nothing are first on PATH, and each scenario has its own workspace.
set -u
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigMember="magic-tester"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh" ] || rigRefuse "harness not found at the origin this workspace resolves: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to send under"

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessPermissionContactCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl.fixture" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl.fixture"
## The curl first on PATH is the fixture; it serves replies.later.json from the first call made once a file named by replies.later.when (a glob) exists.
RIG_CURL_FIXTURE="$rigTmp/bin/curl.fixture"
export RIG_CURL_FIXTURE
cat > "$rigTmp/bin/curl" <<'RIGCURL'
#!/bin/sh
if [ -n "${RIG_SCENARIO:-}" ] && [ -f "$RIG_SCENARIO/replies.later.json" ] && [ -f "$RIG_SCENARIO/replies.later.when" ] ; then
	for rigWhen in $( cat "$RIG_SCENARIO/replies.later.when" ) ; do
		[ -e "$rigWhen" ] || continue
		mv -f "$RIG_SCENARIO/replies.later.json" "$RIG_SCENARIO/replies.json"
		break
	done
fi
exec "$RIG_CURL_FIXTURE" "$@"
RIGCURL
chmod +x "$rigTmp/bin/curl"
## The ps first on PATH answers the whole-host listing with nothing and hands every other call to the real ps.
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
	LC_ALL=C awk 'NR == 1 { firstLine = $0 ; } END { if ( NR == 0 ) { firstLine = "empty-output" ; } print firstLine ; }' "$1"
}
rigCalls(){ ## method
	LC_ALL=C awk -v wantMethod="$1" '$0 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG" 2>/dev/null || printf 'no-such-log'
}
rigVerdictLine(){
	LC_ALL=C awk '/^VERDICT: / { print ; verdictFound = 1 ; exit ; } END { if ( ! verdictFound ) { print "no-verdict-line" ; } ; }' "$rigScenarioDir/out"
}
## The pending-reply records of the scenario, oldest first by the post they stand at.
rigRecordFiles(){
	local recordFile
	for recordFile in "$rigWs/.local/agents/pending"/*.md "$rigWs/.local/agents/pending/closed"/*.md ; do
		[ -f "$recordFile" ] || continue
		printf '%s\t%s\n' "$( LC_ALL=C sed -n 's/^question-ts: //p' "$recordFile" | sed -n 1p )" "$recordFile"
	done | LC_ALL=C sort | cut -f2-
}
rigRecordField(){ ## field of the first record
	LC_ALL=C awk -v fieldKey="$1" '$0 == "---" { if ( ++dashCount == 2 ) { exit ; } next ; } dashCount == 1 && index( $0, fieldKey ": " ) == 1 { print substr( $0, length( fieldKey ) + 3 ) ; fieldFound = 1 ; exit ; } END { if ( ! fieldFound ) { print "none" ; } ; }' "$( rigRecordFiles | LC_ALL=C sed -n 1p )" 2>/dev/null || printf 'no-record'
}
## The text a post, or an edit of one, carries: the JSON string of its body, as sent.
rigTextOf(){ ## body file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk '{ textAt = index( $0, "\"text\":\"" ) ; if ( ! textAt ) { next ; } restText = substr( $0, textAt + 8 ) ; endAt = 0 ; markList[1] = "\",\"thread_ts\":" ; markList[2] = "\",\"ts\":" ; markList[3] = "\",\"blocks\":" ; for ( markNo = 1 ; markNo <= 3 ; markNo++ ) { markAt = index( restText, markList[markNo] ) ; if ( markAt > 0 && ( endAt == 0 || markAt < endAt ) ) { endAt = markAt ; } ; } if ( endAt > 0 ) { print substr( restText, 1, endAt - 1 ) ; } exit ; }' "$1"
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
	rigTextOf "$1" | LC_ALL=C awk -v wantText="$2" '{ restText = $0 ; while ( ( hitAt = index( restText, wantText ) ) > 0 ) { hitCount++ ; restText = substr( restText, hitAt + length( wantText ) ) ; } ; } END { print hitCount + 0 ; }'
}

rigBotToken="rig-bot-token-TEAM"
rigScenarioDir=""
rigSession=""
rigWs=""
rigTaskRef="the report rework"
rigReason="the rig reworks its report files"
rigStart(){ ## scenario directory name
	rigScenarioDir="$rigTmp/$1"
	rigSession="rig-contact-$1"
	rigWs="$rigScenarioDir/ws"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigWs/IN"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=%s\n' "$rigBotToken" \
		> "$rigWs/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
	## Places by name, under no folder of this machine: the workspace itself, two folders outside it, and one that is read-only.
	printf '%s\t%s\t%s\t%s\t%s\n' rig-ws workspace read-write "$rigWs" workspace rig-out directory read-write /dev/null/rig-contact/out owner rig-far directory read-write /dev/null/rig-contact/far owner rig-ro directory read-only /dev/null/rig-contact/ro owner \
		> "$rigWs/.local/agents/directories.registry"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
	rigThreadNow 1 ""
}
## The ts the fake Slack gives the n-th post of a scenario.
rigPostTs(){ ## n
	printf '1700000001.000%s01' "$1"
}
## The thread of one post as conversations.replies returns it, with the owner's click on it or none.
rigThreadNow(){ ## which post, the owner's reaction name or empty
	rm -f "$rigScenarioDir/replies.later.json" "$rigScenarioDir/replies.later.when"
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"first"%s}],"has_more":false}\n' "$( rigPostTs "$1" )" \
		"${2:+,\"reactions\":[{\"name\":\"$2\",\"count\":2,\"users\":[\"URIGSELF1\",\"URIGOWNER\"]}]}" > "$rigScenarioDir/replies.json"
}

## How many calls that change something in Slack the scenario has made: a post, an edit, an emoji.
rigWrites(){
	LC_ALL=C awk '$0 == "chat.postMessage" || $0 == "chat.update" || $0 == "reactions.add" || $0 == "reactions.remove" { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG" 2>/dev/null
}
## One served call of a tool, as the rig's member in the session rigSession. A question nobody answers is re-waited by design, so a killed run is reported as such.
## With settle the guard is a quiet time, counted from the first thread read and restarted at every post, edit or emoji.
rigKilled=""
rigCall(){ ## guard seconds, tool, argument object, optional settle
	rigKilled="no"
	local callPid callNow callStartLeft=120 callLeft="$1" callReads="$( rigCalls conversations.replies )" callWrites="$( rigWrites )"
	set -m
	( cd "$rigWs" && printf '%s' "$3" | env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_THREAD \
		MDAT_DATA_ROOT="$rigScenarioDir/data" MDAT_SPAWN_SESSION_ID="$rigSession" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigWs" MDAT_SPAWN_AGENT="$rigMember" MDAT_HARNESS_WAIT_TIMEOUT=1 \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh" --intern-tool "$2" --access-read-root "$rigWs" --access-write-root "$rigWs/IN" ) > "$rigScenarioDir/out" 2> "$rigScenarioDir/err" &
	callPid=$!
	set +m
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
		rigKilled="yes"
		{ kill -TERM -- "-$callPid" || : ; sleep 1 ; kill -KILL -- "-$callPid" || : ; wait "$callPid" || : ; } 2>/dev/null
	fi
	wait "$callPid" 2>/dev/null || :
}
## One team operation in the scenario's workspace, as no session of its own; out and err kept as op.out and op.err.
rigOp(){ ## operation and its arguments
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
		MDAT_DATA_ROOT="$rigScenarioDir/data" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigWs" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ) > "$rigScenarioDir/op.out" 2> "$rigScenarioDir/op.err" || :
}
## One refused call asked alone, of the human-owner; with a quiet time it is a call nobody answers, ended by the rig once it only waits.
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
	LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*$/\1/p' "$rigScenarioDir/op.out" | sed -n 1p | LC_ALL=C awk '{ print ; grantFound = 1 ; } END { if ( ! grantFound ) { print "none" ; } ; }'
}
## The emoji of the tooling's own on one post: "<placed, in order>|<taken off, in order>".
rigEmoji(){ ## which post
	printf '%s|%s' "$( LC_ALL=C awk -v wantTs="$( rigPostTs "$1" )" '$1 == wantTs { emojiOut = emojiOut ( emojiOut == "" ? "" : " " ) $2 ; } END { print emojiOut ; }' "$rigScenarioDir/reactions" 2>/dev/null )" \
		"$( LC_ALL=C awk -v wantTs="$( rigPostTs "$1" )" '$1 == wantTs { emojiOut = emojiOut ( emojiOut == "" ? "" : " " ) $2 ; } END { print emojiOut ; }' "$rigScenarioDir/reactions.removed" 2>/dev/null )"
}

## The thread of one post with a reply of the owner under it, as conversations.replies returns it.
rigThreadReply(){ ## which post, the owner's words
	rm -f "$rigScenarioDir/replies.later.json" "$rigScenarioDir/replies.later.when"
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"first"},{"ts":"1700000001.000%s50","thread_ts":"%s","user":"URIGOWNER","text":"%s"}],"has_more":false}\n' \
		"$( rigPostTs "$1" )" "$1" "$( rigPostTs "$1" )" "$2" > "$rigScenarioDir/replies.json"
}
## A refusal the rig records itself, for a call the harness would not make: prints its id.
rigLogged(){ ## tool, target
	rigOp --intern-op-permission-refusal-log "$rigMember" --session-id "$rigSession" --tool "$1" --target "$2" --reason 'a call the rig made up'
	LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/op.out" | sed -n 1p
}

## A contact of the scenario, recorded by the tool that keeps them; the call it is refused for, recorded as the contacts tool records it.
rigContact(){ ## id
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_THREAD MDAT_DATA_ROOT="$rigScenarioDir/data" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigWs" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsContacts.fn.sh" --collect-contact --id "$1" --name "Alice Two" --email alice@rig.example --reached-by "$rigMember" ) > "$rigScenarioDir/contact.out" 2> "$rigScenarioDir/contact.err"
}
rigRefusedFor(){ ## contact id, tool, target -- the refusal id
	rigOp --intern-op-permission-refusal-log "contact:$1" --session-id "$rigSession" --tool "$2" --target "$3" --reason 'what the contact asked'
	LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/op.out" | sed -n 1p
}
rigAllows(){ ## contact id -- the allows: of its record
	LC_ALL=C sed -n 's/^allows: //p' "$rigScenarioDir/data/contacts/persons/$1.md" | LC_ALL=C sed -E 's/[0-9]{8}T[0-9]{6}Z/<time>/g'
}
## What the chain says of a contact for one call in one session: the first words after GRANT:, or none.
rigContactGranted(){ ## contact id, session, tool, target
	rigOp --intern-op-permission-grant-read "contact:$1" --session-id "$2" --tool "$3" --target "$4"
	LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*$/\1/p' "$rigScenarioDir/op.out" | sed -n 1p | LC_ALL=C awk '{ print ; grantFound = 1 ; } END { if ( ! grantFound ) { print "none" ; } ; }'
}

echo "-- a permission asked for a contact, answered by a click on 👤: the contact itself is granted --"
rigStart click
rigContact alice-two
rigFirst="$( rigRefusedFor alice-two dispatch job-30 )"
[ -n "$rigFirst" ] || rigRefuse "the rig recorded no refusal for the contact"
rigThreadNow 1 bust_in_silhouette
rigAskOne "$rigFirst"
rigAssert "his click on 👤 is the answer: allow-contact" "$rigKilled:$( rigFirstLine "$rigScenarioDir/out" ):$( rigVerdictLine )" "no:ASK-RESULT: RECEIVED:VERDICT: allow-contact"
rigAssert "the first line of the post says the call and the contact it is refused for, and what an allow grants: that and nothing wider" \
	"$( rigTextLine "$rigScenarioDir/post.1" 'Allow **dispatch** on `job-30` for **contact:alice-two**? An allow grants exactly that, and nothing wider.' )" "yes"
rigAssert "under how to answer: deny, the session and the contact; not once, not a folder, not a project" \
	"$( rigTextLine "$rigScenarioDir/post.1" '- click ❌ to deny, or 🔁 to allow for this session' ):$( rigTextLine "$rigScenarioDir/post.1" '- or click 👤 to allow **dispatch** to the contact `alice-two`, for good, whatever the session' ):$( rigTextLine "$rigScenarioDir/post.1" '- or reply `deny` or `allow-session`, or `allow-contact` for 👤' ):$( rigTextCount "$rigScenarioDir/post.1" 'allow-once' ):$( rigTextCount "$rigScenarioDir/post.1" '📁' )" \
	"yes:yes:yes:0:0"
rigAssert "the emoji placed are the cross, the repeat sign and 👤; answered, it gets the answered mark and the bot takes its own answer emoji off" "$( rigEmoji 1 )" "x repeat bust_in_silhouette white_check_mark|x repeat bust_in_silhouette"
rigAssert "the request is a single permission, closed with that verdict" "$( rigRecordFiles | LC_ALL=C awk 'END { print NR + 0 ; }' ):$( rigRecordField kind ):$( rigRecordField status ):$( rigRecordField verdict )" "1:permission:reply-received:allow-contact"
rigAssert "the grant is an entry of the allows: of the contact's record, signed by the account that answered, and one dated line of its log says it, by his name" \
	"$( rigAllows alice-two ):$( LC_ALL=C grep -c -E -- '-- human-owner -- allowed: dispatch job-30 \(standing\)$' "$rigScenarioDir/data/contacts/persons/alice-two.md" )" "contact:dispatch:job-30:URIGOWNER:<time>:1"
rigAssert "the confirmation in the thread says the grant is the contact's, for good: to the contact, not to the member that asked" \
	"$( rigCalls chat.postMessage ):$( cat "$rigScenarioDir/posted-as.2" 2>/dev/null ):$( rigHolds "$rigScenarioDir/post.2" "\"thread_ts\":\"$( rigPostTs 1 )\"" ):$( rigHolds "$rigScenarioDir/post.2" 'Read: `allow-contact` by human-owner. Granted: dispatch on job-30 to contact:alice-two, for the contact, whatever the session.' )" \
	"2:$rigBotToken:yes:yes"
rigAssert "the chain reads it for the contact in any session, and for no other call or contact; the member that asked holds nothing by it" \
	"$( rigContactGranted alice-two some-other-session dispatch job-30 ):$( rigContactGranted alice-two some-other-session dispatch job-31 ):$( rigContactGranted alice-two some-other-session other-tool job-30 ):$( rigGranted dispatch job-30 )" "contact:none:none:none"

echo "-- answered by a word: allow-session is a session grant for the contact --"
rigStart word
rigContact alice-two
rigThreadReply 1 'allow-session'
rigAskOne "$( rigRefusedFor alice-two dispatch job-30 )"
rigAssert "his reply allow-session: the verdict, a session grant in this session's grants for the contact, the record's allows: untouched" \
	"$rigKilled:$( rigVerdictLine ):$( rigContactGranted alice-two "$rigSession" dispatch job-30 ):$( rigContactGranted alice-two some-other-session dispatch job-30 ):$( rigGranted dispatch job-30 ):$( rigAllows alice-two )" \
	"no:VERDICT: allow-session:session:none:none:"
rigAssert "the confirmation says it is for this session, to the contact" "$( rigHolds "$rigScenarioDir/post.2" 'Granted: dispatch on job-30 to contact:alice-two, for this session.' )" "yes"

echo "-- where the refusal is not a contact's, the contact answer is not offered --"
rigStart member
rigThreadReply 1 'allow-contact'
rigAskOne "$( rigLogged dispatch job-30 )"
rigAssert "the post of a member's refusal has no 👤 and names no allow-contact; the three plain emoji are placed" \
	"$( rigTextCount "$rigScenarioDir/post.1" '- or click 👤 to allow' ):$( rigTextCount "$rigScenarioDir/post.1" 'allow-contact' ):$( rigEmoji 1 )" "0:0:x one repeat|"
rigAssert "typed all the same, it is no answer: the request comes back, stays open, and nothing is granted" \
	"$rigKilled:$( rigVerdictLine ):$( rigRecordField status ):$( rigGranted dispatch job-30 )" "no:VERDICT: RETURNED:reply-pending:none"

echo "-- who answers --"
rigStart holder
rigContact alice-two
rigAskOne "$( rigRefusedFor alice-two dispatch job-30 )" 8
( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_THREAD MDAT_SPAWN_SESSION_ID=rig-contact-coordinator MDAT_SPAWN_AGENT=magic-coordinator \
	MDAT_DATA_ROOT="$rigScenarioDir/data" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigWs" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --answer-escalation --team-member magic-coordinator "$( rigRecordFiles | LC_ALL=C sed -n 1p | LC_ALL=C sed 's|.*/||; s|\.md$||' )" allow-contact ) \
	> "$rigScenarioDir/op.out" 2> "$rigScenarioDir/op.err"
rigAssert "magic-coordinator answers allow-contact for a call it does not hold: not applied, the request stays open, nothing is granted" \
	"$( rigRecordField status ):$( rigAllows alice-two ):$( rigContactGranted alice-two some-other-session dispatch job-30 )" "reply-pending::none"

echo "-- the verdict reader, asked directly: the click and the word count only where the contact is offered --"
rigReadContact(){ ## offered (1 or empty), the rendered answers, one a line
	printf '%s\n' "$2" | MDAT_VERDICT_KIND=permission MDAT_VERDICT_CONTACT="$1" MDAT_VERDICT_AUTHORS=URIGOWNER MDAT_VERDICT_ASKING=URIGSELF1 \
		LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsEscalationVerdict.awk" | LC_ALL=C tr '\t' '|' | LC_ALL=C cut -d'|' -f1-2
}
rigClickContact(){ ## reaction names of the owner...
	local clickName clickOut=""
	for clickName in "$@" ; do clickOut="$clickOut${clickOut:+$'\n'}reaction on the question: [reactions: $clickName x1 (URIGOWNER)]" ; done
	printf '%s' "$clickOut"
}
rigAssert "offered: the 👤 click is allow-contact, and so is the word, first on its line" \
	"$( rigReadContact 1 "$( rigClickContact bust_in_silhouette )" ):$( rigReadContact 1 '1700000001.000200 | URIGOWNER | allow-contact' ):$( rigReadContact 1 '1700000001.000200 | URIGOWNER | Allow-Contact, for good' )" \
	"allow-contact|URIGOWNER:allow-contact|URIGOWNER:allow-contact|URIGOWNER"
rigAssert "two clicks never widen what one gives: the cross and the repeat sign each win over 👤" \
	"$( rigReadContact 1 "$( rigClickContact bust_in_silhouette x )" ):$( rigReadContact 1 "$( rigClickContact bust_in_silhouette repeat )" )" "deny|URIGOWNER:allow-session|URIGOWNER"
rigAssert "not offered: neither the click nor the word is an answer" \
	"$( rigReadContact '' "$( rigClickContact bust_in_silhouette )" ):$( rigReadContact '' '1700000001.000200 | URIGOWNER | allow-contact' )" "RETURNED|:RETURNED|"
rigFill(){ ## want, template, form -- the slots come from the caller's environment
	ASKP_WANT="$1" ASKP_FORM="$3" LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsToolingTemplateFill.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsAskPostFill.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/templates/$2" 2>&1
}
rigAssert "the filler: with a contact the permission post places 👤 beside the cross and the repeat sign, and with none the three as before" \
	"$( ASKP_F_contact=alice-two rigFill reactions request-permission.post.format.md grant | LC_ALL=C tr '\n' ' ' ):$( rigFill reactions request-permission.post.format.md grant | LC_ALL=C tr '\n' ' ' )" "x repeat bust_in_silhouette :x one repeat "

rigAssert "no request went anywhere but a Slack method" "$( cat "$rigTmp"/*/curl.log 2>/dev/null | LC_ALL=C awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION CONTACT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_PERMISSION_CONTACT: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
