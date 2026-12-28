#!/usr/bin/env bash
## Behavioural check on the folder Foreign projects of the console’s Contacts and Pending Questions, run rather than read: the approval of a limited project by the human-owner, through the real dispatcher.
## Held: the folder stands in Contacts always, and in Pending Questions, with its number, while a project waits; it lists each limited project with its state, what waits first; the left window shows what the selected project declares, what is new and what is gone since its approval, and the calls that write;
## Enter asks before it approves, for the digest that was shown, and `d` before it takes an approval back; a project that cannot be approved says why; an account that is not the human-owner’s reads, and its approval is refused with the reason.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenProjectsLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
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
rigHold(){ ## what is asserted, drive, the words the frame holds...
	local holdName="$1" holdDrive="$2" holdWord holdMissing=""
	shift 2
	for holdWord in "$@" ; do
		[ "$( rigLiveHolds "$holdDrive" "$holdWord" )" = yes ] || holdMissing+="[$holdWord]"
	done
	rigAssert "$holdName" "$holdMissing" ""
}
rigDrive(){ ## tag, the rest of the script as printf text -- the screen in the folder, with its projects read
	rigLiveWhere "$1"
	printf '%b' "size 130 50\nturn\nat pending foreign-projects\nwait list 30\nturn\n$2" | rigLiveDrive
}
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	LC_ALL=C sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}
rigContacts(){ ## the operation, its words...
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) 2> "$rigTmp/contacts.err"
}
rigStates(){ ## each project with its state, as the store has them
	rigContacts --access-projects | LC_ALL=C awk -F '\t' '{ printf "%s%s:%s", ( NR > 1 ? " " : "" ), $1, $2 ; }'
}

mkdir -p "$rigWs/source/farm"
printf 'Name: farm\n' > "$rigWs/source/farm/repository.inf"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"

echo "-- 1. no project waits --"
rigLiveWhere none
printf '%b' 'turn\nwait count 30\nat pending\nwait list 20\nwait count 30\nturn\nrowids ROOT\nat @contacts foreign-projects\nwait list 30\nturn\nrowids IDS\nat @contacts\nwait list 20\nturn\nrowids HOME\nkeys DOWN DOWN\nturn\nwait focus 30\nturn\nshow PAGE\n' | rigLiveDrive
rigAssert "Foreign projects stands in Contacts, and not in Pending Questions, where none waits" "$( rigIds none HOME ) | $( rigIds none ROOT )" ".. holders foreign-projects | .."
rigAssert "with no foreign project the folder is empty" "$( rigIds none IDS )" ".."
rigHold "and says so in one sentence" none "No foreign project declares access rows or tools."

echo "-- 2. what waits, and what it declares --"
for rigProject in barn lamps ; do
	mkdir -p "$rigWs/source/farm/$rigProject/data/portal"
	printf 'Name: farm/%s\nDeclares: magic-team:access:data/access.list magic-team:part:%s:data/portal\n' "$rigProject" "$rigProject" > "$rigWs/source/farm/$rigProject/project.inf"
	printf 'feature\t%s-see\ttier-client\ttier-admin\tSee the %s\tOpens it\nrole:%s-hand\ttitle\tHand of the %s\nrole:%s-hand\tprovides\tfeature:%s-see\n' "$rigProject" "$rigProject" "$rigProject" "$rigProject" "$rigProject" "$rigProject" > "$rigWs/source/farm/$rigProject/data/access.list"
	printf 'part\tTools of %s\tline\ttier-client\ncall\thome\tread\ttier-client\nabout\thome\tShows all\ncall\tadd\twrite\t%s-see\nabout\tadd\tAdds one\n' "$rigProject" "$rigProject" > "$rigWs/source/farm/$rigProject/data/portal/part.list"
	printf 'echo "{}"\n' > "$rigWs/source/farm/$rigProject/data/portal/part.sh"
done
rigLiveWhere stands
printf '%b' 'turn\nwait count 30\nturn\nat pending\nwait list 20\nwait count 30\nturn\nrowids ROOT\nshow PAGE\n' | rigLiveDrive
rigAssert "while projects wait, the folder stands in Pending Questions" "$( rigIds stands ROOT )" ".. foreign-projects"
rigHold "with their number" stands "Foreign projects [2]"
rigDrive waits 'rowids IDS\nkeys DOWN\nturn\nwait view 30\nturn\nshow PAGE\n'
rigAssert "each foreign project has a row, by its name" "$( rigIds waits IDS )" ".. farm/barn farm/lamps"
rigHold "its state, what it declares, and the tool that writes" waits "Waits for your approval" "barn-see" "See the barn" "Hand of the barn" "Tools of barn" "Adds one" "write" "Files outside"
rigAssert "nothing of a project never approved is marked as new" "$( rigLiveHolds waits "new  " )" "no"

