#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the service threads of a workspace: the general steps the schedule pass keeps, each as a thread of its own, none of them
## depending on the schedule thread (AgentsToolsServiceThread, `--intern-service <kind> --one`). The kinds are children, knowledge, control and
## sweeps. Held:
##   1. a pass of a kind runs the steps of that kind and no step of another kind
##   2. a kind the thread does not know runs none, and is refused by the operation with rc 1 and a line that names it
## Offline: no network, one mktemp tree. The steps themselves are stand-ins that count their calls.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigDecl="$rigPackage/sh-lib/schedule/AgentsTools.ServiceThread.decl.include"
rigFn="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsServiceThreadCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

## One pass of a kind with every step a stand-in that says its name: the steps that ran, in order, comma-joined.
rigPass(){ ## kind
	( bash -c '
		AgentsToolsScheduleThreadChildrenKeep(){ echo children ; }
		AgentsToolsScheduleThreadKnowledgeKeep(){ echo knowledge ; }
		AgentsToolsScheduleThreadControlKeep(){ echo control >&2 ; }
		AgentsToolsCleanupSweep(){ :; }
		AgentsToolsCleanupSweepDetached(){ echo cleanup ; }
		AgentsToolsSessionStoreWrite(){ :; }
		AgentsToolsSpawnedRetentionRunDetached(){ echo retention ; }
		. "$1" || exit 90
		AgentsToolsServiceThread "$2"' _ "$rigDecl" "$1" 2>&1 ) | LC_ALL=C tr '\n' ',' | sed 's/,$//'
}
echo "-- 1. a pass of a kind runs the steps of that kind alone --"
rigAssert "children" "$( rigPass children )" "children"
rigAssert "knowledge" "$( rigPass knowledge )" "knowledge"
rigAssert "control" "$( rigPass control )" "control"
rigAssert "sweeps run the cleanup sweep and the retention" "$( rigPass sweeps )" "cleanup,retention"

echo "-- 2. a kind it does not know --"
rigAssert "a pass of it runs no step" "$( rigPass nonsense )" ""
rigDir="$rigTmp/ws"
mkdir -p "$rigDir/.local/agents" "$rigDir/data"
rigOut="$( env -i PATH=/usr/bin:/bin HOME="$rigTmp" MMDAPP="$rigDir" MDAT_DATA_ROOT="$rigDir/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" bash "$rigFn" --intern-service nonsense --one 2>&1 < /dev/null )" ; rigRc=$?
rigAssert "the operation refuses it with rc 1 and names it" "$rigRc:$( printf '%s\n' "$rigOut" | grep -c -F 'nonsense' || : )" "1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SERVICE THREAD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SERVICE_THREAD: OK (%d assertions, offline)\n' "$rigPassCount"
