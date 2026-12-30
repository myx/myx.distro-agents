#!/usr/bin/env bash
## Behavioural check on the folder Requests of the console’s Pending Questions, run rather than read, through the real dispatcher, the real service of the Hub and its real programs.
## Held: with no Hub on the host the folder does not stand there, and a person who is no admin does not see it either; an admin gets the three kinds of request, each with who asks, the words and what is done with it;
## an answer given here counts with the one given in the Hub, and the act is then done; a request is dismissed here; and what a stranger wrote sends no control character to the terminal.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenRequestsLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigPackage/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
rigServicePid=""
trap '[ -z "$rigServicePid" ] || kill "$rigServicePid" 2> /dev/null ; rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"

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
	printf '%b' "size 130 40\\nturn\\nwait list 20\\nat @pending\\nwait list 60\\nwait count 60\\nturn\\nat @pending requests\\nwait list 60\\nturn\\n$2" | rigLiveDrive
}
rigPending(){ ## tag -- Pending Questions itself, once its numbers are read
	rigLiveWhere "$1"
	printf 'turn\nwait list 20\nat @pending\nwait list 60\nwait count 60\nturn\nrowids IDS\nget SAID\nshow PAGE\n' | rigLiveDrive
}
rigEnv=( env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
rigContacts(){ ## the operation, its words... -- as the owner at this console, who alone gives a tier
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}

rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id kay --name "Kay Admin" --organisation acme --reached-by magic-tester --tier tier-client --email kay@example.org
rigContacts --collect-contact --id ivy --name "Ivy Admin" --organisation acme --reached-by magic-tester --tier tier-admin --email ivy@example.org
rigContacts --collect-contact --id ian --name "Ian Admin" --organisation acme --reached-by magic-tester --tier tier-admin --email ian@example.org
rigContacts --collect-contact --id hal --name "Hal Client" --organisation acme --reached-by magic-tester --tier tier-client --email hal@example.org

echo "-- 1. where nothing is to be seen --"
rigPending nohub
rigAssert "with no Hub on this host the folder does not stand there, and no read failed" "$( rigIds nohub IDS | tr ' ' '\n' | grep -c -x requests )/$( rigIds nohub SAID.counters | grep -o "requests=[0-9]*" )/$( rigLiveHolds nohub "A read failed" )" "0/requests=0/no"

## the requests as the service keeps them, which AgentsRigPortalCheck holds
mkdir -p "$rigWs/.local/agents/rig-portal/state"
printf '{"new@example.org":{"provider":"google","note":"I mend \\u001b]0;taken\\u0007the lamps","since":"2026-12-29T10:00:00Z"}}' > "$rigWs/.local/agents/rig-portal/state/access-requests.json"
printf '{"feature-request:1":{"person":"hal","name":"Hal Client","keyword":"feature:dim","title":"Dim the lamp","note":"For the hall","since":"2026-12-29T11:00:00Z"}}' > "$rigWs/.local/agents/rig-portal/state/feature-requests.json"
printf '{"person-request:1":{"command":"person-drop","arguments":{"id":"ian"},"by":"ivy","since":"2026-12-29T12:00:00Z","state":"open","stamp":"","answers":{"ivy":"yes"}},"person-request:2":{"command":"person-suspend","arguments":{"id":"ian","act":"suspend"},"by":"ivy","since":"2026-12-29T13:00:00Z","state":"open","stamp":"","answers":{"ivy":"yes"}}}' > "$rigWs/.local/agents/rig-portal/state/person-requests.json"
( cd "$rigWs" && exec "${rigEnv[@]}" python3 -B "$rigPackage/sh-lib/rig/AgentsRigPortalService.py" --listen 127.0.0.1:0 --path /rig/portal --commands "$rigPackage/sh-lib/rig/rig-portal-commands.list" --state-root "$rigWs/.local/agents/rig-portal/state" \
	--model-program "$rigPackage/sh-lib/rig/AgentsRigPortalModel.sh" --tool-program "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" --console-program "$rigPackage/sh-lib/rig/AgentsRigPortalConsolePerson.sh" ) > "$rigTmp/service.out" 2>&1 &
rigServicePid=$!
for rigTry in 1 2 3 4 5 6 7 8 9 10 ; do grep -q LISTENING "$rigTmp/service.out" && break ; sleep 1 ; done
grep -q LISTENING "$rigTmp/service.out" || rigRefuse "the service did not start: $( < "$rigTmp/service.out" )"

rigPending nobody
rigAssert "nor where no contact is named for the account" "$( rigIds nobody IDS | tr ' ' '\n' | grep -c -x requests )/$( rigIds nobody SAID.counters | grep -o "requests=[0-9]*" )/$( rigLiveHolds nobody "A read failed" )" "0/requests=0/no"
rigContacts --collect-contact --id kay --name "Kay Admin" --organisation acme --reached-by magic-tester --keyword "login:$( id -un )"
rigPending client
rigAssert "nor for a person below tier-admin" "$( rigIds client IDS | tr ' ' '\n' | grep -c -x requests )/$( rigIds client SAID.counters | grep -o "requests=[0-9]*" )/$( rigLiveHolds client "A read failed" )" "0/requests=0/no"
rigContacts --collect-contact --id kay --name "Kay Admin" --organisation acme --reached-by magic-tester --tier tier-admin

echo "-- 2. what waits --"
rigPending home
rigAssert "an admin has the folder in Pending Questions" "$( rigIds home IDS | tr ' ' '\n' | grep -c -x requests )/$( rigIds home SAID.counters | grep -o "requests=[0-9]*" )" "1/requests=4"
rigDrive list 'rowids IDS\nshow PAGE\n'
rigAssert "it holds the requests of the Hub, and all of them" "$( rigIds list IDS | wc -w | tr -d ' ' )" "5"
rigHold "the table says who asks, for what, and where it stands" list "new@example.org" "Asks for access" "Hal Client" "Asks for the feature Dim the lamp" "Asks to suspend this person" "open"
rigDrive rows 'keys DOWN\nturn\nshow PAGE\nkeys DOWN\nturn\nshow PAGE\nkeys DOWN\nturn\nshow PAGE\nkeys DOWN\nturn\nshow PAGE\n'
rigHold "one for access gives the way of the sign-in, the words, and how the person is let in" rows "signed in with" "google" "the lamps" "add the address to a contact"
rigAssert "and nothing of it that a terminal obeys" "$( LC_ALL=C grep -c "$( printf '\033]0;taken' )" "$rigTmp/screen-rows.out" )" "0"
rigHold "one for a feature gives the keyword to give" rows "feature:dim" "For the hall" "give the contact that keyword"
rigHold "one the admins decide says who asks, what it is about and how it is decided" rows "asked by" "ivy" "What it is about" "suspend" "more than half of the admins"

echo "-- 3. what is done with each --"
rigDrive wrong 'keys DOWN\nturn\nkeys y\nturn\nget SAID\nshow PAGE\n'
rigAssert "one for access takes no yes, and the key says where it is given" "$( rigIds wrong SAID.dialog )/$( rigLiveHolds wrong "it is given under Contacts, or dismissed here" )" "/yes"
rigDrive other 'keys DOWN DOWN DOWN\nturn\nkeys d\nturn\nget SAID\nshow PAGE\n'
rigAssert "one that another person asked for is not taken back" "$( rigIds other SAID.dialog )/$( rigLiveHolds other "only who asked takes it back" )" "/yes"
rigDrive refuse 'keys DOWN DOWN DOWN\nturn\nkeys j\nturn\nshow PAGE\nget ASK\nkeys ENTER\nturn\nwait action 90\nturn\nshow PAGE\nwait list 60\nturn\nrowids IDS\nshow PAGE\n'
rigAssert "a refusal is asked about before it is sent" "$( rigIds refuse ASK.dialog | cut -d: -f1 )" "request-refuse"
rigHold "a refusal is kept, and it waits for the others" refuse "It waits for the other admins and owners" "you refused"
rigAssert "nothing failed, and no row moved" "$( rigLiveHolds refuse "The answer failed" )/$( rigIds refuse IDS | tr " " "\n" | tail -1 )" "no/person-request:2"
rigDrive agree 'keys DOWN DOWN DOWN DOWN\nturn\nkeys y\nturn\nkeys ENTER\nturn\nwait action 90\nturn\nshow PAGE\nwait list 60\nturn\nrowids IDS\nshow PAGE\n'
rigHold "an answer that completes the count says that it is done" agree "It was agreed and is done"
rigAssert "and the act is done: that contact is suspended, by both of them, and the one refused is not removed" "$( ( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --contact-record ian ) > "$rigTmp/ian.out" ; grep -c "^is-suspended: yes" "$rigTmp/ian.out" )/$( grep -c "ivy.*kay\|kay.*ivy" "$rigTmp/ian.out" )" "1/1"
rigDrive drop 'keys DOWN\nturn\nkeys d\nturn\nshow PAGE\nkeys ENTER\nturn\nwait action 90\nturn\nwait list 60\nturn\nrowids IDS\nshow PAGE\n'
rigHold "a dismissal says what it means" drop "cannot ask again for 30 days"
rigAssert "and the request is off the list, here and in the Hub" "$( rigIds drop IDS | grep -c access: )/$( grep -c '"dropped"' "$rigWs/.local/agents/rig-portal/state/access-requests.json" )" "0/1"

kill "$rigServicePid" ; wait "$rigServicePid" 2> /dev/null ; rigServicePid=""
rigDrive gone 'show PAGE\n'
rigHold "where the service ended since, the folder says so" gone "does not run on this host"

echo
echo "AgentsManagerScreenRequestsLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
