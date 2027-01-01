#!/usr/bin/env bash
## Behavioural check of `--manager-service-start`, and of the command `service-start` of the Hub, which calls it.
## Held: a stopped schedule thread is started and its lock names a living process; one that runs is left alone and said to run;
## a service that is switched off, an unknown one and a call with no name are refused, and nothing is started.
## Offline, rig tree only. The thread is the real one, started in the rig and ended through rig-control-threads.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the process helper of the rig is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the control-thread fixture of the rig is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerServiceStartCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigStarted=""
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigProcSignalWithChildren KILL $rigStarted ; [ -n "${RIG_KEEP_TREE:-}" ] || rm -rf -- "$rigTmp"' EXIT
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
. "$rigPackage/sh-test/check-fixtures/rig-schedule-loop.include.sh" || rigRefuse "the schedule fixture of the rig is missing from the package"
rigScheduleSetup 1
rigAt 1792404000
rigLock="$rigWs/.local/agents/schedule-thread/thread.lock"
## The pid the lock names, while that process lives.
rigThreadPid(){
	local pidLine=""
	{ IFS= read -r pidLine < "$rigLock" || [ -n "$pidLine" ] ; } 2> /dev/null || return 0
	pidLine="${pidLine%% *}"
	case "$pidLine" in ''|*[!0-9]*) return 0 ;; esac
	! kill -0 "$pidLine" 2> /dev/null || printf '%s\n' "$pidLine"
}
rigCall(){ ## a setting NAME=value, the script of the package, its words -- rc, the output with TABs as |, and the error text
	local callSetting="$1" callScript="$2" ; shift 2
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigDir/home" PATH="$rigDir/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$rigScn" RIG_TMP="$rigTmp" "$callSetting" bash "$rigPackage/$callScript" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err"
	printf '%s %s %s' "$?" "$( tr '\t' '|' < "$rigTmp/out" )" "$( sed 's/.*⛔ ERROR: //' "$rigTmp/err" )"
}
rigHub(){ ## the service named
	printf '{"person":{"account":"ada","tier":"tier-admin"},"role":"tier-admin:*","arguments":{"service":"%s"}}' "$1" | rigCall RIG_NONE= sh-lib/rig/AgentsRigPortalTool.sh service-start
}
rigTools=sh-scripts/DistroAgentsTools.fn.sh

echo "-- refusals start nothing --"
rigAssert "a call with no name says what is wanted" "$( rigCall RIG_NONE= "$rigTools" --manager-service-start )" "1  --manager-service-start wants one service: schedule-thread or comms-reader"
rigAssert "an unknown service is refused" "$( rigCall RIG_NONE= "$rigTools" --manager-service-start lamps )" "1  --manager-service-start wants one service: schedule-thread or comms-reader"
rigAssert "a thread that is switched off is not started" "$( rigCall MDAT_SCHEDULE_THREAD=off "$rigTools" --manager-service-start schedule-thread )" "1  --manager-service-start: schedule-thread is not started: off"
rigAssert "a reader that is switched off is not started" "$( rigCall MDAT_COMMS_READER=off "$rigTools" --manager-service-start comms-reader )" "1  --manager-service-start: comms-reader is not started: off"
rigAssert "the Hub refuses an unknown service" "$( rigHub lamps )" "1  no such service"
rigAssert "and no thread runs" "$( rigThreadPid )" ""

echo "-- a stopped thread is started, and one that runs is left alone --"
rigAssert "the start says so" "$( rigCall RIG_NONE= "$rigTools" --manager-service-start schedule-thread )" "0 service|schedule-thread|started "
rigFirst="$( rigThreadPid )"
[ -z "$rigFirst" ] || rigProcNote "$rigFirst"
rigAssert "the lock names a living process" "${rigFirst:+living}" "living"
rigAssert "a second start finds it running" "$( rigCall RIG_NONE= "$rigTools" --manager-service-start schedule-thread )" "0 service|schedule-thread|runs "
rigAssert "the Hub is told the same" "$( rigHub schedule-thread )" '0 {"command":"service-state","arguments":{"service":"schedule-thread","state":"runs"}} '
rigAssert "it is still the first process" "$( rigThreadPid )" "$rigFirst"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SERVICE START CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SERVICE_START: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
