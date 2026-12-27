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
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalPeopleCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/home" "$rigTmp/data" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in keeper-x magic-coordinator ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf '%s\n' '---' "name: $rigMember" 'description: rig member' '---' > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
cd "$rigWs" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )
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
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=nobody-on-this-rig\n' > "$rigWs/.local/.agents/magic-team.agent.env"

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalPeopleCheck.py" "$rigPackage" "$rigTmp"
