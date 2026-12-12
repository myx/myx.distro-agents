#!/usr/bin/env bash
## Behavioural check on the `blocked-by` guard of `AgentsToolsDispatcherScheduleStartPending` (AgentsTools.DispatcherSchedule.decl.include), run rather than
## read: an approved pending item whose `blocked-by` carries a `blocker`, a `malformed` or a `missing` row is held in `board-pending`, never
## moved, and says one line naming that entry; a name in a concluded state holds nothing and the item starts. Offline: the pace, the flags,
## the handler, the spawn and the move are stubs recording their own calls, so no board item is advanced and no session is made.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigHere/schedule/AgentsTools.DispatcherSchedule.decl.include" ] || rigRefuse "the schedule's functions are not at the origin this workspace resolves: $rigHere"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsStartPendingBlockedByCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigRealOrigin="$MDLT_ORIGIN"
rigWs="$rigTmp/ws"
rigData="$rigWs/data"
rigSpawnLog="$rigTmp/spawn.log"
rigMoveLog="$rigTmp/move.log"
mkdir -p "$rigWs/.local"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills" rigOwnerOrigin="$MDLT_ORIGIN"
rigOwnerBoardReady || rigRefuse "the board of the rig was not made ready to be written"
## A tree of the origin's own, as real copies, so each load the pass makes finds the file it names, with the move stubbed on top.
rigOrigin="$rigTmp/origin"
mkdir -p "$rigOrigin/myx/myx.distro-agents/sh-lib/board"
rigCopyTree "$rigRealOrigin/myx/myx.distro-.local" "$rigOrigin/myx/myx.distro-.local" || rigRefuse "the origin's local package is not there"
rigCopyTree "$rigRealOrigin/myx/myx.distro-agents/sh-lib" "$rigOrigin/myx/myx.distro-agents/sh-lib" || rigRefuse "the origin's sh-lib is not there"
cat > "$rigOrigin/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardAdvance.exec.include" <<'RIGMOVE'
printf '%s\n' "$*" >> "${RIG_MOVE_LOG:?}"
return 0
RIGMOVE
export RIG_MOVE_LOG="$rigMoveLog"
export MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_WORKSPACE_MODE=team-rig MDSC_CMD=check
## Sourced as the schedule thread sources them, with no `set -u`: they read variables a caller may not have set.
set +u
MDLT_ORIGIN="$rigRealOrigin" . "$rigHere/schedule/AgentsTools.ScheduleFlags.decl.include"
MDLT_ORIGIN="$rigRealOrigin" . "$rigHere/schedule/AgentsTools.ScheduleMemberFlags.decl.include"
MDLT_ORIGIN="$rigRealOrigin" . "$rigHere/schedule/AgentsTools.DispatcherSchedule.decl.include" > /dev/null 2>&1
set -u
type AgentsToolsDispatcherScheduleStartPending > /dev/null 2>&1 || rigRefuse "AgentsToolsDispatcherScheduleStartPending is not defined by sourcing the schedule's functions"
export MDLT_ORIGIN="$rigOrigin"

## The stubs: a fast machine in worktime, no duty and no run of any member, and a type table of this check's own, so the pass's guarded load
## of the handler's include is skipped and the handler beside it stays a stub. The move is the last step before the spawn, so a row that
## records no move was turned away above it.
AgentsToolsScheduleFlagsCurrentFlags(){ printf 'worktime: yes\novertime: no\nemergency: no\n' ; }
AgentsToolsBoardItemHandlerTypeTable(){ printf 'task\tmagic-team.verify.routine.md\tyes\n' ; }
AgentsToolsBoardItemHandler(){ printf 'routine\tmagic-team.coworking.routine.md\tstub\n' ; }
AgentsToolsDispatcherScheduleSpawn(){ printf '%s\n' "$*" >> "$rigSpawnLog" ; }
AgentsToolsScheduleFlagsPaceText(){ printf 'pace: 1000 of 300 calls in 30 minutes -- under 7000, a duty start is allowed\n' ; }
AgentsToolsDispatcherScheduleWorkDutyRecord(){ return 1 ; }
AgentsToolsDispatcherScheduleMemberRuns(){ return 1 ; }
AgentsToolsScheduleMemberFlagsOverrideLeft(){ return 0 ; }

