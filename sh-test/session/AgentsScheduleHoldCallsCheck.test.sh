#!/usr/bin/env bash
## Behavioural check on what starts the coordinator's duty while the schedule holds, and on the marker the flag keeps for the Wait
## (`AgentsToolsDispatcherScheduleWorkDuty` and `AgentsToolsScheduleOverride` in AgentsTools.DispatcherSchedule.decl.include). Over a rig, each row against its control with no hold:
##   1. THE MARKER: setting the flag writes `schedule/holding` with the moment the hold began, clearing it removes it, and a pass removes the marker of a flag that ended on its own.
##   2. THE START TRIGGER: under the hold the coordinator's duty starts when the held source `slack:holding-calls` holds an unhandled message, and for that alone.
##      It is one look by the source's own probe (no session named, so no pointer moves and no reaction is given), from the moment the hold began.
##   3. REFUSING ROWS: news in the tag source (a DM or a mention of anyone) starts nothing while the held source holds none, and the tag source is not read at all.
##   4. THE POINTERS OF THE DUTY THAT RUNS WHEN THE SCHEDULE DOES NOT HOLD (handed, handed-from) stay where they were when a held start gives the duty its message.
##   5. THE CONTROL: with no hold the duty starts on its inbox work as before, the held source is not read, and the start moves the duty's pointer.
## The steps below the pass are stand-ins that count their calls, the spawner is a counter, and the held source's probe is a stand-in that answers as the rig says. The tag files are written by the schedule's own writers.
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
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScheduleHoldCallsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigMembers="$rigTmp/members" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/agents" "$rigHome" || exit 1
: > "$rigTmp/settings"
: > "$rigTmp/calls"
for rigOne in keeper-rig-one magic-coordinator ; do
	mkdir -p "$rigMembers/$rigOne" || exit 1
	printf 'status: active\n' > "$rigMembers/$rigOne/SKILL.md"
	printf '# armed\n' > "$rigMembers/$rigOne/$rigOne.armed.md"
done
for rigOne in magic-coordinator.off-duty.routine.md magic-coordinator.work-duty.routine.md ; do
	printf -- '---\ntype: routine\n---\n\nrig\n' > "$rigMembers/magic-coordinator/$rigOne" || exit 1
done
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerOrigin="$MDLT_ORIGIN"
rigOwnerBoardReady || exit 1
for rigOne in keeper-rig-one magic-coordinator ; do
	rigOwnerInboxReady "$rigOne" || exit 1
	printf -- '---\ntype: note\n---\n\nrig work\n' | rigOwnerInboxPut "$rigOne" note-20261106T000000Z-rig.md || exit 1
