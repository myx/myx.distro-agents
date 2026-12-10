#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the cache-to-inbox transfer: one pass per reader hands the actionable messages the comms cache holds into that reader's own inbox, once each, and moves that reader's own pointer.
## Held: the rig's store holds the events this check wrote, every id in the EventIdentifier form; a reader with no pointer gets one cursor a source, each seeded to that source's newest ingested id, and hands over nothing; a pass hands over the message in the reader's own direct conversation, one item named from the message's own id, its `communication-channel-id` the full pointer; a tag in a channel thread hands its message over and the untagged one beside it does not; a message the reader itself wrote and another member's conversation are not handed over; an `edit` about a message already handed over delivers it once; a quiet pass writes no item and moves no pointer; a source whose events file cannot be read leaves every cursor where it was and the pass reports the failure; a reader with no `.user-id` file hands over its direct conversation, nothing by tag, and says so once; a message in a slower source, whose own id sorts before the reader's mark, is still handed over (the row a single member-wide pointer fails); the pointer file is `pointer <id>` and one `source <key> <id>` a source, its moment this pass's; a sweep in a workspace that keeps no team data hands nothing over, and the same message in a team rig is handed over; a sweep over two readers asks the team-data gate once; a message the team's own account wrote is not handed over though it tags the reader, a person's, a contact's and another team's bot's are, and the source's cursor moves past the skipped message so a later pass does not look at it again.
## Offline: no service is reached, and the store is the check's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
## A rig inherits its runner's session, and this check must read none of it.
for rigDrop in ${!MDAT_SPAWN_@} MDAT_SESSION_ID MDAT_SESSION_THREAD MDAT_CONVERSATION_THREADS MDAT_WAIT_REMIND harnessSessionId harnessAgent CLAUDE_CODE_SESSION_ID ; do
	unset "$rigDrop" 2> /dev/null || :
done
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCommsTransferCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX "$rigTmp" 2> /dev/null || : ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigScn="$rigTmp/scn" rigStore="$rigTmp/ws/.local/cache/comms/slack"
rigData="$rigScn/data" rigPointerDir="$rigWs/.local/cache/comms/.transfer"
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigTmp/skills/keeper-rig" "$rigTmp/skills/unread-rig" "$rigScn" \
	"$rigStore" "$rigData/inboxes/keeper-rig/incoming" "$rigData/inboxes/unread-rig/incoming"
## The pointer folder is not made here: the transfer makes its own on a fresh workspace, which is the case the collect thread meets.
printf 'keeper-rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md"
printf 'unread-rig\n' > "$rigTmp/skills/unread-rig/unread-rig.basic.md"
rigReader="keeper-rig" rigReaderId="URIGME01" rigOther="unread-rig" rigOtherId="URIGOTHER1"
## A person writes the messages handed over, and the team's own accounts (the members' reading ids, the team bot) write none a reader is given.
rigPersonId="URIGPERSON1" rigContactId="URIGCONTACT1" rigBotId="URIGBOT0001" rigForeignBotId="URIGFOREIGN1"

## The subject has to be there: a check whose include is absent would report rows about nothing, an empty store, a pointer never written and a pass that never ran all looking alike from here.
for rigInclude in "$rigOrigin"/myx/myx.distro-agents/sh-lib/*/AgentsTools.CommsTransfer.include ; do break ; done
for rigIngestInclude in "$rigOrigin"/myx/myx.distro-agents/sh-lib/*/AgentsTools.CommsIngestPass.include ; do break ; done
[ -f "$rigInclude" ] || { echo "⛔ ERROR: the transfer is not at the origin this workspace resolves: $rigInclude" >&2 ; exit 1 ; }

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## One source of the rig's store: its `.state.txt` pulling line, its own folder, and the month folder the events go in.
rigSource(){ ## the folder name, the target, the member
	mkdir -p "$rigStore/$1/202611"
	printf '1793600000 %s 0\n\nslack-thread %s %s false\n' "$2" "$2" "$3" > "$rigStore/$1/.state.txt"
	printf '%s\n' "$rigStore/$1/202611"
}
## One event: `id`, kind, message id, author, text. Sixteen columns, the store's own form, a TAB between each.
rigEvent(){ ## the month folder, the id, the kind, the message id, the author, the text
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
		"$2" "$3" "$4" "$5" "$4" "" "$6" "" "" "" "" "" "" "" "" "" >> "$1/events.txt"
}

