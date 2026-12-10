#!/usr/bin/env bash
## Behavioural check on what a permission post asks for: its first line, under the title, is made from the refused call as the refusal record holds it (the tool, the target, who it was refused for) and says that an allow grants exactly that; each of those is said once, the refusal stands by its id under the first line, and no block repeats them; the asker's own words, the question and the reason, are shown under `Why this task needs it` and nowhere else, so a post never asks in free text for more than its answer grants.
## Proved end to end (the same tool and target stand in the first line of the post and in the confirmation of the grant), under the second name of the tools, in the record, in the request asked again changed, and in the post edited once the request is withdrawn. The asker gives the reason only: the same call asked again while its request is open is not posted again however it is worded, and another call is never taken for it: asked of the human-owner while that request is open it is added to it, and the one post asks for both (AgentsHarnessPermissionJoinCheck holds that prompt).
## Offline: a Slack-shaped fake curl, first on PATH, answers every request.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigHarness in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh ; do break ; done
rigMember="magic-tester"

[ -f "$rigHarness" ] || { echo "⛔ ERROR: harness not found at the origin this workspace resolves: $rigHarness -- refusing to report a result" >&2 ; exit 1 ; }
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || { echo "⛔ ERROR: MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to send under -- refusing to report a result" >&2 ; exit 1 ; }

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionPostLeadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl" || { echo "⛔ ERROR: the fake curl fixture is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
chmod +x "$rigTmp/bin/curl"
export PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || { echo "⛔ ERROR: the fake curl is not first on PATH, so this check could issue real requests -- refusing to report a result" >&2 ; exit 1 ; }

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRecordFile(){
	local recordFile
	for recordFile in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
		[ ! -f "$recordFile" ] || { printf '%s' "$recordFile" ; return 0 ; }
	done
	printf '%s' "$rigScenarioDir/no-record"
}
rigRecordId(){
	local recordId
	recordId="$( rigRecordFile )" ; recordId="${recordId##*/}"
	printf '%s' "${recordId%.md}"
}
## The text a post, or an edit of one, carries: the JSON string of its body, as sent.
rigTextOf(){ ## body file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk '{ textAt = index( $0, "\"text\":\"" ) ; if ( ! textAt ) { next ; } restText = substr( $0, textAt + 8 ) ; endAt = 0 ; markList[1] = "\",\"thread_ts\":" ; markList[2] = "\",\"ts\":" ; markList[3] = "\",\"blocks\":" ; for ( markNo = 1 ; markNo <= 3 ; markNo++ ) { markAt = index( restText, markList[markNo] ) ; if ( markAt > 0 && ( endAt == 0 || markAt < endAt ) ) { endAt = markAt ; } ; } if ( endAt > 0 ) { print substr( restText, 1, endAt - 1 ) ; } exit ; }' "$1"
}
## The first line of a permission post, under its title: what the person is asked to allow.
rigLeadOf(){ ## body file
	local leadText
	leadText="$( rigTextOf "$1" )"
	case "$leadText" in
		*'# 🔐 Permission'*'\n\n'*) leadText="${leadText#*'# 🔐 Permission'}" ; leadText="${leadText#*'\n\n'}" ; printf '%s' "${leadText%%'\n'*}" ;;
		*) printf 'no-permission-title' ;;
	esac
}
## How many times a text stands in a post under its title, its author line left out.
rigUnderTitle(){ ## body file, text
	local underText
	underText="$( rigTextOf "$1" )"
	printf '%s\n' "${underText#*'# 🔐 Permission'}" | LC_ALL=C awk -v wantText="$2" '{ restText = $0 ; while ( ( findAt = index( restText, wantText ) ) > 0 ) { hitCount++ ; restText = substr( restText, findAt + length( wantText ) ) ; } ; } END { print hitCount + 0 ; }'
}
## What stands under `Why this task needs it`, up to the next heading.
rigWhyOf(){ ## body file
	local whyText
	whyText="$( rigTextOf "$1" )"
	case "$whyText" in
		*'**💡 Why this task needs it**\n'*) whyText="${whyText#*'**💡 Why this task needs it**\n'}" ; printf '%s' "${whyText%%'\n\n**'*}" ;;
		*) printf 'no-why-heading' ;;
	esac
}
## How many times a text stands in the text of a post.
rigTimesIn(){ ## body file, text
	rigTextOf "$1" | LC_ALL=C awk -v wantText="$2" '{ restText = $0 ; while ( ( findAt = index( restText, wantText ) ) > 0 ) { hitCount++ ; restText = substr( restText, findAt + length( wantText ) ) ; } ; } END { print hitCount + 0 ; }'
}

