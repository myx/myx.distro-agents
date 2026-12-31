#!/usr/bin/env bash
## Behavioural check on the acts on a person at the console’s Contacts, run rather than read, through the real dispatcher, the real service of the Hub and its real programs.
## Held: a contact is added, changed, suspended, let in and removed on the page, each after its plan, and the record says so after each; what a person has stands with the way it came, and so do the holders of a keyword; what a person or a role sees in the Hub stands too;
## an act on an admin waits for the other admins as a request of the Hub; what is not to be done is refused with its reason; no value of a person stands in the words of a call; and with no service the page stays readable.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenContactActsLiveCheck )" || exit 1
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
rigLines(){ ## drive, pattern -- how many lines of the frames of that drive match the pattern, as grep -E reads it
	grep -c -E -- "$2" "$rigTmp/screen-$1.out" || :
}
rigDrive(){ ## tag, the contact, the rest of the script as printf text -- the screen at Contacts, on that row
	rigLiveWhere "$1"
	printf '%b' "size 130 50\\nturn\\nwait list 20\\nat @contacts\\nwait list 60\\nturn\\nselect $2\\nturn\\n$3" | rigLiveDrive
}
rigEnv=( env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
rigContacts(){ ## the operation, its words... -- as the owner at this console, who alone gives a tier
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigRecord(){ ## contact, field -- that field of the record, as its owner prints it
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --contact-record "$1" ) 2> /dev/null | LC_ALL=C sed -n "s/^$2: //p" | sed -n 1p
}

rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id kay --name "Kay Admin" --organisation acme --reached-by magic-tester --tier tier-admin --email kay@example.org --keyword "login:$( id -un )"
rigContacts --collect-contact --id ivy --name "Ivy Admin" --organisation acme --reached-by magic-tester --tier tier-admin --email ivy@example.org
rigContacts --collect-contact --id ian --name "Ian Admin" --organisation acme --reached-by magic-tester --tier tier-admin --email ian@example.org
rigContacts --collect-contact --id ora --name "Ora Owner" --organisation acme --reached-by magic-tester --tier tier-owner --email ora@example.org
## a project that brings a role and a feature
mkdir -p "$rigWs/source/farm/barn/data"
printf 'Name: farm\n' > "$rigWs/source/farm/repository.inf"
printf 'Name: farm/barn\nDeclares: magic-team:access:data/access.list\n' > "$rigWs/source/farm/barn/project.inf"
printf 'feature\tbarn-see\ttier-client\ttier-admin\tSee the barn\tOpens it\nrole:barn-hand\ttitle\tHand of the barn\nrole:barn-hand\tprovides\tfeature:barn-see\n' > "$rigWs/source/farm/barn/data/access.list"
rigContacts --access-projects
rigContacts --access-project-approve farm/barn "$( LC_ALL=C grep -o -E '[0-9a-f]{64}' "$rigTmp/contacts.out" | sed -n 1p )"

echo "-- 1. with no service --"
rigDrive nohub ivy 'keys v\nturn\nwait plan 120\nturn 3\nshow BOX\n'
rigAssert "the box says why, and the page stays readable" "$( rigLines nohub '^BOX[|].*It is not known: no Hub was started on this host' ) $( rigLiveHolds nohub 'Ian Admin' )" "1 yes"

mkdir -p "$rigWs/.local/agents/rig-portal/state"
( cd "$rigWs" && exec "${rigEnv[@]}" python3 -B "$rigPackage/sh-lib/rig/AgentsRigPortalService.py" --listen 127.0.0.1:0 --path /rig/portal --commands "$rigPackage/sh-lib/rig/rig-portal-commands.list" --state-root "$rigWs/.local/agents/rig-portal/state" \
	--model-program "$rigPackage/sh-lib/rig/AgentsRigPortalModel.sh" --tool-program "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" --console-program "$rigPackage/sh-lib/rig/AgentsRigPortalConsolePerson.sh" ) > "$rigTmp/service.out" 2>&1 &
rigServicePid=$!
for rigTry in 1 2 3 4 5 6 7 8 9 10 ; do grep -q LISTENING "$rigTmp/service.out" && break ; sleep 1 ; done
grep -q LISTENING "$rigTmp/service.out" || rigRefuse "the service did not start: $( < "$rigTmp/service.out" )"

echo "-- 2. a contact is added --"
rigDrive add kay 'keys n\nturn\nget FORM\nkeys Z o e SPACE N e w TAB z o e @ e x a m p l e . o r g ENTER\nturn 3\nget PLAN\nshow PLAN\nkeys ENTER\nturn 3\nwait action 120\nwait list 60\nturn 4\nrowids IDS\nget DONE\nshow DONE\n'
rigAssert "n opens the form, and its plan says each value" "$( rigLiveVal FORM dialog add | cut -d: -f1 ) $( rigLiveVal PLAN dialog add | cut -d: -f1 ) $( rigLines add '^PLAN[|].*Name: none +-> +Zoe New' ) $( rigLines add '^PLAN[|].*zoe@example.org' )" "contact-add contact-add-plan 1 1"
rigAssert "the contact is recorded, and stands in the list" "$( rigRecord zoe-new display-name )/$( rigRecord zoe-new tier )/$( sed -n 's/^IDS=//p' "$rigTmp/screen-add.out" | tr ' ' '\n' | grep -c -x zoe-new )" "Zoe New/tier-contact/1"
rigAssert "neither the name nor the address stands in the words of a call" "$( rigLiveCalls '^--manager-contact-add$' add ) $( rigLiveCalls 'example.org' add )" "1 0"

echo "-- 3. its details are changed --"
rigDrive change zoe-new 'keys c\nturn\nwait plan 120\nturn 3\nshow FORM\nkeys ENTER\nturn 3\nget SAME\nshow SAME\nkeys TAB TAB TAB N u r s e ENTER\nturn 3\nshow PLAN\nkeys ENTER\nturn 3\nwait action 120\nwait list 60\nturn 4\nshow DONE\n'
rigAssert "the form stands with what is recorded" "$( rigLines change '^FORM[|].*║ +Zoe New +║' ) $( rigLines change '^FORM[|].*║ +zoe@example.org +║' )" "1 1"
rigAssert "with nothing changed it stays, and says so" "$( rigLiveVal SAME dialog change | cut -d: -f1 ) $( rigLines change '^SAME[|].*nothing is changed' )" "contact-save 1"
rigAssert "the plan holds the one value that changes, and the rest stays on the record" "$( rigLines change '^PLAN[|].*Position: none +-> +Nurse' ) $( rigLines change '^PLAN[|].*Name: ' ) $( rigRecord zoe-new role )/$( rigRecord zoe-new display-name )/$( rigRecord zoe-new email )" "1 0 Nurse/Zoe New/zoe@example.org"

echo "-- 4. suspended, and let in --"
rigDrive suspend zoe-new 'keys s\nturn\nwait plan 120\nturn 3\nget PLAN\nshow PLAN\nkeys ENTER\nturn 3\nwait action 120\nwait list 60\nturn 4\nshow DONE\n'
rigAssert "the plan says what it does and what the person has now" "$( rigLiveVal PLAN dialog suspend | cut -d: -f1 ) $( rigLines suspend '^PLAN[|].*signed out at once' ) $( rigLines suspend '^PLAN[|].*Tier for the team: tier-contact' )" "contact-suspend-plan 1 1"
rigAssert "the record and the list say so" "$( rigRecord zoe-new is-suspended ) $( rigLines suspend '^DONE[|].*>Zoe New +suspended' )" "yes 1"
rigDrive admit zoe-new 'keys s\nturn\nwait plan 120\nturn 3\nget PLAN\nkeys ENTER\nturn 3\nwait action 120\nwait list 60\nturn 4\nshow DONE\n'
rigAssert "the same key lets the person in again" "$( rigLiveVal PLAN dialog admit | cut -d: -f1 ) $( rigRecord zoe-new is-suspended | grep -c yes )" "contact-admit-plan 0"

echo "-- 5. what a person has, and who has a keyword --"
rigDrive access kay 'keys v\nturn\nwait plan 120\nturn 3\nshow BOX\n'
rigAssert "the box holds the tier and each keyword with the way it came" "$( rigLines access '^BOX[|].*Tier for the team: tier-admin' ) $( rigLines access "^BOX[|].*Keyword login:$( id -un )" ) $( rigLines access '^BOX[|].*given to this person' )" "1 1 1"
rigDrive holders kay 'keys h\nturn\nget WORD\nkeys TAB DOWN SPACE ENTER\nturn\nwait plan 120\nturn 3\nshow BOX\n'
rigAssert "a keyword of the contact is chosen, and its holders stand with the way" "$( rigLiveVal WORD dialog holders | cut -d: -f1 ) $( rigLines holders '^BOX[|].*Kay Admin \(kay\)' ) $( rigLines holders "^BOX[|].*login:$( id -un ): given to this person" )" "contact-word 1 1"
rigDrive nobody kay 'keys h\nturn\nkeys r o l e : n i g h t ENTER\nturn\nwait plan 120\nturn 3\nshow BOX\n'
rigAssert "one that nobody has says so" "$( rigLines nobody '^BOX[|].*Nobody has it' )" "1"

mkdir -p "$rigWs/source/farm/shed"
printf 'Name: farm/shed\nDeclares: magic-team:product:shed\n' > "$rigWs/source/farm/shed/project.inf"
rigContacts --collect-contact --id zoe-new --name "Zoe New" --organisation acme --reached-by magic-tester --scope-tier shed=tier-client
rigDrive equal ian 'keys l\nturn\nwait plan 120\nturn 3\nshow BOX\n'
rigAssert "one whose tier is not below that of this account is refused with the reason" "$( rigLines equal '^BOX[|].*It is not known: the tier of the person is not below yours' )" "1"
rigDrive seen zoe-new 'keys l\nturn\nwait plan 120\nturn 3\nget BOX\nshow BOX\n'
rigAssert "what a person of a lower tier sees opens at once, with the tier, the role shown and the others, the lists, the workspaces and the people" "$( rigLiveVal BOX dialog seen | cut -d: -f1 ) $( rigLines seen '^BOX[|].*Tier: tier-contact' ) $( rigLines seen '^BOX[|].*Role shown: Contact: < All >' ) $( rigLines seen '^BOX[|].*Other roles: Client: shed' ) $( rigLines seen '^BOX[|].*Lists: .*sessions' ) $( rigLines seen '^BOX[|].*\(organisation:acme\)' ) $( rigLines seen '^BOX[|].*Zoe New \(zoe-new\)' )" "contact-look 1 1 1 1 1 1"

rigContacts --collect-contact --id zoe-new --name "Zoe New" --organisation acme --reached-by magic-tester --keyword role:barn-hand
rigDrive role zoe-new 'keys v\nturn\nwait plan 120\nturn 3\nshow BOX\n'
rigAssert "a role stands with its title, and the feature it opens with the chain it came by" "$( rigLines role '^BOX[|].*Role Hand of the barn \(role:barn-hand\)' ) $( rigLines role '^BOX[|].*Feature See the barn: open' ) $( rigLines role '^BOX[|].*feature:barn-see: role:barn-hand' )" "1 1 1"
rigDrive rolelook zoe-new 'keys l\nturn\nget WHICH\nkeys DOWN SPACE ENTER\nturn\nwait plan 120\nturn 3\nget BOX\nshow BOX\n'
rigAssert "with a role held it asks which, the person first, and shows what the role alone sees" "$( rigLiveVal WHICH dialog rolelook | cut -d: -f1 ) $( rigLiveVal BOX dialog rolelook | cut -d: -f1 ) $( rigLines rolelook '^BOX[|].*contact +role:barn-hand' ) $( rigLines rolelook '^BOX[|].*It is not known' )" "contact-view contact-look 1 0"
rigAssert "a feature that no keyword decided says from which tier it opens" "$( rigLines access '^BOX[|].*by default it opens from the tier tier-client' )" "1"

echo "-- 6. what is refused, and what waits --"
rigDrive owner ora 'keys s\nturn\nwait plan 120\nturn 3\nshow PLAN\nkeys ENTER\nturn 3\nshow STILL\n'
rigAssert "a person this account may not change is refused in the plan, and nothing is sent" "$( rigLines owner '^PLAN[|].*Nothing is written: the account of this console may not change this person' ) $( rigLiveCalls '^--manager-contact-suspend' owner ) $( rigRecord ora is-suspended | grep -c yes )" "1 0 0"
rigDrive locked ora 'keys c\nturn\nwait plan 120\nturn 3\nshow FORM\n'
rigAssert "and so does the form of the details" "$( rigLines locked '^FORM[|].*Nothing is written: the account of this console may not change this person' )" "1"
rigDrive admin ian 'keys d\nturn\nwait plan 120\nturn 3\nshow PLAN\nkeys y e s ENTER\nturn 3\nwait action 120\nturn 4\nshow DONE\n'
rigAssert "the plan on an admin says that the admins decide" "$( rigLines admin '^PLAN[|].*The admins decide on this together' )" "1"
rigAssert "it waits as a request of the Hub, and the admin stays" "$( rigLiveHolds admin 'It waits for the other admins' ) $( grep -c '"person-drop"' "$rigWs/.local/agents/rig-portal/state/person-requests.json" ) $( rigRecord ian tier )" "yes 1 tier-admin"
rigDrive own kay 'keys d\nturn\nwait plan 120\nturn 3\nshow PLAN\nkeys y e s ENTER\nturn 3\nshow DONE\n'
rigAssert "the own account is not removed here" "$( rigLines own '^PLAN[|].*Nothing is written: the account of this console may not change this person' ) $( rigLiveCalls '^--manager-contact-drop' own ) $( rigRecord kay tier )" "1 0 tier-admin"
rigDrive none acme 'keys d\nturn\nget SAID\nshow SAID\n'
rigAssert "an organisation is no person" "$( rigLiveVal SAID dialog none )/$( rigLiveHolds none 'for a contact, not for what is selected' )" "/yes"

echo "-- 7. removed --"
rigDrive wordless zoe-new 'keys d\nturn\nwait plan 120\nturn 3\nkeys ENTER\nturn 3\nget STILL\nshow STILL\n'
rigAssert "without the word nothing is done" "$( rigLiveVal STILL dialog wordless | cut -d: -f1 ) $( rigLiveCalls '^--manager-contact-drop' wordless ) $( rigRecord zoe-new tier )" "contact-drop-plan 0 tier-contact"
rigDrive drop zoe-new 'keys d\nturn\nwait plan 120\nturn 3\nkeys y e s ENTER\nturn 3\nwait action 120\nwait list 60\nturn 4\nshow DONE\n'
rigAssert "the access goes and the record stays" "$( rigRecord zoe-new display-name )/$( rigRecord zoe-new tier )/$( rigRecord zoe-new email | grep -c @ )" "Zoe New/tier-moot/0"

kill "$rigServicePid" ; wait "$rigServicePid" 2> /dev/null ; rigServicePid=""

echo
echo "AgentsManagerScreenContactActsLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
