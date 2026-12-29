#!/usr/bin/env bash
## AgentsRigPortalOutsideCheck -- Jira and Confluence searched and read from the rig portal, on a scratch rig: what each one is asked, what is shown of its answer, and what a rig without it says.
## The cases are in AgentsRigPortalOutsideCheck.py, beside this file. A stand-in for curl answers for both sites. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalOutsideCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/temp" "$rigTmp/ws/.local/agents/members/magic-coordinator" "$rigTmp/home" "$rigTmp/bin" "$rigTmp/data" || exit 1
printf '%s\n' '---' 'name: magic-coordinator' 'description: rig member' '---' > "$rigTmp/ws/.local/agents/members/magic-coordinator/SKILL.md"
printf 'rig\n' > "$rigTmp/ws/.local/agents/members/magic-coordinator/magic-coordinator.basic.md"
cat > "$rigTmp/bin/curl" <<'RIGCURL'
#!/bin/sh
cat > /dev/null
for curlWord in "$@" ; do case "$curlWord" in https://*) printf '%s\n' "$curlWord" >> "$RIG_ROOT/asked" ;; esac ; done
curlFile=""
while [ $# -gt 0 ] ; do [ "$1" != -o ] || curlFile="$2" ; shift ; done
[ -z "$curlFile" ] || { cp "$RIG_ROOT/picture" "$curlFile" ; printf '\n%s' "$( tail -n 1 "$RIG_ROOT/answer" )" ; exit 0 ; }
cat "$RIG_ROOT/answer"
RIGCURL
chmod +x "$rigTmp/bin/curl" || exit 1
cd "$rigTmp/ws" || exit 1
env -i RIG_ROOT="$rigTmp" MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" \
	python3 -B "$rigPackage/sh-test/common/AgentsRigPortalOutsideCheck.py" "$rigPackage"
