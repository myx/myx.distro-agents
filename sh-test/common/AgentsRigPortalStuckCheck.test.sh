#!/usr/bin/env bash
## AgentsRigPortalStuckCheck -- what stands still on a rig, as its portal shows it, run on a scratch rig: which causes are rows, what each holds up, and what each person is told.
## The cases are in AgentsRigPortalStuckCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers. Offline.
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
rigTmp="$( rigTempDir AgentsRigPortalStuckCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/agents/members/magic-coordinator" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/pending" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/live" "$rigWs/.local/temp" "$rigHome" "$rigData" "$rigTmp/bin" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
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
rigContacts --collect-product --id rmm2 --name "Remote manager"
rigContacts --collect-product --id zeta --name "Zeta"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id ivy --name "Ivy Admin" --organisation acme --tier tier-admin --reached-by keeper-x
rigContacts --collect-contact --id ada --name "Ada Scoped" --organisation acme --scope-tier rmm2=tier-client --reached-by keeper-x

rigOwnerBoardReady || rigRefuse "the board could not be made"
rigItem(){ ## state, name, date, header lines, title
	printf -- '---\ntype: task\nowner: keeper-x\ndate: %s\n%s\n---\n\n# %s\n\nThe text of the item.\n' "$3" "$4" "$5" | rigOwnerBoardPut "$1" "$2.md" || rigRefuse "the item $2 could not be written"
}
rigItem running task-20261101T0800Z-engine '2026-11-01 08:00 +0200' 'item-products: rmm2' 'The engine'
rigItem backlog task-20261101T0900Z-base '2026-11-01 09:00 +0200' $'item-products: rmm2\ngroomed-at: 2026-11-05 10:00 +0200' 'The base'
rigItem blocked task-20261101T1000Z-mid '2026-11-01 10:00 +0200' $'item-products: rmm2\nblocked-by: task-20261101T0900Z-base.md' 'The middle'
rigItem blocked task-20261101T1100Z-top '2026-11-01 11:00 +0200' $'item-products: rmm2\nblocked-by: task-20261101T1000Z-mid' 'The top'
rigItem blocked task-20261101T1200Z-ztop '2026-11-01 12:00 +0200' $'item-products: zeta\nblocked-by: task-20261101T0900Z-base' 'Zebra hidden move'
rigItem blocked task-20261102T0800Z-loopa '2026-11-02 08:00 +0200' $'item-products: rmm2\nblocked-by: task-20261102T0900Z-loopb' 'Loop A'
rigItem blocked task-20261102T0900Z-loopb '2026-11-02 09:00 +0200' $'item-products: rmm2\nblocked-by: task-20261102T0800Z-loopa' 'Loop B'
rigItem blocked task-20261103T0800Z-wait '2026-11-03 08:00 +0200' $'item-products: rmm2\nblocked-by: task-20261101T0800Z-engine\nsession-id: s-idle\ncondition: waits for the engine' 'A wait on a running item'
rigItem blocked task-20261104T0800Z-lone '2026-11-04 08:00 +0200' $'item-products: rmm2\nblocked-by: task-gone' 'Lone'
rigItem review task-20261105T0800Z-rev '2026-11-05 08:00 +0200' $'item-products: rmm2\nreview-since-epoch: 1793000000\nreview-by: magic-tester' 'To be reviewed'
rigItem review task-20261105T0900Z-askrev '2026-11-05 09:00 +0200' $'item-products: rmm2\nresolved-at: 2026-11-06 10:00 +0200' 'Review asked'
rigItem blocked task-20261106T0800Z-zeta '2026-11-06 11:00 +0200' $'item-products: zeta\ncondition: waits for the secret-word' 'Zebra own wait'

