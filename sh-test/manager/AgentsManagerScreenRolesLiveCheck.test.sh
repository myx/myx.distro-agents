#!/usr/bin/env bash
## Behavioural check on the choice of a role in the console, run rather than read, through the real dispatcher, the real service of the Hub and its real programs.
## Held: with no Hub on the host the choice says why there is none; the box offers the whole console and each role held; a role for one product leaves the levels, the numbers, the rows and the commands of that role alone,
## and the menu bar says it; the whole console comes back with no role; an owner of the whole team keeps every level; a role that is not held any more leaves what is shown as it was; an answer that comes after the role was given up says nothing; and roles that are known later, as of a Hub that starts, are offered by the same screen.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenRolesLiveCheck )" || exit 1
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
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}
rigHasId(){ ## drive, tag, id -- yes where the level holds a row of that id
	case " $( rigIds "$1" "$2" ) " in *" $3 "*) echo yes ;; *) echo no ;; esac
}
rigBar(){ ## drive, tag -- what the menu bar of that frame says of the role
	sed -n "s/^$2[|]//p" "$rigTmp/screen-$1.out" | sed -n 1p | grep -o -E '(Acting as|Asking for) [A-Za-z]+: [^ ]+( [A-Za-z]+ >)?' || :
}
rigDrive(){ ## tag, the script as printf text -- a screen whose roles are read
	rigLiveWhere "$1"
	printf '%b' "size 150 44\\nturn\\nwait list 20\\nwait role 60\\nturn\\n$2" | rigLiveDrive
}
rigEnv=( env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
rigContacts(){ ## the operation, its words... -- as the owner at this console, who alone gives a tier
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}

mkdir -p "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:alpha\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nDeclares: magic-team:product:beta\n' > "$rigWs/source/myx/proj.two/project.inf"
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id kay --name "Kay Client" --organisation acme --reached-by magic-tester --tier tier-contact --scope-tier alpha=tier-admin --email kay@example.org --keyword "login:$( id -un )"
rigContacts --collect-contact --id mia --name "Mia Client" --organisation acme --reached-by magic-tester --tier tier-contact --scope-tier beta=tier-client --email mia@example.org

echo "-- 1. where no role is known --"
rigDrive nohub 'keys W\nturn\nget SAID\nrowids ROOT\nshow PAGE\n'
rigAssert "with no Hub the choice opens no box and says why" "$( rigIds nohub SAID.dialogTitle )/$( rigIds nohub SAID.notice | grep -c 'No role is known here: the rig portal does not run on this host' )/$( rigLiveHolds nohub "A read failed" )" "/1/no"
rigAssert "the console is whole" "$( rigHasId nohub ROOT dashboard )/$( rigHasId nohub ROOT settings )" "yes/yes"

mkdir -p "$rigWs/.local/agents/rig-portal/state"
( cd "$rigWs" && exec "${rigEnv[@]}" python3 -B "$rigPackage/sh-lib/rig/AgentsRigPortalService.py" --listen 127.0.0.1:0 --path /rig/portal --commands "$rigPackage/sh-lib/rig/rig-portal-commands.list" --state-root "$rigWs/.local/agents/rig-portal/state" \
	--model-program "$rigPackage/sh-lib/rig/AgentsRigPortalModel.sh" --tool-program "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" --console-program "$rigPackage/sh-lib/rig/AgentsRigPortalConsolePerson.sh" ) > "$rigTmp/service.out" 2>&1 &
rigServicePid=$!
for rigTry in 1 2 3 4 5 6 7 8 9 10 ; do grep -q LISTENING "$rigTmp/service.out" && break ; sleep 1 ; done
grep -q LISTENING "$rigTmp/service.out" || rigRefuse "the service did not start: $( < "$rigTmp/service.out" )"

echo "-- 2. a role for one product --"
rigDrive part 'rowids WHOLE\nat @products\nwait list 60\nturn\nrowids ALLPRODUCTS\nat @dashboard\nwait list 60\nturn\nrowids PANELS\nat\nkeys W\nturn\nget BOX\nbox BOX\nkeys DOWN DOWN SPACE ENTER\nturn\nshow ASKED\nwait role 60\nturn\nshow ACTING\nrowids ROOT\nget ROOT\nat @products\nwait list 60\nturn\nrowids PRODUCTS\nat @dashboard\nwait list 60\nturn\nrowids NOPANELS\nkeys W\nturn\nkeys UP UP SPACE ENTER\nturn\nat\nturn\nrowids BACK\nshow BACK\n'
rigAssert "the box offers the whole console first, then each role held" "$( rigIds part BOX.dialogTitle )/$( rigIds part BOX.dialogOptions )" "Act As/role=,tier-contact:*,tier-admin:product-alpha"
rigAssert "until the answer is there the menu bar says what is asked for, then what is shown" "$( rigBar part ASKED )/$( rigBar part ACTING )" "Asking for Admin: alpha/Acting as Admin: alpha"
rigAssert "the levels the Hub lacks, or does not give this role, are gone, the others stay" \
	"$( for rigRoot in settings consoles manuals magic-team ; do printf '%s:%s ' "$rigRoot" "$( rigHasId part ROOT "$rigRoot" )" ; done )" "settings:no consoles:no manuals:no magic-team:yes "
rigAssert "the panels, which count the whole rig, are not of this role" "$( rigHasId part PANELS sessions )/$( rigHasId part NOPANELS sessions )" "yes/no"
rigAssert "of two products it shows its one" "$( rigIds part ALLPRODUCTS )/$( rigIds part PRODUCTS )" ".. alpha beta/.. alpha"
rigAssert "no role is the whole console again, and the menu bar says nothing" "$( [ "$( rigIds part BACK )" = "$( rigIds part WHOLE )" ] && echo same || echo other )/$( rigBar part BACK )" "same/"

echo "-- 3. an owner of the whole team --"
rigContacts --collect-contact --id kay --name "Kay Client" --organisation acme --reached-by magic-tester --tier tier-owner --scope-tier alpha=tier-admin --email kay@example.org --keyword "login:$( id -un )"
## from the second choice on the tool program refuses a role in the words of the operation, as for one taken away meanwhile
printf '%s\n' 'case "$*" in "--manager-role-list "*) echo "⛔ ERROR: --manager-role-list: the role is not held now" >&2 ; exit 1 ;; esac' "exec bash $( printf '%q' "$rigTools" ) \"\$@\"" > "$rigTmp/taken.sh"
rigDrive all "rowids WHOLE\nkeys W\nturn\nkeys DOWN SPACE ENTER\nturn\nwait role 60\nturn\nshow ACTING\nrowids ROOT\ntools bash $rigTmp/taken.sh\nkeys W\nturn\nkeys DOWN SPACE ENTER\nturn\nwait role 60\nget LOST\nturn\nshow LOST\n"
rigAssert "the owner of the whole team keeps every level" "$( rigBar all ACTING )/$( [ "$( rigIds all ROOT )" = "$( rigIds all WHOLE )" ] && echo same || echo other )" "Acting as Owner: < All >/same"
rigAssert "a role that is refused leaves the one shown, and says why" "$( rigBar all LOST )/$( rigIds all LOST.notice )" "Acting as Owner: < All >/Act as: the role is not held now"
printf '%s\n' 'case "$*" in "--manager-role-list "*) sleep 3 ; echo "⛔ ERROR: --manager-role-list: the role is not held now" >&2 ; exit 1 ;; esac' "exec bash $( printf '%q' "$rigTools" ) \"\$@\"" > "$rigTmp/late.sh"
rigDrive late "tools bash $rigTmp/late.sh\nkeys W\nturn\nkeys DOWN SPACE ENTER\nturn\nshow ASKED\nkeys W\nturn\nkeys UP SPACE ENTER\nturn\nshow GIVENUP\nwait role 60\nturn\nget LATE\nshow LATE\n"
rigAssert "an answer that comes after the role was given up says nothing" "$( rigBar late ASKED )/$( rigBar late GIVENUP )/$( rigBar late LATE )/$( rigIds late LATE.notice )" "Asking for Owner: < All >///"
printf '%s\n' 'case "$*" in --manager-role-list) exit 0 ;; esac' "exec bash $( printf '%q' "$rigTools" ) \"\$@\"" > "$rigTmp/none.sh"
rigLiveWhere later
printf '%b' "size 150 44\ntools bash $rigTmp/none.sh\nturn\nwait list 20\nwait role 60\nturn\ntools bash $rigTools\nkeys W\nturn\nget FIRST\nwait role 60\nturn\nkeys W\nturn\nget SECOND\n" | rigLiveDrive
rigAssert "roles that are known later are offered by the same screen" "$( rigIds later FIRST.dialogTitle )/$( rigIds later SECOND.dialogTitle )" "/Act As"

echo "AgentsManagerScreenRolesLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
