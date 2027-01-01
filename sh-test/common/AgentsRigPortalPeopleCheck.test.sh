#!/usr/bin/env bash
## AgentsRigPortalPeopleCheck -- people and accounts through the rig portal, run, not read: who may add, change and remove whom, and what a person does with the own account.
## The cases are in AgentsRigPortalPeopleCheck.py, beside this file. This part makes the scratch rig, and then takes the account of this machine out of it, so no case passes as the human-owner. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
for rigTool in python3 ssh-keygen ; do command -v "$rigTool" > /dev/null || rigRefuse "this machine has no $rigTool" ; done
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalPeopleCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigDistroWorkspace "$rigWs" farm || rigRefuse "the scratch workspace could not be made"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/home" "$rigTmp/data" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_ACCESS_PROJECTS=farm/web-lamp\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in keeper-x magic-coordinator ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf '%s\n' '---' "name: $rigMember" 'description: rig member' '---' > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
rigDistroProject "$rigWs" farm web-lamp "Declares: magic-team:part:lamp:data/portal magic-team:access:data/access.list"$'\n' || rigRefuse "the project web-lamp could not be made"
mkdir -p "$rigWs/source/farm/web-lamp/data/portal"
printf 'part\tLamp\tlight\nfeature\tlamp-dim\tnobody\ttier-admin\tDim the lamp\tMakes it darker\nfeature\tlamp-power\tnobody\ttier-owner\tPower\tCuts it\ncall\tdim\twrite\tlamp-dim\n' > "$rigWs/source/farm/web-lamp/data/portal/part.list"
printf 'role:lighting\ttitle\tLighting\nrole:lighting\trequires\tfeature:lamp-dim\nrole:power\trequires\tfeature:lamp-power\nkeyword\tx:lamp-id:\ttext\tone\ttier-admin\tLamp number\n' > "$rigWs/source/farm/web-lamp/data/access.list"
cd "$rigWs" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )
rigContacts(){ ## the operation, its words...
	"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-organisation --id lamps --name "Lamp Works"
rigContacts --collect-product --id rmm2 --name "Remote manager"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --owner yes --tier tier-owner --email boss@example.org --reached-by keeper-x
rigContacts --collect-contact --id olga --name "Olga Second" --organisation acme --tier tier-owner --email olga@example.org --reached-by keeper-x
rigContacts --collect-contact --id ivy --name "Ivy Admin" --organisation acme --tier tier-admin --email ivy@example.org --reached-by keeper-x
rigContacts --collect-contact --id ian --name "Ian Admin" --organisation acme --tier tier-admin --email ian@example.org --reached-by keeper-x
rigContacts --collect-contact --id kim --name "Kim Project" --organisation acme --tier tier-contact --scope-tier rmm2=tier-admin --email kim@example.org --reached-by keeper-x
rigContacts --collect-contact --id hal --name "Hal Client" --organisation acme --role Buyer --tier tier-client --scope-tier rmm2=tier-client --email hal@example.org --email hal.two@example.org --reached-by keeper-x
## two standing permissions, written by the owner of the record, one with an end
"${rigEnv[@]}" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionRecord.decl.include" \
	&& AgentsToolsContactsAccessAllowAdd hal "contact:Read:$( AgentsToolsPermissionEscape "/rig/a, b/**" ):human-owner:20261223T000000Z" "/rig/a, b/**" \
	&& AgentsToolsContactsAccessAllowAdd hal "contact:Edit:/rig/x/**:olga:20261223T010203Z:20270102T030405Z" "/rig/x/**"' > "$rigTmp/contacts.out" 2>&1 || rigRefuse "the permissions of the rig could not be written: $( < "$rigTmp/contacts.out" )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=nobody-on-this-rig\nMDAT_ACCESS_PROJECTS=farm/web-lamp\n' > "$rigWs/.local/.agents/magic-team.agent.env"

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalPeopleCheck.py" "$rigPackage" "$rigTmp"
