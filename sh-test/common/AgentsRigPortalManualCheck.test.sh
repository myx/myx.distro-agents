#!/usr/bin/env bash
## AgentsRigPortalManualCheck -- the manuals of the projects in the Hub, run on a scratch workspace: the projects that have a manual of a kind are listed, and one manual is read.
## The cases are in AgentsRigPortalManualCheck.py, beside this file. This part makes the workspace: four projects, of which one has both manuals, two a README.md alone, and one neither. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalManualCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigTmp/home" || exit 1
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
for rigProject in zz-base zz-last aa-app mm-none ; do rigDistroProject "$rigWs" rigrepo "$rigProject" "" ; done
printf 'A badge line.\n\n# The "base" \\ of all  \n\nIts text.\n\n# Another heading\n' > "$rigWs/source/rigrepo/zz-base/README.md"
printf 'No heading here.\n#hashtag\n' > "$rigWs/source/rigrepo/aa-app/README.md"
printf 'Plain.\n' > "$rigWs/source/rigrepo/zz-last/README.md"
printf '# aa magic\n\nMaintainer notes.\n' > "$rigWs/source/rigrepo/aa-app/MAGIC.md"
cd "$rigWs" || exit 1
env -i HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalManualCheck.py" "$rigPackage"
