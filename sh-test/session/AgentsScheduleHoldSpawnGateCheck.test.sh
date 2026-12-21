#!/usr/bin/env bash
## Behavioural check on the one door every start of the schedule passes, `AgentsToolsDispatcherScheduleSpawn`
## (sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include): while `holding` is on it starts two things, the coordinator's duty on a
## call from comms and an emergency, each marked by its step with `agentsScheduleHoldPass`. The hold is read at the start itself, so
## one set while a pass runs stops that pass's later starts. The real function runs; the tool it starts a session by is a stand-in that counts.
## Offline: no session is made and no setting of any workspace is read or written.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the schedule's include is not at $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScheduleHoldSpawnGateCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents" "$rigTmp/home" || exit 1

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
cat > "$rigTmp/prelude.sh" <<'PRELUDE'
MMDAPP="$RIG_WS" ; export MMDAPP
MDAT_WORKSPACE_MODE=team-rig ; export MDAT_WORKSPACE_MODE
set +e +u
## The stand-in is defined first, so the include keeps it in place of its own loader.
DistroAgentsTools(){ printf 'spawn\t%s\n' "$*" >> "$RIG_CALLS" ; printf 'SESSION_ID=rig-session\n' ; }
. "$RIG_INCLUDE" > /dev/null 2>&1 || exit 1
AgentsToolsConfigOption(){
	local optKey="${3:-}" optValue="" optLine=""
	while IFS= read -r optLine ; do
		case "$optLine" in "$optKey="*) optValue="${optLine#"$optKey="}" ;; esac
	done < "$RIG_SETTINGS"
	printf '%s\n' "${optValue:-${4:--}}"
}
AgentsToolsDispatcherScheduleDayFirst(){ printf 'no\n' ; }
## One start by its key: the key and its status, then the background start is waited for by its result file.
rigStart(){ ## key, the hold-pass mark (may be empty)
	local startRc=0 startLeft=100
	rm -rf "$MMDAPP/.local/agents/schedule/starting"
	agentsScheduleHoldPass="${2:-}" AgentsToolsDispatcherScheduleSpawn "$1" --routine rig.routine.md magic-coordinator > /dev/null 2>&1 || startRc=$?
	while [ "$startRc" = 0 ] && [ ! -f "$MMDAPP/.local/agents/schedule/starting/$1.rc" ] && [ "$startLeft" -gt 0 ] ; do
		sleep 0.1 ; startLeft=$(( startLeft - 1 ))
	done
	printf '%s:%s\n' "$1" "$startRc"
}
PRELUDE
rigRun(){ ## the shell words to run after the prelude
	: > "$rigTmp/calls"
	env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigTmp/home" MDLT_ORIGIN="$MDLT_ORIGIN" MDSC_CMD=check \
		RIG_SETTINGS="$rigTmp/settings" RIG_CALLS="$rigTmp/calls" RIG_INCLUDE="$rigInclude" RIG_WS="$rigWs" \
		bash -c '. "$1" ; shift ; eval "$*"' rig-run "$rigTmp/prelude.sh" "$@" > "$rigTmp/out" 2>&1
}
rigSpawns(){ grep -c '^spawn' "$rigTmp/calls" || : ; }
rigKeys="magic-team.daily.routine.md supervision.magic-coordinator advance.magic-coordinator pending.task-20261203T0320Z-a work-duty.keeper-rig-one work-duty.magic-coordinator"

echo "-- 1. under a hold no key starts --"
printf 'MDAT_SCHEDULE_HOLDING=on\n' > "$rigTmp/settings"
rigRun "for rigKey in $rigKeys ; do rigStart \"\$rigKey\" ; done"
rigAssert "under a hold every start of the schedule is refused" "$( grep -c ':1$' "$rigTmp/out" || : )" 6
rigAssert "and no session is asked for" "$( rigSpawns )" 0

echo "-- 2. the starts that pass are the coordinator's duty on a call, and an emergency --"
rigRun 'rigStart work-duty.magic-coordinator call'
rigAssert "the coordinator's duty on a call starts under a hold" "$( grep -c -x 'work-duty.magic-coordinator:0' "$rigTmp/out" || : ):$( rigSpawns )" "1:1"
rigRun 'rigStart pending.task-20261203T0320Z-a emergency ; rigStart advance.magic-coordinator emergency'
rigAssert "an emergency pending item and an emergency advance start under a hold" "$( grep -c ':0$' "$rigTmp/out" || : ):$( rigSpawns )" "2:2"
rigRun 'rigStart work-duty.keeper-rig-one call ; rigStart advance.magic-coordinator call ; rigStart supervision.magic-coordinator emergency ; rigStart pending.task-20261203T0320Z-a urgent'
rigAssert "no mark opens the hold for another member, another key or another tier" "$( grep -c ':1$' "$rigTmp/out" || : ):$( rigSpawns )" "4:0"

echo "-- 3. the controls: no hold, and a hold whose time has ended --"
: > "$rigTmp/settings"
rigRun "for rigKey in $rigKeys ; do rigStart \"\$rigKey\" ; done"
rigAssert "CONTROL: with no hold every key starts" "$( grep -c ':0$' "$rigTmp/out" || : ):$( rigSpawns )" "6:6"
printf 'MDAT_SCHEDULE_HOLDING=until 100\n' > "$rigTmp/settings"
rigRun 'rigStart advance.magic-coordinator'
rigAssert "CONTROL: a hold that ended by its own time stops nothing" "$( rigSpawns )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCHEDULE HOLD SPAWN GATE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'SCHEDULE_HOLD_SPAWN_GATE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
