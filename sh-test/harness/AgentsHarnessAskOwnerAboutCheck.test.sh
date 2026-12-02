#!/usr/bin/env bash
## Behavioural check on what an ask says about itself, run through --intern-tool, the path the
## myx.distro MCP uses. Every ask has a cold reader: a person, or a member with none of the
## asking run's context. Covers: the About line every ask post opens with, to the human-owner
## and to a team member alike, filled by the tooling from the asking run's own records -- the
## plain title of the task it works on, and the system it concerns -- and left out whole where
## those records name neither; the plain-words refusal of a question carrying a file path, a
## file name with a line, a code token in backticks, an internal id or a bare uuid, for every
## ask kind and every addressee, with the same detail in the context accepted for a member; the
## same refusal of its options and context, a clock time anywhere and a context of more than 60
## words, for an ask of a person, with the detail sent to the item the post names; the refusal of
## options that answer two decisions at once, for every addressee; and the request an authority
## check posts, which says in words what it allows and about what.
## Offline: a Slack-shaped fake curl is first on PATH, and every scenario runs in its own
## workspace under this check's temp tree, in $MMDAPP/.local/temp.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigMember="magic-tester"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to send under"

mkdir -p "$MMDAPP/.local/temp" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessAskOwnerAboutCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigTempRemove "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the store-write fixture is missing from the package"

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
rigFirstLine(){
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk 'NR == 1 { firstLine = $0 ; } END { if ( NR == 0 ) { firstLine = "empty-output" ; } print firstLine ; }' "$1"
}
## What a post was sent with: its body text, one line per line.
rigPostedLines(){ ## post number
	[ -f "$rigScenarioDir/post.$1" ] || return 0
	LC_ALL=C awk '{
		at = index( $0, "\"text\":\"" ) ; if ( ! at ) { exit ; } ;
		rest = substr( $0, at + 8 ) ;
		end = 0 ;
		marks[1] = "\",\"thread_ts\":" ; marks[2] = "\",\"ts\":" ; marks[3] = "\",\"blocks\":" ;
		for ( markNo = 1 ; markNo <= 3 ; markNo++ ) { markAt = index( rest, marks[markNo] ) ; if ( markAt > 0 && ( end == 0 || markAt < end ) ) { end = markAt ; } ; }
		if ( end > 0 ) { rest = substr( rest, 1, end - 1 ) ; }
		gsub( /\\n/, "\n", rest ) ;
		print rest ;
	}' "$rigScenarioDir/post.$1" 2>/dev/null
}
## Where a post first carries a word, counting from 1, or 0 where it carries none.
rigLineOf(){ ## post number, word
	LC_ALL=C awk -v wantWord="$2" 'index( $0, wantWord ) { print NR ; found = 1 ; exit ; } END { if ( ! found ) { print 0 ; } ; }' <<< "$( rigPostedLines "$1" )"
}
## How many lines of a post carry a word.
rigTimes(){ ## post number, word
	LC_ALL=C awk -v wantWord="$2" 'index( $0, wantWord ) { hitCount++ ; } END { print hitCount + 0 ; }' <<< "$( rigPostedLines "$1" )"
}
rigPosts(){ ## method
	[ -f "$rigScenarioDir/calls" ] || { printf '0' ; return 0 ; }
	LC_ALL=C awk -v wantMethod="$1" '$1 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$rigScenarioDir/calls" 2>/dev/null || printf 'no-such-log'
}
rigVerdictLine(){
	LC_ALL=C awk '/^VERDICT: / { print ; found = 1 ; exit ; } END { if ( ! found ) { print "no-verdict-line" ; } ; }' "$rigScenarioDir/out"
}
## The first correction the call printed, or `none`.
rigCorrectionLine(){
	LC_ALL=C awk '/^CORRECTION: / { print ; found = 1 ; exit ; } END { if ( ! found ) { print "none" ; } ; }' "$rigScenarioDir/out"
}
## The word the first correction names: its first double-quoted text, or `none`.
rigCorrectionWord(){
	LC_ALL=C awk '/^CORRECTION: / { sub( /^[^"]*"/, "" ) ; sub( /".*$/, "" ) ; print ; found = 1 ; exit ; } END { if ( ! found ) { print "none" ; } ; }' "$rigScenarioDir/out"
}
## Whether the first correction carries a text, as yes or no.
rigCorrectionHas(){ ## text
	if rigCorrectionLine | LC_ALL=C grep -q -F -- "$1" ; then printf 'yes' ; else printf 'no' ; fi
}
## A text of that many words in sentences of ten, none of them a shape the check refuses, and
## none a fault of the plain-language floor, which measures the post as well. A remainder of
## fewer than five words joins the last sentence.
rigWords(){ ## how many
	LC_ALL=C awk -v wantCount="$1" '
		BEGIN {
			wordTotal = split( "the report job reads the old sync and then stops", wordList, " " ) ;
			for ( wordNo = 1 ; wordNo <= wantCount ; wordNo++ ) {
				printf "%s%s", ( wordNo > 1 ? " " : "" ), wordList[ ( wordNo - 1 ) % wordTotal + 1 ] ;
				if ( wordNo == wantCount || ( wordNo % 10 == 0 && wantCount - wordNo >= 5 ) ) { printf "." ; }
			}
		}
	'
}
## The shape the refusal names, as the check reads it out of the line: `<a shape>` or `none`.
rigRefusalShape(){ ## the call's output file
	LC_ALL=C awk '
		/^CORRECTION: / {
			said = $0 ;
			sub( /^.* carries /, "", said ) ;
			sub( /, which .*/, "", said ) ;
			sub( / \(.*/, "", said ) ;
			print said ; found = 1 ; exit ;
		}
		END { if ( ! found ) { print "none" ; } ; }
	' "$1"
}

rigScenarioDir=""
rigScenarioName=""
rigSession=""
rigKilled=""
rigStart(){ ## scenario directory name, the run id the ask is made as
	rigScenarioName="$1"
	rigScenarioDir="$rigTmp/$1"
	rigSession="$2"
	rigKilled="no"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/.local/agents" "$rigScenarioDir/ws/IN" "$rigScenarioDir/data"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' \
		> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigScenarioDir/ws/.local/.agents/$rigMember.agent.env"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
	rigWs="$rigScenarioDir/ws" ; rigData="$rigScenarioDir/data" ; rigAs="$rigMember"
}
## One thread as conversations.replies returns it: its first message with what the scenario
## puts on it, then the later messages.
rigThread(){ ## first message ts suffix, its extra fields (may be empty), later messages (may be empty)
	printf '{"ok":true,"messages":[{"ts":"1700000001.%s","user":"URIGSELF1","text":"first"%s}%s],"has_more":false}\n' \
		"$1" "$2" "$3" > "$rigScenarioDir/replies.json"
}
rigOwnerClick(){ ## option name the owner clicked
	printf ',"reactions":[{"name":"%s","count":2,"users":["URIGSELF1","URIGOWNER"]}]' "$1"
}

## The run's own records: the task it works on, and the workspace it executes in. Written by
## the stores' own writers, never by hand.
rigAskTask="task-20300101T0000Z-retire-the-old-sync"
rigAskTitle="Task: retire the old sync from the reporting job"
rigAskSystem="ws-rig-farm"
rigAskRunRecords(){
	rigOwnerBoardWrite running "$rigAskTask.md" -- '---\ntype: task\nowner: %s\n---\n\n# %s\n\nThe reporting job stops at the old sync.\n' "$rigMember" "$rigAskTitle" \
		|| rigRefuse "the board item of the run's task could not be written"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: %s\nspawned-by: %s\nexecuting-workspace: %s\nsession-comment: the rig ask\n---\n' \
		"$rigSession" "$rigSession" "$rigMember" "$rigAskTask" "$rigAskSystem" | rigOwnerSpawnPut "$rigSession" \
		|| rigRefuse "the run's own record could not be written"
}

## One served call of a tool. A question nobody answers is re-waited without end by design, so
## the guard is the scenario's: a killed run is reported as such, never as a result.
rigCall(){ ## guard seconds, tool, argument object
	local callPid callLeft
	rigKilled="no"
	set -m
	( cd "$rigScenarioDir/ws" && printf '%s' "$3" | env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_THREAD \
		MDAT_DATA_ROOT="$rigScenarioDir/data" MDAT_SPAWN_SESSION_ID="$rigSession" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT="$rigMember" \
		MDAT_HARNESS_WAIT_TIMEOUT=1 MDAT_SLACK_READ_BOUND_SECONDS=60 \
		bash "$rigHarness" --intern-tool "$2" --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws/IN" ) > "$rigScenarioDir/out" 2> "$rigScenarioDir/err" &
	callPid=$!
	set +m
	callLeft="$1"
	while kill -0 "$callPid" 2>/dev/null && [ "$callLeft" -gt 0 ] ; do
		sleep 1
		callLeft=$(( callLeft - 1 ))
	done
	if kill -0 "$callPid" 2>/dev/null ; then
		rigKilled="yes"
		{ kill -TERM -- "-$callPid" ; sleep 1 ; kill -KILL -- "$callPid" ; wait "$callPid" ; } 2>/dev/null
	fi
	wait "$callPid" 2>/dev/null || :
}

rigDecisionOptions='"options":"alpha -- the unit checks\nbeta -- the lint"'

## The plain-words renderer of the tree under test, where it has one: on a tree without it the act
## is passed as it stands, which is what the authority scenario's assertions then measure.
. "$rigHere/questions/AgentsTools.AskAbout.include" || true
rigPlainWords(){ ## value
	if type AgentsToolsAskWordsPlain > /dev/null 2>&1 ; then AgentsToolsAskWordsPlain "$1" ; else printf '%s' "$1" ; fi
}

echo "-- a decision to the human-owner from a run working a task: its post says what it is about --"
rigStart decision-about about-run
rigAskRunRecords
rigThread 000101 "$( rigOwnerClick one )" ""
rigCall 180 EscalateDecision "{\"to\":\"human-owner\",\"level\":\"scope\",\"question\":\"Which check should run first?\",$rigDecisionOptions}"
rigAssert "the post carries the task's title once, above the question" \
	"$( rigTimes 1 "$rigAskTitle" ):$( [ "$( rigLineOf 1 "$rigAskTitle" )" -gt 0 ] && [ "$( rigLineOf 1 "$rigAskTitle" )" -lt "$( rigLineOf 1 'Which check should run first?' )" ] && echo above || echo not-above )" \
	"1:above"
rigAssert "and the system it concerns, on the same line as the title" \
	"$( rigLineOf 1 "$rigAskSystem" ):$( rigLineOf 1 "$rigAskTitle" )" \
	"$( rigLineOf 1 "$rigAskTitle" ):$( rigLineOf 1 "$rigAskTitle" )"
rigAssert "the system is printed once" "$( rigTimes 1 "$rigAskSystem" )" "1"
rigAssert "two posts made -- the question, then its confirmation -- and the owner's click is the answer" \
	"$( rigPosts chat.postMessage ):$rigKilled:$( rigVerdictLine )" "2:no:VERDICT: alpha"

echo "-- a run whose records name no task: the About line is left out whole, and the ask still goes --"
rigStart decision-no-records about-none
rigThread 000101 "$( rigOwnerClick two )" ""
rigCall 180 EscalateDecision "{\"to\":\"human-owner\",\"level\":\"scope\",\"question\":\"Which check should run first?\",$rigDecisionOptions}"
rigAssert "no title and no system, so the About group holds the level line alone, and the question goes: two posts, its confirmation after it" \
	"$( rigTimes 1 "$rigAskTitle" ):$( rigTimes 1 "$rigAskSystem" ):$( rigTimes 1 'About' ):$( rigTimes 1 'Level:' ):$( rigPosts chat.postMessage )" "0:0:1:1:2"
rigAssert "the answer still reads: the second option" "$rigKilled:$( rigVerdictLine )" "no:VERDICT: beta"

echo "-- the same About line on an ask to a team member, who is a cold reader too --"
rigStart member-about about-member
rigAskRunRecords
rigCall 180 AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"Which check should run first?","wait":false}'
rigAssert "a question to a member carries the title and the system once each" \
	"$( rigPosts chat.postMessage ):$( rigTimes 1 "$rigAskTitle" ):$( rigTimes 1 "$rigAskSystem" )" "1:1:1"

echo "-- a path is refused for every ask kind and every addressee, and accepted in the context --"
rigStart kind-decision-path about-kind-decision
rigAskRunRecords
rigCall 40 EscalateDecision '{"to":"human-owner","level":"scope","question":"Which of these two should I keep, /Volumes/rig/skin/a or b?","options":"keep -- the first\nother -- the second"}'
rigAssert "a decision to the human-owner: refused, naming the path, and nothing posted" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigPosts chat.postMessage )" "a file path:0"