rigItem(){ ## state, item -- one board item there, holding nothing but its type and owner
	printf -- '---\ntype: task\nowner: magic-developer\n---\n\n# %s\n' "$2" | rigOwnerBoardPut "$1" "$2.md" || rigRefuse "board/$1/$2.md was not written"
}
rigSaid="" rigOut=""
rigPass(){ ## item, the item's header lines -- rigOut as `moved|spawned|state folder`, and the pass's own output in rigSaid
	rm -f "$rigData/board/pending"/*.md "$rigSpawnLog" "$rigMoveLog" 2> /dev/null || :
	{ printf '%s\n' '---' 'approved-by: human-owner' 'owner: magic-developer' "$@" ; printf '%s\n' '---' '' '# an item' ; } | rigOwnerBoardLegacyPut "$1" || rigRefuse "the rig's board item $1 was not written"
	rigSaid="$( AgentsToolsDispatcherScheduleStartPending 2>&1 )"
	rigOne=""
	for rigFolder in "$rigData"/board/* ; do [ ! -f "$rigFolder/$1" ] || rigOne="${rigFolder##*/}" ; done
	rigOut="$( [ -s "$rigMoveLog" ] && printf moved || printf stayed )|$( [ -s "$rigSpawnLog" ] && printf spawned || printf silent )|$rigOne"
}

rigItem running task-open
rigItem backlog task-later
rigItem processed task-done

rigPass task-plain.md
rigAssert "control: an approved item with no blocked-by is moved and started, and stays pending only because the move is a stub" \
	"$rigOut" "moved|spawned|pending"
rigAssert "control: that pass prints no holding line" \
	"$( printf '%s' "$rigSaid" | grep -c 'blocked-by' || : )" 0

rigPass task-held-a.md 'blocked-by: task-open'
rigAssert "a blocked-by naming an item in running holds the item: never moved, never started, and left in board-pending" \
	"$rigOut" "stayed|silent|pending"
rigAssert "that hold names the item, the entry that holds it, and the entry's kind" \
	"$rigSaid" "start-pending: task-held-a.md is not started: task-open stands in its blocked-by as a blocker entry, which holds it"

rigPass task-held-b.md 'blocked-by: task-later'
rigAssert "a blocked-by naming an item in backlog, an open state, holds the item too" \
	"$rigOut" "stayed|silent|pending"

rigPass task-held-c.md 'blocked-by: task-gone'
rigAssert "a bare name that stands in no state folder holds the item, as the 2026-12-06 ruling decides" \
	"$rigOut" "stayed|silent|pending"
rigAssert "that hold names the entry as a missing entry" \
	"$rigSaid" "start-pending: task-held-c.md is not started: task-gone stands in its blocked-by as a missing entry, which holds it"

rigPass task-held-d.md 'blocked-by: sub/task-gone'
rigAssert "an entry that is no bare item name holds the item" \
	"$rigOut" "stayed|silent|pending"
rigAssert "that hold names the entry as a malformed entry" \
	"$rigSaid" "start-pending: task-held-d.md is not started: sub/task-gone stands in its blocked-by as a malformed entry, which holds it"

rigPass task-held-e.md 'blocked-by: task-done, task-open'
rigAssert "of two names, the open one holds the item" \
	"$rigOut" "stayed|silent|pending"
rigAssert "of two names, the line names the entry that holds, not the concluded one" \
	"$rigSaid" "start-pending: task-held-e.md is not started: task-open stands in its blocked-by as a blocker entry, which holds it"

rigPass task-free.md 'blocked-by: task-done'
rigAssert "a blocked-by naming an item in processed, a concluded state, holds nothing: the item is moved and started" \
	"$rigOut" "moved|spawned|pending"
rigAssert "and the concluded name is not said as a hold" \
	"$( printf '%s' "$rigSaid" | grep -c 'blocked-by' || : )" 0

if [ "$rigFails" -ne 0 ] ; then echo "⛔ START PENDING BLOCKED BY CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1 ; fi
echo "START_PENDING_BLOCKED_BY: OK ($rigPasses assertions, offline)"
