#!/usr/bin/env bash
## Behavioural check on which members the schedule starts a work duty for, and why (`AgentsToolsDispatcherScheduleWorkDuty` in
## AgentsTools.DispatcherSchedule.decl.include). What is measured is the start and its stated reason, never the roster: the roster, the duty
## records, the flags, the pace and the spawner are all stand-ins, so each rule is met on its own.
## Held:
##   1. worktime starts a standing member that has work, and says so with no reason clause.
##   2. overtime alone (worktime off) starts every standing member with work, as worktime does.
##   3. emergency alone (worktime off) starts a member other than the coordinator only for a pending task it owns marked urgent or emergency.
##   4. A pending item of the member carrying no mark starts nothing out of hours.
##   5. the coordinator starts in emergency out of hours, whatever it owns.
##   6. A `dispatch-*` pending item is never the reason a member starts. That one rule is declared and is not met: see the row that names it.
##   7. A member with a duty already running is left alone.
##   8. out of worktime with no flag on, the coordinator alone is started, on demand: its off-duty. The keepers wait.
##   9. a workspace that keeps no team data starts nothing, and says why: its board, inbox and note writes are refused there,
##      and its spawns fail with no agent launched. Its control is the row after it, the same pass in a team rig.
##  10. the routine follows the permission: a duty the schedule allows runs the work-duty routine, and one started on demand
##      with no permission runs the off-duty one.
##  11. the coordinator's direct task, out of hours: an item of kind inquiry-* in a member's own inbox that the coordinator
##      sent. A note it sent does not start the member, an inquiry from anyone else does not, and an empty inbox does not.
## Offline: no clock is faked, no workspace is read, and the spawner is a counter.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include" ] || rigRefuse "the schedule's include is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScheduleWorkDutyCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigData="$rigTmp/data" rigMembers="$rigTmp/members" rigSpawned="$rigTmp/spawned"
for rigName in keeper-rig-one keeper-rig-two magic-coordinator ; do mkdir -p "$rigMembers/$rigName" ; printf "status: active\n" > "$rigMembers/$rigName/SKILL.md" ; printf '# armed\n' > "$rigMembers/$rigName/$rigName.armed.md" ; done
mkdir -p "$rigMembers/keeper-rig-one" "$rigMembers/keeper-rig-two" "$rigSpawned" "$rigTmp/home" || exit 1
## The coordinator holds both duty routines, as the real member does: the hours alone then decide which one its duty runs.
for rigOne in magic-coordinator.off-duty.routine.md magic-coordinator.work-duty.routine.md ; do
	printf -- '---\ntype: routine\n---\n\nrig\n' > "$rigMembers/magic-coordinator/$rigOne" || exit 1