rigStart kind-question-path about-kind-question
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"human-owner","level":"scope","question":"Which of the two files under /Volumes/rig/skin/ should go?","select":"yes-no"}'
rigAssert "a question to the human-owner: refused too" "$( rigRefusalShape "$rigScenarioDir/out" )" "a file path"

rigStart kind-readback-path about-kind-readback
rigAskRunRecords
rigCall 40 ConfirmReadback '{"to":"human-owner","level":"scope","question":"Is /Volumes/rig/skin/a the right file?","understood":"The rig keeps it.","source":"The message of today.","will_do":"Keep it."}'
rigAssert "a readback: refused too" "$( rigRefusalShape "$rigScenarioDir/out" )" "a file path"

rigStart kind-permission-path about-kind-permission
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"May I write /Volumes/rig/skin/a now?","wait":false}'
rigAssert "a question to a member: refused too, since a member is a cold reader" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigPosts chat.postMessage )" "a file path:0"

rigStart context-path about-context
rigAskRunRecords
rigCall 180 AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"Which of these two should I keep?","context":"They are the two folders /Volumes/rig/skin/a and /Volumes/rig/skin/b.","wait":false}'
rigAssert "the same path in the context of an ask to a member is accepted: the About line on the post, the path once" \
	"$rigKilled:$( rigPosts chat.postMessage ):$( rigTimes 1 "$rigAskTitle" ):$( rigTimes 1 '/Volumes/rig/skin/a' )" "no:1:1:1"

