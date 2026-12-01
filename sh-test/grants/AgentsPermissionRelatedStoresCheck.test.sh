#!/usr/bin/env bash
## Behavioural check of the session stores a session's grants are read from (AgentsToolsPermissionRelatedStores,
## AgentsTools.PermissionHolds.include), on every permission read of a tool call: the session's own, then its coworking session's, then
## its parent's, each once, never a name with a slash, and no process started to drop a repeat. Offline: a temp workspace holding run
## records only.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subject by its function's name, wherever its include stands.
rigLib="$( LC_ALL=C grep -l '^AgentsToolsPermissionRelatedStores()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigLib" ] || rigRefuse "no include of the package defines AgentsToolsPermissionRelatedStores"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsPermissionRelatedStoresCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the owner-writes fixture is missing from the package"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigWs="$rigTmp/ws"
mkdir -p "$rigTmp/shim" "$rigWs/.local/agents" || rigRefuse "the rig folders could not be made"
rigRun(){ ## run id, session-id, parent-spawn-id: the run record of that run, written by the spawn store's owner
	printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-spawn-id: %s\n---\n' "$1" "$2" "$3" | rigOwnerSpawnPut "$1" || rigRefuse "the run record $1 could not be written"
}
rigRun rig-run rig-cow rig-parent
rigRun rig-alone rig-alone ""
rigRun rig-odd "../rig-up" rig-cow
## A shim before awk on PATH notes each start.
rigReal="$( command -v awk )" || rigRefuse "no awk on PATH"
printf '#!/bin/sh\nprintf "%%s\\n" awk >> "%s"\nexec "%s" "$@"\n' "$rigTmp/starts" "$rigReal" > "$rigTmp/shim/awk" || rigRefuse "the awk shim could not be written"
chmod +x "$rigTmp/shim/awk" || rigRefuse "the awk shim could not be made runnable"
rigStores(){ ## run id -- the stores, one line each, joined by spaces
	( PATH="$rigTmp/shim:$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" && AgentsToolsPermissionRelatedStores "$2"' rig "$rigLib" "$1" ) | LC_ALL=C tr '\n' ' '
}

: > "$rigTmp/starts"
rigAssert "own, then coworking, then parent" "$( rigStores rig-run )" "rig-run rig-cow rig-parent "
rigAssert "a coworking session that is the run's own is named once, and an empty parent not at all" "$( rigStores rig-alone )" "rig-alone "
rigAssert "a name with a slash is never a store" "$( rigStores rig-odd )" "rig-odd rig-cow "
rigAssert "a run with no record is its own store alone" "$( rigStores rig-none )" "rig-none "
rigAssert "no awk was started" "$( LC_ALL=C awk '/^awk$/ { awkCount++ ; } END { print awkCount + 0 ; }' "$rigTmp/starts" )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION RELATED STORES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PERMISSION_RELATED_STORES: OK (%d assertions, offline, temp workspace only)\n' "$rigPassCount"
