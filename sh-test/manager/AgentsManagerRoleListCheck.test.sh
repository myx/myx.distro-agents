#!/usr/bin/env bash
## Behavioural check on `--manager-role-list`: the roles of the person at a console, and what one role opens there, through the real operation, the real service of the Hub and its real programs.
## Held: with no Hub on the host, or no person named for the account, it prints nothing and does not fail; each role comes once for all it is held for and once a product; a role in the whole team from tier-admin up opens all;
## any other opens what the Hub gives that role, and nothing the Hub lacks; a role the person does not hold is refused.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerRoleListCheck )" || exit 1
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
rigEnv=( env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
rigContacts(){ ## the operation, its words... -- as the owner at this console, who alone gives a tier
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigRoles(){ ## [role] -- the answer in roles.out, its errors in roles.err, its status in rigStatus
	rigStatus=0
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --manager-role-list "$@" ) > "$rigTmp/roles.out" 2> "$rigTmp/roles.err" || rigStatus=$?
}
rigHas(){ ## a row, its fields apart by a space -- yes where the answer holds it whole
	tr '\t' ' ' < "$rigTmp/roles.out" | grep -q -x -F -- "$1" && echo yes || echo no
}

mkdir -p "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:alpha\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nDeclares: magic-team:product:beta\n' > "$rigWs/source/myx/proj.two/project.inf"
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id kay --name "Kay Client" --organisation acme --reached-by magic-tester --tier tier-contact --scope-tier alpha=tier-admin --scope-tier beta=tier-admin --email kay@example.org

echo "-- 1. where no role is known --"
rigRoles
rigAssert "with no Hub on this host nothing is printed, and it is no failure" "$rigStatus/$( wc -c < "$rigTmp/roles.out" | tr -d ' ' )/$( wc -c < "$rigTmp/roles.err" | tr -d ' ' )" "0/0/0"
rigRoles tier-admin:\*
rigAssert "a role asked for there is refused with the reason" "$rigStatus/$( grep -c 'ERROR: --manager-role-list: no Hub was started on this host' "$rigTmp/roles.err" )" "1/1"
rigRoles one two
rigAssert "two roles are refused with the syntax" "$rigStatus/$( grep -c 'syntax is --manager-role-list' "$rigTmp/roles.err" )" "1/1"

mkdir -p "$rigWs/.local/agents/rig-portal/state"
( cd "$rigWs" && exec "${rigEnv[@]}" python3 -B "$rigPackage/sh-lib/rig/AgentsRigPortalService.py" --listen 127.0.0.1:0 --path /rig/portal --commands "$rigPackage/sh-lib/rig/rig-portal-commands.list" --state-root "$rigWs/.local/agents/rig-portal/state" \
	--model-program "$rigPackage/sh-lib/rig/AgentsRigPortalModel.sh" --tool-program "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" --console-program "$rigPackage/sh-lib/rig/AgentsRigPortalConsolePerson.sh" ) > "$rigTmp/service.out" 2>&1 &
rigServicePid=$!
for rigTry in 1 2 3 4 5 6 7 8 9 10 ; do grep -q LISTENING "$rigTmp/service.out" && break ; sleep 1 ; done
grep -q LISTENING "$rigTmp/service.out" || rigRefuse "the service did not start: $( < "$rigTmp/service.out" )"

rigRoles
rigAssert "with nobody named for the account nothing is printed, and it is no failure" "$rigStatus/$( wc -c < "$rigTmp/roles.out" | tr -d ' ' )/$( wc -c < "$rigTmp/roles.err" | tr -d ' ' )" "0/0/0"

echo "-- 2. a person who holds a tier for two products --"
rigContacts --collect-contact --id kay --name "Kay Client" --organisation acme --reached-by magic-tester --tier tier-contact --scope-tier alpha=tier-admin --scope-tier beta=tier-admin --email kay@example.org --keyword "login:$( id -un )"
rigRoles
rigAssert "each role comes once for all it is held for and once a product" "$rigStatus/$( awk -F '\t' '{ print $1 " " $2 " " $4 " " $6; }' "$rigTmp/roles.out" | tr '\n' ';' )" \
	"0/role tier-contact:* tier-contact whole;role tier-admin:* tier-admin part;role tier-admin:product-alpha tier-admin part;role tier-admin:product-beta tier-admin part;"
rigRoles tier-admin:product-alpha
rigAssert "a role for one product is a narrow one, and one row says so" "$rigStatus/$( grep '^acting' "$rigTmp/roles.out" | tr '\t' ' ' )" "0/acting tier-admin:product-alpha some"
rigAssert "it opens what the Hub gives it: the sessions, the board, a message to a session" "$( rigHas 'opens read --manager-session-active-list' )/$( rigHas 'opens read --manager-team-data-read board' )/$( rigHas 'opens act --manager-session-message' )" "yes/yes/yes"
rigAssert "and nothing that the Hub lacks, nor the Dashboard, which is of the whole rig" "$( rigHas 'opens read --manager-keys-list' )/$( rigHas 'opens act --manager-config-set' )/$( rigHas 'opens read --manager-dashboard-read' )" "no/no/no"
rigAssert "the help of the keys stays, and so does the choice of a role" "$( rigHas 'opens command help' )/$( rigHas 'opens command act-as' )" "yes/yes"
rigAssert "of the groups it shows the one product" "$( awk -F '\t' '$1 == "shown" && $2 == "group" { printf "%s;", $3; }' "$rigTmp/roles.out" )" "product:alpha;"
rigRoles tier-owner:\*
rigAssert "a role the person does not hold is refused" "$rigStatus/$( wc -c < "$rigTmp/roles.out" | tr -d ' ' )/$( grep -c 'the role is not held now' "$rigTmp/roles.err" )" "1/0/1"

echo "-- 3. an admin of the whole team --"
rigContacts --collect-contact --id kay --name "Kay Client" --organisation acme --reached-by magic-tester --tier tier-admin --scope-tier alpha=tier-admin --scope-tier beta=tier-admin --email kay@example.org --keyword "login:$( id -un )"
rigRoles tier-admin:\*
rigAssert "the role in the whole team opens all, what the Hub lacks too" "$rigStatus/$( grep '^acting' "$rigTmp/roles.out" | tr '\t' ' ' )/$( rigHas 'opens read --manager-keys-list' )/$( rigHas 'opens act --manager-session-join' )" "0/acting tier-admin:* all/yes/yes"
rigAssert "of the panels it closes those of the owner, not those of its tier" "$( rigHas 'closes panel tokens' )/$( rigHas 'closes panel sessions' )" "yes/no"

echo "AgentsManagerRoleListCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
