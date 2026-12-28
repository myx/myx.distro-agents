#!/usr/bin/env bash
## AgentsRigPortalDispatchCheck -- the board as the rig portal shows it, run on a scratch rig: which items each person sees, what is told of them, and what is asked of the coordinator.
## The cases are in AgentsRigPortalDispatchCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalDispatch.exec.include" ] || rigRefuse "the command is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalDispatchCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/agents/members/magic-coordinator" "$rigWs/.local/temp" "$rigHome" "$rigData" "$rigTmp/bin" || exit 1
## a stand-in awk notes each product map that is built, and the real awk runs
rigAwk="$( command -v awk )" || rigRefuse "this machine has no awk"
printf '#!/bin/sh\ncase "$*" in *AgentsContactsProductMap.awk*) echo map >> %q ;; esac\nexec %q "$@"\n' "$rigTmp/map.count" "$rigAwk" > "$rigTmp/bin/awk" && chmod +x "$rigTmp/bin/awk" || rigRefuse "the stand-in for awk could not be made"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
for rigName in keeper-x magic-coordinator ; do
	printf '%s\n' '---' "name: $rigName" 'description: rig member' '---' > "$rigWs/.local/agents/members/$rigName/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigName/$rigName.basic.md"
done
cd "$rigWs" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" )
rigContacts(){ ## the operation, its words...
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-product --id rmm2 --name "Remote manager"
rigContacts --collect-product --id zeta --name "Zeta"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id ivy --name "Ivy Admin" --organisation acme --tier tier-admin --reached-by keeper-x
rigContacts --collect-contact --id hal --name "Hal Client" --organisation acme --tier tier-client --reached-by keeper-x
rigContacts --collect-contact --id gil --name "Gil Lower" --organisation acme --tier tier-client --scope-tier rmm2=tier-contact --reached-by keeper-x
rigContacts --collect-contact --id ada --name "Ada Scoped" --organisation acme --scope-tier rmm2=tier-client --reached-by keeper-x
rigContacts --collect-contact --id kim --name "Kim Project" --organisation acme --scope-tier rmm2=tier-admin --scope-tier zeta=tier-client --reached-by keeper-x
rigContacts --collect-contact --id ben --name "Ben Contact" --organisation acme --reached-by keeper-x

rigOwnerBoardReady || rigRefuse "the board could not be made"
rigItem(){ ## state, name, header lines, title
	printf -- '---\ntype: task\nowner: keeper-x\ndate: 2026-01-01 10:00 +0200\n%s\n---\n\n# %s\n\nThe text of the item, secret-body.\n' "$3" "$4" | rigOwnerBoardPut "$1" "$2.md" || rigRefuse "the item $2 could not be written"
}
rigItem running task-20260101T1000Z-fleet 'item-products: rmm2' 'Care for the "fleet" \ north'
rigItem blocked task-20260102T1000Z-zeta $'item-products: zeta\ncondition: waits for the secret-word of the vendor\nblocked-by: task-20260101T1000Z-fleet\nreview-by: magic-tester' 'Move Zeta'
rigItem backlog task-20260103T1000Z-inner $'track: inner\nreview-by: magic-architect\nblocked-by:  task-20260101T1000Z-fleet' 'The own work of the team'
rigItem backlog task-20260104T1000Z-both 'item-products: rmm2 zeta' 'Both products'

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalDispatchCheck.py" "$rigPackage" "$rigTmp"