## The posts of a scenario that are permission requests, known by their title: a post is found by what it holds and never by its number, since a wait may post a reminder of its own between two requests.
rigPermissionPost(){ ## which one, counted from 1 -> its body file
	local postNo=1 postSeen=0
	while [ -f "$rigScenarioDir/post.$postNo" ] ; do
		case "$( rigTextOf "$rigScenarioDir/post.$postNo" )" in
			*'\n# 🔐 Permission'*) postSeen=$(( postSeen + 1 )) ; [ "$postSeen" != "$1" ] || { printf '%s' "$rigScenarioDir/post.$postNo" ; return 0 ; } ;;
		esac
		postNo=$(( postNo + 1 ))
	done
	printf '%s' "$rigScenarioDir/no-permission-post-$1"
}
rigPermissionPosts(){ ## -> how many there are
	local postsNo=1
	while [ -f "$( rigPermissionPost "$postsNo" )" ] ; do postsNo=$(( postsNo + 1 )) ; done
	printf '%s' "$(( postsNo - 1 ))"
}
## Whether any post of the scenario holds a text.
rigAnyPostHolds(){ ## text
	local anyNo=1
	while [ -f "$rigScenarioDir/post.$anyNo" ] ; do
		! LC_ALL=C grep -q -F -- "$1" "$rigScenarioDir/post.$anyNo" 2> /dev/null || { printf 'yes' ; return 0 ; }
		anyNo=$(( anyNo + 1 ))
	done
	printf 'no'
}

