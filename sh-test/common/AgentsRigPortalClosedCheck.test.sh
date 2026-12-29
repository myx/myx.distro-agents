#!/usr/bin/env bash
## AgentsRigPortalClosedCheck -- the closed sessions of a rig, as its portal shows them, run on a scratch rig: the pages, their order, and what each person is told.
## The cases and the sessions they read are in AgentsRigPortalClosedCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"

. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalClosedCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/agents/members/magic-coordinator" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/pending" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/live" "$rigWs/.local/temp" "$rigHome" "$rigData" "$rigTmp/bin" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
for rigName in keeper-x magic-coordinator ; do
	printf '%s\n' '---' "name: $rigName" 'description: rig member' '---' > "$rigWs/.local/agents/members/$rigName/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigName/$rigName.basic.md"
done
printf '#!/bin/sh\nexit 0\n' > "$rigTmp/bin/ps" && chmod +x "$rigTmp/bin/ps" || rigRefuse "the stand-in for ps could not be made"
## a stand-in awk notes each product map that is built, and the real awk runs
rigAwk="$( command -v awk )" || rigRefuse "this machine has no awk"
printf '#!/bin/sh\ncase "$*" in *AgentsContactsProductMap.awk*) echo map >> %q ;; esac\nexec %q "$@"\n' "$rigTmp/map.count" "$rigAwk" > "$rigTmp/bin/awk" && chmod +x "$rigTmp/bin/awk" || rigRefuse "the stand-in for awk could not be made"
cd "$rigWs" || exit 1
rigEnv=( env -i AGENTS_REGISTRY_HOUSEKEEPING=1 MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" )
rigContacts(){ ## the operation, its words...
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
for rigName in rmm2 zeta page ; do
	rigContacts --collect-product --id "$rigName" --name "Product $rigName"
done
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id ivy --name "Ivy Admin" --organisation acme --tier tier-admin --reached-by keeper-x
rigContacts --collect-contact --id lou --name "Lou Lowered" --organisation acme --tier tier-owner --scope-tier rmm2=tier-client --reached-by keeper-x
rigContacts --collect-contact --id ada --name "Ada Scoped" --organisation acme --scope-tier rmm2=tier-client --reached-by keeper-x
rigContacts --collect-contact --id pam --name "Pam Pages" --organisation acme --scope-tier page=tier-client --reached-by keeper-x

## Spawn records of stdin, one a block: a line with the run, then the record, then a line `.`; each session is then closed by the index's own writer, with the end word of its block’s first line.
cat > "$rigTmp/session-close.sh" <<'RIGWRITE'
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnScope.decl.include" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionClosedAppend.decl.include" || exit 1
while IFS=$'\t' read -r runName endWord ; do
	recordText=""
	while IFS= read -r recordLine && [ "$recordLine" != . ] ; do recordText+="$recordLine"$'\n' ; done
	if [ -n "$recordText" ] ; then
		mkdir -p "$MMDAPP/.local/agents/spawned/$runName" || exit 1
		AgentsSpawnRecordWrite "$runName" "$runName" <<< "$recordText" || exit 1
		AgentsToolsSpawnScopeIndexAdd "$MMDAPP/.local/agents/spawned/$runName/$runName.spawn.md"
	fi
	AgentsToolsSessionClosedAppend "$runName" "$endWord" - || exit 1
done
RIGWRITE

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalClosedCheck.py" "$rigPackage" "$rigTmp"