done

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
## ONE PRELUDE, AND EVERY CALL IS A SHELL OF ITS OWN OVER IT. The include is sourced first, because it defines these very functions.
cat > "$rigTmp/prelude.sh" <<'PRELUDE'
MMDAPP="$RIG_WS" ; export MMDAPP
MDAT_DATA_ROOT="$RIG_DATA" ; export MDAT_DATA_ROOT
MDAT_WORKSPACE_MODE=team-rig ; export MDAT_WORKSPACE_MODE
MDAT_SCHEDULE_THREAD=off ; export MDAT_SCHEDULE_THREAD
set +e +u
. "${RIG_INCLUDE%/schedule/*}/schedule/AgentsTools.ScheduleCommon.decl.include" || exit 1
. "${RIG_INCLUDE%/schedule/*}/schedule/AgentsTools.ScheduleFlags.decl.include" || exit 1
. "${RIG_INCLUDE%/schedule/*}/team-data/AgentsTools.TeamRegistry.decl.include" || exit 1
. "$RIG_INCLUDE" > /dev/null 2>&1 || exit 1
. "${RIG_INCLUDE%/schedule/*}/schedule/AgentsTools.ScheduleOverride.decl.include" || exit 1
AgentsToolsConfigOption(){
	local optVerb="$2" optKey optValue="" optLine=""
	[ -n "${RIG_SETTINGS:-}" ] || { echo "⛔ ERROR: rig AgentsToolsConfigOption: RIG_SETTINGS is not set -- nothing was written" >&2 ; return 2 ; }
	shift 2
	optKey="${1:-}"
	while IFS= read -r optLine ; do
		case "$optLine" in "$optKey="*) optValue="${optLine#"$optKey="}" ;; esac
	done < "$RIG_SETTINGS"
	case "$optVerb" in
		--select-default) [ -n "$optValue" ] || optValue="${2:--}" ; printf '%s\n' "$optValue" ;;
		--upsert|--set)
			grep -v -e "$optKey=" "$RIG_SETTINGS" > "$RIG_SETTINGS.next" 2> /dev/null || :
			printf '%s=%s\n' "$optKey" "$2" >> "$RIG_SETTINGS.next"
			mv "$RIG_SETTINGS.next" "$RIG_SETTINGS"
		;;
		--delete)
			grep -v -e "$optKey=" "$RIG_SETTINGS" > "$RIG_SETTINGS.next" 2> /dev/null || :
			mv "$RIG_SETTINGS.next" "$RIG_SETTINGS"
		;;
		*) return 1 ;;
	esac
	return 0
}
AgentsToolsScheduleCommon(){ return 0 ; }
AgentsToolsScheduleFlagsCurrentFlags(){
	printf 'worktime: yes\nweekend: no\nholidays: no\n'
	AgentsToolsScheduleCommonFlagLine holding "" "" "$( date +%s )"
	printf 'emergency: no\novertime: no\nlearning: no\nsupervised: no\n'
	return 0
}
AgentsToolsDispatcherScheduleSpawnReport(){ : ; }
AgentsToolsDispatcherScheduleLearningStep(){ : ; }
AgentsToolsDispatcherScheduleAutorun(){ : ; }
AgentsToolsDispatcherScheduleStartPending(){ : ; }
AgentsToolsDispatcherScheduleIdleRunsEnd(){ : ; }
AgentsToolsDispatcherScheduleRetestDrain(){ : ; }
AgentsToolsDispatcherScheduleSupervision(){ : ; }
AgentsToolsDispatcherScheduleImportantEmergency(){ : ; }
AgentsToolsScheduleFlagsPaceText(){ printf 'pace: 1 of 9 calls in 5 minutes -- under 4s, a duty start is allowed\n' ; return 0 ; }
AgentsToolsScheduleFlagsPaceAllows(){ return 0 ; }
AgentsToolsDispatcherScheduleTeamTags(){ return 0 ; }
AgentsToolsDispatcherScheduleDmTags(){ return 0 ; }
## The old trigger, counted: under the hold it must not be read at all.
AgentsToolsDispatcherScheduleTagNews(){ printf 'tagnews\t%s\n' "$1" >> "$RIG_CALLS" ; [ "${RIG_TAG_NEWS:-}" = "$1" ] ; }
AgentsToolsDispatcherScheduleDismiss(){ return 0 ; }
AgentsToolsDispatcherScheduleDutyRestartDue(){ return 1 ; }
AgentsToolsDispatcherScheduleDutyBlockedDetach(){ return 1 ; }
AgentsToolsTeamRegistryDirectoryText(){ local rigM ; for rigM in keeper-rig-one magic-coordinator ; do printf '%s\t%s/%s\n' "$rigM" "$RIG_MEMBERS" "$rigM" ; done ; }
AgentsToolsDispatcherScheduleSpawn(){ printf 'start\t%s\t%s\n' "$1" "${agentsScheduleHoldPass:-no}" >> "$RIG_CALLS" ; return 0 ; }
AgentsToolsDispatcherScheduleStartedDutyRecords(){ : ; }
AgentsToolsDispatcherScheduleDutyStaleClose(){ : ; }
AgentsToolsDispatcherScheduleDutyLifetime(){ : ; }
AgentsToolsDispatcherScheduleWorkDutyRecord(){ return 1 ; }
## The held source's probe, the function the pass calls: it holds a row where the rig says, and every call is logged whole.
AgentsToolsMemberWaitHolding(){
	printf 'probe\t%s\n' "$*" >> "$RIG_CALLS"
	case "${RIG_HELD:-}" in yes) printf '1 | URIGOWNER | rig\n' > "$3" ;; *) : > "$3" ;; esac
	return 0
}
PRELUDE
rigRun(){ ## the shell words to run after the prelude
	env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigHome" MDLT_ORIGIN="$MDLT_ORIGIN" MDSC_CMD=check \
		RIG_SETTINGS="$rigTmp/settings" RIG_CALLS="$rigTmp/calls" RIG_INCLUDE="$rigInclude" RIG_WS="$rigWs" RIG_DATA="$rigData" \
		RIG_MEMBERS="$rigMembers" RIG_HELD="${rigHeld:-}" RIG_TAG_NEWS="${rigTagNews:-}" \
		bash -c '. "$1" ; shift ; eval "$*"' rig-run "$rigTmp/prelude.sh" "$@" > "$rigTmp/out" 2>&1 &
	rigRunPid="$!"
	rigProcNote "$rigRunPid"
	rigLeft=60
	while [ "$rigLeft" -gt 0 ] ; do
		kill -0 "$rigRunPid" 2> /dev/null || break
		sleep 1 ; rigLeft=$(( rigLeft - 1 ))
	done
	if kill -0 "$rigRunPid" 2> /dev/null ; then
		rigProcSignal TERM "$rigRunPid" || :
		rigOut="<the call stood still for 60 seconds>"
	else
		wait "$rigRunPid" 2> /dev/null
		rigOut="$( cat "$rigTmp/out" )"
	fi
}
rigPass(){ : > "$rigTmp/calls" ; rigRun '( AgentsToolsDispatcherScheduleLoop )' ; }
rigHold(){ ## on|off
	if [ "$1" = on ] ; then rigRun 'AgentsToolsScheduleOverride --override-flag holding > /dev/null'
	else rigRun 'AgentsToolsScheduleOverride --override-flag --no holding > /dev/null' ; fi
}
rigStarts(){ awk -F '\t' '$1 == "start" { sub( /^work-duty\./, "", $2 ) ; printf "%s ", $2 ; }' "$rigTmp/calls" ; }
rigCalls(){ LC_ALL=C grep -c -e "^$1" "$rigTmp/calls" || : ; }
rigMarker(){ ## the marker's word: its moment as a number, `none` where there is no marker
	local markerAt=""
	{ read -r markerAt < "$rigWs/.local/agents/schedule/holding" ; } 2> /dev/null || { printf 'none' ; return 0 ; }
	case "$markerAt" in ''|*[!0-9]*) printf 'bad' ;; *) printf 'number' ;; esac
}
rigPointer(){ ## the duty's pointer of the schedule, handed or handed-from, its ts or `none`
	local pointerAt=""
	{ read -r pointerAt < "$rigWs/.local/agents/schedule/$1/magic-coordinator" ; } 2> /dev/null || pointerAt="none"
	printf '%s' "$pointerAt"
}