rigScenarioDir=""
rigScenarioName=""
rigStart(){ ## scenario directory name
	rigScenarioName="$1"
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/.local/agents" "$rigScenarioDir/ws/IN"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' \
		> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigScenarioDir/ws/.local/.agents/$rigMember.agent.env"
	export RIG_CURL_LOG="$rigScenarioDir/curl.log"
	: > "$RIG_CURL_LOG"
}
rigCall(){ ## guard seconds, tool, argument object -- returns 0, or 1 where the guard ended the run
	local callPid callLeft="$1" callKilled=0
	set -m
	( cd "$rigScenarioDir/ws" && printf '%s' "$3" | env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
		MDAT_SPAWN_SESSION_ID="rig-lead-$rigScenarioName" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT="$rigMember" MDAT_HARNESS_WAIT_TIMEOUT=1 \
		bash "$rigHarness" --intern-tool "$2" --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws/IN" ) > "$rigScenarioDir/out" 2> "$rigScenarioDir/err" &
	callPid=$!
	set +m
	while kill -0 "$callPid" 2> /dev/null && [ "$callLeft" -gt 0 ] ; do
		sleep 1 ; callLeft=$(( callLeft - 1 ))
	done
	if kill -0 "$callPid" 2> /dev/null ; then
		callKilled=1
		{ kill -TERM -- "-$callPid" ; sleep 1 ; kill -KILL -- "-$callPid" ; wait "$callPid" ; } 2> /dev/null
	fi
	wait "$callPid" 2> /dev/null || :
	return "$callKilled"
}

## The asker's words name a whole folder, and the refused call, which is all a grant is written for, is one file in it.
rigFile="/dev/null/rig-lead/folder/one-file.txt"
rigAsked="Allow Write on every file under the rig folder."
rigWhy="The task rewrites one page there."
rigLead="Allow **Write** on \`$rigFile\` for **$rigMember**? An allow grants exactly that, and nothing wider."

echo "-- the first line is made from the refused call, and the asker's words are the reason --"
rigStart owner
rigCall 120 Write "{\"path\":\"$rigFile\",\"content\":\"x\"}"
rigRefusalId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" )"
[ -n "$rigRefusalId" ] || { echo "⛔ ERROR: the rig produced no refusal to ask permission for -- refusing to report a result" >&2 ; exit 1 ; }
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","reactions":[{"name":"%s","count":2,"users":["URIGSELF1","URIGOWNER"]}]}],"has_more":false}\n' one > "$rigScenarioDir/replies.json"
rigCall 200 RequestPermission "{\"to\":\"human-owner\",\"question\":\"$rigAsked\",\"refusal_id\":\"$rigRefusalId\",\"reason\":\"$rigWhy\",\"task_ref\":\"dispatch-rig\"}" ; rigKilled=$?
[ -f "$rigScenarioDir/post.1" ] || { echo "⛔ ERROR: the permission was never posted, so there is no post to read: $( LC_ALL=C head -1 "$rigScenarioDir/out" ) -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "it ran to its answer"                          "$rigKilled:$( LC_ALL=C awk '/^VERDICT: / { print ; foundVerdict = 1 ; exit ; } END { if ( ! foundVerdict ) { print "no-verdict-line" ; } ; }' "$rigScenarioDir/out" )" "0:VERDICT: allow-once"
rigAssert "the first line under the title names the refused tool, its target and who it was refused for, and what an allow grants" "$( rigLeadOf "$rigScenarioDir/post.1" )" "$rigLead"
## Parenthesised patterns keep bash 3.2 from closing this substitution early.
rigAssert "the asker's question is not that line"         "$( case "$( rigLeadOf "$rigScenarioDir/post.1" )" in (*"every file under"*) printf asker ;; (*) printf tooling ;; esac )" tooling
rigAssert "the asker's words stand under Why this task needs it: the question, then the reason" "$( rigWhyOf "$rigScenarioDir/post.1" )" "$rigAsked\\n$rigWhy"
rigAssert "and nowhere else in the post: each stands once" "$( rigTimesIn "$rigScenarioDir/post.1" "$rigAsked" ):$( rigTimesIn "$rigScenarioDir/post.1" "$rigWhy" )" "1:1"
rigAssert "the reason follows the first line at once, and the refusal stands by its id on the last line of the post, where it interrupts nothing" \
	"$( LC_ALL=C grep -q -F -- "nothing wider.\\n\\n**💡 Why this task needs it**" "$rigScenarioDir/post.1" 2> /dev/null && printf yes || printf no ):$( rigTextOf "$rigScenarioDir/post.1" | LC_ALL=C awk '{ lineCount = split( $0, lineOf, /\\n/ ) ; print lineOf[lineCount] ; }' )" "yes:_Refusal:_ \`$rigRefusalId\`"
rigAssert "each fact is said once under the title: the target, the member, the refusal id, and no block repeats them; the tool once in the first line and once more in the line of the folder answer, which says what that answer grants" \
	"$( rigUnderTitle "$rigScenarioDir/post.1" '**Write**' ):$( rigUnderTitle "$rigScenarioDir/post.1" "$rigFile" ):$( rigUnderTitle "$rigScenarioDir/post.1" "$rigMember" ):$( rigUnderTitle "$rigScenarioDir/post.1" "$rigRefusalId" ):$( LC_ALL=C grep -q -F -- 'Refused call' "$rigScenarioDir/post.1" 2> /dev/null && printf yes || printf no ):$( LC_ALL=C grep -q -F -- 'refused for' "$rigScenarioDir/post.1" 2> /dev/null && printf yes || printf no )" "2:1:1:1:no:no"
rigAssert "the lines that say how to answer are as before" "$( LC_ALL=C grep -q -F -- 'click ❌ to deny, 1️⃣ to allow once, or 🔁 to allow for this session' "$rigScenarioDir/post.1" 2> /dev/null && printf yes || printf no )" yes
## What the click granted, as the tooling says it in the thread: the same tool, target and member.
rigAssert "what the click granted is what the first line asked: the confirmation names the same tool, target and member" \
	"$( rigAnyPostHolds "Granted: Write on $rigFile to $rigMember, for this one call." )" yes
rigAssert "the grant itself is written for that one refused call" "$( LC_ALL=C grep -c -x "GRANT: once $rigRefusalId" "$rigScenarioDir/out" )" 1
rigAssert "the record keeps the post as it was sent: the same first line" \
	"$( LC_ALL=C awk 'seenTitle && NF { print ; exit ; } /^# 🔐 Permission/ { seenTitle = 1 ; }' "$( rigRecordFile )" 2> /dev/null )" "$rigLead"

echo "-- the same under the second name of the tools --"
rigStart second-name
rigCall 120 Write "{\"path\":\"$rigFile\",\"content\":\"x\"}"
rigRefusalId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" )"
[ -n "$rigRefusalId" ] || { echo "⛔ ERROR: the rig produced no refusal to ask permission for -- refusing to report a result" >&2 ; exit 1 ; }
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"first","reactions":[{"name":"%s","count":2,"users":["URIGSELF1","URIGOWNER"]}]}],"has_more":false}\n' one > "$rigScenarioDir/replies.json"
rigCall 200 RequestPermission "{\"to\":\"human-owner\",\"question\":\"$rigAsked\",\"refusal_id\":\"$rigRefusalId\",\"reason\":\"$rigWhy\",\"task_ref\":\"dispatch-rig\"}"
rigAssert "its first line is made from the refused call too" "$( rigLeadOf "$rigScenarioDir/post.1" )" "$rigLead"
rigAssert "and the asker's words are the reason there too" "$( rigWhyOf "$rigScenarioDir/post.1" ):$( rigTimesIn "$rigScenarioDir/post.1" "$rigAsked" )" "$rigAsked\\n$rigWhy:1"
rigAssert "with the refusal by its id, and the target and the member said once" \
	"$( LC_ALL=C grep -q -F -- "_Refusal:_ \`$rigRefusalId\`" "$rigScenarioDir/post.1" 2> /dev/null && printf yes || printf no ):$( rigUnderTitle "$rigScenarioDir/post.1" "$rigFile" ):$( rigUnderTitle "$rigScenarioDir/post.1" "$rigMember" ):$( LC_ALL=C grep -q -F -- 'Refused call' "$rigScenarioDir/post.1" 2> /dev/null && printf yes || printf no )" "yes:1:1:no"

echo "-- a request asked again, changed: the same first line, the changed reason --"
rigStart revised
rigCall 120 Write "{\"path\":\"$rigFile\",\"content\":\"x\"}"
rigRefusalId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" )"
[ -n "$rigRefusalId" ] || { echo "⛔ ERROR: the rig produced no refusal to ask permission for -- refusing to report a result" >&2 ; exit 1 ; }
## Nobody answers: each asking call is stopped once its post is up and recorded.
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"first"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 RequestPermission "{\"to\":\"human-owner\",\"question\":\"$rigAsked\",\"refusal_id\":\"$rigRefusalId\",\"reason\":\"$rigWhy\",\"task_ref\":\"dispatch-rig\"}"
[ -f "$( rigRecordFile )" ] || { echo "⛔ ERROR: the permission that is to be asked again was never recorded: $( LC_ALL=C head -1 "$rigScenarioDir/out" ) -- refusing to report a result" >&2 ; exit 1 ; }
rigCall 30 RequestPermission "{\"pending_id\":\"$( rigRecordId )\",\"revise\":true,\"reason\":\"The task rewrites two pages there.\"}"
rigChanged="$( rigPermissionPost 2 )"
[ -f "$rigChanged" ] || { echo "⛔ ERROR: the changed request was never posted, so there is no post to read: $( LC_ALL=C head -1 "$rigScenarioDir/out" ) -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the request and the changed one are the two permission posts there are" "$( rigPermissionPosts )" 2
rigAssert "the changed request says it is updated, and leads with the same refused call" \
	"$( LC_ALL=C grep -q -F -- '# 🔐 Permission ✏️ updated' "$rigChanged" 2> /dev/null && printf yes || printf no ):$( rigLeadOf "$rigChanged" )" "yes:$rigLead"
rigAssert "its reason is the asker's question, then the changed reason" "$( rigWhyOf "$rigChanged" )" "$rigAsked\\nThe task rewrites two pages there."
rigAssert "and it says each fact once too: the target, the member, the refusal id" \
	"$( rigUnderTitle "$rigChanged" "$rigFile" ):$( rigUnderTitle "$rigChanged" "$rigMember" ):$( rigUnderTitle "$rigChanged" "$rigRefusalId" ):$( LC_ALL=C grep -q -F -- 'Refused call' "$rigChanged" 2> /dev/null && printf yes || printf no )" "1:1:1:no"

echo "-- the asker gives the reason only: no question of its own, and the same request known by its call --"
rigStart reason-only
rigCall 120 Write "{\"path\":\"$rigFile\",\"content\":\"x\"}"
rigRefusalId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" )"
[ -n "$rigRefusalId" ] || { echo "⛔ ERROR: the rig produced no refusal to ask permission for -- refusing to report a result" >&2 ; exit 1 ; }
## Nobody answers: an asking call that posts is stopped once its post is up and recorded.
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"first"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 RequestPermission "{\"to\":\"human-owner\",\"refusal_id\":\"$rigRefusalId\",\"reason\":\"$rigWhy\",\"task_ref\":\"dispatch-rig\"}"
[ -f "$rigScenarioDir/post.1" ] || { echo "⛔ ERROR: the request with no question was never posted: $( LC_ALL=C head -1 "$rigScenarioDir/out" ) -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "with no question it is posted, led by the refused call" "$( rigLeadOf "$rigScenarioDir/post.1" )" "$rigLead"
rigAssert "and its reason is the reason alone, with no empty line over it" "$( rigWhyOf "$rigScenarioDir/post.1" )" "$rigWhy"
rigAssert "control: that request is the one permission post so far" "$( rigPermissionPosts )" 1
rigCall 120 RequestPermission "{\"to\":\"human-owner\",\"question\":\"May the rig please have that one page?\",\"refusal_id\":\"$rigRefusalId\",\"reason\":\"Other words for the same call.\",\"task_ref\":\"dispatch-rig\"}" ; rigKilled=$?
rigAssert "the same refused call asked again in other words, while its request is open: not posted again" \
	"$rigKilled:$( LC_ALL=C head -1 "$rigScenarioDir/out" ):$( rigPermissionPosts ):$( rigAnyPostHolds 'May the rig please have that one page?' )" "0:ASK-RESULT: ALREADY-OPEN:1:no"
rigAssert "and it names the request that is open"         "$( LC_ALL=C grep -q -F -- "is already open as pending reply $( rigRecordId )" "$rigScenarioDir/out" 2> /dev/null && printf yes || printf no )" yes
rigCall 120 Write "{\"path\":\"$rigFile\",\"content\":\"x\"}"
rigAgainId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" )"
[ -n "$rigAgainId" ] && [ "$rigAgainId" != "$rigRefusalId" ] || { echo "⛔ ERROR: the same call refused again gave no refusal of its own -- refusing to report a result" >&2 ; exit 1 ; }
rigCall 120 RequestPermission "{\"to\":\"human-owner\",\"refusal_id\":\"$rigAgainId\",\"reason\":\"$rigWhy\",\"task_ref\":\"dispatch-rig\"}"
rigAssert "the same call refused again, a refusal of its own: still that one request, not posted again" \
	"$( LC_ALL=C head -1 "$rigScenarioDir/out" ):$( rigPermissionPosts )" "ASK-RESULT: ALREADY-OPEN:1"
rigAssert "and the open post is left as it was asked: the same call, however often it is asked, changes nothing" "$( [ -e "$rigScenarioDir/edited" ] && printf edited || printf untouched )" untouched
rigCall 120 Write "{\"path\":\"/dev/null/rig-lead/folder/another-file.txt\",\"content\":\"x\"}"
rigOtherId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" )"
[ -n "$rigOtherId" ] || { echo "⛔ ERROR: the rig produced no refusal for the other call -- refusing to report a result" >&2 ; exit 1 ; }
rigCall 30 RequestPermission "{\"to\":\"human-owner\",\"question\":\"May the rig please have that one page?\",\"refusal_id\":\"$rigOtherId\",\"reason\":\"Other words for the same call.\",\"task_ref\":\"dispatch-rig\"}"
## Asked of the human-owner while a request of the session is open, a further call makes no post of its own but is added to the open one: what shows that it is another request is that the open post now asks for both calls.
rigAssert "another refused call, in the very words of the request before it, is not that request: the open post is edited once, and asks for both calls" \
	"$( rigPermissionPosts ):$( LC_ALL=C grep -c . "$rigScenarioDir/edited" 2> /dev/null ):$( LC_ALL=C grep -q -F -- 'one-file.txt' "$rigScenarioDir/edit.1700000001.000101" 2> /dev/null && printf yes || printf no ):$( LC_ALL=C grep -q -F -- 'another-file.txt' "$rigScenarioDir/edit.1700000001.000101" 2> /dev/null && printf yes || printf no ):$( LC_ALL=C grep -q -F -- 'Other words for the same call.' "$rigScenarioDir/edit.1700000001.000101" 2> /dev/null && printf yes || printf no )" \
	"1:1:yes:yes:yes"
rigCall 120 AskQuestion "{\"to\":\"human-owner\",\"wait\":false}"
rigAssert "control: a question that is no permission still needs its question" "$( LC_ALL=C grep -q -F -- 'ERROR: AskQuestion: question is required and was empty' "$rigScenarioDir/out" 2> /dev/null && printf yes || printf no )" yes

echo "-- a request withdrawn: its post, edited, still leads with the refused call --"
rigStart withdrawn
rigCall 120 Write "{\"path\":\"$rigFile\",\"content\":\"x\"}"
rigRefusalId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" )"
[ -n "$rigRefusalId" ] || { echo "⛔ ERROR: the rig produced no refusal to ask permission for -- refusing to report a result" >&2 ; exit 1 ; }
## Nobody answers: the asking call is stopped once its post is up and recorded.
printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"first"}],"has_more":false}\n' > "$rigScenarioDir/replies.json"
rigCall 30 RequestPermission "{\"to\":\"human-owner\",\"question\":\"$rigAsked\",\"refusal_id\":\"$rigRefusalId\",\"reason\":\"$rigWhy\",\"task_ref\":\"dispatch-rig\"}"
[ -f "$( rigRecordFile )" ] || { echo "⛔ ERROR: the permission that is to be withdrawn was never recorded: $( LC_ALL=C head -1 "$rigScenarioDir/out" ) -- refusing to report a result" >&2 ; exit 1 ; }
rigCall 120 RequestPermission "{\"pending_id\":\"$( rigRecordId )\",\"withdraw\":\"the rig went on by itself\"}"
rigAssert "the post was edited"                           "$( LC_ALL=C head -1 "$rigScenarioDir/edited" 2> /dev/null )" "1700000001.000101"
rigAssert "to the same text, led by the refused call"     "$( rigLeadOf "$rigScenarioDir/edit.1700000001.000101" )" "$rigLead"
rigAssert "with the asker's words still the reason, and no How to answer" "$( rigWhyOf "$rigScenarioDir/edit.1700000001.000101" ):$( LC_ALL=C grep -q -F -- 'How to answer' "$rigScenarioDir/edit.1700000001.000101" 2> /dev/null && printf yes || printf no )" "$rigAsked\\n$rigWhy:no"
rigAssert "and the refusal by its id, each fact said once there too" \
	"$( LC_ALL=C grep -q -F -- "_Refusal:_ \`$rigRefusalId\`" "$rigScenarioDir/edit.1700000001.000101" 2> /dev/null && printf yes || printf no ):$( rigUnderTitle "$rigScenarioDir/edit.1700000001.000101" "$rigFile" ):$( rigUnderTitle "$rigScenarioDir/edit.1700000001.000101" "$rigRefusalId" ):$( LC_ALL=C grep -q -F -- 'Refused call' "$rigScenarioDir/edit.1700000001.000101" 2> /dev/null && printf yes || printf no )" "yes:1:1:no"

rigAssert "no request left this box"                    "$( LC_ALL=C awk '/^url:/ { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp"/*/curl.log )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION POST LEAD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a permission post can ask, in the asker's own words, for more than its answer grants" >&2
	echo "  fix:  repair the question and reason parts of sh-lib/templates/request-permission.post.format.md, or the filling of parts in AgentsAskPostFill.awk -- never the assertion" >&2
	exit 1
fi
printf 'PERMISSION_POST_LEAD: OK (%d assertions, offline)\n' "$rigPassCount"
