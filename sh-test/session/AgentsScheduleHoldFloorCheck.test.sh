#!/usr/bin/env bash
## Behavioural check on what a hold stops and what it leaves running (epic S22, the hold floor): a hold stops the start of new work and
## never the review of handbacks, the release of finished sessions or the close of a dead run, and the coordinator's duty runs its board
## group under a hold. `AgentsToolsDispatcherScheduleLoop` and `AgentsToolsDispatcherScheduleWorkDuty`, in AgentsTools.DispatcherSchedule.decl.include, run
## for three passes over a rig, each row against its control with no hold:
##   1. HOLDING IS HOLDING (the human-owner's rule): no autorun, no supervision, no retest drain and no duty. The pending start
##      runs, and starts the items whose tier is `urgent` or `emergency` alone. The emergency step still runs on those two tiers.
##   2. UNDER A HOLD ONLY HIS DIRECT MESSAGE WAKES THE COORDINATOR'S DUTY: the board's news starts nothing, and a message from
##      the human-owner in his direct conversation starts the coordinator's duty alone.
##   3. UNDER A HOLD A DEAD DUTY RECORD IS CLOSED, the finished runs are released, and every live duty is told to go,
##      the coordinator's included: the dismissal takes it once it waits idle, and no lifetime rule keeps it.
##   4. THE CONTROLS: the same rig with no hold starts the whole roster, runs every step, closes, releases and runs the lifetime.
## The steps below the pass are stand-ins that count their calls, and the spawner is a counter. The board and the inboxes are written by
## their owners. Offline: no session is made and no setting of any workspace is read or written.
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
rigTmp="$( rigTempDir AgentsScheduleHoldFloorCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigMembers="$rigTmp/members" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/agents" "$rigHome" || exit 1
: > "$rigTmp/settings"
: > "$rigTmp/calls"
: > "$rigTmp/duty"
for rigOne in keeper-rig-one keeper-rig-two magic-coordinator ; do
	mkdir -p "$rigMembers/$rigOne" || exit 1
	printf 'status: active\n' > "$rigMembers/$rigOne/SKILL.md"
	printf '# armed\n' > "$rigMembers/$rigOne/$rigOne.armed.md"
done
for rigOne in magic-coordinator.off-duty.routine.md magic-coordinator.work-duty.routine.md ; do
	printf -- '---\ntype: routine\n---\n\nrig\n' > "$rigMembers/magic-coordinator/$rigOne" || exit 1