## The text of a spawn record is on stdin. The writer stands in a file, so no quoting layer sits between.
cat > "$rigTmp/session-write.sh" <<'RIGWRITE'
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnScope.decl.include" || exit 1
AgentsSpawnRecordWrite "$1" "$1" || exit 1
AgentsToolsSpawnScopeIndexAdd "$MMDAPP/.local/agents/spawned/$1/$1.spawn.md"
RIGWRITE
rigRecord(){ ## folder, session id, owner, routine or -, status, started-at, session name, product
	mkdir -p "$rigWs/.local/agents/spawned/$1"
	{
		printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nworkspace: ws\nowner: %s\nstatus: %s\nstarted-at: %s\nsession-comment: %s\nitem-products: %s\n' "$2" "$1" "$rigHost" "$3" "$5" "$6" "$7" "$8"
		[ "$4" = - ] || printf 'routine: %s\n' "$4"
		printf -- '---\n\n# Spawn session: %s\n' "$2"
	} | "${rigEnv[@]}" bash "$rigTmp/session-write.sh" "$1" > /dev/null 2> "$rigTmp/session.err" || rigRefuse "the session $2 could not be written: $( < "$rigTmp/session.err" )"
}
rigRecord box-ask s-ask keeper-x - spawn-started '2026-11-07 09:00 +0200' 'Asks the owner' rmm2
rigRecord box-own s-own keeper-x - spawn-started '2026-11-07 09:10 +0200' 'Asks the client' rmm2
rigRecord box-wd s-wd keeper-x - spawn-started '2026-11-07 09:20 +0200' 'Asks and withdraws' rmm2
rigRecord box-rev s-rev keeper-x - spawn-started '2026-11-07 09:30 +0200' 'Asks for a review' rmm2
rigRecord box-zeta s-zeta keeper-x - spawn-started '2026-11-07 09:40 +0200' 'Zebra session' zeta
rigRecord box-idle s-idle keeper-x - spawn-started '2026-11-07 10:00 +0200' 'Night build' rmm2
rigRecord box-ok s-ok keeper-x nightly spawn-succeeded '2026-11-08 09:00 +0200' 'Good night' rmm2
rigRecord box-f1 s-f1 keeper-x nightly spawn-failed '2026-11-09 09:00 +0200' 'First failure' rmm2
rigRecord box-f2 s-f2 keeper-x nightly spawn-failed '2026-11-10 09:00 +0200' 'Second failure' rmm2
rigRecord box-zf s-zfail magic-coordinator zroutine spawn-failed '2026-11-10 10:00 +0200' 'Zebra failure' zeta
## a death and an end that was ordered: the status word of either says the other thing
rigRecord box-dead s-dead keeper-x weekly spawn-ended-without-close '2026-11-10 11:00 +0200' 'Died' rmm2
mkdir -p "$rigWs/.local/agents/sessions/s-dead/control" && printf 'box-dead member=keeper-x role=executor found=2026-11-10T10:00:00Z how=told\n' > "$rigWs/.local/agents/sessions/s-dead/control/dead" || rigRefuse "the death could not be written"
rigRecord box-kill s-kill keeper-x $'monthly\nkilled-by: boss' spawn-failed '2026-11-10 12:00 +0200' 'Ended by a person' rmm2

rigAsk(){ ## addressee, session, kind, item, name of the file for the id -- the question on stdin
	"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-pending-reply-open keeper-x --to "$1" --session-id "$2" --kind "$3" --item "$4" --address-to "$1" > "$rigTmp/$5" 2> "$rigTmp/ask.err" || rigRefuse "the question to $1 could not be written: $( < "$rigTmp/ask.err" )"
}
printf 'May the middle be restarted?\n' | rigAsk human-owner s-ask question task-20261101T1000Z-mid ask-one
printf 'Which address do you prefer?\n' | rigAsk ada s-own question task-20261103T0800Z-wait ask-ada
printf 'Is the top still wanted?\n' | rigAsk human-owner s-wd question task-20261101T1100Z-top ask-drop
printf 'Shall the zebra wait?\n' | rigAsk human-owner s-zeta question task-20261106T0800Z-zeta ask-zeta
printf 'Please accept it.\n' | rigAsk human-owner s-rev review task-20261105T0900Z-askrev ask-rev

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalStuckCheck.py" "$rigPackage" "$rigTmp"