## The reader's own direct conversation: someone else's message, a second one that is edited later, then the reader's own message.
rigDmName="slack-URIGME01-D0RIGDM01"
rigDmMonth="$( rigSource "$rigDmName" D0RIGDM01:1793600000.000001 "$rigReader" )"
rigEvent "$rigDmMonth" 20261110T100000000Z-000001A01 msg 1793600000.000001 "$rigPersonId" RIG-DM-ONE
rigEvent "$rigDmMonth" 20261110T100100000Z-000002A01 msg 1793600000.000002 "$rigPersonId" RIG-DM-TWO
rigEvent "$rigDmMonth" 20261110T100200000Z-000003A01 edit 1793600000.000002 "$rigPersonId" RIG-DM-TWO-EDITED
rigEvent "$rigDmMonth" 20261110T100300000Z-000004A01 msg 1793600000.000003 "$rigReaderId" RIG-DM-OWN
printf '20261110T100300000Z-000004A01\n' > "$rigStore/$rigDmName/.ingest.txt"
## A channel thread: one message tagging the reader, one naming nobody.
rigChName="slack-CRIGCH00001-1793600000.000010"
rigChMonth="$( rigSource "$rigChName" CRIGCH00001:1793600000.000010 "$rigReader" )"
rigEvent "$rigChMonth" 20261110T100400000Z-000005A01 msg 1793600000.000011 "$rigPersonId" "RIG-TAGGED-<@$rigReaderId>"
rigEvent "$rigChMonth" 20261110T100500000Z-000006A01 msg 1793600000.000012 "$rigPersonId" RIG-UNTAGGED
printf '20261110T100500000Z-000006A01\n' > "$rigStore/$rigChName/.ingest.txt"
## Another member's own direct conversation: never this reader's to see.
rigOtName="slack-URIGOTHER1-D0RIGOT001"
rigOtMonth="$( rigSource "$rigOtName" D0RIGOT001:1793600000.000020 "$rigOther" )"
rigEvent "$rigOtMonth" 20261110T100600000Z-000007A01 msg 1793600000.000021 "$rigPersonId" RIG-OTHER-DM
printf '20261110T100600000Z-000007A01\n' > "$rigStore/$rigOtName/.ingest.txt"
## The readers' own Slack ids, the files the cache keeps: `<epoch> <U-id>`.
printf '1793600000 %s\n' "$rigReaderId" > "$rigStore/.user-id-$rigReader.txt"
printf '1793600000 %s\n' "$rigOtherId" > "$rigStore/.user-id-$rigOther.txt"

