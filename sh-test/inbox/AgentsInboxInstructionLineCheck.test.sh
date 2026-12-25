#!/usr/bin/env bash
## Behavioural check on the instruction line delivered with a member's unprocessed inbox items (S18.3): wherever the tooling hands
## a member its unprocessed items -- an inbox section of the session-context scan, and a Wait result for its own inbox -- the block
## ends with one line saying what the reading run does with each item. Held:
##   1. the scan: a section holding an unprocessed item ends with the line
##   2. the scan: a section holding no item carries no line, and says so in its NOTE as before
##   3. the scan: the read-only widened inbox of another member carries none -- its items are not the acting member's to mark
##   4. the Wait: the arrived block ends with the line, after the item it delivers
##   5. the Wait: an empty inbox is no arrival -- the line alone never makes one, so the wait says TIMEOUT
##   6. a NAMED unprocessed item, whose block is printed on its own (--item --item-include-inbox with every section declined), ends
##      with the line too: it delivers an unprocessed item as a section does, so it says what to do with it
##   7. the named read of an item ALREADY processed carries none: it is not an unprocessed item, so nothing is owed on it
##   8. the line printed with an inquiry says an inquiry never stays, and that it leaves answered, placed on a board item that names it, marked with its reason where it is routed on, or trashed
## Red before the change: no such line is delivered anywhere, and the scan's sections pass straight from the last item to the next heading.
## Offline: no comms source is read or configured; every tree is this rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPkg="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPkg/sh-scripts/DistroAgentsTools.fn.sh"
rigInstruction='inbox items: handle each item, then trash it with --trash-inbox-item, or --mark-inbox-processed where the record must stay. An item that is no inquiry may stay with a stated reason. An inquiry never stays: it leaves the inbox answered with --answer-inbox-inquiry, placed on a board item that names it, marked with its reason where it is routed on, or trashed.'
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsInboxInstructionLineCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The whole rig, made fresh: a workspace, a team data root, a skillset with three members in it.
rigScene(){ ## name
	rigDir="$rigTmp/$1" ; rigWs="$rigDir/ws" ; rigData="$rigDir/data" ; rigSkills="$rigDir/skills" ; rigHome="$rigDir/home"
	rm -rf "$rigDir"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigHome" "$rigData/board" "$rigSkills/rig-member" "$rigSkills/rig-other"
	rigOwnerWs="${rigWs:-$rigTmp/ws}" rigOwnerData="${rigData:-${rigD:-${rigStore:-${rigOut:-$rigTmp/data}}}}" rigOwnerHome="${rigHome:-$rigTmp/home}" rigOwnerSkills="${rigSkills:-$rigTmp/skills}"
	rigInboxReady "$rigData" rig-member rig-other || rigRefuse "could not make the inboxes ready to be written"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member/rig-member.basic.md"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-other/rig-other.basic.md"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
}
rigItem(){ ## member, item name, title
	printf -- '---\ntype: %s\nfrom: rig-other\n---\n\n# %s\n\nA rig body.\n' "${2%%-*}" "$3" | rigOwnerInboxPut "$1" "$2"
}
## One call of the tool, in the rig's own workspace and team data, guarded to stay inside the rig.
rigCall(){ ## result name, the operation's words...
	local callName="$1" callRc=0
	shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_WAIT_REMIND=off RIG_TMP="$rigTmp" RIG_TOOL="$rigTool" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MDAT_DATA_ROOT outside the rig tree" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_TOOL" "$@"
		' rig "$@" > "$rigDir/$callName.out" 2> "$rigDir/$callName.err" < /dev/null || callRc=$?
	printf '%s' "$callRc" > "$rigDir/$callName.rc"
}
## Whether a section of the scan ends with the instruction line: 1 where its last non-blank line is that line, else 0.
## A section runs from its own heading to the next inbox-section heading.
rigSectionEnds(){ ## file, section heading
	awk -v sectionHeading="$2" -v wantText="$rigInstruction" '
		$0 == sectionHeading { insideFlag = 1 ; lastLine = "" ; seenFlag = 1 ; next ; }
		insideFlag && /^## (Active Inbox Inquiry Items|Current Inbox Reflections|Current Inbox Notes|Other Inbox Items|Additional Inbox)/ { insideFlag = 0 ; next ; }
		insideFlag && /^$/ { next ; }
		insideFlag { lastLine = $0 ; }
		END { if ( !seenFlag ) { print "nosection" ; exit ; } ; print ( lastLine == wantText ) ? 1 : 0 ; }
	' "$rigDir/$1.out"
}
## Whether a result's last non-blank line is the instruction: 1 where it is, else 0.
rigLastLineIs(){ ## result name
	awk -v wantText="$rigInstruction" 'NF { lastLine = $0 ; } END { print ( lastLine == wantText ) ? 1 : 0 ; }' "$rigDir/$1.out" 2> /dev/null
}
## How many times the instruction line stands anywhere in a result.
rigInstructionCount(){ ## result name
	grep -c -x -F -- "$rigInstruction" "$rigDir/$1.out" 2> /dev/null || :
}
rigResult(){ ## result name -- the outcome word of its WAIT-RESULT line
	local resultWord
	resultWord="$( LC_ALL=C sed -n 's/^WAIT-RESULT: \([A-Z]*\).*/\1/p' "$rigDir/$1.out" | head -1 )"
	printf '%s' "${resultWord:-none}"
}

