#!/usr/bin/env bash
## AgentsRigPortalSubsystemCheck -- the subsystems of the tooling in the Hub: each is listed with what may be done with it, the manual of one is read, and an install, an update and an uninstall run as tasks on the line of the deploys.
## The cases are in AgentsRigPortalSubsystemCheck.py, beside this file. This part makes a workspace where two subsystems are missing, and a tooling whose local tools only write down what they are told. Nothing is installed. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalSubsystemCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigTmp/home" "$rigWs/.local/agents" || exit 1
for rigPart in .local system source agents ; do mkdir -p "$rigWs/.local/myx/myx.distro-$rigPart/sh-scripts" || exit 1 ; done
printf 'Name: myx.distro-source\nDeclares: \\\n\tdistro-image-sync:source-prepare-pull:repo:myx/myx.distro-source:main:git@rig.example:tools/source.git \\\n' > "$rigWs/.local/myx/myx.distro-source/project.inf"
printf '# The source\n\nIt says "take in".\n' > "$rigWs/.local/myx/myx.distro-source/README.md"
## the local tools of these toolings write down what they are told, and fail where a file says so
for rigOrigin in whole sourceless ; do
	mkdir -p "$rigTmp/$rigOrigin/myx" || exit 1
	for rigPart in agents .local system source ; do
		[ "$rigOrigin $rigPart" != "sourceless source" ] || continue
		mkdir -p "$rigTmp/$rigOrigin/myx/myx.distro-$rigPart" && cp -R "$MDLT_ORIGIN/myx/myx.distro-$rigPart/sh-lib" "$MDLT_ORIGIN/myx/myx.distro-$rigPart/sh-scripts" "$rigTmp/$rigOrigin/myx/myx.distro-$rigPart/" || rigRefuse "the tooling could not be copied: $rigPart"
	done
	printf '%s\n' '#!/bin/sh' "printf '%s\\n' \"\$*\" >> '$rigTmp/local.calls'" 'echo "the local tools are told: $*"' "[ ! -f '$rigTmp/fails' ]" > "$rigTmp/$rigOrigin/myx/myx.distro-.local/sh-scripts/DistroLocalTools.fn.sh"
done
: > "$rigTmp/local.calls"
cd "$rigWs" || exit 1
env -i HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigTmp/whole" MDLT_OPTION="--run-from-path $rigTmp/whole" MDAT_WORKSPACE_MODE=team-rig "$( command -v python3 )" -B "$rigPackage/sh-test/common/AgentsRigPortalSubsystemCheck.py" "$rigPackage" "$rigTmp"