rigStoreEvents(){ local eventsFile ; for eventsFile in "$rigStore"/*/[0-9][0-9][0-9][0-9][0-9][0-9]/events.txt ; do [ ! -f "$eventsFile" ] || LC_ALL=C cat "$eventsFile" ; done ; }

## One pass of the transfer for a member: the include sourced where the rig's workspace is, its one function called, in a subshell of this shell so nothing of it outlives the rig.
rigPass(){ ## member -- the pass's rc
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" "MDAT_SKILLSET_ROOT=$rigTmp/skills" \
		"MDAT_DATA_ROOT=$rigData" "MDAT_SPAWN_AGENT=$1" "MDAT_WORKSPACE_MODE=${rigMode:-team-rig}" \
		bash -c '. "$1" ; AgentsCommsTransferSlack "$2"' _ "$rigInclude" "$1" ) > "$rigScn/pass.out" 2> "$rigScn/pass.err"
}

## One sweep, the transfer's one caller in the tooling: its ingest and its commit are stand-ins, and each ask of the team-data gate is a line of gates before the gate's own answer.
rigSweep(){ ## -- the sweep's rc
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" "MDAT_SKILLSET_ROOT=$rigTmp/skills" \
		"MDAT_DATA_ROOT=$rigData" "MDAT_WORKSPACE_MODE=${rigMode:-team-rig}" "RIG_GATES=$rigScn/gates" \
		bash -c '. "$1" || exit 90
			for gateFile in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.TeamDataGate.include ; do break ; done
			. "$gateFile" || exit 90
			eval "rigGateReal()$( declare -f AgentsToolsTeamDataGateOpen | sed 1d )"
			AgentsToolsTeamDataGateOpen(){ printf "gate\n" >> "$RIG_GATES" ; rigGateReal ; }
			AgentsCommsIngestPass(){ return 0 ; }
			AgentsToolsCollectCommit(){ return 0 ; }
			AgentsCommsSweepPass 0' _ "$rigIngestInclude" ) > "$rigScn/pass.out" 2> "$rigScn/pass.err"
}

echo "-- the control: the rig's store holds the events this check wrote --"
rigAssert "the store holds 7 events" "$( rigStoreEvents | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )" 7
rigAssert "and every id is the EventIdentifier form" "$( rigStoreEvents | LC_ALL=C cut -f1 | LC_ALL=C awk '$0 ~ /^[0-9]{8}T[0-9]{9}Z-[0-9]{6}[0-9A-F]{3}$/ { idCount++ ; } END { print idCount + 0 ; }' )" 7

echo "-- a reader with no pointer gets one cursor a source, each its newest ingested id, and hands over nothing --"
rigPass "$rigReader"
rigAssert "the pass ran" "$?" 0
rigAssert "no item was written" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )" 0
rigAssert "one cursor a source of the reader's own two" "$( LC_ALL=C awk '$1 == "source" { print $2 ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )" 2
rigAssert "the direct conversation's cursor is its own newest" "$( LC_ALL=C awk -v wantKey="$rigDmName" '$1 == "source" && $2 == wantKey { print $3 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" 20261110T100300000Z-000004A01
rigAssert "and the reader's mark is the newer of the two" "$( LC_ALL=C awk '$1 == "pointer" { print $2 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" 20261110T100500000Z-000006A01

echo "-- a pass hands over the message in the reader's own direct conversation --"
{
	printf 'pointer %s\n' 20261110T100500000Z-000006A01
	printf 'source %s %s\n' "$rigChName" 20261110T100000000Z-000001A01
	printf 'source %s %s\n' "$rigDmName" 20261110T100000000Z-000001A01
} > "$rigPointerDir/$rigReader.txt"
sleep 1 ; touch "$rigStore/$rigDmName/.ingest.txt" "$rigStore/$rigChName/.ingest.txt"
rigPass "$rigReader"
rigAssert "the pass ran" "$?" 0
rigAssert "two items are written, the edited message named once" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )" 2
rigAssert "and the edited one is named from that message's own id" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e 'note-20261102T0613Z-slack-1793600000.000002.md' )" 1

echo "-- its communication-channel-id is the full pointer --"
rigAssert "the item carries the channel and its ts" \
	"$( LC_ALL=C sed -n "s/^communication-channel-id: //p" "$rigData/inboxes/$rigReader/incoming/note-20261102T0613Z-slack-1793600000.000002.md" 2> /dev/null | LC_ALL=C sed -n 1p )" \
	"slack:D0RIGDM01:1793600000.000002"

echo "-- a tag in a channel thread hands its message over, and an untagged one does not --"
rigAssert "the tagged message is handed over" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000011.md' )" 1
rigAssert "the untagged message is not" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000012.md' )" 0

echo "-- the reader's own message, and another member's conversation, are not handed over --"
rigAssert "the reader's own message is not" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000003.md' )" 0
rigAssert "and two items stand, none from the other conversation" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )" 2

echo "-- an edit about a message already handed over delivers it once --"
rigPass "$rigReader"
rigAssert "the pass ran" "$?" 0
rigAssert "the edited message still has one item" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000002.md' )" 1
rigAssert "and no item is named after an event id" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -- 'note-20261110T10' )" 0

echo "-- a quiet pass writes no item and moves no pointer --"
rigMarkBefore="$( LC_ALL=C awk '$1 == "pointer" { print $2 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )"
rigCursorBefore="$( LC_ALL=C awk -v wantKey="$rigDmName" '$1 == "source" && $2 == wantKey { print $3 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )"
rigPass "$rigReader"
rigAssert "the quiet pass ran" "$?" 0
rigAssert "the inbox holds what it held" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )" 2
rigAssert "and the reader's mark did not move" "$( LC_ALL=C awk '$1 == "pointer" { print $2 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" "$rigMarkBefore"
rigAssert "and neither did the direct conversation's cursor" "$( LC_ALL=C awk -v wantKey="$rigDmName" '$1 == "source" && $2 == wantKey { print $3 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" "$rigCursorBefore"

echo "-- a source whose events file cannot be read leaves every cursor where it was --"
chmod 000 "$rigStore/$rigChName/202611/events.txt"
sleep 1 ; touch "$rigStore/$rigChName/.ingest.txt"
rigPass "$rigReader"
rigAssert "the pass reports the failure" "$?" 1
rigAssert "naming the file it could not read" "$( LC_ALL=C grep -c 'could not read' "$rigScn/pass.err" )" 1
rigAssert "and the reader's mark is where it was" "$( LC_ALL=C awk '$1 == "pointer" { print $2 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" "$rigMarkBefore"
rigAssert "and the direct conversation's cursor too" "$( LC_ALL=C awk -v wantKey="$rigDmName" '$1 == "source" && $2 == wantKey { print $3 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" "$rigCursorBefore"
chmod 644 "$rigStore/$rigChName/202611/events.txt"

echo "-- a reader with no .user-id hands over its direct conversation and nothing by tag --"
rm -f "$rigStore/.user-id-$rigOther.txt"
rigOt2Name="slack-URIGOTHER1-D0RIGOT002"
rigOt2Month="$( rigSource "$rigOt2Name" D0RIGOT002:1793600000.000030 "$rigOther" )"
rigEvent "$rigOt2Month" 20261110T100700000Z-000008A01 msg 1793600000.000031 "$rigPersonId" RIG-OTHER-DM-TWO
printf '20261110T100700000Z-000008A01\n' > "$rigStore/$rigOt2Name/.ingest.txt"
rigCh2Name="slack-CRIGCH00001-1793600000.000040"
rigCh2Month="$( rigSource "$rigCh2Name" CRIGCH00001:1793600000.000040 "$rigOther" )"
rigEvent "$rigCh2Month" 20261110T100800000Z-000009A01 msg 1793600000.000032 "$rigPersonId" "RIG-TAG-<@$rigOtherId>"
printf '20261110T100800000Z-000009A01\n' > "$rigStore/$rigCh2Name/.ingest.txt"
rigPass "$rigOther"
rigAssert "the pass ran" "$?" 0
## The first pass seeds each source to its own newest, so it hands nothing over by design; a message that arrives after that seed is the one this row asks about, and its id sorts after the seed because the store mints ids in time order.
rigEvent "$rigOt2Month" 20261110T100900000Z-00000BA01 msg 1793600000.000033 "$rigPersonId" RIG-OTHER-DM-THREE
sleep 1 ; printf '20261110T100900000Z-00000BA01\n' > "$rigStore/$rigOt2Name/.ingest.txt"
printf '20261110T100900000Z-00000BA01\n' > "$rigStore/$rigCh2Name/.ingest.txt"
rigPass "$rigOther"
rigAssert "the pass ran" "$?" 0
rigAssert "the direct conversation is handed over" "$( find "$rigData/inboxes/$rigOther/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000033.md' )" 1
rigAssert "and the tag reaches nothing" "$( find "$rigData/inboxes/$rigOther/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000032.md' )" 0
rigAssert "and the pass says why it reads no tag" "$( LC_ALL=C grep -c 'no .user-id file names' "$rigScn/pass.err" )" 1

echo "-- a message in a slower source, its own id before the reader's mark, is still handed over --"
rigSlowId="20261110T100450000Z-000001A01"
rigEvent "$rigDmMonth" "$rigSlowId" msg 1793600000.000004 "$rigPersonId" RIG-SLOW-SOURCE
sleep 1 ; printf '%s\n' "$rigSlowId" > "$rigStore/$rigDmName/.ingest.txt"
rigAssert "the slow message's id sorts before the reader's mark" \
	"$( [ "$rigSlowId" \< "$( LC_ALL=C awk '$1 == "pointer" { print $2 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" ] && printf yes || printf no )" yes
rigPass "$rigReader"
rigAssert "the pass ran" "$?" 0
rigAssert "and the slow message is handed over" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000004.md' )" 1
rigAssert "the direct conversation's cursor moved to it" "$( LC_ALL=C awk -v wantKey="$rigDmName" '$1 == "source" && $2 == wantKey { print $3 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" "$rigSlowId"
rigAssert "while the reader's mark stayed on the newer id" "$( LC_ALL=C awk '$1 == "pointer" { print $2 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" 20261110T100500000Z-000006A01

echo "-- the pointer file is \`pointer <id>\` and one \`source <key> <id>\` a source --"
rigAssert "its first line is the reader's mark" "$( LC_ALL=C head -1 "$rigPointerDir/$rigReader.txt" | LC_ALL=C awk '$1 == "pointer" { print "yes" ; exit ; }' )" yes
rigAssert "its other lines are cursors, one a source" "$( LC_ALL=C awk '$1 == "source" { print $2 ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )" 2
rigAssert "every id in it is the EventIdentifier form" \
	"$( LC_ALL=C awk '{ eventId = ( $1 == "pointer" ) ? $2 : $3 ; lineCount++ ; if (eventId ~ /^[0-9]{8}T[0-9]{9}Z-[0-9]{6}[0-9A-F]{3}$/) okCount++ ; } END { print ( lineCount == okCount ) ? "all" : lineCount - okCount ; }' "$rigPointerDir/$rigReader.txt" )" all
rigAssert "and its moment is this pass's" \
	"$( [ -n "$( find "$rigPointerDir/$rigReader.txt" -newer "$rigStore/$rigDmName/.ingest.txt" 2> /dev/null )" ] && printf newer || printf older )" newer

echo "-- a workspace that keeps no team data has no inbox: a sweep hands nothing over, refuses nothing and moves no pointer --"
rigEvent "$rigDmMonth" 20261110T101000000Z-00000CA01 msg 1793600000.000005 "$rigPersonId" RIG-NO-TEAM-DATA
sleep 1 ; printf '20261110T101000000Z-00000CA01\n' > "$rigStore/$rigDmName/.ingest.txt"
rigCountBefore="$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )"
rigPointerBefore="$( cat "$rigPointerDir/$rigReader.txt" )"
rigMode=just-agents ; rigSweep ; rigRcNoData=$? ; rigMode=""
rigAssert "the sweep ran, and said nothing" "$rigRcNoData $( LC_ALL=C awk '/./ { errorLines++ ; } END { print errorLines + 0 ; }' "$rigScn/pass.err" )" "0 0"
rigAssert "no item was written" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )" "$rigCountBefore"
rigAssert "and the pointer is as it was" "$( cat "$rigPointerDir/$rigReader.txt" )" "$rigPointerBefore"

echo "-- control: the same message, in a team rig, is handed over --"
rigPass "$rigReader"
rigAssert "the pass ran" "$?" 0
rigAssert "and the message is handed over" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000005.md' )" 1

echo "-- a sweep over two readers asks the team-data gate once --"
rm -f "$rigScn/gates"
rigSweep
rigAssert "the sweep ran" "$?" 0
rigAssert "control: the sweep's list names both readers" "$( LC_ALL=C awk -F'\t' 'NF { print $1 ; }' "$rigPointerDir/sources.txt" 2> /dev/null | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" "$rigReader $rigOther "
rigAssert "the gate was asked once" "$( LC_ALL=C awk '/./ { gateCount++ ; } END { print gateCount + 0 ; }' "$rigScn/gates" 2> /dev/null )" 1

echo "-- the team's own post is not handed over, whatever it tags; a person's, a contact's and another bot's are --"
printf '1793600000 %s\n' "$rigBotId" > "$rigStore/.user-id-rig-bot.txt"
rigTmName="slack-CRIGCH00002-1793600000.000050"
rigTmMonth="$( rigSource "$rigTmName" CRIGCH00002:1793600000.000050 "$rigReader" )"
rigEvent "$rigTmMonth" 20261110T101100000Z-000013A01 msg 1793600000.000050 "$rigPersonId" RIG-SEED-ROOT
printf '20261110T101100000Z-000013A01\n' > "$rigStore/$rigTmName/.ingest.txt"
rigPass "$rigReader"
rigAssert "the first pass over the new source only seeds it" "$?:$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000050.md' )" "0:0"
rigEvent "$rigTmMonth" 20261110T101200000Z-000014A01 msg 1793600000.000051 "$rigPersonId" "RIG-PERSON-<@$rigReaderId>"
rigEvent "$rigTmMonth" 20261110T101300000Z-000015A01 msg 1793600000.000052 "$rigContactId" "RIG-CONTACT-<@$rigReaderId>"
rigEvent "$rigTmMonth" 20261110T101400000Z-000016A01 msg 1793600000.000053 "$rigForeignBotId" "RIG-FOREIGN-BOT-<@$rigReaderId>"
rigEvent "$rigTmMonth" 20261110T101500000Z-000017A01 msg 1793600000.000054 "$rigBotId" "RIG-TEAM-STATUS-<@$rigReaderId>"
sleep 1 ; printf '20261110T101500000Z-000017A01\n' > "$rigStore/$rigTmName/.ingest.txt"
rigPass "$rigReader"
rigAssert "the pass ran" "$?" 0
rigAssert "a status post of the team's own bot that tags the reader is not handed over" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000054.md' )" 0
rigAssert "a person's message that tags the reader is handed over" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000051.md' )" 1
rigAssert "a contact's message that tags the reader is handed over" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000052.md' )" 1
rigAssert "another team's bot message that tags the reader is handed over" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C grep -c -F -e '-slack-1793600000.000053.md' )" 1
rigAssert "the source's cursor is past the skipped message" "$( LC_ALL=C awk -v wantKey="$rigTmName" '$1 == "source" && $2 == wantKey { print $3 ; exit ; }' "$rigPointerDir/$rigReader.txt" 2> /dev/null )" 20261110T101500000Z-000017A01
rigCountBefore="$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )"
sleep 1 ; touch "$rigStore/$rigTmName/.ingest.txt"
rigPass "$rigReader"
rigAssert "a later pass looks at the skipped message no more: no item is added" "$( find "$rigData/inboxes/$rigReader/incoming" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C sed 's|.*/||' | LC_ALL=C awk 'NF' | LC_ALL=C awk 'END { print NR ; }' )" "$rigCountBefore"

printf '\n  %s passed, %s failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" -eq 0 ] || exit 1
printf 'COMMS_TRANSFER: OK\n'