done
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerOrigin="$MDLT_ORIGIN"
rigOwnerBoardReady || exit 1
## Every member has an inbox item, so the inbox is never what decides a start below.
for rigOne in keeper-rig-one keeper-rig-two magic-coordinator ; do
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
## ONE PRELUDE, AND EVERY CALL IS A SHELL OF ITS OWN OVER IT. The include is sourced first, because it defines these very functions: a stand-in
## placed before it would be overwritten by the real one, and the check would measure the real schedule instead of its rig.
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
## magic-team --select-default <key> <fallback> | --upsert <key> <value> | --delete <key>, over the rig's own key file.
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
## The flags: the hours are the rig's, and the holding line is the real flag line over the rig's own settings.
AgentsToolsScheduleFlagsCurrentFlags(){
	printf 'worktime: yes\nweekend: no\nholidays: no\n'
	AgentsToolsScheduleCommonFlagLine holding "" "" "$( date +%s )"
	printf 'emergency: no\novertime: no\nlearning: no\nsupervised: no\n'
	return 0
}
## The steps of the pass that start or release, each a counter.
AgentsToolsDispatcherScheduleSpawnReport(){ printf 'report\n' >> "$RIG_CALLS" ; }
AgentsToolsDispatcherScheduleLearningStep(){ printf 'learn\n' >> "$RIG_CALLS" ; }
AgentsToolsDispatcherScheduleAutorun(){ printf 'autorun\n' >> "$RIG_CALLS" ; }
AgentsToolsDispatcherScheduleStartPending(){ printf 'start-pending\n' >> "$RIG_CALLS" ; }
AgentsToolsDispatcherScheduleIdleRunsEnd(){ printf 'idle-runs\n' >> "$RIG_CALLS" ; }
AgentsToolsDispatcherScheduleRetestDrain(){ printf 'retest\n' >> "$RIG_CALLS" ; }
AgentsToolsDispatcherScheduleSupervision(){ printf 'supervision\n' >> "$RIG_CALLS" ; }
AgentsToolsDispatcherScheduleImportantEmergency(){ printf 'emergency\n' >> "$RIG_CALLS" ; }
## What the duty step asks of the rest: the pace allows, the roster is the rig's three members, no tag is news, and the spawner counts.
AgentsToolsScheduleFlagsPaceText(){ printf 'pace: 1 of 9 calls in 5 minutes -- under 4s, a duty start is allowed\n' ; return 0 ; }
AgentsToolsScheduleFlagsPaceAllows(){ return 0 ; }
AgentsToolsDispatcherScheduleTeamTags(){ return 0 ; }
AgentsToolsDispatcherScheduleDmTags(){ return 0 ; }
AgentsToolsDispatcherScheduleTagNews(){ [ "${RIG_DM_NEWS:-}" = "$1" ] ; }
## The held source's probe, the function the pass calls under a hold: it holds a row for the member the rig names.
AgentsToolsMemberWaitHolding(){ case "${RIG_DM_NEWS:-}" in "$1") printf '1 | URIGOWNER | rig\n' > "$3" ;; *) : > "$3" ;; esac ; return 0 ; }
AgentsToolsDispatcherScheduleDismiss(){ printf 'dismiss\t%s\n' "${RIG_DISMISSING:-member}" >> "$RIG_CALLS" ; return 0 ; }
AgentsToolsDispatcherScheduleTagCarry(){ return 0 ; }
AgentsToolsDispatcherScheduleTagGive(){ return 0 ; }
AgentsToolsDispatcherScheduleDutyRestartDue(){ return 1 ; }
AgentsToolsDispatcherScheduleDutyBlockedDetach(){ return 1 ; }
AgentsToolsTeamRegistryDirectoryText(){ local rigM ; for rigM in keeper-rig-one keeper-rig-two magic-coordinator ; do printf '%s\t%s/%s\n' "$rigM" "$RIG_MEMBERS" "$rigM" ; done ; }
AgentsToolsDispatcherScheduleSpawn(){ printf 'start\t%s\n' "$1" >> "$RIG_CALLS" ; return 0 ; }
## A dead duty record and a live duty's lifetime, each a counter. A member holds a live duty where RIG_DUTY names it, or where an earlier pass started it.
AgentsToolsDispatcherScheduleStartedDutyRecords(){ [ -z "${RIG_STALE:-}" ] || printf '%s\n' "$RIG_STALE" ; }
AgentsToolsDispatcherScheduleDutyStaleClose(){ printf 'close\t%s\n' "$1" >> "$RIG_CALLS" ; return 0 ; }
AgentsToolsDispatcherScheduleDutyLifetime(){ printf 'lifetime\t%s\n' "$2" >> "$RIG_CALLS" ; return 0 ; }
AgentsToolsDispatcherScheduleWorkDutyRecord(){
	grep -q -x -F -e "$1" "$RIG_DUTY" 2> /dev/null && { printf '%s/rig.spawn.md\n' "$RIG_WS" ; return 0 ; }
	grep -q -x -F -e "start"$'\t'"work-duty.$1" "$RIG_CALLS" 2> /dev/null && { printf '%s/rig.spawn.md\n' "$RIG_WS" ; return 0 ; }
	return 1
}
PRELUDE
## EVERY CALL IS BOUNDED: a step that is not a stand-in would otherwise run the whole schedule in this rig, so the check says a call stood still.
rigRun(){ ## the shell words to run after the prelude
	: > "$rigTmp/calls"
	env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigHome" MDLT_ORIGIN="$MDLT_ORIGIN" MDSC_CMD=check \
		RIG_SETTINGS="$rigTmp/settings" RIG_CALLS="$rigTmp/calls" RIG_INCLUDE="$rigInclude" RIG_WS="$rigWs" RIG_DATA="$rigData" \
		RIG_MEMBERS="$rigMembers" RIG_DUTY="$rigTmp/duty" RIG_STALE="${rigStale:-}" RIG_DM_NEWS="${rigDmNews:-}" \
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
## Three passes, each in a subshell of its own, so a pass starts from no state of the one before. The schedule starts one duty a pass.
rigPasses(){ rigRun 'for rigPass in 1 2 3 ; do ( AgentsToolsDispatcherScheduleLoop ) ; done' ; }
rigHold(){ ## on|off
	if [ "$1" = on ] ; then rigRun 'AgentsToolsScheduleOverride --override-flag holding > /dev/null'
	else rigRun 'AgentsToolsScheduleOverride --override-flag --no holding > /dev/null' ; fi
}
rigStarts(){ ## the members whose duty the passes started, in the order they were started
	awk -F '\t' '$1 == "start" { sub( /^work-duty\./, "", $2 ) ; printf "%s ", $2 ; }' "$rigTmp/calls"
}
rigCalls(){ ## a line of the call log, whole -- how many times it stands there
	grep -c -x -F -- "$1" "$rigTmp/calls" || :
}
rigReview(){ printf -- '---\ntype: task\nowner: magic-coordinator\n---\n\n# rig\n' | rigOwnerBoardPut review task-20261120T000000Z-rig-review.md || rigRefuse "the review item could not be written" ; }
rigNoReview(){ rm -f "$rigData/board/review"/*.md ; }

echo "-- 1. holding is holding: no duty starts, and only his direct message wakes the coordinator --"
rigHold on
rigAssert "the rig is holding: the flags line says so" "$( rigRun 'AgentsToolsScheduleFlagsCurrentFlags --current-flags' ; grep -c -x 'holding: yes' "$rigTmp/out" || : )" 1
rigReview
rigPasses
rigAssert "the board has a review item: no duty is started, the board's news wakes nothing under a hold" "$( rigStarts )" ""
rigDmNews=magic-coordinator
rigPasses
rigAssert "a message from the human-owner in his direct conversation starts the coordinator's duty alone" "$( rigStarts )" "magic-coordinator "
rigDmNews=""
rigAssert "no autorun routine is started" "$( rigCalls autorun )" 0
rigAssert "the pending start runs under the hold, its own tier filter the guard" "$( rigCalls start-pending )" 3
rigAssert "no supervision is started" "$( rigCalls supervision )" 0
rigAssert "the emergency step still runs under the hold, its own tier filter the guard" "$( rigCalls emergency )" 3
rigAssert "no retest drain is started" "$( rigCalls retest )" 0
rigAssert "the finished runs are released, in each of the three passes" "$( rigCalls idle-runs )" 3
rigAssert "and what ended is reported, and the learning step runs" "$( rigCalls report ):$( rigCalls learn )" "3:3"
rigNoReview
rigPasses
rigAssert "the board has no news: no duty is started, whatever the inboxes hold" "$( rigStarts )" ""

echo "-- 2. under a hold a dead duty record is closed, a member's live duty is told to go --"
rigStale="$rigTmp/dead.spawn.md"
rigPasses
rigAssert "a dead duty record is closed in each pass" "$( rigCalls "$( printf 'close\t%s' "$rigStale" )" )" 3
rigStale=""
## The coordinator holds a live duty too, so no start in the pass ends the walk before the keeper's duty is reached.
printf 'keeper-rig-one\nmagic-coordinator\n' > "$rigTmp/duty"
rigPasses
rigAssert "every live duty is told to go in each pass, the coordinator's included, and no lifetime rule keeps one" "$( rigCalls "$( printf 'dismiss\tmember' )" ):$( rigCalls "$( printf 'lifetime\tkeeper-rig-one' )" ):$( rigCalls "$( printf 'lifetime\tmagic-coordinator' )" )" "6:0:0"
: > "$rigTmp/duty"

echo "-- 3. the controls: the same rig with no hold --"
rigHold off
rigAssert "the flags line says no hold" "$( rigRun 'AgentsToolsScheduleFlagsCurrentFlags --current-flags' ; grep -c -x 'holding: no' "$rigTmp/out" || : )" 1
rigReview
rigPasses
rigAssert "with a review item the whole roster is started, the coordinator first" "$( rigStarts )" "magic-coordinator keeper-rig-one keeper-rig-two "
rigAssert "the autorun, the pending start, the supervision, the emergency and the retest steps all run" \
	"$( rigCalls autorun ):$( rigCalls start-pending ):$( rigCalls supervision ):$( rigCalls emergency ):$( rigCalls retest )" "3:3:3:3:3"
rigAssert "the finished runs are released, with no hold too" "$( rigCalls idle-runs )" 3
rigNoReview
rigPasses
rigAssert "with no board news the roster is still started, on its inbox work" "$( rigStarts )" "magic-coordinator keeper-rig-one keeper-rig-two "
rigStale="$rigTmp/dead.spawn.md"
rigPasses
rigAssert "a dead duty record is closed in each pass, with no hold too" "$( rigCalls "$( printf 'close\t%s' "$rigStale" )" )" 3
rigStale=""
## The coordinator holds a live duty too, so no start in the pass ends the walk before the keeper's duty is reached.
printf 'keeper-rig-one\nmagic-coordinator\n' > "$rigTmp/duty"
rigPasses
rigAssert "with no hold the lifetime rule of a member's live duty runs in each pass, and it is not told to go" "$( rigCalls "$( printf 'lifetime\tkeeper-rig-one' )" ):$( rigCalls "$( printf 'dismiss\tmember' )" )" "3:0"
: > "$rigTmp/duty"

echo "-- 4. cleared again, a hold that was set and lifted leaves nothing behind --"
rigHold on
rigHold off
rigReview
rigPasses
rigAssert "after the hold is lifted the roster is started again" "$( rigStarts )" "magic-coordinator keeper-rig-one keeper-rig-two "
rigAssert "and the pass no longer says it is holding" "$( grep -c 'holding:' "$rigTmp/out" || : )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCHEDULE HOLD FLOOR CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'SCHEDULE_HOLD_FLOOR: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