echo "-- a file name with a line, a code token, an internal id and a bare uuid are refused by name --"
rigStart shape-line about-line
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"human-owner","level":"scope","question":"Is FORK.md:53 the line that changed?","select":"yes-no"}'
rigAssert "a file name and line" "$( rigRefusalShape "$rigScenarioDir/out" )" "a file name and line"

rigStart shape-backticks about-backticks
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"human-owner","level":"scope","question":"Which of `alpha` and `beta` should I run?","select":"yes-no"}'
rigAssert "a code token between backticks" "$( rigRefusalShape "$rigScenarioDir/out" )" "a code token between backticks"

rigStart shape-id about-id
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"human-owner","level":"scope","question":"Should refusal-f76d9a57 be lifted now?","select":"yes-no"}'
rigAssert "an internal id" "$( rigRefusalShape "$rigScenarioDir/out" )" "an internal id"

rigStart shape-uuid about-uuid
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"human-owner","level":"scope","question":"Is 5f1007f3-4d21-4c0e-9a77-8c1f2b3d4e5f still waiting?","select":"yes-no"}'
rigAssert "a bare uuid" "$( rigRefusalShape "$rigScenarioDir/out" )" "an internal id"

rigStart shape-hex about-hex
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"human-owner","level":"scope","question":"May I answer question 7e6ebbc0 with yes?","select":"yes-no"}'
rigAssert "a bare hex id, as a permission request showed it" "$( rigRefusalShape "$rigScenarioDir/out" )" "an internal id"

echo "-- a plain question still goes, which is the control on the refusal --"
rigStart plain-question about-plain
rigAskRunRecords
rigCall 180 AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"Should cafe food stay cheap?","wait":false}'
rigAssert "a plain question, with no shape in it, is posted with no correction" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigPosts chat.postMessage )" "none:1"

echo "-- an ask of a person: its options and its context are said in plain words too, and the detail goes on the item --"
rigItemPlace="on the item \"$rigAskTitle\""
rigStart owner-option-id about-owner-option-id
rigAskRunRecords
rigCall 40 EscalateDecision '{"to":"human-owner","level":"scope","question":"Which of these two should I keep?","options":"keep -- the first\nlift -- lift refusal-f76d9a57 first"}'
rigAssert "an option with an internal id, to the human-owner: refused, naming the id, and nothing posted" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionWord ):$( rigPosts chat.postMessage )" "an internal id:refusal-f76d9a57:0"
rigAssert "it says the id goes on the item, by its title, never in the context, and that nothing was sent" \
	"$( rigCorrectionHas "put the id $rigItemPlace" ):$( rigCorrectionHas 'in the context' ):$( rigCorrectionHas 'Nothing was sent.' )" "yes:no:yes"

