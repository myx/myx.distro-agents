#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the service thread as a thread: `--intern-service <kind> --run` (AgentsTools.InternService.exec.include). Held, run rather than read:
##   1. A START RUNS ONE PASS AND SERVES: the thread's log says it runs, the pass has run, and the thread ends by itself once no request came for
##      MDAT_SCHEDULE_IDLE_SECONDS.
##   2. A SECOND START OF THE SAME KIND REFUSES on its own stderr, rc 1, and adds no refusal to the serving thread's log.
##   3. A START OF ANOTHER KIND IS NO SECOND ONE: each kind has a folder of its own, and both serve at once.
##   4. TWO ASKS AT ONCE START ONE THREAD, as the shared start does it: the log says one serves, and it ends once on idle.
## Offline: a rig of this check's own, and the real operation over it. No spawner, git or network is reached.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFn="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "the dispatcher is not at $rigFn"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends threads is missing"
rigTmp="$( rigTempDir AgentsServiceThreadRunCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws"
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigProcSignalWithChildren KILL ${rigFirstPid:-0} 2> /dev/null ; rigProcSignalWithChildren KILL ${rigOtherPid:-0} 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigWs/.local/agents/spawned" "$rigTmp/store" "$rigWs/.local/temp" "$rigTmp/home" || exit 1
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
## One real `--intern-service <kind> --run`, with the rig's own environment: it ends by itself after six idle seconds.
rigRunService(){ ## kind, the file this call's own output goes to
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SCHEDULE_IDLE_SECONDS=6 \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigTmp/store" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigFn" --intern-service "$1" --run ) > "$2" 2>&1
}
## Waits for the log of a kind to say it serves: the pid serving.
rigServeWait(){ ## kind
	local waitLeft=150
	while [ "$waitLeft" -gt 0 ] ; do
		grep -q -F 'the thread runs as pid' "$rigWs/.local/agents/service-thread-$1/thread.log" 2> /dev/null && break
		sleep 0.2 ; waitLeft=$(( waitLeft - 1 ))
	done
	awk '{ print $1 ; exit ; }' "$rigWs/.local/agents/service-thread-$1/thread.lock" 2> /dev/null
}

echo "-- 1. a start runs one pass, serves, and ends by itself on idle --"
rigRunService children "$rigTmp/first.log" &
rigFirstPid="$!" ; rigProcNote "$rigFirstPid" || :
rigServePid="$( rigServeWait children )"
[ -n "$rigServePid" ] || rigRefuse "no service thread served the rig, so these rows would assert on nothing"
rigProcNote "$rigServePid" || :

echo "-- 2. a second start of the same kind refuses --"
rigRefusalsBefore="$( grep -c -F 'already runs' "$rigWs/.local/agents/service-thread-children/thread.log" 2> /dev/null || : )"
rigRunService children "$rigTmp/second.log"
rigSecondRc=$?
rigAssert "the second start refuses with rc 1" "$rigSecondRc" 1
rigAssert "and says on its own stderr that one already runs" "$( grep -c -F 'already runs' "$rigTmp/second.log" 2> /dev/null || : )" 1
rigAssert "and the serving thread's log gained no refusal from it" "$( grep -c -F 'already runs' "$rigWs/.local/agents/service-thread-children/thread.log" 2> /dev/null || : )" "$rigRefusalsBefore"

echo "-- 3. another kind serves beside it --"
rigRunService knowledge "$rigTmp/other.log" &
rigOtherPid="$!" ; rigProcNote "$rigOtherPid" || :
rigOtherServe="$( rigServeWait knowledge )"
rigAssert "a thread of another kind serves while the first does" "$( [ -n "$rigOtherServe" ] && kill -0 "$rigServePid" 2> /dev/null && printf both || printf not )" both

rigLeft=60
while [ "$rigLeft" -gt 0 ] && [ ! -f "$rigWs/.local/agents/children/.indexed" ] ; do sleep 0.1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the pass ran: the children lists were kept" "$( [ -f "$rigWs/.local/agents/children/.indexed" ] && printf kept || { printf none ; cat "$rigWs/.local/agents/service-thread-children/thread.log" >&2 ; } )" kept

echo "-- 1b. both end by themselves once idle --"
rigLeft=300
while [ "$rigLeft" -gt 0 ] ; do
	{ kill -0 "$rigFirstPid" 2> /dev/null || kill -0 "$rigOtherPid" 2> /dev/null ; } || break
	sleep 0.1 ; rigLeft=$(( rigLeft - 1 ))
done
rigAssert "neither is left running" "$( kill -0 "$rigFirstPid" 2> /dev/null && printf first ; kill -0 "$rigOtherPid" 2> /dev/null && printf other ; printf end )" end

echo "-- 4. two asks at once start one thread --"
## One ask the way a periodic place makes it: the shared start of the thread, for the sweeps kind.
rigAskService(){ ## the file this ask's own output goes to
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SCHEDULE_IDLE_SECONDS=6 \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigTmp/store" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.OnDemandThread.decl.include" || exit 90 ; AgentsToolsOnDemandThread "$MMDAPP/.local/agents/service-thread-sweeps" --intern-service sweeps --run' ) > "$1" 2>&1
}
rigAskService "$rigTmp/ask-a.log" &
rigAskA="$!"
rigAskService "$rigTmp/ask-b.log" &
rigAskB="$!"
wait "$rigAskA" "$rigAskB"
rigServeWait sweeps > /dev/null
sleep 3
rigAssert "the log says it serves once, and its lock names a live process" "$( grep -c -F 'the thread runs as pid' "$rigWs/.local/agents/service-thread-sweeps/thread.log" 2> /dev/null || : ):$( kill -0 "$( awk '{ print $1 ; exit ; }' "$rigWs/.local/agents/service-thread-sweeps/thread.lock" 2> /dev/null )" 2> /dev/null && printf live || printf gone )" "1:live"
rigLeft=300
while [ "$rigLeft" -gt 0 ] && ! grep -q -F 'no request came for' "$rigWs/.local/agents/service-thread-sweeps/thread.log" 2> /dev/null ; do sleep 0.1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "it ends once on idle: one end line, and still one serve line" "$( grep -c -F 'no request came for' "$rigWs/.local/agents/service-thread-sweeps/thread.log" 2> /dev/null || : ):$( grep -c -F 'the thread runs as pid' "$rigWs/.local/agents/service-thread-sweeps/thread.log" 2> /dev/null || : )" "1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SERVICE THREAD RUN CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'SERVICE_THREAD_RUN: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
