#!/usr/bin/env bash
## Behavioural check of the main loop on a rig host whose daemon is disabled: the marker $MMDAPP/.local/agents/mdci-daemon-disabled.flag. The real
## loop (--one) runs in the schedule rig of its own (check-fixtures/rig-schedule-loop.include.sh); the console, curl, date and every setting are
## this rig's own. Held:
##   1. CONTROL: with no marker an iteration does its work: it says its children lists were rebuilt.
##   2. WHILE THE MARKER STANDS an iteration says the daemon is disabled and does none of that work.
##   3. WITH THE MARKER GONE the same rig works again.
## Red before the change: the marked iteration did its work as an unmarked one.
## Offline, rig tree only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" ] || rigRefuse "dispatcher not found"
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMainLoopDaemonMarkerCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigStarted=""
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigProcSignalWithChildren KILL $rigStarted ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
. "$rigPackage/sh-test/check-fixtures/rig-schedule-loop.include.sh" || rigRefuse "the schedule rig fixture is missing from the package"
rigScheduleSetup 0
## Monday 2026-10-19 in Etc/GMT-3, 13:00.
rigAt 1792404000
rigMarker="$rigWs/.local/agents/mdci-daemon-disabled.flag"
rigWork(){ ## the output file name -- how many lines of the iteration's own work it holds
	LC_ALL=C grep -c 'children lists rebuilt' "$rigDir/$1.err" || :
}
rigStand(){ ## the output file name -- how many lines say the daemon is disabled
	LC_ALL=C grep -c 'the daemon is disabled on this host' "$rigDir/$1.err" || :
}

echo "-- 1. control: no marker --"
rigOneRun plain ; rigWaitStarts
rigAssert "the iteration does its work, and says nothing of a disabled daemon" "$( rigWork plain ) $( rigStand plain )" "1 0"

echo "-- 2. the marker stands --"
: > "$rigMarker"
rigOneRun marked ; rigWaitStarts
rigAssert "the iteration says the daemon is disabled, and does none of its work" "$( rigWork marked ) $( rigStand marked )" "0 1"

echo "-- 3. the marker is gone --"
rm -f "$rigMarker"
rigOneRun again ; rigWaitStarts
rigAssert "the same rig works again" "$( rigWork again ) $( rigStand again )" "1 0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MAIN LOOP DAEMON MARKER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'MAIN_LOOP_DAEMON_MARKER: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