rigStart member-option-id about-member-option-id
rigAskRunRecords
rigCall 180 AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"Which of these two should I keep?","select":"one","options":"keep -- the first\nlift -- lift refusal-f76d9a57 first","wait":false}'
rigAssert "the same ask to a member is sent as before, with no correction" "$( rigCorrectionLine ):$( rigPosts chat.postMessage )" "none:1"

rigOwnerContext(){ ## scenario name, context text
	rigStart "$1" "about-$1"
	rigAskRunRecords
	rigCall 40 AskQuestion "{\"to\":\"human-owner\",\"level\":\"scope\",\"question\":\"Should it go ahead?\",\"select\":\"yes-no\",\"context\":\"$2\",\"wait\":false}"
}
rigOwnerContext context-owner-path 'The folder is /Volumes/rig/skin/a today.'
rigAssert "a file path in the context, to the human-owner: refused, naming it, nothing posted" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionWord ):$( rigPosts chat.postMessage )" "a file path:/Volumes/rig/skin/a:0"
rigAssert "it says the path goes on the item, never in the context" \
	"$( rigCorrectionHas "put the path $rigItemPlace" ):$( rigCorrectionHas 'in the context' )" "yes:no"
rigOwnerContext context-owner-line 'The change is at FORK.md:53 today.'
rigAssert "a file name with a line in the context: refused, naming it" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionWord ):$( rigCorrectionHas "put the file and line $rigItemPlace" )" "a file name and line:FORK.md:53:yes"
rigOwnerContext context-owner-ticks 'The command is `alpha` today.'
rigAssert "a code token in backticks in the context: refused" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionHas "put the code $rigItemPlace" )" "a code token between backticks:yes"
rigOwnerContext context-owner-id 'The refusal refusal-f76d9a57 is open.'
rigAssert "an internal id in the context: refused, naming it" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionWord ):$( rigCorrectionHas "put the id $rigItemPlace" )" "an internal id:refusal-f76d9a57:yes"
rigOwnerContext context-owner-uuid 'The run 5f1007f3-4d21-4c0e-9a77-8c1f2b3d4e5f is still open.'
rigAssert "a bare uuid in the context: refused, naming it" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionWord )" "an internal id:5f1007f3-4d21-4c0e-9a77-8c1f2b3d4e5f"
rigOwnerContext context-owner-clock 'It stopped at 11:53 UTC today.'
rigAssert "a clock time with a zone after it in the context: refused, naming the time, nothing posted" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionWord ):$( rigPosts chat.postMessage )" "a clock time:11:53:0"
rigAssert "it says the time goes on the item, never in the context, and that nothing was sent" \
	"$( rigCorrectionHas "put the time $rigItemPlace" ):$( rigCorrectionHas 'in the context' ):$( rigCorrectionHas 'Nothing was sent.' )" "yes:no:yes"
rigOwnerContext context-owner-clock-bare 'It stopped at 09:05 today.'
rigAssert "a clock time with no zone: refused too" "$( rigCorrectionWord )" "09:05"

rigStart clock-owner-question about-clock-owner-question
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"human-owner","level":"scope","question":"Did it stop at 09:05?","select":"yes-no","wait":false}'
rigAssert "a clock time in the question, to the human-owner: refused, naming it" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionWord ):$( rigPosts chat.postMessage )" "a clock time:09:05:0"
rigStart clock-owner-option about-clock-owner-option
rigAskRunRecords
rigCall 40 EscalateDecision '{"to":"human-owner","level":"scope","question":"When should it run?","options":"later -- at 14:30Z\nnow -- right away"}'
rigAssert "a clock time in an option, to the human-owner: refused, naming it" \
	"$( rigRefusalShape "$rigScenarioDir/out" ):$( rigCorrectionWord ):$( rigPosts chat.postMessage )" "a clock time:14:30Z:0"
rigStart clock-member about-clock-member
rigAskRunRecords
rigCall 180 AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"Did it stop at 09:05?","context":"It stopped at 11:53 UTC.","wait":false}'
rigAssert "a clock time in an ask to a member is sent as before" "$( rigCorrectionLine ):$( rigPosts chat.postMessage )" "none:1"

rigStart order-option-first about-order-option-first
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"human-owner","level":"scope","question":"Which one should I keep?","select":"one","options":"keep -- /Volumes/rig/skin/a\nlift -- the second","context":"The folder is /Volumes/rig/skin/b today.","wait":false}'
rigAssert "the options are read before the context: the first offending word is the option's" "$( rigCorrectionWord )" "/Volumes/rig/skin/a"

echo "-- the context of an ask of a person holds at most 60 words --"
rigOwnerContext context-owner-words-61 "$( rigWords 61 )"
rigAssert "61 words, to the human-owner: refused, saying how many, nothing posted" \
	"$( rigCorrectionHas 'holds 61 words' ):$( rigCorrectionHas 'the 60 a person reads' ):$( rigPosts chat.postMessage )" "yes:yes:0"
rigAssert "it says the evidence goes on the item, never in the context, and that nothing was sent" \
	"$( rigCorrectionHas "put the evidence $rigItemPlace" ):$( rigCorrectionHas 'in the context' ):$( rigCorrectionHas 'Nothing was sent.' )" "yes:no:yes"
rigOwnerContext context-owner-words-60 "$( rigWords 60 )"
rigAssert "60 words: sent, with no correction" "$( rigCorrectionLine ):$( rigPosts chat.postMessage )" "none:1"
rigStart context-member-words-61 about-context-member-words-61
rigAskRunRecords
rigCall 180 AskQuestion "{\"to\":\"magic-team\",\"address_to\":\"magic-tester\",\"question\":\"Should it go ahead?\",\"context\":\"$( rigWords 61 )\",\"wait\":false}"
rigAssert "61 words, to a member: sent as before" "$( rigCorrectionLine ):$( rigPosts chat.postMessage )" "none:1"