echo "-- 3. the approval --"
rigDrive asked 'keys DOWN\nturn\nwait view 30\nturn\nkeys ENTER\nturn\nget ASK\nbox BOX\nkeys TAB ENTER\nturn\n'
rigAssert "Enter asks first, naming the project" "$( rigLiveVal ASK dialogTitle asked )" "Approve: farm/barn"
rigHold "the box says that its tools run on this rig, and which of them write" asked "programs run on this" "Adds one"
rigAssert "Cancel approves nothing" "$( rigStates ) $( rigLiveCalls '^--manager-access-project-approve' asked )" "farm/barn:waiting farm/lamps:waiting 0"
rigDrive approved 'keys DOWN\nturn\nwait view 30\nturn\nkeys ENTER\nturn\nkeys ENTER\nwait action 30\nturn\nwait list 30\nturn\nrowids IDS\n'
rigAssert "OK approves that one, once" "$( rigStates ) $( rigLiveCalls '^--manager-access-project-approve farm/barn [0-9a-f]{64}$' approved )" "farm/barn:approved farm/lamps:waiting 1"
rigAssert "what waits stands first" "$( rigIds approved IDS )" ".. farm/lamps farm/barn"

echo "-- 4. a change after the approval --"
printf 'call\tburn\twrite\tbarn-see\nabout\tburn\tBurns all\n' >> "$rigWs/source/farm/barn/data/portal/part.list"
LC_ALL=C sed 's/^about.home.*$//' "$rigWs/source/farm/barn/data/portal/part.list" | LC_ALL=C grep -v -e '^$' -e 'home' > "$rigTmp/part.list" && cp "$rigTmp/part.list" "$rigWs/source/farm/barn/data/portal/part.list"
rigDrive changed 'rowids IDS\nkeys DOWN\nturn\nwait view 30\nturn\nshow PAGE\n'
rigHold "it says that it changed, who approved it, what is new and what is gone" changed "Changed since its approval" "new" "Burns all" "gone" "Shows all"
## the files change between the look and the approval: what was not shown is not approved
printf '#!/usr/bin/env bash\ncase "$1" in --manager-access-project-approve) printf "echo more\\n" >> "%s" ;; esac\nexec bash "%s" "$@"\n' "$rigWs/source/farm/barn/data/portal/part.sh" "$rigTools" > "$rigTmp/tools-raced"
rigDrive raced "tools bash $rigTmp/tools-raced\\nkeys DOWN\\nturn\\nwait view 30\\nturn\\nkeys ENTER\\nturn\\nkeys ENTER\\nwait action 30\\nturn\\nshow PAGE\\n"
rigHold "files that changed after the look are not approved, and it says why" raced "not the digest"
rigAssert "and the project stays changed" "$( rigStates )" "farm/barn:changed farm/lamps:waiting"

echo "-- 5. an approval taken back --"
rigDrive kept 'keys DOWN\nturn\nwait view 30\nturn\nkeys d\nturn\nget DROP\nkeys TAB ENTER\nturn\n'
rigAssert "d asks first, and Cancel takes nothing back" "$( rigLiveVal DROP dialogTitle kept ) $( rigStates )" "Take the approval back: farm/barn farm/barn:changed farm/lamps:waiting"
rigDrive dropped 'keys DOWN\nturn\nwait view 30\nturn\nkeys d\nturn\nkeys ENTER\nwait action 30\nturn\n'
rigAssert "OK takes it back" "$( rigStates )" "farm/barn:waiting farm/lamps:waiting"
rigDrive nodrop 'keys DOWN\nturn\nwait view 30\nturn\nkeys d\nturn\nget NONE\n'
rigAssert "a project with no approval has none to take back" "$( rigLiveVal NONE dialogTitle nodrop )" ""

echo "-- 6. what cannot be approved, and who may not --"
ln -s /etc/hosts "$rigWs/source/farm/barn/data/portal/hosts"
rigDrive link 'keys DOWN\nturn\nwait view 30\nturn\nkeys ENTER\nturn\nget NONE\nshow PAGE\n'
rigHold "a project that holds a link says why it cannot be approved" link "cannot be approved" "link"
rigAssert "and Enter opens no approval of it" "$( rigLiveVal NONE dialogTitle link )" ""
rm -f -- "$rigWs/source/farm/barn/data/portal/hosts"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=somebody-else\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigDrive other 'keys DOWN\nturn\nwait view 30\nturn\nkeys ENTER\nturn\nkeys ENTER\nwait action 30\nturn\nshow PAGE\n'
rigHold "another account is refused, with the reason" other "human-owner"
rigAssert "and nothing was approved" "$( rigStates )" "farm/barn:waiting farm/lamps:waiting"

echo
echo "AgentsManagerScreenProjectsLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
