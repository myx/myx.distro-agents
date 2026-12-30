#!/usr/bin/env bash
## Behavioural check on planned work asked for at the console’s board (Team Data > Board), run rather than read, through the real dispatcher.
## Held: the operation leaves with the coordinator the same words as the rig portal does for the same person, for new work, for another order and for an end;
## it refuses what the rig portal refuses, with its reason, and then leaves nothing.
## On the board `n` asks for work, with the member wished, and on an open item `o` asks for another order and `d` to take it back. A done item takes neither, and says why.
## What was asked stands in What I Asked, and what could not be sent stands in its own form again, and in no other.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenBoardAskLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigPackage/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"

## what is asked goes to the coordinator, and names a member of the team
for rigName in magic-coordinator keeper-x ; do
	rigLiveSkill "$rigName" SKILL.md <<< $'---\nname: '"$rigName"$'\nstatus: active\ndescription: rig member\n---'
	rigLiveSkill "$rigName" "$rigName.basic.md" <<< $'---\nname: '"$rigName"$'\n---\nrig identity'
done

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	[ $# = 3 ] || rigRefuse "an assertion of $# words: $1"
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHold(){ ## what is asserted, drive, the words the frame holds...
	local holdName="$1" holdDrive="$2" holdWord holdMissing=""
	shift 2
	for holdWord in "$@" ; do
		[ "$( rigLiveHolds "$holdDrive" "$holdWord" )" = yes ] || holdMissing+="[$holdWord]"
	done
	rigAssert "$holdName" "$holdMissing" ""
}
rigDrive(){ ## tag, the folder below the board or nothing, the rest of the script as printf text -- the screen in the folder, with its rows read
	rigLiveWhere "$1"
	printf '%b' "size 130 40\nturn\nwait list 20\nat @teamdata board $2\nwait list 60\nturn\n$3" | rigLiveDrive
}
rigEnv=( env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
rigContacts(){ ## the operation, its words...
	( cd "$rigWs" && "${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=magic-tester bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigInbox="$rigStore/inboxes/magic-coordinator/incoming"
rigLeft(){ ## what was left with the coordinator since the last call, whole, without the header that names its own moment
	local leftName leftNames
	leftNames="$( ls "$rigInbox" 2> /dev/null )"
	while IFS= read -r leftName ; do
		[ -n "$leftName" ] || continue
		case $'\n'"$rigSeen"$'\n' in *$'\n'"$leftName"$'\n'*) ;; *) LC_ALL=C awk '/^---$/ && fenceCount < 2 { fenceCount++ ; next ; } fenceCount == 1 { if ( $0 ~ /^from:/ ) print ; next ; } { print ; }' "$rigInbox/$leftName" ;; esac
	done <<< "$leftNames"
	rigSeen="$leftNames"
}
rigSeen=""
rigConsole(){ ## the text on stdin, the words of the ask -- the operation, its answer in console.out
	rigLiveOp --manager-asked-ask "$@" > "$rigTmp/console.out"
}
rigPortal(){ ## the arguments of the ask, as JSON -- the same person asks in the rig portal
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" dispatch-ask <<< '{"person":{"account":"ada","name":"ada","tier":"'"$rigTier"'"},"role":"","arguments":'"$1"'}' ) > "$rigTmp/portal.out" 2>&1
}
## $rigSeen is kept by the shell that calls, so what was left goes through a file
rigSame(){ ## what is asserted, the words, the text, the arguments of the portal
	local sameConsole samePortal sameStatus
	rigLeft > /dev/null
	printf '%b' "$3" | rigConsole $2 && sameStatus=0 || sameStatus=$?
	rigLeft > "$rigTmp/left.txt" ; sameConsole="$( < "$rigTmp/left.txt" )"
	sleep 1
	rigPortal "$4" || rigRefuse "the rig portal did not take: $4: $( < "$rigTmp/portal.out" )"
	rigLeft > "$rigTmp/left.txt" ; samePortal="$( < "$rigTmp/left.txt" )"
	[ -n "$samePortal" ] || rigRefuse "the rig portal left nothing: $4"
	rigAssert "$1" "$sameStatus:$sameConsole" "0:$samePortal"
	sleep 1
}
rigRefused(){ ## what is asserted, the words, the text, the reason
	local refusedStatus
	rigLeft > /dev/null
	printf '%b' "$3" | rigConsole $2 && refusedStatus=0 || refusedStatus=$?
	rigLeft > "$rigTmp/left.txt"
	rigAssert "$1" "$refusedStatus:$( grep -c -F -e "$4" "$rigTmp/console.out" ):$( wc -c < "$rigTmp/left.txt" | tr -d ' ' )" "1:1:0"
}

. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigData="$rigStore"
rigOwnerBoardReady || rigRefuse "the board could not be made"
rigItem(){ ## state, name, title
	printf -- '---\ntype: task\nowner: keeper-x\ndate: 2026-01-01 10:00 +0200\n---\n\n# %s\n\nThe text of the item.\n' "$3" | rigOwnerBoardPut "$1" "$2.md" || rigRefuse "the item $2 could not be written"
}
rigItem backlog task-20260101T1000Z-lamps "Light the hall"
rigItem processed task-20260102T1000Z-done "Lit the cellar"
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id ada --name "Ada One" --organisation acme --reached-by magic-tester --keyword "login:$( id -un )"

echo "-- 1. a person with no part in the plan --"
rigTier=tier-contact
rigRefused "new work is asked for by an owner or an admin of the team alone" "give" "Light it" "an owner or an admin of the team"
rigRefused "and an item is open to the team alone" "order task-20260101T1000Z-lamps" "First" "the text of an item is open to the team alone"

echo "-- 2. an admin of the team: the same words as in the rig portal --"
rigTier=tier-admin
rigContacts --collect-contact --id ada --name "Ada One" --organisation acme --reached-by magic-tester --tier tier-admin
rigSame "new work, with the member wished" "give keeper-x" 'Light the "hall" \\ north\n\tand the cellar' '{"ask":"give","member":"keeper-x","text":"Light the \"hall\" \\ north\n\tand the cellar"}'
rigSame "new work for whoever the team chooses" "give" "Light it" '{"ask":"give","member":"","text":"Light it"}'
rigSame "another order of an open item" "order task-20260101T1000Z-lamps" "Before the lamps" '{"ask":"order","item":"task-20260101T1000Z-lamps","text":"Before the lamps"}'
rigSame "the end of one" "withdraw task-20260101T1000Z-lamps" "It is day" '{"ask":"withdraw","item":"task-20260101T1000Z-lamps","text":"It is day"}'
rigRefused "no member of that name" "give keeper-nobody" "Light it" "no such member"
rigRefused "no item of that name" "order task-none" "First" "no such item"
rigRefused "a done item has no order any more" "order task-20260102T1000Z-done" "First" "no such item"
rigRefused "a name that is none" 'order x"y' "First" "no such item"
rigRefused "an empty text" "give" " \n" "the text is empty"
rigRefused "an item is named" "withdraw" "Why" "syntax"
rigRefused "no other kind" "keep task-20260101T1000Z-lamps" "Why" "syntax"
rigRefused "and no word more" "give keeper-x more" "Why" "syntax"

echo "-- 3. on the board --"
rigDrive give "" 'keys n\nturn\nwait list 60\nturn\nget FORM\nshow PAGE\n'
rigHold "n opens the form, with who may be wished and who decides" give "Ask for work" "What is to be done" "Whoever the team chooses" "keeper-x" "decides on it" "What I Asked"
rigLeft > /dev/null
rigDrive send "" 'keys n\nturn\nwait list 60\nturn\nkeys TAB ENTER\nturn\nshow EMPTY\nkeys L i g h t SPACE i t BACKTAB DOWN TAB TAB ENTER\nturn\nwait action 60\nturn\nshow PAGE\n'
rigLeft > "$rigTmp/left.txt"
rigHold "with no words it is not sent" send "nothing is asked: no words are typed"
rigAssert "sent, the coordinator has the words and the member wished" "$( grep -c -x -e 'Light it' -e 'Member wished: [km].*' "$rigTmp/left.txt" ):$( rigLiveCalls '^--manager-asked-ask give [km]' send )" "2:1"
rigHold "and a box says where it stands, as in the rig portal" send "Work asked for" "The coordinator of the team has your request"
rigDrive order backlog 'keys DOWN\nturn\nkeys o\nturn\nshow FORM\nkeys F i r s t TAB ENTER\nturn\nwait action 60\nturn\nshow PAGE\n'
rigLeft > "$rigTmp/left.txt"
rigHold "o asks for another order of the item selected" order "Ask for another order" "task-20260101T1000Z-lamps"
rigAssert "and the coordinator has it" "$( grep -c -x -e 'First' -e 'Board item: task-20260101T1000Z-lamps' "$rigTmp/left.txt" )" "2"
rigDrive withdraw backlog 'keys DOWN\nturn\nkeys d\nturn\nshow FORM\nkeys D a y TAB ENTER\nturn\nwait action 60\nturn\nshow PAGE\n'
rigLeft > "$rigTmp/left.txt"
rigHold "d asks to take it back" withdraw "Ask to take it back" "Why it is not needed"
rigAssert "and the coordinator has that" "$( grep -c -x -e '# Work asked back in the Hub' -e 'Day' -e 'Board item: task-20260101T1000Z-lamps' "$rigTmp/left.txt" )" "3"
rigDrive done processed 'keys DOWN\nturn\nkeys o\nturn\nget SAID\nshow PAGE\n'
rigAssert "a done item opens no form" "$( rigLiveVal SAID dialog )" ""
rigHold "and says why" done "only open work"
rigDrive folder "" 'keys DOWN\nturn\nkeys o\nturn\nget SAID\n'
rigAssert "nor does a folder" "$( rigLiveVal SAID dialog )" ""

echo "-- 4. what came of it, and what could not be sent --"
rigLiveWhere asked
printf 'size 130 40\nturn\nwait list 20\nat @activity asked\nwait list 60\nturn\nshow PAGE\n' | rigLiveDrive
rigHold "all three stand in What I Asked by their kind" asked "Work asked for" "Another order of work" "Work to take back"
chmod 500 "$rigInbox"
rigDrive kept backlog 'keys DOWN\nturn\nkeys o\nturn\nkeys S t a y TAB ENTER\nturn\nwait action 60\nturn\nbox SAID\nkeys ESC\nturn\nkeys o\nturn\nbox AGAIN\nkeys ESC\nturn\nkeys d\nturn\nbox OTHER\n'
chmod 700 "$rigInbox"
rigHold "one that cannot be left with the team is said to have failed" kept "nothing was asked"
rigAssert "its words stand in its own form again, and in no other" "$( sed -nE 's/^(AGAIN|OTHER).*Stay.*/\1/p' "$rigOut" | sort -u | tr '\n' ' ' )" "AGAIN "

echo
echo "AgentsManagerScreenBoardAskLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