echo "-- options that answer two decisions at once are refused, whoever is asked --"
rigStart both-owner about-both-owner
rigAskRunRecords
rigCall 40 EscalateDecision '{"to":"human-owner","level":"scope","question":"Which of these should I keep?","options":"both -- keep the two\nfirst -- the first only"}'
rigAssert "an option that begins both, to the human-owner: refused as two decisions, naming the word, nothing posted" \
	"$( rigCorrectionWord ):$( rigCorrectionHas 'this ask holds two decisions' ):$( rigPosts chat.postMessage )" "both:yes:0"
rigAssert "it says to ask each alone, and to check each against the records, the routine and the member whose grants cover it" \
	"$( rigCorrectionHas 'Ask each alone, and before asking check each against the records, the routine that owns the work and the member whose grants cover it.' ):$( rigCorrectionHas 'Nothing was sent.' )" "yes:yes"
rigStart neither-owner about-neither-owner
rigAskRunRecords
rigCall 40 EscalateDecision '{"to":"human-owner","level":"scope","question":"Which of these should I keep?","options":"1) first -- the first only\n2) NEITHER -- keep none"}'
rigAssert "a numbered option that begins NEITHER, in capitals: refused, naming the word" "$( rigCorrectionWord ):$( rigPosts chat.postMessage )" "NEITHER:0"
rigStart both-member about-both-member
rigAskRunRecords
rigCall 40 AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"Which of these should I keep?","select":"one","options":"- Both, the two\n- first -- the first only","wait":false}'
rigAssert "a bulleted option that begins Both, to a team member: refused too, nothing posted" \
	"$( rigCorrectionWord ):$( rigCorrectionHas 'this ask holds two decisions' ):$( rigPosts chat.postMessage )" "Both:yes:0"
rigStart both-order about-both-order
rigAskRunRecords
rigCall 40 EscalateDecision '{"to":"human-owner","level":"scope","question":"Which of the two files under /Volumes/rig/skin/ should go?","options":"both -- the two\nfirst -- the first only"}'
rigAssert "two decisions are checked before the question: the question's path is not the correction" "$( rigCorrectionHas 'this ask holds two decisions' ):$( rigCorrectionHas 'a file path' )" "yes:no"
rigStart both-middle-owner about-both-middle-owner
rigAskRunRecords
rigCall 180 AskQuestion '{"to":"human-owner","level":"scope","question":"Which of these should I keep?","select":"one","options":"keep -- both files stay\nlift -- the second only","wait":false}'
rigAssert "an option that has the word both in its middle: sent to the human-owner" "$( rigCorrectionLine ):$( rigPosts chat.postMessage )" "none:1"
rigStart both-middle-member about-both-middle-member
rigAskRunRecords
rigCall 180 AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"Which of these should I keep?","select":"one","options":"keep -- both files stay\nlift -- the second only","wait":false}'
rigAssert "and to a team member" "$( rigCorrectionLine ):$( rigPosts chat.postMessage )" "none:1"

echo "-- a well-formed ask of a person goes, and its post is the one it always was --"
rigStart control-owner about-control-owner
rigAskRunRecords
rigThread 000101 "$( rigOwnerClick one )" ""
rigCall 180 EscalateDecision '{"to":"human-owner","level":"scope","question":"Which check should run first?","context":"The two checks both take about a minute.","options":"alpha -- the unit checks\nbeta -- the lint"}'
rigAssert "two posts and the owner's click is the answer" "$( rigPosts chat.postMessage ):$rigKilled:$( rigCorrectionLine ):$( rigVerdictLine )" "2:no:none:VERDICT: alpha"
rigAssert "the first post is the text it was, with the level line added under the About line" "$( rigPostedLines 1 | LC_ALL=C cksum )" "1480642601 586"

echo "-- a permission ask to a person names the place it asks for, and its reason is read as any context is --"
## The check itself, called as the harness calls it, with the tool name, whether a person is asked, the item title, the
## question, the options, the context and the kind. The set's own entries are fields of the post and are not read.
rigPermQuestion='May the rig write the skin folder /Volumes/rig/skin/a?'
rigPermReason='The rig builds the skin in the folder /Volumes/rig/skin and needs it to finish the work.'
rigAssert "to a person: the place in the question and in the reason is not refused" \
	"$( AgentsToolsAskFieldsCheck RequestPermission yes "$rigAskTitle" "$rigPermQuestion" "" "$rigPermReason" permission ):rc=$?" ":rc=0"
rigAssert "the same words of another kind to a person are refused, naming the path" \
	"$( AgentsToolsAskFieldsCheck AskQuestion yes "$rigAskTitle" "$rigPermQuestion" "" "$rigPermReason" question | LC_ALL=C awk '{ sub( /^[^"]*"/, "" ) ; sub( /".*$/, "" ) ; print ; exit ; }' )" "/Volumes/rig/skin/a?"
rigAssert "to a person, a permission reason still holds no internal id, which stays on the item" \
	"$( AgentsToolsAskFieldsCheck RequestPermission yes "$rigAskTitle" "May the rig write it?" "" "The refusal refusal-f76d9a57 is open." permission | LC_ALL=C grep -c -F "an internal id (\"refusal-f76d9a57\")" ):$( AgentsToolsAskFieldsCheck RequestPermission yes "$rigAskTitle" "May the rig write it?" "" "It stopped at 11:53." permission | LC_ALL=C grep -c -F 'a clock time ("11:53")' )" "1:1"
rigAssert "to a person, a permission reason holds at most 60 words" \
	"$( AgentsToolsAskFieldsCheck RequestPermission yes "$rigAskTitle" "May the rig write it?" "" "$( rigWords 61 )" permission | LC_ALL=C grep -c -F 'holds 61 words' )" "1"