echo "-- 1. the scan: a section holding an unprocessed item ends with the line --"
rigScene scan
rigItem rig-member inquiry-20261101T0100Z-rig-one.md "Inquiry: one"
rigItem rig-member note-20261101T0101Z-rig-two.md "Note: two"
rigCall scan1 --intern-op-session-context-scan rig-member --all-types --no-slack --no-email --no-trello --no-board-related \
	--do-inbox-inquiry-active --do-inbox-notes --do-inbox-reflections --do-inbox-other --context rig
rigAssert "the scan ran"                                          "$( cat "$rigDir/scan1.rc" )" 0
rigAssert "the inquiry section ends with the instruction"          "$( rigSectionEnds scan1 '## Active Inbox Inquiry Items' )" 1
rigAssert "the notes section ends with the instruction"            "$( rigSectionEnds scan1 '## Current Inbox Notes' )" 1

echo "-- 2. the scan: a section holding no item carries no line --"
rigAssert "the reflections section has no item, so no instruction" "$( rigSectionEnds scan1 '## Current Inbox Reflections' )" 0
rigAssert "and it says so in its NOTE as before"                   "$( grep -c '^\*\*NOTE:\*\* no new Current Inbox Reflections' "$rigDir/scan1.out" )" 1
rigAssert "the line stands once per section holding items, and nowhere else" "$( rigInstructionCount scan1 )" 2

echo "-- 3. the scan: the widened read-only inbox of another member carries none --"
rigItem rig-other inquiry-20261101T0102Z-rig-three.md "Inquiry: three"
rigCall scan2 --intern-op-session-context-scan rig-member --all-types --no-slack --no-email --no-trello --no-board-related \
	--do-inbox-inquiry-active --do-inbox-also-member rig-other --context rig
rigAssert "the widened inbox is shown"                             "$( grep -c -x '## Active Inbox Inquiry Items -- rig-other' "$rigDir/scan2.out" )" 1
rigAssert "the acting member's own section still ends with the line" "$( rigSectionEnds scan2 '## Active Inbox Inquiry Items' )" 1
rigAssert "the widened section ends with no instruction"           "$( rigSectionEnds scan2 '## Active Inbox Inquiry Items -- rig-other' )" 0

echo "-- 4. the Wait: the arrived block ends with the line, after the item --"
rigScene wait
rigItem rig-member note-20261101T0101Z-rig-two.md "Note: two"
rigCall wait1 --wait-for-input --team-member rig-member --wait-source inbox:rig-member --wait-timeout 5 --wait-poll-interval 1 --wait-since-utime 1
rigAssert "the wait returned on the item"                          "$( rigResult wait1 ):$( cat "$rigDir/wait1.rc" )" "RECEIVED:0"
rigAssert "the item is delivered"                                  "$( grep -c -x 'note-20261101T0101Z-rig-two.md' "$rigDir/wait1.out" )" 1
rigAssert "the block ends with the instruction"                    "$( awk -v wantText="$rigInstruction" '
	/^# --- end ---$/ { if ( insideFlag ) { print ( lastLine == wantText ) ? 1 : 0 ; doneFlag = 1 ; exit ; } ; }
	/^$/ { next ; }
	/^# / { next ; }
	{ lastLine = $0 ; insideFlag = 1 ; }
	END { if ( !doneFlag ) { print "noend" ; } ; }' "$rigDir/wait1.out" )" 1

