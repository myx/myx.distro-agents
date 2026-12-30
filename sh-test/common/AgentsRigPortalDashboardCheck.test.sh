#!/usr/bin/env bash
## AgentsRigPortalDashboardCheck -- the panels of the Dashboard in the Hub, run on a scratch machine: each is sent from its own lowest tier, and none that has no tier declared.
## The cases are in AgentsRigPortalDashboardCheck.py, beside this file. This part makes the machine: a team rig with one session, a store of team data and the queue of the retests. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalDashboardCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws-here" ; rigData="$rigWs/.local/agents/team-data-root"
mkdir -p "$rigWs/.local/temp" "$rigData/board/board-pending" "$rigTmp/home/.agents/magic-team/retest-queue/waiting" "$rigTmp/skills" || exit 1
printf 's-one s-one - righost keeper-rig spawn-succeeded 0 sp-1 - - ws-here 2026-10-01_10:00_+0000 2026-10-01_10:30_+0000 - - -\n' > "$rigWs/.local/agents/spawned-sessions.registry"
cd "$rigWs" || exit 1
env -i HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig MDAT_DATA_ROOT="$rigData" MDAT_DATA_ROOT_OF="$rigWs" MDAT_SKILLSET_ROOT="$rigTmp/skills" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalDashboardCheck.py" "$rigPackage" "$rigTmp"
