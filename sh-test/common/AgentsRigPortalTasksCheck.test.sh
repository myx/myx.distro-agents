#!/usr/bin/env bash
## AgentsRigPortalTasksCheck -- the tasks in the rig portal, with the real runner of the source tooling over a scratch workspace: what is read, how output goes on, who stopped a task, and what the start of the service does.
## The cases are in AgentsRigPortalTasksCheck.py, beside this file. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" ] || rigRefuse "the runner of tasks is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalTasksCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local" || exit 1
MMDAPP="$rigTmp/ws" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalTasksCheck.py" "$MDLT_ORIGIN" "$rigTmp"