echo "-- 5. the Wait: an empty inbox is no arrival --"
rm -f "$rigData/inboxes/rig-member/incoming"/*.md
rigCall wait2 --wait-for-input --team-member rig-member --wait-source inbox:rig-member --wait-timeout 2 --wait-poll-interval 1 --wait-since-utime 1
rigAssert "a quiet bound, not an arrival the line alone made"      "$( rigResult wait2 ):$( cat "$rigDir/wait2.rc" )" "TIMEOUT:0"
rigAssert "and no instruction is delivered with nothing to handle" "$( rigInstructionCount wait2 )" 0

echo "-- 6. a named unprocessed item's own block ends with the line --"
## The named block is the other block that delivers an unprocessed item: --item names it, --item-include-inbox prints it, and
## every section is declined here so the named print is the only one that can carry the line.
rigScene named
rigItem rig-member inquiry-20261101T0100Z-rig-named.md "Inquiry: named one"
rigCall named1 --intern-op-session-context-scan rig-member --state backlog --item inquiry-20261101T0100Z-rig-named.md --item-include-inbox \
	--all-types --no-slack --no-email --no-trello --no-board-related --no-inbox-inquiry --no-inbox-reflections --no-inbox-notes --no-inbox-other --context rig
rigAssert "the named scan ran"                                     "$( cat "$rigDir/named1.rc" )" 0
rigAssert "control: it delivered the named item as its own block"   "$( grep -c -x '## inbox/inquiry-20261101T0100Z-rig-named.md' "$rigDir/named1.out" )" 1
rigAssert "the named item's block ends with the instruction"        "$( rigLastLineIs named1 )" 1

movedOne="inquiry-20261001T0100Z-rig-done.md"
printf -- '---\ntype: inquiry\nfrom: rig-other\nprocessed-at: 2026-10-01 10:00 +0200\n---\n\nA rig body.\n' | rigOwnerInboxPut rig-member "$movedOne"
## Filed into processed/ by the inbox's own mark, so the reading below is of an item the store itself calls processed.
rigCall markOne --mark-inbox-processed --team-member rig-member "$movedOne" --reason "rig reason"
rigAssert "control: the mark filed the item as processed" "$( cat "$rigDir/markOne.rc" )" 0
rigCall named2 --intern-op-session-context-scan rig-member --state backlog --item "$movedOne" --item-include-inbox --include-processed \
	--all-types --no-slack --no-email --no-trello --no-board-related --no-inbox-inquiry --no-inbox-reflections --no-inbox-notes --no-inbox-other --context rig
rigAssert "control: the already-processed named item was delivered"  "$( LC_ALL=C grep -c -x "## inbox/$movedOne" "$rigDir/named2.out" )" 1
rigAssert "an already-processed item carries no instruction"        "$( rigInstructionCount named2 )" 0

echo "-- 7. the wording reaches the reader character for character, a backslash included --"
## The line is the librarian's and may one day carry a backslash. `awk -v` decodes one out of its value before the program sees
## it, and `ENVIRON` does not (reference/shell.md), so the line travels in the environment. Read here through the real program,
## a manifest naming one inbox source, and the wording this block was given.
printf '1\tinbox:rig-member\t%s\n' "$rigTmp/line6.body" > "$rigTmp/line6.manifest"
printf 'note-rig-6.md\n' > "$rigTmp/line6.body"
rigLine6='keep it where the record says C:\path and stays'
rigAssert "a wording carrying a backslash is printed as it was written" \
	"$( INBOX_LINE="$rigLine6" LC_ALL=C awk -v manifestFile="$rigTmp/line6.manifest" -f "$rigPkg/sh-lib/wait/AgentsWaitArrivalsOrder.awk" < /dev/null | grep -c -x -F -- "$rigLine6" )" 1

echo "-- 8. the line printed with an inquiry reads true for an inquiry --"
## An inquiry leaves the inbox answered, placed on a board item that names it, or trashed (AgentsTools.InquiryClose.decl.include), and is never kept.
rigScene inquiryline
rigItem rig-member inquiry-20261101T0100Z-rig-nine.md "Inquiry: nine"
rigCall scan9 --intern-op-session-context-scan rig-member --all-types --no-slack --no-email --no-trello --no-board-related --do-inbox-inquiry-active --context rig
rigPrinted="$( LC_ALL=C grep -m 1 '^inbox items: ' "$rigDir/scan9.out" )"
rigAssert "the line ends the inquiry section, and says an inquiry never stays and how it leaves"  "$( rigSectionEnds scan9 '## Active Inbox Inquiry Items' ):$( for rigWord in 'An inquiry never stays' '--answer-inbox-inquiry' 'placed on a board item that names it' 'marked with its reason where it is routed on' 'or trashed' ; do case "$rigPrinted" in (*"$rigWord"*) printf y ;; (*) printf n ;; esac ; done )" 1:yyyyy
rigAssert "it no longer says to keep an item with a stated reason without naming the inquiry"       "$( case "$rigPrinted" in (*'or keep it with a stated reason'*) printf kept ;; (*) printf gone ;; esac )" gone

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ INBOX INSTRUCTION LINE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'INBOX_INSTRUCTION_LINE: OK (%d assertions, offline)\n' "$rigPassCount"
