#!/usr/bin/env bash
## AgentsRigPortalPlaceCheck -- the places of the machine in the Hub, run on a scratch machine: the workspaces and the folders the tooling knows by name are listed, and one is read with what stands in it.
## The cases are in AgentsRigPortalPlaceCheck.py, beside this file. This part makes the machine: two workspaces, a folder, a folder that is gone, two members and one session. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalPlaceCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws-here" ; rigFar="$rigTmp/ws-far" ; rigShared="$rigTmp/home/.agents/magic-team"
mkdir -p "$rigWs/.local/agents/members/keeper-rig" "$rigFar/.local/agents" "$rigShared" "$rigTmp/skills" "$rigTmp/docs" || exit 1
printf 'ws-here\tworkspace\tread-write\t%s\tworkspace\ndocs\tdirectory\tread-only\t%s\trig/project-docs\ngone\tdirectory\tread-write\t%s\towner\n' "$rigWs" "$rigTmp/docs" "$rigTmp/gone" > "$rigWs/.local/agents/directories.registry"
printf 'ws-far\tworkspace\tread-write\t%s\tworkspace\n' "$rigFar" > "$rigFar/.local/agents/directories.registry"
printf '%s\t%s\n' ws-here "$rigWs" docs "$rigWs" gone "$rigWs" ws-far "$rigFar" > "$rigShared/directories.registry"
printf 'keeper-rig\t%s\n' "$rigWs" > "$rigShared/member-homes.registry"
printf 'keeper-rig\t%s\tlocal-copy\t-\t%s\n' "$rigWs" "$rigWs/.local/agents/members/keeper-rig" > "$rigShared/members.registry"
printf 's-one s-one - righost keeper-rig spawn-succeeded 0 sp-1 - - ws-here 2026-10-01_10:00_+0000 2026-10-01_10:30_+0000 - - -\n' > "$rigWs/.local/agents/spawned-sessions.registry"
: > "$rigWs/DistroSourceConsole.sh"
cd "$rigWs" || exit 1
env -i HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig MDAT_SKILLSET_ROOT="$rigTmp/skills" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalPlaceCheck.py" "$rigPackage" "$rigTmp"
