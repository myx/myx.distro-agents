#!/usr/bin/env bash
## Behavioural check on what a hold does to the two schedule steps that read an item's `mark:`: a hold does no board work and starts no
## session, and only `emergency` passes it. `AgentsToolsDispatcherScheduleStartPending` and `AgentsToolsDispatcherScheduleImportantEmergency`, both in
## sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include, reached from `AgentsToolsDispatcherScheduleLoop`. The real functions run over a rig of
## their own: the board and the inbox are written by their owners, the spawner, the pace, the items tool and the other steps of the pass
## are stubs, and the hold is answered through both doors the tooling reads it by, the `holding:` line of the flags and
## `AgentsToolsScheduleMemberFlagsOverrideLeft MDAT_SCHEDULE_HOLDING`, so a row measures the decision and not the door.
## HELD, each row beside the control that must come out the other way:
##   1. A HELD PASS STARTS AN `emergency` PENDING ITEM ALONE, not an `urgent` or `important` one. Control: with no hold it starts that.
##   2. ONLY `emergency` PASSES THE HOLD. An item marked `urgent` or `important`, or carrying no `mark:`, does not start and is not moved
##      out of pending, and an inline item of a member with a live duty is not handed to that duty. Controls: with no hold each goes.
##   3. UNDER A HOLD AN `emergency` ITEM ALONE STARTS THE ADVANCE, confirmed with the human-owner; an `urgent` or `important` item of
##      magic-coordinator's incoming starts none. Controls: with no hold each mark starts the advance routine.
## Offline: nothing is spawned, posted or moved outside this rig's own tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
tierHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
tierRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$tierHere/schedule/AgentsTools.DispatcherSchedule.decl.include" ] || tierRefuse "the schedule's functions are not at the origin this workspace resolves: $tierHere"
[ -f "$tierHere/inbox/AgentsInboxMarkScan.awk" ] || tierRefuse "the inbox mark scan is not at the origin this workspace resolves: $tierHere"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
tierTmp="$( rigTempDir AgentsScheduleTierHoldFloorCheck )" || exit 1
tierTmp="$( cd "$tierTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$tierTmp"' EXIT
tierFails=0 tierPasses=0
tierAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; tierPasses=$(( tierPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; tierFails=$(( tierFails + 1 )) ; fi
}
## Every store of this rig is written by its owner's own writer, never by hand here.
tierRealOrigin="$MDLT_ORIGIN"
tierWs="$tierTmp/ws"
tierData="$tierWs/data"
tierPending="$tierData/board/pending"
tierIncoming="$tierData/inboxes/magic-coordinator/incoming"
tierSpawnLog="$tierTmp/spawn.log"
tierItemsLog="$tierTmp/items.log"
tierPassLog="$tierTmp/steps.log"
tierConfirmLog="$tierTmp/confirm.log"
mkdir -p "$tierWs/.local" "$tierIncoming"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$tierWs" rigOwnerData="$tierData" rigOwnerHome="$tierTmp/home" rigOwnerSkills="$tierTmp/skills" rigOwnerOrigin="$MDLT_ORIGIN"
rigOwnerBoardReady || tierRefuse "the board's folders could not be made ready"
rigOwnerInboxReady magic-coordinator || tierRefuse "the coordinator's inbox could not be made ready"
## A tree of the origin's own: its whole sh-lib and sh-scripts as real copies, with the one items tool stubbed on top.
tierOrigin="$tierTmp/origin"
mkdir -p "$tierOrigin/myx/myx.distro-agents/sh-scripts"
rigCopyTree "$tierRealOrigin/myx/myx.distro-.local" "$tierOrigin/myx/myx.distro-.local" || tierRefuse "the origin's local package is not there"
rigCopyTree "$tierRealOrigin/myx/myx.distro-agents/sh-lib" "$tierOrigin/myx/myx.distro-agents/sh-lib" || tierRefuse "the origin's sh-lib is not there"
cat > "$tierOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh" <<'TIERITEMS'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${TIER_ITEMS_LOG:?}"
[ -z "${TIER_ITEMS_FAIL:-}" ] || { echo "⛔ ERROR: the move was refused" >&2 ; exit 1 ; }
exit 0
TIERITEMS
export TIER_ITEMS_LOG="$tierItemsLog"
export MMDAPP="$tierWs" MDAT_DATA_ROOT="$tierData" MDSC_CMD=check
## The includes are sourced as the schedule thread sources them, with no `set -u`: they read variables a caller may not have set.
set +u
MDLT_ORIGIN="$tierRealOrigin" . "$tierHere/schedule/AgentsTools.ScheduleFlags.decl.include"
MDLT_ORIGIN="$tierRealOrigin" . "$tierHere/schedule/AgentsTools.ScheduleMemberFlags.decl.include"
MDLT_ORIGIN="$tierRealOrigin" . "$tierHere/schedule/AgentsTools.DispatcherSchedule.decl.include" > /dev/null 2>&1
MDLT_ORIGIN="$tierRealOrigin" . "$tierHere/board/AgentsTools.BoardItemHandler.decl.include" > /dev/null 2>&1
set -u
type AgentsToolsDispatcherScheduleStartPending > /dev/null 2>&1 || tierRefuse "AgentsToolsDispatcherScheduleStartPending is not defined by sourcing the schedule's functions"
type AgentsToolsDispatcherScheduleImportantEmergency > /dev/null 2>&1 || tierRefuse "AgentsToolsDispatcherScheduleImportantEmergency is not defined by sourcing the schedule's functions"
type AgentsToolsDispatcherScheduleLoop > /dev/null 2>&1 || tierRefuse "AgentsToolsDispatcherScheduleLoop is not defined by sourcing the schedule's functions"
export MDLT_ORIGIN="$tierOrigin"

## THE RIG'S STATE, read by the stubs below: the hold, the worktime, the live duties and the running members.
tierHold=no tierWorktime=yes tierDutyMembers="" tierRunMembers=""
## Both doors of the hold answer from one value, so a row measures the decision and not the door the build happens to read.
AgentsToolsScheduleMemberFlagsOverrideLeft(){ case "${1:-}" in
	MDAT_SCHEDULE_HOLDING) [ "$tierHold" = yes ] && printf 'on\n' ; return 0 ;;
esac ; return 0 ; }
AgentsToolsScheduleFlagsCurrentFlags(){ printf 'worktime: %s\novertime: no\nemergency: no\nholding: %s\n' "$tierWorktime" "$tierHold" ; }
AgentsToolsDispatcherScheduleStartsAllowed(){ return 0 ; }
AgentsToolsDispatcherScheduleStartingAllowed(){ return 0 ; }
AgentsToolsBoardItemHandler(){ printf 'routine\t%s\tstub\n' "$( sed -n 's/^handler-routine: //p' "$1" | sed -n 1p | LC_ALL=C grep . || printf 'magic-team.verify.routine.md' )" ; }
## The gate of the limit's own file stands beside its stand-in, so the pass's guarded load leaves the stand-in in place.
AgentsToolsSpawnSessionParent(){ : ; }
AgentsToolsSpawnLimitReached(){ return 1 ; }
AgentsToolsDispatcherScheduleSpawn(){ printf '%s\n' "$*" >> "$tierSpawnLog" ; }
AgentsToolsScheduleFlagsPaceText(){ printf 'pace: 1000 of 300 calls in 30 minutes -- under the limit, a duty start is allowed\n' ; }
AgentsToolsDispatcherScheduleWorkDutyRecord(){ case " $tierDutyMembers " in *" $1 "*) printf 'record\n' ; return 0 ;; esac ; return 1 ; }
AgentsToolsDispatcherScheduleMemberRuns(){ case " $tierRunMembers " in *" $1 "*) return 0 ;; esac ; return 1 ; }
## The pass's other steps, each a counter, so a joined run says whether the pass ran at all. The pending start and the
## important-and-emergency step are the real functions, and are never stubbed here.
AgentsToolsDispatcherScheduleSpawnReport(){ printf 'spawn-report\n' >> "$tierPassLog" ; }
AgentsToolsDispatcherScheduleAutorun(){ printf 'autorun\n' >> "$tierPassLog" ; }
AgentsToolsDispatcherScheduleWorkDuty(){ printf 'work-duty\n' >> "$tierPassLog" ; }
AgentsToolsDispatcherScheduleIdleRunsEnd(){ printf 'idle-runs\n' >> "$tierPassLog" ; }
AgentsToolsDispatcherScheduleRetestDrain(){ printf 'retest-drain\n' >> "$tierPassLog" ; }
AgentsToolsDispatcherScheduleSupervision(){ printf 'supervision\n' >> "$tierPassLog" ; }
AgentsToolsDispatcherScheduleLearningStep(){ printf 'learning\n' >> "$tierPassLog" ; }
## The emergency confirmation posts to the owner's channel; here it is a line in a log, so nothing leaves the rig.
AgentsToolsDispatcherScheduleEmergencyConfirm(){ printf '%s\n' "$1" >> "$tierConfirmLog" ; }

