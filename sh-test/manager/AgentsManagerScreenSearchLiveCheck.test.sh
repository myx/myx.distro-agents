#!/usr/bin/env bash
## Behavioural check on the root Search of the console’s Magic Team block, run rather than read, through the real dispatcher and the real programs of the Hub, with no Hub running.
## Held: one line of words finds people, projects and sessions, documents, talk and commands, each kind under its own heading with its number; a find shows what is known of it;
## a kind with no find says so, and one that fails says why and holds back no other; the same words stand ready for Jira and Confluence; and a person below tier-owner gets no talk, below tier-admin neither names nor help.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenSearchLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigPackage/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT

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
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	LC_ALL=C sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}
## the first kind is the list of the page, and the others come along with it
rigSettled='wait list 90\nturn 2\nwait also 90\nturn 2\nwait also 90\nturn 2\nwait also 90\nturn 2\n'
rigDrive(){ ## tag, the keys of the words, the rest of the script as printf text -- the screen in the root, with the words searched
	rigLiveWhere "$1"
	printf '%b' "size 130 50\\nturn\\nwait list 20\\nat @search\\nturn 2\\nselect ask\\nturn\\nkeys ENTER\\nturn\\nkeys $2 ENTER\\nturn 2\\n$rigSettled$3" | rigLiveDrive
}
rigEnv=( env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
rigCall(){ ## the words of the operation... -- what it printed, its errors too, then its exit status on a line
	local callStatus=0
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigFn" "$@" ) 2>&1 < /dev/null || callStatus=$?
	printf '%s\n' "$callStatus"
}
rigContacts(){ ## the operation, its words... -- as the owner at this console
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigOwner(){ ## the account that is the owner’s at this console
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$1" > "$rigWs/.local/.agents/magic-team.agent.env"
}

rigOwner "$( id -un )"
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id ada --name "Ada Quokka" --organisation acme --reached-by magic-tester --tier tier-admin --email ada@example.org --keyword "login:$( id -un )"
## the names are read with the declarations of the projects, so the workspace is a set-up one
rigDistroWorkspace "$rigWs" farm || rigRefuse "the scratch workspace could not be made"
rigLiveSkill magic-tester SKILL.md <<< $'---\nname: magic-tester\ndescription: rig member\n---'
mkdir -p "$rigWs/source/farm/barn/docs" "$rigStore/board/running"
printf 'Name: farm/barn\n' > "$rigWs/source/farm/barn/project.inf"
printf '# Barn\n\n## Order\n\nThe quokka of the barn restarts at night.\n' > "$rigWs/source/farm/barn/README.md"
printf -- '---\ntype: task\nowner: keeper-x\n---\n\n# A board item on the quokka\n\nIt waits.\n' > "$rigStore/board/running/task-20260101T0000Z-quokka.md"
rigLiveSession 11111111-1111-4111-8111-111111111111
( export MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigStore" ; . "$rigPackage/sh-lib/session/AgentsTools.SessionChat.decl.include" && printf 'The quokka is fed at dawn.\n' | AgentsToolsSessionChatAppend 11111111-1111-4111-8111-111111111111 magic-tester all - local own 2026-12-20T10:00:00Z ) || rigRefuse "the talk could not be written"

echo "-- 1. the operation --"
rigAssert "a kind it does not know, no words, and two letters are refused" "$( for rigWords in "smells quokka" "documents" "documents qu" ; do rigCall --manager-search $rigWords | tail -n 1 ; done | tr -d '\n' )" "111"
rigAssert "each kind answers with the frame of the Hub" "$( for rigKind in names documents talk help ; do rigCall --manager-search "$rigKind" quokka | sed -n 's/^{"command":"\([a-z-]*\)".*/\1/p' ; done | tr '\n' ' ' )" "names-found knowledge-found talk-found help-found "
rigAssert "a quote in the words is a character of them" "$( rigCall --manager-search documents 'the "quokka"' | tail -n 1 )" "0"

echo "-- 2. the page, for the owner --"
rigLiveWhere before
printf '%b' 'size 130 50\nturn\nwait list 20\nat @search\nturn 2\nrowids IDS\nshow PAGE\n' | rigLiveDrive
rigAssert "before a search the page holds the line that starts one, and nothing is sent" "$( rigIds before IDS ) $( rigLiveCalls '^--manager-search' before )" ".. ask 0"
rigDrive found 'q u o k k a' 'rowids IDS\nshow PAGE\nselect names:contact:ada\nturn 2\nshow ADA\nselect documents:0\nturn 2\nshow DOC\nselect talk:0\nturn 2\nshow TALK\n'
rigAssert "each kind has its heading, in this order, and its finds under it" "$( rigIds found IDS | tr ' ' '\n' | sed 's/:.*//' | uniq | tr '\n' ' ' )" ".. ask names documents talk help "
rigAssert "a heading has its number, and one with no find says so" "$( rigLines found '^PAGE[|].*People, projects and sessions \[1\]' ) $( rigLines found '^PAGE[|].*Talk \[1\]' ) $( rigLines found '^PAGE[|].*Commands: nothing found' )" "1 1 1"
rigAssert "each kind was asked once" "$( rigLiveCalls '^--manager-search [a-z]* quokka$' found )" "4"
rigAssert "a person shows the id and the tier" "$( rigLines found '^ADA[|].*Ada Quokka' | sed 's/^[1-9][0-9]*$/some/' ) $( rigLines found '^ADA[|].*tier-admin' )" "some 1"
rigAssert "a document shows where it stands and the words around" "$( rigLiveHolds found 'quokka of the barn restarts' )" "yes"
rigAssert "talk shows who said it, and the words" "$( rigLines found '^TALK[|]│magic-tester' ) $( rigLines found '^TALK[|]│.*quokka is fed at dawn' )" "1 1"
rigDrive open 'q u o k k a' 'select names:contact:ada\nturn\nkeys ENTER\nturn 2\nwait list 60\nturn 3\nget PERSON\n'
rigAssert "Enter on a person opens the contact" "$( rigLiveVal PERSON selected open )" "ada"
rigDrive said 'q u o k k a' 'select talk:0\nturn\nkeys ENTER\nturn 2\nwait list 60\nturn 3\nget SAID\n'
rigAssert "Enter on talk opens its session" "$( rigLiveVal SAID selected said )" "11111111-1111-4111-8111-111111111111"
rigDrive member 't e s t e r' 'select names:member:magic-tester\nturn\nkeys ENTER\nturn 2\nwait list 60\nturn 3\nget MEMBER\n'
rigAssert "a team member is no contact, and opens in Team Members" "$( rigLiveVal MEMBER selected member )" "magic-tester"
rigDrive help 'm a n a g e r - s e a r c h' 'show PAGE\n'
rigAssert "a word that nothing holds leaves every heading with its sentence" "$( rigLines help '^PAGE[|].*nothing found' | sed 's/^[1-9][0-9]*$/some/' )" "some"
rigDrive outside 'q u o k k a' 'at @outside\nturn 4\nwait list 60\nturn 2\nshow PAGE\n'
rigAssert "the same words are looked up in Jira and Confluence once that page is opened" "$( rigLiveCalls '^--manager-outside-search quokka$' outside )" "1"
rigDrive short 'q u' 'get FORM\nshow PAGE\n'
rigAssert "two letters stay in the form, and are not sent" "$( rigLiveVal FORM dialog short | cut -d: -f1 ) $( rigLiveCalls '^--manager-search' short )" "search-words 0"

echo "-- 3. for a person below --"
rigOwner nobody-here
rigDrive admin 'q u o k k a' 'rowids IDS\n'
rigAssert "an admin gets no talk" "$( rigIds admin IDS | tr ' ' '\n' | sed 's/:.*//' | uniq | tr '\n' ' ' )" ".. ask names documents help "
rigOwner "$( id -un )"
rigContacts --collect-contact --id ada --name "Ada Quokka" --organisation acme --reached-by magic-tester --tier tier-client
rigOwner nobody-here
rigDrive client 'q u o k k a' 'rowids IDS\nshow PAGE\n'
rigAssert "a client gets the documents alone, and none of a project not held" "$( rigIds client IDS ) $( rigLiveHolds client 'restarts at night' )" ".. ask documents no"
rigOwner "$( id -un )"
rigContacts --collect-contact --id ada --name "Ada Quokka" --organisation acme --reached-by magic-tester --drop-keyword "login:$( id -un )"
rigOwner nobody-here
rigDrive unnamed 'q u o k k a' 'show PAGE\n'
rigAssert "an account that no contact is named for is told so" "$( rigLiveHolds unnamed 'no contact is named for the account' )" "yes"

echo
echo "AgentsManagerScreenSearchLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