echo "-- 1. the marker follows the flag --"
rigHold on
rigAssert "setting the flag writes the marker with a moment" "$( rigMarker )" "number"
rigHold off
rigAssert "clearing the flag removes the marker" "$( rigMarker )" "none"
rigHold on
: > "$rigTmp/settings"
rigPass
rigAssert "a pass removes the marker of a flag that ended on its own" "$( rigMarker )" "none"

echo "-- 2, 3, 4. the start trigger is the held source, and the pointers of the other duty stay --"
rigHold on
## The tag source holds a newer message than the duty's pointer: a DM or a mention of anyone.
rigRun 'AgentsToolsDispatcherScheduleTagNote magic-coordinator 1767000001.000000 "" ; AgentsToolsDispatcherScheduleTagGive magic-coordinator ; AgentsToolsDispatcherScheduleTagNote magic-coordinator 1767000002.000000 ""'
rigHandedBefore="$( rigPointer handed )"
rigTagNews=magic-coordinator rigHeld=""
rigPass
rigAssert "news in the tag source with none in the held source starts nobody" "$( rigStarts )" ""
rigAssert "the tag source is not read under the hold" "$( rigCalls tagnews )" "0"
rigAssert "the held source's probe is called once in the pass" "$( rigCalls probe )" "1"
{ read -r rigMarkAt < "$rigWs/.local/agents/schedule/holding" ; } 2> /dev/null || rigRefuse "the hold has no marker to read"
rigAssert "the probe is called for the coordinator, from the moment the hold began, with the schedule's own look file, as one whole line" "$( grep -c -x -F -- "$( printf 'probe\tmagic-coordinator %s %s' "$rigMarkAt" "$rigWs/.local/agents/schedule/holding-look" )" "$rigTmp/calls" || : )" "1"
rigAssert "the look leaves no file behind" "$( ls "$rigWs/.local/agents/schedule" | grep -c '^holding-look' || : )" "0"
rigHeld=yes
rigPass
rigAssert "an unhandled message in the held source starts the coordinator's duty alone" "$( rigStarts )" "magic-coordinator "
rigAssert "that start is marked as a call's, which the spawner's hold gate passes" "$( rigCalls "$( printf 'start\twork-duty.magic-coordinator\tcall' )" )" "1"
rigAssert "the pointer of the duty that runs when the schedule does not hold stays where it was" "$( rigPointer handed ):$( rigPointer handed-from )" "$rigHandedBefore:none"
rigTagNews="" rigHeld=""

echo "-- 5. the control: with no hold the duty starts on its inbox work, and the held source is not read --"
rigHold off
rigPass
rigAssert "the coordinator's duty starts on its inbox work, one start a pass" "$( rigStarts )" "magic-coordinator "
rigAssert "the held source is not read" "$( rigCalls probe )" "0"
rigAssert "a start with no hold is marked as no call's" "$( rigCalls "$( printf 'start\twork-duty.magic-coordinator\tcall' )" )" "0"
rigAssert "the start moves the duty's pointer to the newest tag" "$( rigPointer handed )" "1767000002.000000"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCHEDULE HOLD CALLS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'SCHEDULE_HOLD_CALLS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