tierItem(){ ## file name, then header lines -- one approved item of this rig's board-pending
	local itemName="$1"
	shift
	{ printf '%s\n' '---' 'approved-by: human-owner' 'handler-routine: magic-team.epic-build.routine.md' ; printf '%s\n' "$@" ; printf '%s\n' '---' '' '# an item' ; } | rigOwnerBoardPut pending "$itemName"
}
tierMarked(){ ## file name, mark -- one item of the coordinator's incoming carrying that mark
	{ printf '%s\n' '---' 'type: note' 'from: rig' 'owner: magic-coordinator' "mark: $2" ; printf '%s\n' '---' '' '# a note' ; } | rigOwnerInboxPut magic-coordinator "$1"
}
tierReset(){ rm -rf "$tierPending"/*.md "${tierPending%/pending}/running"/*.md "$tierIncoming"/*.md "$tierSpawnLog" "$tierItemsLog" "$tierPassLog" "$tierConfirmLog" "$tierWs/.local/agents/schedule/seen/skips-said" ; tierHold=no tierWorktime=yes tierDutyMembers="" tierRunMembers="" ; unset agentsSchedulePassNow agentsSchedulePassFlagsAt agentsSchedulePassFlags agentsSchedulePassStarted agentsScheduleStartsRefused agentsScheduleSkipAt agentsScheduleSkipRows 2> /dev/null || : ; }
tierSpawnedOf(){ ## the key a start names, as its first word -- how many starts name it
	[ -f "$tierSpawnLog" ] || { printf '0\n' ; return 0 ; }
	awk -v wantText="$1" '$1 == wantText { rowCount++ ; } END { print rowCount + 0 ; }' "$tierSpawnLog"
}
## Moved is read where the pass wrote it: an item lies in the rig's board-running.
tierMoved(){ local movedFile ; for movedFile in "${tierPending%/pending}/running"/*.md ; do [ ! -f "$movedFile" ] || { printf 'moved' ; return 0 ; } ; done ; printf 'untouched' ; }
tierPasses(){ [ -f "$tierPassLog" ] && grep -c -x 'spawn-report' "$tierPassLog" || printf '0' ; }
tierConfirmed(){ ## item file name -- how many confirmations name it
	[ -f "$tierConfirmLog" ] || { printf '0\n' ; return 0 ; }
	awk -v wantText="$1" '$0 == wantText { rowCount++ ; } END { print rowCount + 0 ; }' "$tierConfirmLog"
}
tierConfirmedAny(){ [ -f "$tierConfirmLog" ] && wc -l < "$tierConfirmLog" | tr -d ' ' || printf '0' ; }
tierOut=""
tierRunCall(){ ## the function to call -- its own output
	tierOut="$( "$@" 2>&1 )"
}
tierRunPass(){ tierRunCall AgentsToolsDispatcherScheduleStartPending ; }
tierRunLoop(){ tierRunCall AgentsToolsDispatcherScheduleLoop ; }

echo "-- 1. a held pass starts an emergency pending item alone --"
tierReset
tierHold=yes
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: emergency'
tierRunLoop
tierAssert "under a hold one pass of the loop starts an approved emergency item" "$( tierSpawnedOf pending.task-20261203T0320Z-a ):$( tierMoved )" "1:moved"
tierReset
tierHold=yes
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: urgent'
tierRunLoop
tierAssert "CONTROL: the held pass ran a step of its own" "$( tierPasses )" "1"
tierAssert "under a hold one pass of the loop starts no approved urgent item, and leaves it in pending" "$( tierSpawnedOf pending.task-20261203T0320Z-a ):$( tierMoved )" "0:untouched"
tierReset
tierHold=yes
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: important'
tierRunLoop
tierAssert "an important item is not started by a held pass" "$( tierPasses ):$( tierSpawnedOf pending.task-20261203T0320Z-a )" "1:0"
tierReset
tierHold=no
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: important'
tierRunLoop
tierAssert "CONTROL: with no hold the same pass starts that item, so the row above is about the hold" "$( tierPasses ):$( tierSpawnedOf pending.task-20261203T0320Z-a )" "1:1"

echo "-- 2. under a hold only emergency passes: nothing else starts or leaves pending --"
tierReset
tierHold=yes
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: urgent'
tierRunPass
tierAssert "under a hold an urgent item does not start, and stays in pending" "$( tierSpawnedOf pending.task-20261203T0320Z-a ):$( tierMoved )" "0:untouched"
tierReset
tierHold=yes
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: emergency'
tierRunPass
tierAssert "under a hold an emergency item starts, and is moved to running" "$( tierSpawnedOf pending.task-20261203T0320Z-a ):$( tierMoved )" "1:moved"
tierInline(){ ## -- one approved inline item of a member with a live duty, marked urgent
	printf '%s\n' '---' 'approved-by: human-owner' 'handler-routine: magic-team.inline.routine.md' 'owner: magic-developer' 'mark: urgent' '---' '' '# an item' | rigOwnerBoardPut pending task-20261203T0320Z-inline.md
}
tierReset
tierHold=yes
tierDutyMembers=magic-developer
tierInline
tierRunPass
tierAssert "under a hold an inline item is not handed to a live duty, and stays in pending" "$( tierMoved )" "untouched"
tierReset
tierDutyMembers=magic-developer
tierInline
tierRunPass
tierAssert "CONTROL: with no hold that inline item goes to the duty, so the row above is about the hold" "$( tierMoved )" "moved"
tierReset
tierHold=yes
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: important'
tierRunPass
tierAssert "under a hold an important item does not start, and stays in pending" "$( tierSpawnedOf pending.task-20261203T0320Z-a ):$( tierMoved )" "0:untouched"
tierReset
tierHold=yes
tierItem task-20261203T0320Z-a.md 'owner: magic-developer'
tierRunPass
tierAssert "under a hold an item carrying no mark does not start, and stays in pending" "$( tierSpawnedOf pending.task-20261203T0320Z-a ):$( tierMoved )" "0:untouched"
tierReset
tierHold=no
tierItem task-20261203T0320Z-a.md 'owner: magic-developer'
tierRunPass
tierAssert "CONTROL: with no hold an item carrying no mark starts, so the row above is about the hold" "$( tierSpawnedOf pending.task-20261203T0320Z-a )" "1"
tierReset
tierHold=no
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: important'
tierRunPass
tierAssert "CONTROL: with no hold an important item starts, so the held row is about the hold and not the mark" "$( tierSpawnedOf pending.task-20261203T0320Z-a )" "1"
tierReset
tierHold=no
tierItem task-20261203T0320Z-a.md 'owner: magic-developer' 'mark: urgent'
tierRunPass
tierAssert "and an urgent item starts with no hold" "$( tierSpawnedOf pending.task-20261203T0320Z-a )" "1"

echo "-- 3. under a hold the important-and-emergency step starts the advance for an emergency alone --"
tierReset
tierHold=yes
tierWorktime=no
tierMarked note-20261203T0320Z-urgent.md urgent
tierRunCall AgentsToolsDispatcherScheduleImportantEmergency
tierAssert "under a hold an urgent item of the coordinator's incoming starts no advance routine" "$( tierSpawnedOf advance.magic-coordinator )" "0"
tierAssert "and it is no emergency: nothing is confirmed for it" "$( tierConfirmedAny )" "0"
tierReset
tierHold=yes
tierWorktime=no
tierMarked note-20261203T0321Z-emergency.md emergency
tierRunCall AgentsToolsDispatcherScheduleImportantEmergency
tierAssert "under a hold an emergency item starts the advance, and is confirmed with the human-owner" \
	"$( tierSpawnedOf advance.magic-coordinator ):$( tierConfirmed note-20261203T0321Z-emergency.md )" "1:1"
tierReset
tierHold=yes
tierWorktime=no
tierMarked note-20261203T0322Z-important.md important
tierRunCall AgentsToolsDispatcherScheduleImportantEmergency
tierAssert "under a hold an important item starts nothing, so the urgent row is about the tier" "$( tierSpawnedOf advance.magic-coordinator ):$( tierConfirmedAny )" "0:0"
tierReset
tierHold=no
tierWorktime=no
tierMarked note-20261203T0323Z-important.md important
tierRunCall AgentsToolsDispatcherScheduleImportantEmergency
tierAssert "CONTROL: with no hold an important item still starts the advance, so the row above is about the hold" "$( tierSpawnedOf advance.magic-coordinator )" "1"
tierReset
tierHold=no
tierWorktime=no
tierMarked note-20261203T0324Z-urgent.md urgent
tierRunCall AgentsToolsDispatcherScheduleImportantEmergency
tierAssert "and with no hold an urgent item starts the advance too" "$( tierSpawnedOf advance.magic-coordinator )" "1"
tierReset
tierHold=yes
tierWorktime=no
tierMarked note-20261203T0325Z-urgent.md urgent
tierMarked note-20261203T0326Z-emergency.md emergency
tierRunCall AgentsToolsDispatcherScheduleImportantEmergency
tierAssert "under a hold an urgent item beside an emergency one starts the advance once, and only the emergency is confirmed" \
	"$( tierSpawnedOf advance.magic-coordinator ):$( tierConfirmed note-20261203T0326Z-emergency.md ):$( tierConfirmed note-20261203T0325Z-urgent.md )" "1:1:0"

if [ "$tierFails" -ne 0 ] ; then echo "⛔ TIER HOLD FLOOR CHECK FAILED: $tierFails of $(( tierPasses + tierFails )) assertion(s)" >&2 ; exit 1 ; fi
printf 'TIER_HOLD_FLOOR: OK (%d assertions, offline, rig tree only)\n' "$tierPasses"
