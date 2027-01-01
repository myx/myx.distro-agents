#!/usr/bin/env bash
## Behavioural check on the folder What I Asked of the console’s Activity, run rather than read, through the real dispatcher.
## Held: with no contact named for the login account it says which keyword names one; with nothing asked it says so; it lists what that person asked in the rig portal, and nobody else’s, the newest first;
## the left window shows the kind, where it stands, when, who answered, and the words and the answer whole.
## An answer is new until this person says it was read, and `v` says so, in the rig portal too.
## What the person asked for that admins decide in the Hub stands among them, with what came of it, and an act on a person is taken off with `d`.
## `n` asks the team: an empty question is not sent, one that is sent stands first in the list and in the rig portal, with its words as typed, and nobody asks for whom no contact is named.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenAskedLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigPackage/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"

## the questions of the portal go to the coordinator
rigLiveSkill magic-coordinator SKILL.md <<< $'---\nname: magic-coordinator\ndescription: rig member\n---'
rigLiveSkill magic-coordinator magic-coordinator.basic.md <<< $'---\nname: magic-coordinator\n---\nrig identity'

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
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	LC_ALL=C sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}
rigDrive(){ ## tag, the rest of the script as printf text -- the screen in the folder, with its rows read
	rigLiveWhere "$1"
	printf '%b' "size 130 40\nturn\nwait list 20\nat @activity asked\nwait list 60\nturn\n$2" | rigLiveDrive
}
rigEnv=( env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
rigContact(){ ## id, name, more words...
	( cd "$rigWs" && "${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=magic-tester bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --collect-contact --id "$1" --name "$2" --organisation acme --reached-by magic-tester "${@:3}" ) > "$rigTmp/contacts.out" 2>&1 \
		|| rigRefuse "the contact $1 could not be written: $( < "$rigTmp/contacts.out" )"
}
rigAsk(){ ## account, the question as the inside of a JSON string -- the name of the ask, of the one file that is new
	local askNames
	askNames="$( ls "$rigStore/inboxes/magic-coordinator/incoming" 2> /dev/null )"
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" question-ask <<< '{"person":{"account":"'"$1"'","name":"'"$1"'","tier":"tier-contact"},"role":"","arguments":{"text":"'"$2"'"}}' ) > "$rigTmp/ask.out" 2>&1 \
		|| { echo "⛔ ERROR: the question of $1 could not be asked: $( < "$rigTmp/ask.out" )" >&2 ; return 1 ; }
	ls "$rigStore/inboxes/magic-coordinator/incoming" | grep -v -x -F -e "${askNames:-none}" | sed 's/\.md$//'
}

( cd "$rigWs" && "${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=magic-tester bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --collect-organisation --id acme --name "Acme Works" ) > "$rigTmp/contacts.out" 2>&1 || rigRefuse "the organisation could not be written: $( < "$rigTmp/contacts.out" )"
rigContact ada "Ada One"
rigContact ben "Ben Two"

echo "-- 1. who is asked for --"
rigLiveWhere home
printf 'turn\nwait list 20\nat @activity\nwait list 20\nturn\nrowids IDS\n' | rigLiveDrive
rigAssert "What I Asked stands in Activity, after What Is Stuck" "$( rigIds home IDS )" ".. active-sessions closed-sessions top-tokens active-agents waiting-agents failed-agents closed-agents stuck asked"
rigDrive nobody 'show PAGE\n'
rigHold "with no contact for the login account it says so, and which keyword names one" nobody "No contact is named for the account $( id -un )" "login:$( id -un )"
rigAssert "and that is no failed read" "$( rigLiveHolds nobody "A read failed" )" "no"
rigDrive nobodyrow 'keys DOWN\nturn\nshow PAGE\n'
rigHold "the row says the same once it is selected, with the place where an owner names one" nobodyrow "No contact is named for the account $( id -un )" "under Contacts"
rigDrive noasker 'keys n\nturn\nget SAID\nshow PAGE\n'
rigAssert "and nobody asks: no form opens" "$( rigIds noasker SAID.dialog )/$( rigLiveHolds noasker "no contact is named for this account" )" "/yes"
rigContact ada "Ada One" --keyword "login:$( id -un )"
rigDrive none 'rowids IDS\nshow PAGE\n'
rigAssert "with nothing asked the folder is empty" "$( rigIds none IDS )" ".."
rigHold "and says so in one sentence" none "You have not asked anything yet."

echo "-- 2. what was asked --"
rigFirst="$( rigAsk ada 'When is the hall lit?\nAnd the \"cellar\"?' )" || rigRefuse "no first ask"
## the name of an ask begins with its second, which is their order
sleep 1
rigSecond="$( rigAsk ada 'Who has the key?' )" || rigRefuse "no second ask"
rigAsk ben 'A question of somebody else' > /dev/null || rigRefuse "no ask of another person"
( cd "$rigWs" && "${rigEnv[@]}" MDAT_SPAWN_AGENT=magic-coordinator bash "$rigPackage/sh-scripts/DistroAgentsItems.fn.sh" --answer-inbox-inquiry --team-member magic-coordinator "$rigFirst.md" --text "From dusk to dawn." ) > "$rigTmp/answer.out" 2>&1 \
	|| rigRefuse "the answer could not be written: $( < "$rigTmp/answer.out" )"
rigDrive list 'rowids IDS\nshow PAGE\n'
rigAssert "it lists what this person asked, the newest first, and nobody else’s" "$( rigIds list IDS )" ".. $rigSecond $rigFirst"
rigHold "the table says what, the kind and where each stands" list "Who has the key?" "When is the hall lit?" "Question" "Waiting to be taken up" "Answered"

echo "-- 3. the one selected --"
rigDrive open 'keys DOWN\nturn\nshow PAGE\n'
rigHold "one that waits says so, with the words" open "where it stands" "Waiting to be taken up" "Your words" "Who has the key?"
rigAssert "and shows no answer" "$( rigLiveHolds open "The answer" )" "no"
rigDrive done 'keys DOWN DOWN\nturn\nshow PAGE\n'
rigHold "an answered one gives the words and the answer whole, who answered and when" done "And the \"cellar\"?" "The answer" "From dusk to dawn." "answered by" "magic-coordinator" "answered on"

echo "-- 4. an answer is new until it is read --"
rigHold "the table and the ask selected both say that it is not read" done "Answered, not read"
rigDrive wait 'keys DOWN\nturn\nkeys v\nturn\nshow PAGE\nkeys DOWN\nturn\nshow NEXT\n'
rigAssert "one that waits has no answer to mark, and the key says so on the screen, until the next key" "$( grep -c '^PAGE.*it has no answer yet' "$rigOut" ),$( grep -c '^NEXT.*it has no answer yet' "$rigOut" )" "1,0"
rigDrive mark 'keys DOWN DOWN\nturn\nkeys v\nwait action 60\nturn\nwait list 60\nturn\nshow PAGE\n'
rigAssert "marked, it is new no longer" "$( rigLiveHolds mark "not read" ),$( rigLiveHolds mark "Answered" )" "no,yes"
rigAssert "the rig portal says the same of it" "$( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" asks-read <<< '{"person":{"account":"ada","name":"ada","tier":"tier-contact"},"role":"","arguments":{}}' \
	| python3 -c 'import json, sys ; print([[itemData["state"], itemData.get("isSeen")] for itemData in json.load(sys.stdin)["arguments"]["items"]])' )" "[['open', False], ['answered', True]]"

echo "-- 5. a question asked here --"
rigDrive form 'keys n\nturn\nget SAID\nshow PAGE\nkeys TAB ENTER\nturn\nget EMPTY\nshow PAGE\n'
rigHold "n opens the form, which says who asks and where the answer comes" form "Ask the team" "as the contact named for your account" "What I Asked, here and in the Hub"
rigAssert "an empty question is not sent: the form stays" "$( rigIds form EMPTY.dialog | cut -d: -f1 )/$( rigLiveHolds form "nothing is asked: no words are typed" )" "asked-ask/yes"
rigDrive send 'keys n\nturn\nkeys W h y SPACE " $ x " SPACE ? TAB ENTER\nturn\nwait action 60\nturn\nwait list 60\nturn\nrowids IDS\nshow PAGE\n'
rigAssert "sent, it stands first in the list" "$( rigIds send IDS | awk '{ print NF, $3, $4 ; }' )" "4 $rigSecond $rigFirst"
rigDrive again 'keys n\nturn\nkeys D o n e TAB ENTER\nturn\nwait action 60\nturn\nshow TOLD\nkeys ESC\nturn\nkeys n\nturn\nkeys TAB ENTER\nturn\nshow PAGE\n'
rigHold "a box says that the team has it, and where the answer comes" again "Your question" "The team has your question."
rigHold "after one was sent the form is empty again" again "nothing is asked: no words are typed"
rigHold "with its words, waiting to be taken up" send 'Why "$x" ?' "Waiting to be taken up"
rigAssert "the rig portal shows the same words, as typed, to the same person, and the team who asked" "$( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" asks-read <<< '{"person":{"account":"ada","name":"ada","tier":"tier-contact"},"role":"","arguments":{}}' \
	| python3 -c 'import json, sys ; print(json.load(sys.stdin)["arguments"]["items"][1]["text"])' )/$( grep -l -r -F 'Asked by: the contact ada, tier-contact of the team.' "$rigStore/inboxes/magic-coordinator" | wc -l | tr -d ' ' )" 'Why "$x" ?/4'

echo "-- 6. what the admins decide --"
mkdir -p "$rigWs/.local/agents/rig-portal/state"
cat > "$rigTmp/hub-frame.json" <<'RIG_FRAME'
{"person-request-drop": {"command": "command-done", "arguments": {}},
"requests-read": {"command": "requests-found", "arguments": {"requests": [{"id": "person-request:1", "kind": "person-request", "name": "ben", "note": "ada", "account": "ada", "text": "the address is taken", "since": "2001-01-02T09:00:00Z", "action": "person-drop", "state": "failed", "answer": "yes", "arguments": {"id": "ben"}}]}},
"requests-own": {"command": "requests-found", "arguments": {"requests": [
{"id": "feature-request:1", "kind": "feature", "title": "Files of the rig", "text": "For the hall", "asked": "2099-01-02T09:00:00Z", "state": "open", "answer": "", "answered": "", "by": "", "outcome": "waiting"},
{"id": "person-request:1", "kind": "person", "title": "ben", "text": "", "asked": "2001-01-02T09:00:00Z", "state": "answered", "answer": "the address is taken", "answered": "", "by": "", "outcome": "failed", "action": "person-drop", "act": ""}]}}}
RIG_FRAME
python3 -B "$rigPackage/sh-test/check-fixtures/rig-hub-console.py" "$rigWs/.local/agents/rig-portal/state" "$rigTmp/hub-frame.json" & rigHub=$!
for _ in 1 2 3 4 5 6 7 8 9 10 ; do [ ! -S "$rigWs/.local/agents/rig-portal/state/console.sock" ] || break ; sleep 0.3 ; done
rigDrive decided 'rowids IDS\nshow PAGE\nkeys DOWN\nturn\nshow WAITS\n'
rigAssert "they stand among the asks by their moment" "$( rigIds decided IDS | awk '{ print $2, $NF ; }' )" "feature-request:1 person-request:1"
rigHold "the table says what each is and what came of it" decided "New feature" "An admin decides" "Change of a person or a role" "It could not be done"
rigHold "the one selected shows what was written for it" decided "Your words" "For the hall"
rigDrive taken 'keys END\nturn\nshow PAGE\nkeys d\nturn\nget BOX\nkeys ENTER\nturn\nwait action 60\nturn\nshow DONE\n'
rigHold "an act on a person says which, and why it failed" taken "Asks to remove the access of this person" "the address is taken"
rigAssert "d takes it off the list, once that was confirmed" "$( rigIds taken BOX.dialog | cut -d: -f1 )/$( grep -c -x -F -- "$( id -un ) person-request-drop {\"request\": \"person-request:1\"}" "$rigTmp/hub-frame.json.asked" )" "request-drop/1"
rigDrive kept 'keys DOWN\nturn\nkeys d\nturn\nget BOX\nshow PAGE\n'
rigAssert "a feature is not taken back, and the key says so" "$( rigIds kept BOX.dialog )/$( rigLiveHolds kept "only a request about a person is taken off" )" "/yes"
kill "$rigHub" ; wait "$rigHub" 2> /dev/null || :
rm -f "$rigWs/.local/agents/rig-portal/state/console.sock"

echo "-- 7. a question that cannot be left --"
chmod 500 "$rigStore/inboxes/magic-coordinator/incoming"
rigDrive refused 'keys n\nturn\nkeys S t a y TAB ENTER\nturn\nwait action 60\nturn\nbox SAID\nkeys ESC\nturn\nkeys n\nturn\nshow PAGE\n'
chmod 700 "$rigStore/inboxes/magic-coordinator/incoming"
rigHold "a question that cannot be left with the team is said to have failed" refused "The question failed" "nothing was asked"
rigHold "and what was typed stands in the form again" refused "Ask the team" "Stay"

echo
echo "AgentsManagerScreenAskedLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
