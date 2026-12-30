#!/usr/bin/env bash
## AgentsRigPortalProductCheck -- the card of a product, as the rig portal and the console show it, run on a scratch rig: its facts, its counts, and what each person is told.
## The cases are in AgentsRigPortalProductCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"

. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalProductCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/agents/members/magic-coordinator" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/pending" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/live" "$rigWs/.local/temp" "$rigWs/source/myx/proj.one" "$rigHome" "$rigData" "$rigTmp/bin" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:rmm2\n' > "$rigWs/source/myx/proj.one/project.inf"
for rigName in keeper-x magic-coordinator ; do
	printf '%s\n' '---' "name: $rigName" 'description: rig member' '---' > "$rigWs/.local/agents/members/$rigName/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigName/$rigName.basic.md"
done
## no process of this machine is seen, and no process of the rig lives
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
rigContacts --collect-product --id rmm2 --name "Remote \"manager\"" --summary "Looks after routers" --jira RMM --jira OPS --confluence RMMDOC
rigContacts --collect-product --id zeta --name "Zeta"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id ada --name "Ada Scoped" --organisation acme --scope-tier rmm2=tier-client --reached-by keeper-x
## one is suspended, and one stands higher for the team than for the products
rigContacts --collect-contact --id sue --name "Sue Pended" --organisation acme --scope-tier rmm2=tier-admin --suspended yes --reached-by keeper-x
rigContacts --collect-contact --id low --name "Low Here" --organisation acme --tier tier-admin --scope-tier rmm2=tier-contact --scope-tier zeta=tier-contact --reached-by keeper-x
rigContacts --collect-contact --id con --name "Con Tact" --organisation acme --tier tier-contact --reached-by keeper-x
## the wiki has no site here
"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --agents-config-option magic-team --upsert JIRA_SITE acme.example.invalid > "$rigTmp/option.out" 2>&1 || rigRefuse "the site of the tracker was not written: $( < "$rigTmp/option.out" )"

rigOwnerBoardReady || rigRefuse "the board could not be made"
rigItem(){ ## state, name, header lines, title
	printf -- '---\ntype: task\nowner: keeper-x\ndate: 2026-11-01 08:00 +0200\n%s\n---\n\n# %s\n\nThe text of the item.\n' "$3" "$4" | rigOwnerBoardPut "$1" "$2.md" || rigRefuse "the item $2 could not be written"
}
rigItem running task-20261101T0800Z-engine 'item-products: rmm2' 'The engine'
rigItem backlog task-20261101T0900Z-base 'mdsc-select-projects: myx/proj.one' 'The base'
rigItem blocked task-20261101T1000Z-mid $'item-products: rmm2\nblocked-by: task-gone' 'The middle'
rigItem blocked task-20261101T1100Z-top $'item-products: rmm2\nblocked-by: task-gone-too' 'The top'
rigItem processed task-20261101T1200Z-done 'item-products: rmm2' 'Done'
rigItem blocked task-20261101T1300Z-zeta $'item-products: zeta\ncondition: waits for the secret-word' 'Zebra own wait'

## The text of a spawn record is on stdin. The writer stands in a file, so no quoting layer sits between.
cat > "$rigTmp/session-write.sh" <<'RIGWRITE'
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnScope.decl.include" || exit 1
AgentsSpawnRecordWrite "$1" "$1" || exit 1
AgentsToolsSpawnScopeIndexAdd "$MMDAPP/.local/agents/spawned/$1/$1.spawn.md"
RIGWRITE
rigRecord(){ ## session id, status, started-at, product
	mkdir -p "$rigWs/.local/agents/spawned/$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nworkspace: ws\nowner: keeper-x\nroutine: nightly-%s\nstatus: %s\nstarted-at: %s\nitem-products: %s\n---\n\n# Spawn session: %s\n' "$1" "$1" "$rigHost" "$1" "$2" "$3" "$4" "$1" |
		"${rigEnv[@]}" bash "$rigTmp/session-write.sh" "$1" > /dev/null 2> "$rigTmp/session.err" || rigRefuse "the session $1 could not be written: $( < "$rigTmp/session.err" )"
}
rigRecord s-ok spawn-succeeded '2026-11-08 09:00 +0200' rmm2
rigRecord s-bad spawn-failed '2026-11-09 09:00 +0200' rmm2
rigRecord s-zeta spawn-started '2026-11-10 09:00 +0200' zeta
rigRecord s-one spawn-started '2026-11-07 09:00 +0200' rmm2
rigRecord s-two spawn-started '2026-11-07 09:10 +0200' rmm2

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalProductCheck.py" "$rigPackage" "$rigTmp"
