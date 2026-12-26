#!/usr/bin/env bash
## AgentsRigPortalModelCheck -- the programs that read a rig for its portal, run on a scratch rig: who sees which group, session and question, and what an opened session shows to whom.
## The cases are in AgentsRigPortalModelCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalModel.sh" ] || rigRefuse "the model program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalModelCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
rigAgents="$rigTmp/ws/.local/agents"

mkdir -p "$rigTmp/ws/.local/.agents" "$rigAgents/members/keeper-x" "$rigAgents/spawned" "$rigAgents/pending" "$rigAgents/sessions" "$rigAgents/live" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/bin" "$rigTmp/data/board/running"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigAgents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigAgents/members/keeper-x/keeper-x.basic.md"
## no process of this machine is seen, and no process of the rig lives
printf '#!/bin/sh\nexit 0\n' > "$rigTmp/bin/ps" && chmod +x "$rigTmp/bin/ps" || rigRefuse "the stand-in for ps could not be made"
cd "$rigTmp/ws" || exit 1
rigEnv=( env -i AGENTS_REGISTRY_HOUSEKEEPING=1 MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )

rigContacts(){ ## the operation, its words...
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( cat "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-organisation --id other --name "Other House"
rigContacts --collect-product --id rmm2 --name "Remote manager"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id ivy --name "Ivy Admin" --organisation acme --tier tier-admin --reached-by keeper-x
rigContacts --collect-contact --id hal --name "Hal Client" --organisation acme --tier tier-client --reached-by keeper-x
rigContacts --collect-contact --id gil --name "Gil Lower" --organisation acme --tier tier-client --scope-tier rmm2=tier-contact --reached-by keeper-x
rigContacts --collect-contact --id ada --name "Ada Scoped" --organisation acme --scope-tier rmm2=tier-client --reached-by keeper-x
rigContacts --collect-contact --id ben --name "Ben Contact" --organisation acme --reached-by keeper-x
rigContacts --collect-contact --id eve --name "Eve Elsewhere" --organisation other --reached-by keeper-x

## The text of a spawn record is on stdin. The writer stands in a file, so no quoting layer sits between.
cat > "$rigTmp/session-write.sh" <<'RIGWRITE'
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnScope.decl.include" || exit 1
AgentsSpawnRecordWrite "$1" "$1" || exit 1
[ "$2" = - ] || AgentsToolsSpawnScopeIndexAdd "$MMDAPP/.local/agents/spawned/$1/$1.spawn.md"
RIGWRITE
rigSession(){ ## folder, session id, name, product or -
	mkdir -p "$rigAgents/spawned/$1" "$rigAgents/sessions/$2/control"
	printf 'state: running\nstate-at: 2026-11-20 10:00 +0200\nreason: the rig says so\nseq: 1\n' > "$rigAgents/sessions/$2/control/state"
	{
		printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nworkspace: ws\nowner: keeper-x\nstatus: spawn-started\nstarted-at: 2026-11-20 10:00 +0200\nsession-comment: %s\n' "$2" "$1" "$rigHost" "$3"
		[ "$4" = - ] || printf 'item-products: %s\n' "$4"
		printf -- '---\n\n# Spawn session: %s\n' "$2"
	} | "${rigEnv[@]}" bash "$rigTmp/session-write.sh" "$1" "$4" > /dev/null 2> "$rigTmp/session.err" || rigRefuse "the session $2 could not be written: $( cat "$rigTmp/session.err" )"
}
rigSession box1 s-one 'Care for the "fleet" \ north' rmm2
rigSession box2 s-two "Night build" -
printf '# Checklist\n\n- [x] Read the fleet\n- [ ] Restart it\n' > "$rigAgents/spawned/box1/keeper-x.checklist.md"

printf -- '---\ntype: task\nowner: keeper-x\ndate: 2026-11-20 10:00 +0200\n---\n\n# Restart the fleet\n' | rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigTmp/data" rigOwnerHome="$rigTmp/home" rigOwnerBoardPut running task-20261120T0800Z-fleet.md || rigRefuse "the item could not be written"
rigAsk(){ ## addressee, file for the id -- the question on stdin
	"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-pending-reply-open keeper-x --to "$1" --session-id s-one --kind question --item task-20261120T0800Z-fleet --address-to "$1" > "$2" 2> "$rigTmp/ask.err" || rigRefuse "the question to $1 could not be written: $( cat "$rigTmp/ask.err" )"
}
printf 'May the "fleet" be restarted tonight?\n' | rigAsk human-owner "$rigTmp/ask-owner"
printf 'Which address do you prefer?\n' | rigAsk ada "$rigTmp/ask-ada"

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalModelCheck.py" "$rigPackage" "$rigTmp"