rigAssert "to a member, a permission question naming the path is refused as before, in the context" \
	"$( AgentsToolsAskFieldsCheck RequestPermission '' '' "$rigPermQuestion" "" "$rigPermReason" permission | LC_ALL=C grep -c -F 'put the path in the context. Nothing was sent.' )" "1"

echo "-- the request an authority check posts says in words what it allows, and about what --"
rigStart authority-words about-authority
rigAskRunRecords
rigAuthorityPost="$(
	ASKP_F_refused_tool="$( rigPlainWords 'answer question 7e6ebbc0 with yes' )" ASKP_F_refused_for=magic-coordinator \
	ASKP_F_refusal_id=refusal-rig ASKP_F_reason='the manager does not hold that authority' ASKP_F_task='magic-coordinator ran an operation that needs that authority.' \
	ASKP_F_about="$rigAskTitle -- $rigAskSystem" ASKP_F_allowed_words="$( rigPlainWords 'answer question 7e6ebbc0 with yes' )" \
	ASKP_WANT=post ASKP_FORM=grant LC_ALL=C awk -f "$rigHere/comms/AgentsToolingTemplateFill.awk" -f "$rigHere/questions/AgentsAskPostFill.awk" "$rigHere/templates/request-permission.post.format.md"
)"
rigAssert "its first line says the act without the id, and the line under it does too" \
	"$( printf '%s\n' "$rigAuthorityPost" | LC_ALL=C grep -c 'Allow \*\*answer question that one with yes\*\*' ):$( printf '%s\n' "$rigAuthorityPost" | LC_ALL=C grep -c 'This allows: answer question that one with yes.' )" "1:1"
rigAssert "and it carries the About line, so a cold reader knows what it is about" \
	"$( printf '%s\n' "$rigAuthorityPost" | LC_ALL=C grep -c -F "$rigAskTitle" )" "1"

