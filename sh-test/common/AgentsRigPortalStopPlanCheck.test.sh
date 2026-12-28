#!/usr/bin/env bash
## AgentsRigPortalStopPlanCheck -- what a stop of one session would reach, as the rig portal tells it, run on a scratch rig: the runs named, their state, and that nothing is written by the look.
## The cases are in AgentsRigPortalStopPlanCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalStopPlanCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigAgents="$rigTmp/ws/.local/agents"
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
mkdir -p "$rigTmp/ws/.local/.agents" "$rigAgents/members/keeper-x" "$rigAgents/spawned" "$rigAgents/pending" "$rigAgents/sessions" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/bin" "$rigTmp/data" || exit 1
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigAgents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigAgents/members/keeper-x/keeper-x.basic.md"
## no process of this machine is seen, and nothing is sent
printf '#!/bin/sh\nexit 0\n' > "$rigTmp/bin/ps" && printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/ps" "$rigTmp/bin/curl" || rigRefuse "the stand-ins for ps and curl could not be made"
cd "$rigTmp/ws" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_COMMS_READER=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )

## The text of a spawn record is on stdin. The writer stands in a file, so no quoting layer sits between.
cat > "$rigTmp/session-write.sh" <<'RIGWRITE'
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
AgentsSpawnRecordWrite "$1" "$1" || exit 1
RIGWRITE
rigRun(){ ## run, session id, status, one more header line or nothing
	mkdir -p "$rigAgents/spawned/$1" "$rigAgents/sessions/$2"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nworkspace: ws\nowner: keeper-x\nstatus: %s\nstarted-at: 2026-11-20 10:00 +0200\n%s---\n\n# Spawn session: %s\n' "$2" "$1" "$rigHost" "$3" "${4:+$4$'\n'}" "$2" \
		| "${rigEnv[@]}" bash "$rigTmp/session-write.sh" "$1" > /dev/null 2> "$rigTmp/session.err" || rigRefuse "the run $1 could not be written: $( < "$rigTmp/session.err" )"
}
rigMilestone(){ ## run, what it did last
	"${rigEnv[@]}" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscript.decl.include" && AgentsToolsSessionTranscriptMilestone "$1" "$2"' rig "$1" "$2" > /dev/null 2> "$rigTmp/milestone.err" || rigRefuse "the milestone of $1 could not be written: $( < "$rigTmp/milestone.err" )"
}
## s-plan: its founder works, box-wait sits in a wait, box-done has finished, box-soon has not started
rigRun s-plan s-plan spawn-started 'routine: Ночной "обход"'
rigRun box-wait s-plan spawn-started
rigRun box-done s-plan spawn-succeeded
rigRun box-soon s-plan spawn-starting
rigRun s-closed s-closed spawn-succeeded
rigRun s-other s-other spawn-started
mkdir -p "$rigAgents/sessions/s-bare" "$rigAgents/sessions/box-wait" || exit 1
rigMilestone s-plan 'wait going idle'
rigMilestone s-plan 'turn begins'
rigMilestone box-wait 'wait going idle'
## a list of records is kept only for a store that changed in a second already gone
sleep 2

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalStopPlanCheck.py" "$rigPackage" "$rigTmp"