done
rigBoardStates "$rigData" pending || exit 1

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
## The board takes a pending item as its frontmatter, an owner and a mark.
rigPending(){ ## stem, owner, mark
	{
		printf -- '---\ntype: task\nowner: %s\n' "$2"
		[ -z "${3:-}" ] || printf 'mark: %s\n' "$3"
		printf -- '---\n\nrig item\n'
	} | rigStoreItem "$rigData" board pending $1.md
}
rigNoPending(){ rm -f "$rigData/board/pending"/*.md ; }
## The inbox the rows put one item in. The filename carries its own `.md`, which the item's own writer does not add, and
## each name's first word is the item's kind, so the prefix and the type field never disagree.
rigInboxClear(){ rm -f "$rigData/inboxes"/*/incoming/*.md ; }
rigInboxItem(){ ## member, item filename, sender or empty
	{
		printf -- '---\ntype: %s\n' "${2%%-*}"
		[ -z "${3:-}" ] || printf 'from: %s\n' "$3"
		printf -- '---\n\nrig work\n'
	} | rigStoreItem "$rigData" inbox "$1" "$2" || exit 1
}
## The stand-ins. Every one is inherited by the include's `type ... || . ` guards, so no real one is sourced over it.
##   the flags come from RIG_FLAGS, one `<flag>: yes|no` line each;
##   the spawner counts its calls in RIG_CALLS and always answers success;
##   the roster is the two rig members;
##   a duty record exists only where RIG_DUTY names the member.
## The workspace mode the rows run in, read by the gate's own reader: this rig keeps no settings file, so the mode is the
## environment's default (MDAT_WORKSPACE_MODE) and row 9 alone runs where the team data is not kept. File-global on purpose.
rigModeWord=team-rig
rigRun(){ ## -- the reasons the pass stated, from RIG_CALLS, and the line of each
	: > "$rigTmp/calls"
	: > "$rigTmp/run.out"
	: > "$rigTmp/reasons"
	## The schedule starts one duty a pass, so the pass runs three times, a pass for each member there is; a member started in one pass holds its duty in the next.
	for rigPassNo in 1 2 3 ; do
		env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDLT_ORIGIN="$MDLT_ORIGIN" \
			RIG_FLAGS="$rigTmp/flags" RIG_CALLS="$rigTmp/calls" RIG_MEMBERS="$rigMembers" RIG_DUTY="$rigTmp/duty" \
			RIG_DATA="$rigData" RIG_SPAWNED="$rigSpawned" RIG_MODE="$rigModeWord" RIG_REASONS="$rigTmp/reasons" \
			bash -c '
				MMDAPP="${RIG_DATA%/data}" ; export MMDAPP
				MDAT_DATA_ROOT="$RIG_DATA" ; export MDAT_DATA_ROOT
				MDAT_WORKSPACE_MODE="$RIG_MODE" ; export MDAT_WORKSPACE_MODE
				set +e +u
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ScheduleFlags.decl.include"
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamRegistry.decl.include"
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include" > /dev/null 2>&1
				## The include defines every helper this pass calls, so the stand-ins go in AFTER it is sourced, never before.
				AgentsToolsScheduleFlagsCurrentFlags(){ cat "$RIG_FLAGS" ; return 0 ; }
				## The pace gate reads the own measure of the live machine, so an offline check must stand it in: without this the rows
				## follow the speed of the computer they run on.
				AgentsToolsScheduleFlagsPaceText(){ printf "pace: 1 of 9 calls in 30 minutes -- under 7000, a duty start is allowed\n" ; return 0 ; }
				AgentsToolsScheduleFlagsPaceAllows(){ return 0 ; }
				AgentsToolsDispatcherScheduleDutyStaleClose(){ return 0 ; }
				AgentsToolsDispatcherScheduleTeamTags(){ return 0 ; }
				AgentsToolsDispatcherScheduleDmTags(){ return 0 ; }
				AgentsToolsDispatcherScheduleTagNews(){ return 1 ; }
				AgentsToolsTeamRegistryDirectoryText(){ for rigName in keeper-rig-one keeper-rig-two magic-coordinator ; do printf "%s\t%s/%s\n" "$rigName" "$RIG_MEMBERS" "$rigName" ; done ; }
				## The real resolver is measured, never stood in: the folder of the member decides which routine its duty runs.
				AgentsToolsDispatcherScheduleSpawn(){ printf "%s\t%s\n" "$1" "$4" >> "$RIG_CALLS" ; return 0 ; }
				AgentsToolsDispatcherScheduleTagCarry(){ return 0 ; }
				AgentsToolsDispatcherScheduleDemand(){ return 0 ; }
				AgentsToolsDispatcherScheduleDutyRestartDue(){ return 1 ; }
				AgentsToolsDispatcherScheduleWorkDutyRecord(){ { [ -s "$RIG_DUTY" ] && [ "$( cat "$RIG_DUTY" )" = "$1" ] ; } || LC_ALL=C cut -f1 "$RIG_CALLS" 2> /dev/null | grep -q -x -F "work-duty.$1" && { printf "%s/rig.spawn.md\n" "$RIG_SPAWNED" ; return 0 ; } ; return 1 ; }
				AgentsToolsDispatcherScheduleDutyLifetime(){ return 0 ; }
				AgentsToolsDispatcherScheduleWorkDuty 2>> "$RIG_REASONS"
			' > "$rigTmp/run.out" 2> /dev/null
	done
	## In the order the pass started them, never sorted: the order is part of what the rows read.
	printf '%s' "$( LC_ALL=C grep -E '^work-duty\.' "$rigTmp/calls" 2> /dev/null | LC_ALL=C cut -f1 | sed 's/^work-duty\.//' | LC_ALL=C tr '\n' ' ' )"
}
rigRoutineOf(){ ## member -- the routine its start was given, from the last call of the run
	awk -F '\t' -v wantText="work-duty.$1" '$1 == wantText { gotText = $2 ; } END { print gotText ; }' "$rigTmp/calls" 2> /dev/null
}
rigFlags(){ ## the flag lines the pass will read
	printf '%s\n' "$@" > "$rigTmp/flags"
}
rigInWorktime(){ rigFlags "worktime: yes" "weekend: no" "holidays: no" "emergency: no" "overtime: no" "learning: no" "supervised: no" ; }
rigOutOfTime(){ rigFlags "worktime: no" "weekend: no" "holidays: no" "emergency: no" "overtime: no" "learning: no" "supervised: no" ; }
rigOvertime(){ rigFlags "worktime: no" "weekend: no" "holidays: no" "emergency: no" "overtime: yes" "learning: no" "supervised: no" ; }
rigEmergency(){ rigFlags "worktime: no" "weekend: no" "holidays: no" "emergency: yes" "overtime: no" "learning: no" "supervised: no" ; }
rigDuty(){ printf '%s\n' "$1" > "$rigTmp/duty" ; }
rm -f "$rigTmp/duty"
## Every member has an inbox item, so demand is never the thing that varies below.
for rigName in keeper-rig-one keeper-rig-two magic-coordinator ; do
	rigInboxReady "$rigData" "$rigName" || exit 1
	printf -- '---\ntype: note\n---\n\nrig work\n' | rigStoreItem "$rigData" inbox "$rigName" note-20261106T000000Z-rig.md || exit 1
done

echo "-- 1. worktime --"
rigInWorktime ; rigNoPending
## The set order: the coordinator first, then the magic-* members, then every other member; the directory lists the keepers first.
rigAssert "in worktime every standing member with work is started, the coordinator first" "$( rigRun )" "magic-coordinator keeper-rig-one keeper-rig-two "

echo "-- 2. overtime alone --"
rigOvertime ; rigNoPending
## Team overtime gives a duty to a magic-* member alone: the keepers are started in worktime, or for a task of their own marked urgent or emergency.
rigAssert "with overtime on and worktime off, the magic members with work are started and the keepers are not" "$( rigRun )" "magic-coordinator "
rigAssert "and the coordinator's duty runs its work-duty routine" "$( rigRoutineOf magic-coordinator )" "magic-coordinator.work-duty.routine.md"

echo "-- 3. emergency alone, a marked pending task --"
rigEmergency
rigNoPending ; rigPending task-20261106T000000Z-rig keeper-rig-one important
## The marks that pass out of hours are bound by time and not by importance: urgent and emergency pass, important does not (AgentsToolsDispatcherScheduleWorkDuty, dutyOwners).
rigAssert "out of hours a member does not start for a pending task it owns that carries an important mark" "$( rigRun )" "magic-coordinator "
rigNoPending ; rigPending task-20261106T000001Z-rig keeper-rig-two emergency
rigAssert "and for one that carries an emergency mark" "$( rigRun )" "magic-coordinator keeper-rig-two "
rigNoPending ; rigPending task-20261106T000003Z-rig keeper-rig-two urgent
rigAssert "and for one that carries an urgent mark" "$( rigRun )" "magic-coordinator keeper-rig-two "

echo "-- 4. an unmarked pending task out of hours --"
rigNoPending ; rigPending task-20261106T000002Z-rig keeper-rig-one
rigAssert "an unmarked pending task starts no keeper out of hours" "$( rigRun )" "magic-coordinator "

echo "-- 5. the coordinator in emergency --"
rigNoPending
rigAssert "out of hours in emergency, the keepers wait and the coordinator starts" "$( rigRun )" "magic-coordinator "

echo "-- 6. a dispatch-* item is never the reason --"
rigNoPending ; rigPending dispatch-20261106T000000Z-rig keeper-rig-one important
rigAssert "a dispatch-* pending item starts no keeper out of hours" "$( rigRun )" "magic-coordinator "

echo "-- 7. a member whose duty already runs --"
rigInWorktime ; rigNoPending ; rigDuty keeper-rig-one
rigAssert "a member whose duty is already running is not started again" "$( rigRun )" "magic-coordinator keeper-rig-two "
rm -f "$rigTmp/duty"

echo "-- 8. out of worktime, no flag on: the coordinator's off-duty alone --"
rigOutOfTime ; rigNoPending
rigAssert "worktime off, overtime and emergency off: only the coordinator is started, on its demand, the keepers wait" "$( rigRun )" "magic-coordinator "
rigOutOfTime ; rigNoPending ; rigDuty magic-coordinator
rigAssert "a coordinator whose duty already runs is not started again, and no keeper is" "$( rigRun )" ""
rm -f "$rigTmp/duty"

echo "-- 9. a workspace that keeps no team data --"
rigModeWord=just-agents ; rigInWorktime ; rigNoPending
rigAssert "in worktime a workspace that keeps no team data starts nothing" "$( rigRun )" ""
## The refusal is said once a pass (AgentsToolsDispatcherScheduleStartsAllowed), and rigRun runs three passes, so the count is the three.
rigAssert "and says why, once a pass" \
	"$( grep -c -F 'schedule: nothing is started this pass' "$rigTmp/reasons" 2> /dev/null )" "3"
rigAssert "and the reason names the cause, which is the missing team data" \
	"$( grep -c -F 'this workspace keeps no team data' "$rigTmp/reasons" 2> /dev/null )" "3"
rigModeWord=team-rig
rigInWorktime ; rigNoPending
rigAssert "CONTROL: the same pass in the team rig starts them" "$( rigRun )" "magic-coordinator keeper-rig-one keeper-rig-two "

## Which routine the hours give, from the start itself: the resolver is the real one, and the call site is what is measured.
rigOutOfTime ; rigNoPending
rigAssert "the coordinator's duty is started" "$( rigRun )" "magic-coordinator "
rigAssert "out of worktime it runs its off-duty routine" "$( rigRoutineOf magic-coordinator )" "magic-coordinator.off-duty.routine.md"
rigInWorktime ; rigNoPending
rigAssert "CONTROL: in worktime its duty is started" "$( rigRun )" "magic-coordinator keeper-rig-one keeper-rig-two "
rigAssert "in worktime it runs its work-duty routine" "$( rigRoutineOf magic-coordinator )" "magic-coordinator.work-duty.routine.md"

echo "-- 10. which routine the permission gives --"
## The discriminating case: the coordinator is allowed a duty in emergency out of hours, where the clock word and the
## permission word differ. The permission decides, so it runs the work-duty routine.
rigEmergency ; rigNoPending
rigAssert "in emergency out of hours the coordinator duty is started" "$( rigRun )" "magic-coordinator "
rigAssert "out of worktime, allowed by emergency, it runs its work-duty routine" "$( rigRoutineOf magic-coordinator )" "magic-coordinator.work-duty.routine.md"
rigInWorktime ; rigNoPending
rigAssert "CONTROL: in worktime the whole roster starts" "$( rigRun )" "magic-coordinator keeper-rig-one keeper-rig-two "
rigAssert "CONTROL: and the coordinator routine is the work-duty one" "$( rigRoutineOf magic-coordinator )" "magic-coordinator.work-duty.routine.md"
## The plain case, beside the discriminating one: no permission, and the duty is started on demand, so it is the off-duty one.
rigOutOfTime ; rigNoPending
rigAssert "out of worktime, allowed by nothing, it still runs its off-duty routine" "$( rigRun )" "magic-coordinator "
rigAssert "and that routine is the off-duty one" "$( rigRoutineOf magic-coordinator )" "magic-coordinator.off-duty.routine.md"

echo "-- 11. emergency out of hours: the coordinator's direct task --"
rigEmergency
rigNoPending ; rigInboxClear
rigInboxItem keeper-rig-one note-20261106T000200Z-rig.md magic-coordinator
rigAssert "a note the coordinator sent starts no keeper out of hours" "$( rigRun )" "magic-coordinator "
rigNoPending ; rigInboxClear
rigInboxItem keeper-rig-one inquiry-20261106T000201Z-rig.md magic-coordinator
rigAssert "an inquiry the coordinator sent starts that keeper out of hours" "$( rigRun )" "magic-coordinator keeper-rig-one "
rigNoPending ; rigInboxClear
rigInboxItem keeper-rig-one inquiry-20261106T000202Z-rig.md keeper-rig-two
rigAssert "an inquiry another member sent starts nobody out of hours" "$( rigRun )" "magic-coordinator "
## The rows above hold one item per inbox. This one holds two, because two lines in two files are not one direct task.
rigNoPending ; rigInboxClear
rigInboxItem keeper-rig-one note-20261106T000203Z-rig.md magic-coordinator
rigInboxItem keeper-rig-one inquiry-20261106T000204Z-rig.md keeper-rig-two
rigAssert "a coordinator note beside another member's inquiry starts nobody" "$( rigRun )" "magic-coordinator "
rigNoPending ; rigInboxClear
rigAssert "an empty inbox starts nobody out of hours" "$( rigRun )" "magic-coordinator "

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCHEDULE WORK DUTY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'SCHEDULE_WORK_DUTY: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