echo "-- an ask to the human-owner names its level, from the closed list, or it is refused before anything is posted --"
## A header field of the scenario's pending record, open or closed, or `none`.
rigPendingField(){ ## field
	local fieldFile
	for fieldFile in "$rigScenarioDir"/ws/.local/agents/pending/*.md "$rigScenarioDir"/ws/.local/agents/pending/closed/*.md ; do
		[ -f "$fieldFile" ] || continue
		LC_ALL=C awk -v wantField="$1" 'index( $0, wantField ": " ) == 1 { print substr( $0, length( wantField ) + 3 ) ; found = 1 ; exit ; } END { if ( ! found ) { print "none" ; } ; }' "$fieldFile"
		return 0
	done
	printf 'none'
}
rigLevelShown(){ ## level -- the line the owner reads
	case "$1" in
		irreversible) printf 'Level: irreversible -- an act that cannot be undone, or that reaches a production system, other people or a paid service.' ;;
		commitment) printf 'Level: commitment -- the team takes on or drops a piece of work, a client request or a deadline.' ;;
		money) printf 'Level: money -- a cost, a purchase or a paid resource.' ;;
		scope) printf 'Level: scope -- the scope, the plan or the goal of approved work changes.' ;;
		priority) printf 'Level: priority -- one goal goes before another.' ;;
		ruling) printf 'Level: ruling -- a rule or an earlier ruling of yours changes, or two of them conflict.' ;;
		access) printf 'Level: access -- who may reach what.' ;;
	esac
}
rigLevelRefusal(){ ## tool, what the ask named
	printf 'CORRECTION: %s: an ask to the human-owner names its level, and this one names %s. His levels are irreversible, commitment, money, scope, priority, ruling and access. A design choice goes to magic-architect. A choice inside the code or domain of one member goes to that member. The go of a backlog item belongs to magic-team.grooming.routine. A review, a stalled task and the next step of approved work are your own. A matter a rule or a record settles is acted on, never asked. Nothing was sent.' "$1" "$2"
}
rigLevelAsk(){ ## scenario, tool, argument object -- one ask, made in a run that records its task
	rigStart "$1" "level-$1"
	rigAskRunRecords
	rigCall 40 "$2" "$3"
}
rigQuestionNoLevel='"question":"Should cafe food stay cheap?","select":"yes-no","wait":false'
rigLevelAsk level-none-question AskQuestion "{\"to\":\"human-owner\",$rigQuestionNoLevel}"
rigAssert "a question to the human-owner with no level: refused with the whole correction, and nothing posted" \
	"$( [ "$( rigCorrectionLine )" = "$( rigLevelRefusal AskQuestion 'none' )" ] && echo same || rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigPendingField kind )" "same:0:none"
rigLevelAsk level-none-decision EscalateDecision "{\"to\":\"human-owner\",\"question\":\"Which check should run first?\",$rigDecisionOptions}"
rigAssert "a decision to the human-owner with no level: refused the same way, and nothing posted" \
	"$( [ "$( rigCorrectionLine )" = "$( rigLevelRefusal EscalateDecision 'none' )" ] && echo same || rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigPendingField kind )" "same:0:none"
rigLevelAsk level-none-readback ConfirmReadback '{"to":"human-owner","question":"Is this the plan?","understood":"The rig keeps it.","source":"The message of today.","will_do":"Keep it."}'
rigAssert "a readback to the human-owner with no level: refused the same way, and nothing posted" \
	"$( [ "$( rigCorrectionLine )" = "$( rigLevelRefusal ConfirmReadback 'none' )" ] && echo same || rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigPendingField kind )" "same:0:none"
rigLevelAsk level-none-default AskQuestion "{\"to\":\"magic-team\",\"address_to\":\"human-owner\",$rigQuestionNoLevel}"
rigAssert "an ask to the team addressed to him by address_to is his too: refused, nothing posted" \
	"$( rigCorrectionHas 'names its level, and this one names none.' ):$( rigPosts chat.postMessage )" "yes:0"
rigLevelAsk level-none-empty AskQuestion "{\"to\":\"human-owner\",\"level\":\"\",$rigQuestionNoLevel}"
rigAssert "an empty level names none" "$( rigCorrectionHas 'and this one names none.' ):$( rigPosts chat.postMessage )" "yes:0"

rigLevelAsk level-word-outside AskQuestion "{\"to\":\"human-owner\",\"level\":\"urgent\",$rigQuestionNoLevel}"
rigAssert "a word outside the list: refused with the whole correction, naming the word, and nothing posted" \
	"$( [ "$( rigCorrectionLine )" = "$( rigLevelRefusal AskQuestion '"urgent", which is none of them' )" ] && echo same || rigCorrectionLine ):$( rigPosts chat.postMessage )" "same:0"
rigLevelAsk level-word-case AskQuestion "{\"to\":\"human-owner\",\"level\":\"Scope\",$rigQuestionNoLevel}"
rigAssert "the list is exact: a word in another letter case is outside it" "$( rigCorrectionHas '"Scope", which is none of them' ):$( rigPosts chat.postMessage )" "yes:0"

for rigLevelWord in irreversible commitment money scope priority ruling access ; do
	rigLevelAsk "level-word-$rigLevelWord" AskQuestion "{\"to\":\"human-owner\",\"level\":\"$rigLevelWord\",$rigQuestionNoLevel}"
	rigAssert "level $rigLevelWord: posted with no correction, its line once on the post, and the pending record holds it" \
		"$( rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigTimes 1 "$( rigLevelShown "$rigLevelWord" )" ):$( rigPendingField level )" "none:1:1:$rigLevelWord"
done
rigAssert "the level line stands in the About group, under the title and the system" \
	"$( [ "$( rigLineOf 1 'Level: access' )" -gt "$( rigLineOf 1 "$rigAskTitle" )" ] && [ "$( rigLineOf 1 "$rigAskTitle" )" -gt "$( rigLineOf 1 'About' )" ] && echo under || echo not-under ):$( rigLineOf 1 'Level: access' )" "under:$(( $( rigLineOf 1 "$rigAskTitle" ) + 1 ))"

rigStart level-decision-scope level-decision-scope
rigAskRunRecords
rigThread 000101 "$( rigOwnerClick one )" ""
rigCall 180 EscalateDecision "{\"to\":\"human-owner\",\"level\":\"scope\",\"question\":\"Which check should run first?\",$rigDecisionOptions}"
rigAssert "a decision with a level: posted, its line on the post, the record holds it, and the owner's click is the answer" \
	"$( rigTimes 1 "$( rigLevelShown scope )" ):$( rigPendingField level ):$( rigCorrectionLine ):$( rigVerdictLine )" "1:scope:none:VERDICT: alpha"
rigLevelAsk level-readback-ruling ConfirmReadback '{"to":"human-owner","level":"ruling","question":"Is this the plan?","understood":"The rig keeps it.","source":"The message of today.","will_do":"Keep it.","wait":false}'
rigAssert "a readback with a level: posted, its line on the post, and the record holds it" \
	"$( rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigTimes 1 "$( rigLevelShown ruling )" ):$( rigPendingField level )" "none:1:1:ruling"

echo "-- an ask to a team member is as it was: no level needed, and one given is ignored --"
rigLevelAsk level-member-none AskQuestion '{"to":"magic-team","address_to":"magic-tester","question":"Which check should run first?","wait":false}'
rigAssert "a question to a member with no level: posted, with no correction and no level line and no level on the record" \
	"$( rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigTimes 1 'Level:' ):$( rigPendingField level )" "none:1:0:none"
rigMemberNoLevelSum="$( rigPostedLines 1 | LC_ALL=C cksum )"
rigAssert "its post is the one it always was, byte for byte" "$rigMemberNoLevelSum" "3812564631 234"
rigLevelAsk level-member-given AskQuestion '{"to":"magic-team","address_to":"magic-tester","level":"money","question":"Which check should run first?","wait":false}'
rigAssert "the same question to a member with a level: posted with no correction, the level absent from the post and from the record" \
	"$( rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigTimes 1 'Level:' ):$( rigPendingField level )" "none:1:0:none"
rigAssert "and its post is byte for byte the one with no level" "$( rigPostedLines 1 | LC_ALL=C cksum )" "$rigMemberNoLevelSum"
rigLevelAsk level-member-outside AskQuestion '{"to":"magic-team","address_to":"magic-tester","level":"urgent","question":"Which check should run first?","wait":false}'
rigAssert "a word outside the list given to a member is ignored as well: posted, no correction" "$( rigCorrectionLine ):$( rigPosts chat.postMessage )" "none:1"

echo "-- a permission request is its own level, and a contact is not bound --"
rigStart level-permission level-permission
rigAskRunRecords
rigCall 40 Write '{"path":"/Volumes/rig/level/a","content":"x"}'
rigLevelRefusalId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" | head -1 )"
[ -n "$rigLevelRefusalId" ] || rigRefuse "the rig produced no refusal to ask permission for"
rigCall 60 RequestPermission "{\"to\":\"human-owner\",\"question\":\"May the rig write this file?\",\"refusal_id\":\"$rigLevelRefusalId\",\"reason\":\"the rig needs it\",\"task_ref\":\"dispatch-rig\",\"wait\":false}"
rigAssert "a permission request to the human-owner with no level: posted, with no level correction and no level line, and the record holds none" \
	"$( rigCorrectionHas 'names its level' ):$( rigPosts chat.postMessage ):$( rigTimes 1 'Level:' ):$( rigPendingField kind ):$( rigPendingField level )" "no:1:0:permission:none"
rigContactTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsContacts.fn.sh"
rigStart level-contact level-contact
rigAskRunRecords
( cd "$rigScenarioDir/ws" && MMDAPP="$rigScenarioDir/ws" MDAT_DATA_ROOT="$rigScenarioDir/data" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="$rigSession" \
	bash "$rigContactTool" --collect-contact --id alice-two --name "Alice Two" --email alice@rig.example --reached-by "$rigMember" ) > "$rigScenarioDir/contact.out" 2> "$rigScenarioDir/contact.err"
rigCall 60 AskQuestion "{\"to\":\"contact:alice-two\",$rigQuestionNoLevel}"
rigAssert "a question to a contact with no level: no level correction, and the record holds none" "$( rigCorrectionHas 'names its level' ):$( rigPendingField level )" "no:none"

echo "-- a process whose own declarations give the tool no level field asks as it did, since its model cannot pass one --"
## What a model-loop process holds of the declarations it sent: `harnessToolsJson`, or `agentsWireToolsJson` on the Anthropic wire.
rigDeclNoLevel='{"type":"function","function":{"name":"AskQuestion","description":"rig","parameters":{"type":"object","properties":{"to":{"type":"string"},"question":{"type":"string"}}}}}'
rigDeclLevel='{"type":"function","function":{"name":"AskQuestion","description":"rig","parameters":{"type":"object","properties":{"to":{"type":"string"},"level":{"type":"string"},"question":{"type":"string"}}}}}'
rigDeclOther='{"type":"function","function":{"name":"SendMessage","description":"rig","parameters":{"type":"object","properties":{"to":{"type":"string"}}}}}'
rigDeclAnthropicNoLevel='[{"name":"AskQuestion","description":"rig","input_schema":{"type":"object","properties":{"to":{"type":"string"}}}},{"name":"SendMessage","description":"rig","input_schema":{"type":"object","properties":{"level":{"type":"string"}}}}]'
rigLevelStart(){ ## scenario
	rigStart "$1" "level-$1"
	rigAskRunRecords
}
rigLevelStart decl-none-harness
harnessToolsJson="$rigDeclNoLevel" rigCall 40 AskQuestion "{\"to\":\"human-owner\",$rigQuestionNoLevel}"
rigAssert "declarations with no level for the tool: an ask to the owner with none is posted as before, no correction, no level line, no level on the record" \
	"$( rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigTimes 1 'Level:' ):$( rigPendingField level ):$( rigPendingField kind )" "none:1:0:none:question"
rigAssert "and its post is the one a member's ask makes: the title and the system, no level" \
	"$( rigTimes 1 "$rigAskTitle" )" "1"
rigLevelStart decl-given-harness
harnessToolsJson="$rigDeclNoLevel" rigCall 40 AskQuestion "{\"to\":\"human-owner\",\"level\":\"money\",$rigQuestionNoLevel}"
rigAssert "a level given where the declarations lack the field is ignored: posted, absent from the post and from the record" \
	"$( rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigTimes 1 'Level:' ):$( rigPendingField level )" "none:1:0:none"
rigLevelStart decl-none-anthropic
agentsWireToolsJson="$rigDeclAnthropicNoLevel" rigCall 40 AskQuestion "{\"to\":\"human-owner\",$rigQuestionNoLevel}"
rigAssert "the Anthropic wire's own list is read the same way, and a level in another tool's entry is not this tool's: posted as before" \
	"$( rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigTimes 1 'Level:' ):$( rigPendingField level )" "none:1:0:none"
rigLevelStart decl-with-level
harnessToolsJson="$rigDeclLevel" rigCall 40 AskQuestion "{\"to\":\"human-owner\",$rigQuestionNoLevel}"
rigAssert "declarations that carry the level: an ask to the owner with none is refused as today, and nothing is posted" \
	"$( [ "$( rigCorrectionLine )" = "$( rigLevelRefusal AskQuestion 'none' )" ] && echo same || rigCorrectionLine ):$( rigPosts chat.postMessage )" "same:0"
rigLevelStart decl-with-level-given
harnessToolsJson="$rigDeclLevel" rigCall 40 AskQuestion "{\"to\":\"human-owner\",\"level\":\"money\",$rigQuestionNoLevel}"
rigAssert "declarations that carry the level, and a level given: posted with its line, and the record holds it" \
	"$( rigCorrectionLine ):$( rigPosts chat.postMessage ):$( rigTimes 1 "$( rigLevelShown money )" ):$( rigPendingField level )" "none:1:1:money"
rigLevelStart decl-other-tool
harnessToolsJson="$rigDeclOther" rigCall 40 AskQuestion "{\"to\":\"human-owner\",$rigQuestionNoLevel}"
rigAssert "declarations that do not name the tool at all say nothing of its level: the gate holds, refused, nothing posted" \
	"$( rigCorrectionHas 'names its level, and this one names none.' ):$( rigPosts chat.postMessage )" "yes:0"

echo "-- the tools that can address him declare the level with its closed list, and a permission request does not --"
for rigLevelTool in AskQuestion ConfirmReadback EscalateDecision ProposeApprove RequestPermission ; do
	rigAssert "$rigLevelTool: the level and its list are declared once, or not at all for a permission request" \
		"$( LC_ALL=C grep -F "{\"type\":\"function\",\"function\":{\"name\":\"$rigLevelTool\"," "$rigHere/harness/AgentsOpenAiChatWire.sh" | LC_ALL=C grep -c -F '"level":{"type":"string","enum":["irreversible","commitment","money","scope","priority","ruling","access"]' )" \
		"$( [ "$rigLevelTool" = RequestPermission ] && echo 0 || echo 1 )"
done

echo
if [ "$rigFailCount" -eq 0 ] ; then
	printf 'HARNESS_ASK_ABOUT: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
	exit 0
fi
printf 'HARNESS_ASK_ABOUT: FAIL (%d of %d assertions)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))"
exit 1
