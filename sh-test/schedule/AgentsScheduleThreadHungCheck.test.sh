#!/usr/bin/env bash
## Behavioural check of the schedule ask over a thread that lives and makes no pass: a pass that never returns holds the lock, and no start replaces a living holder.
## AgentsToolsScheduleThreadAskDue in a rig, a stand-in process holding thread.lock, the wanted answer held at yes, the ask recorded:
##   1. the first look at a living holder keeps its second in the probe and leaves the holder alone
##   2. a look inside the bound, with no pass since the probe, leaves it alone
##   3. a look past the bound, with no pass since the probe, ends the holder and asks for the next thread
##   4. control: a holder whose last pass is newer than the probe is left alone past the bound, and the probe takes the new second
## Red before the change: the look of 3 left the holder alive and asked for nothing, and no look wrote a probe.
## Offline: a rig workspace of this check's own; the holder is this check's own sleep, in a process group of its own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPkg/sh-lib/run/AgentsTools.RunProcessesBegan.decl.include" || exit 1
rigTmp="$( rigTempDir AgentsScheduleThreadHungCheck )" || exit 1
rigHolder=""
trap '[ -z "$rigHolder" ] || kill -KILL "$rigHolder" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigDir="$rigTmp/ws/.local/agents/schedule-thread"
mkdir -p "$rigDir" || exit 1
rigRigHostSet "$rigTmp/ws" || exit 1
rigAsks="$rigTmp/asks"
rigHold(){ ## a new stand-in holder, a grandchild so its end is not this shell's to collect; its idle bound is 100, so the hung bound is 200
	[ -z "$rigHolder" ] || kill -KILL "$rigHolder" 2> /dev/null
	rigHolder="$( set -m ; sleep 600 > /dev/null 2>&1 & echo "$!" )"
	printf '%s' "$( printf '%s\n' "$rigHolder" | AgentsToolsRunProcessesBegan )" > "$rigDir/thread.lock"
	printf '100\n' > "$rigDir/thread.idle"
	rm -f "$rigDir/hung.probe" "$rigDir/ask-due.stamp" "$rigDir/last-pass.times"
	: > "$rigAsks"
}
rigLook(){ ## the look's second
	env -u MDAT_SCHEDULE_THREAD MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigTmp/ws" rigPkg="$rigPkg" rigAsks="$rigAsks" bash -c '
		. "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadAskDue.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadAsk.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThread.decl.include" || exit 1
		AgentsToolsScheduleThread(){ agentsScheduleThreadKeep=yes ; return 0 ; }
		AgentsToolsScheduleThreadAsk(){ printf "ask\n" >> "$rigAsks" ; return 0 ; }
		AgentsToolsScheduleThreadAskDue "" "$1"' rigLook "$1" 2> /dev/null
}
rigLives(){ kill -0 "$rigHolder" 2> /dev/null && echo lives || echo ended ; }
rigNow="$( date +%s )"

echo "-- 1. the first look at a living holder --"
rigHold
rigAssert "control: the stand-in holder lives" "$( rigLives )" lives
rigLook "$rigNow"
rigAssert "the probe keeps the look's second" "$( cat "$rigDir/hung.probe" 2> /dev/null )" "$rigNow"
rigAssert "the holder is left alone" "$( rigLives )" lives
rigAssert "no thread was asked for" "$( LC_ALL=C grep -cx ask "$rigAsks" )" 0

echo "-- 2. a look inside the bound, no pass since the probe --"
rigLook "$(( rigNow + 61 ))"
rigAssert "the probe stands" "$( cat "$rigDir/hung.probe" 2> /dev/null )" "$rigNow"
rigAssert "the holder is left alone" "$( rigLives )" lives
rigAssert "no thread was asked for" "$( LC_ALL=C grep -cx ask "$rigAsks" )" 0

echo "-- 3. a look past the bound, no pass since the probe --"
rigLook "$(( rigNow + 300 ))"
rigAssert "the hung holder is ended" "$( rigLives )" ended
rigAssert "the next thread is asked for, once" "$( LC_ALL=C grep -cx ask "$rigAsks" )" 1
rigAssert "the probe went with the holder" "$( [ -e "$rigDir/hung.probe" ] && echo stands || echo gone )" gone

echo "-- 4. control: a pass since the probe, past the bound --"
rigHold
rigLook "$(( rigNow + 1000 ))"
sleep 1.1
: > "$rigDir/last-pass.times"
rigLook "$(( rigNow + 1300 ))"
rigAssert "the holder that passed is left alone" "$( rigLives )" lives
rigAssert "the probe takes the new second" "$( cat "$rigDir/hung.probe" 2> /dev/null )" "$(( rigNow + 1300 ))"
rigAssert "no thread was asked for" "$( LC_ALL=C grep -cx ask "$rigAsks" )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SCHEDULE THREAD HUNG CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'SCHEDULE_THREAD_HUNG: OK (%d assertions, offline, rig workspace only)\n' "$rigPass"
