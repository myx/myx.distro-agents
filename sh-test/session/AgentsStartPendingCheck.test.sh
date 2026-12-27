#!/usr/bin/env bash
## Behavioural check on `AgentsToolsDispatcherScheduleStartPending` (AgentsTools.DispatcherSchedule.decl.include), run rather than read: the schedule thread's start of an
## approved item of board-pending, with no agent, one an pass. The spawner, the pace, the items tool and the lookups of live sessions are stubs, so the check
## decides what the function chooses and nothing is started. Held: a slow machine (the pace gate) starts nothing; an item with no `approved-by` is not started;
## a recheck date that is not due holds an item whose condition stands, and one that is due does not; an item is started with its routine and its members and moved to running first;
## an item whose start is its owner alone, and whose owner holds a live duty, is left for that duty, unless it is emergency or the emergency flag is
## on; an item with a restart-session group is started whatever the owner's duty; a member that runs a session already gets another only at a median tool call
## of 5 s or less, unless the item is emergency, and an urgent item is an order and not a pass; one item is started a pass, the oldest by name, and an item the rules leave is no hold on the next.
## A verify waits for its builder: a live builder run holds it, and so does the newest builder run ended without a handback.
## Small work: an item whose handler is `magic-team.inline.routine.md` is no session. Its owner's duty live, it is moved to running with a receipt that says it went to the duty, and the duty is woken
## (the wake marker); the spawn limit and the one-session-a-member throttle do not hold it, and the pace gate, a held start and worktime do. Its owner's duty not live, it stays in pending for the duty start.
## Offline: nothing is spawned, posted or moved.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigHere/schedule/AgentsTools.DispatcherSchedule.decl.include" ] || rigRefuse "the schedule's functions are not at the origin this workspace resolves: $rigHere"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsStartPendingCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
## Every store of this rig is written by its owner's own writer, never by hand here: the board through
## rigOwnerBoardPut, the vault through rigOwnerVaultPut, and a board item of odd frontmatter through rigOwnerStoreItem.
rigRealOrigin="$MDLT_ORIGIN"
rigWs="$rigTmp/ws"
rigData="$rigWs/data"
rigPending="$rigData/board/pending"
rigSpawnLog="$rigTmp/spawn.log"
rigItemsLog="$rigTmp/items.log"
mkdir -p "$rigWs/.local"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills" rigOwnerOrigin="$MDLT_ORIGIN"
rigOwnerBoardReady
## A tree of the origin's own: its whole sh-lib and sh-scripts as real copies, so the function loads what it loads,
## and the one items tool stubbed on top.
rigOrigin="$rigTmp/origin"
mkdir -p "$rigOrigin/myx/myx.distro-agents/sh-scripts"
rigCopyTree "$rigRealOrigin/myx/myx.distro-.local" "$rigOrigin/myx/myx.distro-.local" || rigRefuse "the origin's local package is not there"
rigCopyTree "$rigRealOrigin/myx/myx.distro-agents/sh-lib" "$rigOrigin/myx/myx.distro-agents/sh-lib" || rigRefuse "the origin's sh-lib is not there"
cat > "$rigOrigin/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardAdvance.exec.include" <<'RIGITEMS'
printf '%s\n' "$*" >> "${RIG_ITEMS_LOG:?}"
[ -z "${RIG_ITEMS_FAIL:-}" ] || { echo "⛔ ERROR: the move was refused" >&2 ; return 1 ; }
return 0
RIGITEMS
export RIG_ITEMS_LOG="$rigItemsLog"

export MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDSC_CMD=check
## The two includes are sourced as the schedule thread sources them, with no `set -u`: they read variables a caller may not have set.
set +u
MDLT_ORIGIN="$rigRealOrigin" . "$rigHere/schedule/AgentsTools.ScheduleFlags.decl.include"
MDLT_ORIGIN="$rigRealOrigin" . "$rigHere/schedule/AgentsTools.ScheduleMemberFlags.decl.include"
MDLT_ORIGIN="$rigRealOrigin" . "$rigHere/schedule/AgentsTools.DispatcherSchedule.decl.include" > /dev/null 2>&1
MDLT_ORIGIN="$rigRealOrigin" . "$rigHere/board/AgentsTools.BoardItemHandler.decl.include" > /dev/null 2>&1
set -u
type AgentsToolsDispatcherScheduleStartPending > /dev/null 2>&1 || rigRefuse "AgentsToolsDispatcherScheduleStartPending is not defined by sourcing the schedule's functions"
type AgentsToolsBoardItemHandlerKey > /dev/null 2>&1 || rigRefuse "the board item key reader is not defined"
export MDLT_ORIGIN="$rigOrigin"

## The stubs: what the function asks of the rest of the tooling.
rigMedian=1000 rigDutyMembers="" rigRunMembers="" rigEmergency=no rigWorktime=yes rigHolding=no
AgentsToolsScheduleFlagsCurrentFlags(){ printf 'worktime: %s\novertime: no\nemergency: %s\nholding: %s\n' "$rigWorktime" "$rigEmergency" "$rigHolding" ; }
AgentsToolsBoardItemHandler(){ printf 'routine\t%s\tstub\n' "$( sed -n 's/^handler-routine: //p' "$1" | sed -n 1p | LC_ALL=C grep . || printf 'magic-team.verify.routine.md' )" ; }
rigLimitLine=""
## The gate of the limit's own file stands beside its stand-in, so the pass's guarded load leaves the stand-in in place.
AgentsToolsSpawnSessionParent(){ : ; }
AgentsToolsSpawnLimitReached(){ [ -n "$rigLimitLine" ] || return 1 ; printf '%s\n' "$rigLimitLine" ; }
AgentsToolsDispatcherScheduleSpawn(){ printf '%s\n' "$*" >> "$rigSpawnLog" ; }
AgentsToolsScheduleFlagsPaceText(){ ## the median the check sets, against the limit the caller sets
	local paceLimit="${MDAT_TOOL_PACE_MS:-7000}"
	if [ "$rigMedian" -lt "$paceLimit" ] ; then printf 'pace: %s of 300 calls in 30 minutes -- under %s, a duty start is allowed\n' "$rigMedian" "$paceLimit"
	else printf 'pace: %s of 300 calls in 30 minutes -- over %s, a duty start is held\n' "$rigMedian" "$paceLimit" ; fi
}
AgentsToolsDispatcherScheduleWorkDutyRecord(){ case " $rigDutyMembers " in *" $1 "*) printf 'record\n' ; return 0 ;; esac ; return 1 ; }
AgentsToolsDispatcherScheduleMemberRuns(){ case " $rigRunMembers " in *" $1 "*) return 0 ;; esac ; return 1 ; }
AgentsToolsScheduleMemberFlagsOverrideLeft(){ [ "$1" = MDAT_SCHEDULE_EMERGENCY ] && [ "$rigEmergency" = yes ] && printf 'on\n' ; return 0 ; }

rigItem(){ ## file name, then header lines -- one board item, written by the board's own writer
	local itemName="$1"
	shift
	{ printf '%s\n' '---' ; printf '%s\n' "$@" ; printf '%s\n' '---' '' '# an item' ; } | rigOwnerBoardPut pending "$itemName"
}
rigReset(){ rm -rf "$rigPending"/*.md "$rigData/vault"/*.md "$rigSpawnLog" "$rigItemsLog" "$rigWs/.local/agents/wake" "$rigWs/.local/agents/schedule/seen/skips-said" ; rigMedian=1000 rigDutyMembers="" rigRunMembers="" rigEmergency=no rigWorktime=yes rigHolding=no rigLimitLine="" ; unset RIG_ITEMS_FAIL ; }
rigWoken(){ [ -s "$rigWs/.local/agents/wake/$1" ] && printf 'woken' || printf 'quiet' ; }
rigMoved(){ [ -f "$rigItemsLog" ] && printf 'moved' || printf 'untouched' ; }
rigSpawned(){ [ -f "$rigSpawnLog" ] && wc -l < "$rigSpawnLog" | tr -d ' ' || printf '0' ; }
rigRunPass(){ rigOut="$( AgentsToolsDispatcherScheduleStartPending 2>&1 )" ; }

rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigMedian=9000 ; rigRunPass
rigAssert "a slow machine (median 9 s) starts nothing, and says the pace gate held it" "$( rigSpawned ):$( printf '%s\n' "$rigOut" | grep -c 'held by the pace gate' )" "0:1"

rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigItem task-b.md 'approved-by: human-owner' 'owner: magic-tester' 'mark: urgent'
rigMedian=9000 ; rigRunPass
rigAssert "on a slow machine an urgent item waits for the pace like any other, and both are held" "$( rigSpawned ):$( printf '%s\n' "$rigOut" | grep -c 'held by the pace gate' )" "0:1"

rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigRunPass
rigAssert "a fast machine starts an approved item, once, with its routine and its member" "$( rigSpawned ):$( awk '{ print $1, $2, $3, $4 ; }' "$rigSpawnLog" )" "1:pending.task-a --routine magic-team.verify.routine.md --description"
rigAssert "the spawn names the member as its last word" "$( awk '{ print $NF ; }' "$rigSpawnLog" )" "magic-developer"
rigAssert "the item was moved to running first (the first call), by the items tool, from pending" "$( head -1 "$rigItemsLog" | cut -c1-100 )" "--advance-to-running magic-coordinator task-a.md --from-state:pending"

## A TAKEN PASS: once the pass started something, an ordinary item waits for the next, and an urgent or emergency one still starts.
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
agentsSchedulePassStarted=work-duty.magic-devops ; rigRunPass
rigAssert "a taken pass leaves an ordinary item pending" "$( rigSpawned ):$( rigMoved )" "0:untouched"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'mark: urgent'
rigRunPass
rigAssert "a taken pass still starts an urgent item" "$( rigSpawned )" "1"
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'mark: emergency'
rigRunPass
rigAssert "a taken pass still starts an emergency item" "$( rigSpawned )" "1"
agentsSchedulePassStarted=""

rigReset
rigItem task-a.md 'owner: magic-developer'
rigRunPass
rigAssert "an item with no approved-by is not started" "$( rigSpawned ):$( [ -f "$rigItemsLog" ] && echo moved || echo untouched )" "0:untouched"

## THE GO OF THE EPIC: a child carries `epic:` alone, and the go is read live from that blueprint.
rigEpic(){ ## blueprint file name, then its frontmatter lines -- one epic blueprint in the rig's vault
	local epicName="$1"
	shift
	{ printf '%s\n' '---' 'document-contract: vault-item.epic-blueprint' 'type: epic-blueprint' 'from: magic-coordinator' 'date: 2026-11-02 00:00 +0200' ; printf '%s\n' "$@" ; printf '%s\n' '---' '' '# an epic' ; } | rigOwnerVaultPut "$epicName"
}
rigReset
rigEpic epic-blueprint-20261102T0000Z-rig.md 'approved-by: human-owner (rig-session, 2026-11-02T09:00:00Z)' 'approved-at: 2026-11-02 11:00 +0200'
rigItem task-a.md 'epic: epic-blueprint-20261102T0000Z-rig' 'owner: magic-developer'
rigRunPass
rigAssert "an item whose epic carries a go is started, and moved to running first" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" ):$( [ -f "$rigItemsLog" ] && awk 'NR == 1 { print $1, $2, $3 ; }' "$rigItemsLog" || echo untouched )" "1:magic-developer:--advance-to-running magic-coordinator task-a.md"
rigReset
rigEpic epic-blueprint-20261102T0000Z-rig.md ''
rigItem task-a.md 'epic: epic-blueprint-20261102T0000Z-rig' 'owner: magic-developer'
rigRunPass
rigAssert "the same item, a blueprint with no go: not started, not moved" "$( rigSpawned ):$( [ -f "$rigItemsLog" ] && echo moved || echo untouched )" "0:untouched"

rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'condition: the rig waits for an answer' 'recheck-date: 2099-01-01 00:00 +0000'
rigRunPass
rigAssert "a recheck date that is not due holds an item whose condition stands" "$( rigSpawned )" "0"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'condition: the rig waits for an answer' 'recheck-date: 2000-01-01 00:00 +0000'
rigRunPass
rigAssert "a recheck date that is due does not" "$( rigSpawned )" "1"

rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
RIG_ITEMS_FAIL=1 ; export RIG_ITEMS_FAIL ; rigRunPass
rigAssert "an item the board refuses to move is not started, and the refusal is said" "$( rigSpawned ):$( printf '%s\n' "$rigOut" | grep -c 'not moved to running, nothing started' )" "0:1"
unset RIG_ITEMS_FAIL

## A MOVE THE BOARD REFUSES STARTS THAT ITEM'S SESSION ALONE: the queue behind it goes on.
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigItem task-b.md 'approved-by: human-owner' 'owner: magic-tester'
RIG_ITEMS_FAIL=1 ; export RIG_ITEMS_FAIL ; rigRunPass
rigAssert "a move the board refuses does not stop the queue: the second item is tried as well" "$( printf '%s\n' "$rigOut" | grep -c 'not moved to running, nothing started' )" "2"
unset RIG_ITEMS_FAIL

## A KEY WHOSE START IS HELD IS NOT MOVED: the item stays pending, and the next item is started.
rigReset
mkdir -p "$rigWs/.local/agents/schedule/starting" && : > "$rigWs/.local/agents/schedule/starting/pending.task-a.hold"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigItem task-b.md 'approved-by: human-owner' 'owner: magic-tester'
rigRunPass
rigAssert "an item whose start is held is not moved and says so, and the item behind it is started" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" ):$( printf '%s\n' "$rigOut" | grep -c 'task-a.md waits' ):$( grep -c 'task-a.md' "$rigItemsLog" )" "1:magic-tester:1:0"
rm -f "$rigWs/.local/agents/schedule/starting/pending.task-a.hold"

rigReset
rigDutyMembers="magic-developer"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigRunPass
rigAssert "BATCHING: an item whose owner holds a live duty is left for that duty, not started, not moved" "$( rigSpawned ):$( [ -f "$rigItemsLog" ] && echo moved || echo untouched )" "0:untouched"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'mark: urgent'
rigRunPass
rigAssert "an urgent item is started whatever the owner's duty" "$( rigSpawned )" "1"
rigReset
rigDutyMembers="magic-developer" rigEmergency=yes
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigRunPass
rigAssert "with the emergency flag on, an item is started whatever the owner's duty" "$( rigSpawned )" "1"
rigReset
rigDutyMembers="magic-developer"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-coordinator' 'restart-session: magic-developer, magic-tester'
rigRunPass
rigAssert "an item with a restart-session group is started, since its group does not own it: both members, as two words" "$( rigSpawned ):$( awk '{ print $(NF-1) " " $NF ; }' "$rigSpawnLog" )" "1:magic-developer magic-tester"
rigReset
rigDutyMembers="magic-developer"
rigItem task-a.md 'approved-by: human-owner' 'owner: keeper-myx'
rigRunPass
rigAssert "an item whose owner holds no duty is started: the duty of another member is no hold" "$( rigSpawned )" "1"

rigReset
rigRunMembers="magic-tester"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-tester'
rigMedian=6000 ; rigRunPass
rigAssert "THROTTLE: a member that runs a session, at a median of 6 s (under the 7 s gate), is given no second one" "$( rigSpawned )" "0"
rigMedian=4000 ; rigRunPass
rigAssert "at 4 s it is" "$( rigSpawned )" "1"
rigReset
rigRunMembers="magic-tester"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-tester' 'mark: urgent'
rigMedian=6000 ; rigRunPass
rigAssert "an urgent item is given its session at 6 s all the same" "$( rigSpawned )" "1"
rigReset
rigRunMembers="magic-tester"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-tester'
rigMedian=6000 rigEmergency=yes ; rigRunPass
rigAssert "with the emergency flag on, the throttle gives way" "$( rigSpawned )" "1"
rigReset
rigRunMembers="magic-tester"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigMedian=6000 ; rigRunPass
rigAssert "a member with no session of its own is started at 6 s: the throttle is for a second session of a member" "$( rigSpawned )" "1"

rigReset
rigRunMembers="magic-tester"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-tester'
rigItem task-b.md 'approved-by: human-owner' 'owner: magic-developer'
rigMedian=6000 ; rigRunPass
rigAssert "an item the rules leave is no hold on the next: the first is left at 6 s, the second is started" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" )" "1:magic-developer"
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigItem task-b.md 'approved-by: human-owner' 'owner: magic-tester'
rigRunPass
rigAssert "one item is started a pass, the oldest by name" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" )" "1:magic-developer"

## OUT OF WORKTIME ONLY THE COORDINATOR RUNS: with worktime, overtime and emergency off, only an urgent or emergency item is started.
rigReset
rigWorktime=no
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigRunPass
rigAssert "worktime off: an approved item with no mark starts nothing, and is not moved" "$( rigSpawned ):$( [ -f "$rigItemsLog" ] && echo moved || echo untouched )" "0:untouched"
rigReset
rigWorktime=no
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'mark: urgent'
rigRunPass
rigAssert "worktime off: an urgent item is still started" "$( rigSpawned )" "1"
rigReset
rigWorktime=no
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'mark: important'
rigItem task-b.md 'approved-by: human-owner' 'owner: magic-tester' 'mark: emergency'
rigRunPass
rigAssert "worktime off: an important item waits, the emergency one after it is started" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" )" "1:magic-tester"

## A VERIFY ONLY AFTER NEW WORK, ITS VERDICT KEPT UNTIL THE ITEM CHANGES: read off the records once, then off the kept verdict while the item is unchanged.
rigReset
rigItem task-v.md 'approved-by: human-owner' 'owner: magic-developer'
printf -- '---\nspawn-id: rig-verify-1\nstatus: spawn-succeeded\nstarted-at: 2026-11-01 10:00 +0000\nroutine: magic-team.verify.routine.md\nspawned-by: task-v\ndescription: Board item task-v.md, approved\n---\n\n# rig\n' | rigOwnerSpawnPut rig-verify-1 || rigRefuse "the record of the verify run could not be written"
rigOwnerSpawnRegistry || rigRefuse "the run registry could not be rebuilt"
rigRunPass
rigAssert "an item whose newest run was a verify is not started, and its verdict is kept" \
	"$( rigSpawned ):$( printf '%s\n' "$rigOut" | grep -c 'a verify waits for new work' ):$( cat "$rigWs/.local/agents/schedule/verify-stale/task-v.md" 2> /dev/null )" "0:1:stale"
rm -rf "$rigWs/.local/agents/spawned/rig-verify-1"
rigRunPass
rigAssert "the item unchanged, the next pass takes the kept verdict and reads no record: not started, though that record is gone" \
	"$( rigSpawned ):$( printf '%s\n' "$rigOut" | grep -c 'a verify waits for new work' )" "0:1"
sleep 1 ; rigItem task-v.md 'approved-by: human-owner' 'owner: magic-developer'
rigRunPass
rigAssert "the item written since, the verdict is read again: no verify on record now, so it is started" "$( rigSpawned )" "1"
## A KEPT VERDICT GOES WITH ITS ITEM: three verify items, each with its verdict kept, then none of them pending any more.
rigReset
for rigVerify in task-v1 task-v2 task-v3 ; do
	rigItem "$rigVerify.md" 'approved-by: human-owner' 'owner: magic-developer'
	printf -- '---\nspawn-id: rig-%s\nstatus: spawn-succeeded\nstarted-at: 2026-11-01 10:00 +0000\nroutine: magic-team.verify.routine.md\nspawned-by: %s\ndescription: Board item %s.md, approved\n---\n\n# rig\n' "$rigVerify" "$rigVerify" "$rigVerify" \
		| rigOwnerSpawnPut "rig-$rigVerify" || rigRefuse "the record of a verify run could not be written"
done
rigOwnerSpawnRegistry || rigRefuse "the run registry could not be rebuilt"
rigRunPass
rigAssert "three verify items processed: three verdicts kept" "$( ls "$rigWs/.local/agents/schedule/verify-stale" 2> /dev/null | grep -c -x 'task-v[123].md' )" "3"
rigReset
rigRunPass
rigAssert "none of them pending any more, moved on or gone: no kept file is left" "$( ls "$rigWs/.local/agents/schedule/verify-stale" 2> /dev/null | grep -c 'task-v' )" "0"

## SMALL WORK IS NO SESSION: an item whose handler is the inline routine goes to its owner's duty (the item is moved to running, its receipt says so, the duty is woken).
rigInline='handler-routine: magic-team.inline.routine.md'
rigReset
rigDutyMembers="magic-developer"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' "$rigInline"
rigRunPass
rigAssert "INLINE, the owner's duty live: no session is spawned, and the item is moved to running first, from pending" "$( rigSpawned ):$( head -1 "$rigItemsLog" 2> /dev/null | cut -c1-100 )" "0:--advance-to-running magic-coordinator task-a.md --from-state:pending"
rigAssert "its receipt says it went to the owner's duty, and no spawn receipt is written" "$( grep -c -F -- '--from-state:running --header:upsert:execution-receipt:duty:magic-developer:' "$rigItemsLog" ):$( grep -c -F 'execution-receipt:spawn:' "$rigItemsLog" )" "1:0"
rigAssert "the owner's duty is woken: its wake marker holds the first arrival, written by the start" "$( awk '{ print $2 " " $3 ; }' "$rigWs/.local/agents/wake/magic-developer" 2> /dev/null )" "1 start-pending"
rigAssert "and no other member is woken" "$( ls "$rigWs/.local/agents/wake" 2> /dev/null )" "magic-developer"

rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' "$rigInline"
rigRunPass
rigAssert "INLINE, the owner holding no duty: no session on the item, the item stays in pending, nobody is woken" "$( rigSpawned ):$( rigMoved ):$( rigWoken magic-developer )" "0:untouched:quiet"
rigAssert "and the line says the item waits for the duty of its owner" "$( printf '%s\n' "$rigOut" | grep -c 'start-pending: task-a.md waits for the duty of magic-developer' )" "1"

rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'handler-routine: magic-team.epic-build.routine.md'
rigRunPass
rigAssert "ANOTHER HANDLER is spawned exactly as before: its routine and its owner, moved to running first, nobody woken" \
	"$( rigSpawned ):$( awk '{ print $1, $2, $3, $NF ; }' "$rigSpawnLog" ):$( head -1 "$rigItemsLog" | cut -c1-100 ):$( rigWoken magic-developer )" \
	"1:pending.task-a --routine magic-team.epic-build.routine.md magic-developer:--advance-to-running magic-coordinator task-a.md --from-state:pending:quiet"
rigReset
rigDutyMembers="magic-developer"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'handler-routine: magic-team.epic-build.routine.md'
rigRunPass
rigAssert "ANOTHER HANDLER, the owner's duty live: left for the duty as before, not moved, nobody woken" "$( rigSpawned ):$( rigMoved ):$( rigWoken magic-developer )" "0:untouched:quiet"
rigReset
rigDutyMembers="magic-developer"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'mark: urgent' 'handler-routine: magic-team.epic-build.routine.md'
rigRunPass
rigAssert "ANOTHER HANDLER, urgent, the owner's duty live: spawned as before, nobody woken" "$( rigSpawned ):$( rigWoken magic-developer )" "1:quiet"

## THE HOLDS STILL HOLD AN INLINE ITEM: the pace gate, a held start and worktime; the spawn limit and the throttle are about sessions, and it spawns none.
rigReset
rigDutyMembers="magic-developer"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' "$rigInline"
rigMedian=9000 ; rigRunPass
rigAssert "the pace gate holds an inline item: not moved, nobody woken, and the line says the gate held it" "$( rigSpawned ):$( rigMoved ):$( rigWoken magic-developer ):$( printf '%s\n' "$rigOut" | grep -c 'held by the pace gate' )" "0:untouched:quiet:1"
rigReset
rigDutyMembers="magic-developer"
mkdir -p "$rigWs/.local/agents/schedule/starting" && : > "$rigWs/.local/agents/schedule/starting/pending.task-a.hold"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' "$rigInline"
rigRunPass
rigAssert "an inline item whose start is held is not moved, not woken, and the line says so" "$( rigMoved ):$( rigWoken magic-developer ):$( printf '%s\n' "$rigOut" | grep -c 'task-a.md waits: its start is held' )" "untouched:quiet:1"
rm -f "$rigWs/.local/agents/schedule/starting/pending.task-a.hold"
rigReset
rigDutyMembers="magic-developer" rigWorktime=no
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' "$rigInline"
rigRunPass
rigAssert "worktime off: an inline item with no mark is not moved and not woken" "$( rigMoved ):$( rigWoken magic-developer )" "untouched:quiet"
rigReset
rigDutyMembers="magic-developer" rigWorktime=no
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'mark: urgent' "$rigInline"
rigRunPass
rigAssert "worktime off: an urgent inline item goes to its owner's duty all the same" "$( rigSpawned ):$( rigMoved ):$( rigWoken magic-developer )" "0:moved:woken"
rigReset
rigDutyMembers="magic-developer" rigLimitLine="3 3"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' "$rigInline"
rigRunPass
rigAssert "AT THE SPAWN LIMIT an inline item still goes to its owner's duty: it spawns no session" "$( rigSpawned ):$( rigMoved ):$( rigWoken magic-developer )" "0:moved:woken"
rigReset
rigRunMembers="magic-developer" rigDutyMembers="magic-developer" rigLimitLine="3 3"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'mark: urgent' 'handler-routine: magic-team.epic-build.routine.md'
rigRunPass
rigAssert "CONTROL: at the spawn limit an item of another handler is held, as before" "$( rigSpawned ):$( rigMoved ):$( printf '%s\n' "$rigOut" | grep -c 'held by the spawn limit' )" "0:untouched:1"
rigReset
rigRunMembers="magic-developer" rigDutyMembers="magic-developer" rigMedian=6000
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' "$rigInline"
rigRunPass
rigAssert "a member that runs a session, at a median of 6 s: its inline item goes to its duty all the same, since no second session starts" "$( rigSpawned ):$( rigMoved ):$( rigWoken magic-developer )" "0:moved:woken"
rigReset

## A SKIP IS SAID, NAMING THE ITEM AND THE REASON, ONCE AN HOUR: what is started does not change, the three skips that said nothing before each say a line, and the same item and reason say no second line within the hour.
rigSaid(){ ## fixed text -- how many lines of the last pass hold it
	printf '%s\n' "$rigOut" | grep -c -F -- "$1"
}
rigUntouched(){ [ ! -f "$rigItemsLog" ] && [ "$( rigSpawned )" = 0 ] && printf untouched || printf started ; }
rigReset
agentsSchedulePassNow=2000000000
rigItem task-a.md 'owner: magic-developer'
rigRunPass
rigAssert "NO APPROVAL: the item is left, as before, and the pass says it carries no approval, naming it" "$( rigUntouched ):$( rigSaid 'start-pending: task-a.md is not started: it carries no approval' )" "untouched:1"
rigRunPass
rigAssert "the same pass again an instant later says nothing more of it" "$( rigUntouched ):$( rigSaid 'task-a.md is not started: it carries no approval' )" "untouched:0"
agentsSchedulePassNow=2000003599 ; rigRunPass
rigAssert "one second short of the hour it is still not said again" "$( rigSaid 'task-a.md is not started: it carries no approval' )" "0"
agentsSchedulePassNow=2000003601 ; rigRunPass
rigAssert "past the hour it is said again, once" "$( rigUntouched ):$( rigSaid 'task-a.md is not started: it carries no approval' )" "untouched:1"
rigReset
agentsSchedulePassNow=2000000000
rigDutyMembers="magic-developer"
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigRunPass
rigAssert "BATCHED INTO THE DUTY: the item is left, as before, and the pass names the owner whose duty works it" "$( rigUntouched ):$( rigSaid 'task-a.md is not started by the schedule: its owner magic-developer holds a live duty' )" "untouched:1"
rigRunPass
rigAssert "and says nothing more of it within the hour" "$( rigUntouched ):$( rigSaid 'task-a.md is not started by the schedule' )" "untouched:0"
rigReset
agentsSchedulePassNow=2000000000
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer' 'condition: the rig waits for an answer' 'recheck-date: 2099-01-01 00:00 +0000'
rigRunPass
rigAssert "RECHECK NOT DUE: the item is left, as before, and the pass names the date it waits for" "$( rigUntouched ):$( rigSaid 'task-a.md is not started yet: its recheck date 2099-01-01 00:00 +0000 is not due' )" "untouched:1"
rigRunPass
rigAssert "and says nothing more of it within the hour" "$( rigUntouched ):$( rigSaid 'task-a.md is not started yet' )" "untouched:0"
rigReset
agentsSchedulePassNow=2000000000
rigItem task-a.md 'owner: magic-developer'
rigItem task-b.md 'approved-by: human-owner' 'owner: magic-tester'
rigRunPass
rigAssert "a skipped item is no hold on the next: the approved one is started, and the unapproved one is named" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" ):$( rigSaid 'task-a.md is not started: it carries no approval' )" "1:magic-tester:1"
unset agentsSchedulePassNow

## A BUILD OR AN INVESTIGATE IS NOT STARTED ON THE COORDINATOR: it writes no code and does no domain work, so an item whose headers
## name no other member stays in pending and the pass says what it needs. Each block carries its control: the same item with a member
## that builds is started, so a refusal that fired on every item would be caught here.
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-coordinator' 'handler-routine: magic-team.epic-build.routine.md'
rigRunPass
rigAssert "COORDINATOR BUILD: not started, not moved, and the pass says the headers name no member that builds it" "$( rigUntouched ):$( rigSaid 'task-a.md is not started: magic-coordinator builds nothing and investigates nothing' )" "untouched:1"
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-coordinator' 'restart-session: magic-developer' 'handler-routine: magic-team.epic-build.routine.md'
rigRunPass
rigAssert "CONTROL: the same item with restart-session naming a builder is started, and that member is spawned" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" )" "1:magic-developer"
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-coordinator' 'restart-session: magic-coordinator' 'handler-routine: magic-team.epic-build.routine.md'
rigRunPass
rigAssert "a restart-session naming the coordinator alone is no member that builds, so the item is not started" "$( rigUntouched ):$( rigSaid 'task-a.md is not started: magic-coordinator builds nothing and investigates nothing' )" "untouched:1"
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-coordinator' 'handler-routine: magic-team.investigate.routine.md'
rigRunPass
rigAssert "COORDINATOR INVESTIGATE: not started, and the pass says so" "$( rigUntouched ):$( rigSaid 'task-a.md is not started: magic-coordinator builds nothing and investigates nothing' )" "untouched:1"
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-coordinator' 'handler-routine: magic-team.verify.routine.md'
rigRunPass
rigAssert "CONTROL: a routine that is neither a build nor an investigate still starts on the coordinator, as before" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" )" "1:magic-coordinator"
rigReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-coordinator' 'handler-routine: magic-team.epic-build.routine.md'
rigItem task-b.md 'approved-by: human-owner' 'owner: magic-tester' 'handler-routine: magic-team.epic-build.routine.md'
rigRunPass
rigAssert "a refused item is no hold on the next: the build of another member behind it is started" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" )" "1:magic-tester"
rigReset

## A RUNNING ITEM WHOSE SESSION IS DEAD GOES BACK TO PENDING BEFORE THE QUEUE IS READ, and one that is still worked stays. The live sessions
## are this stub's, so the check decides which run is dead and nothing of the store's own control threads is read.
rigLiveSessions="" rigLiveCalls="$rigTmp/live.calls"
## The gate of the reader's own file stands beside its stand-in, so the pass's guarded load leaves the stand-in in place.
AgentsToolsSessionControlStart(){ : ; }
AgentsToolsSessionControlStartLive(){ ## -- stdin: session ids, a line each, as the real reader takes them
	local liveId
	printf 'x\n' >> "$rigLiveCalls"
	while IFS= read -r liveId ; do
		case " $rigLiveSessions " in *" $liveId "*) printf '%s 1\n' "$liveId" ;; esac
	done
}
rigRunning(){ ## item, then header lines -- one board item in running, written by the board's own writer
	local runName="$1"
	shift
	{ printf '%s\n' '---' ; printf '%s\n' "$@" ; printf '%s\n' '---' '' '# an item' ; } | rigOwnerBoardPut running "$runName"
}
## The revive's move is the board's own write, so it is read where it landed: the item's state folder. Only the advance include is
## stubbed, so a start after a revive leaves the item where the revive put it and the pass's start is read from the spawn log.
rigIn(){ [ -f "$rigData/board/$1/$2" ] && printf 'present' || printf 'gone' ; }
rigHeader(){ sed -n 's/^'"$2"': //p' "$rigData/board/$1/$3" 2> /dev/null | sed -n 1p ; }
## WHETHER A RUN IS LIVE IS THIS CHECK'S ANSWER, as the live sessions are: a rig has no process to see, so the rule the tooling applies is
## stubbed, and a record the check names is live and every other one is not.
rigLiveRuns=""
AgentsToolsSessionSeats(){ : ; }
AgentsToolsSessionRecordLive(){ case " $rigLiveRuns " in *" ${1##*/} "*) return 0 ;; esac ; return 1 ; }
rigRunReset(){ rigReset ; rm -rf "$rigData/board/running"/*.md "$rigData/board/blocked"/*.md "$rigLiveCalls" "$rigWs/.local/agents/schedule/started.records" ; rigLiveRuns="" ; }
rigAged(){ ## path, minutes ago -- ages that path, BSD or GNU date
	local agedEpoch=$(( $( date +%s ) - $2 * 60 ))
	touch -t "$( date -r "$agedEpoch" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$agedEpoch" +%Y%m%d%H%M.%S )" "$1"
}

## A VERIFY START WAITS FOR THE ITEM'S BUILDER: a live builder run holds it, and a finished builder run
## with no handback holds it. A builder handback lets it start. The latest verify-run rule is held above.
rigRunReset
rigItem task-builder-live.md 'approved-by: human-owner' 'owner: magic-developer'
printf -- '---\nsession-id: rig-builder-live\nspawn-id: rig-builder-live\nstatus: spawn-started\nstarted-at: 2026-11-01 10:00 +0000\nroutine: magic-team.epic-build.routine.md\nspawned-by: task-builder-live\ndescription: Board item task-builder-live.md, approved\n---\n\n# rig\n' \
	| rigOwnerSpawnPut rig-builder-live || rigRefuse "the record of the live builder run could not be written"
rigOwnerSpawnRegistry || rigRefuse "the run registry of the live builder could not be rebuilt"
rigLiveRuns="rig-builder-live.spawn.md"
rigRunPass
rigAssert "a verify is held by the item's live builder run, named in its skip line" "$( rigSpawned ):$( rigSaid 'builder run rig-builder-live is still live' )" "0:1"

rigRunReset
rigItem task-builder-ended.md 'approved-by: human-owner' 'owner: magic-developer'
printf -- '---\nsession-id: rig-builder-ended\nspawn-id: rig-builder-ended\nstatus: spawn-succeeded\nstarted-at: 2026-11-01 10:00 +0000\nroutine: magic-team.epic-build.routine.md\nspawned-by: task-builder-ended\ndescription: Board item task-builder-ended.md, approved\n---\n\n# rig\n' \
	| rigOwnerSpawnPut rig-builder-ended || rigRefuse "the record of the ended builder run could not be written"
rigOwnerSpawnRegistry || rigRefuse "the run registry of the ended builder could not be rebuilt"
rigRunPass
rigAssert "a verify is held by the newest builder run's missing handback, named in its skip line" "$( rigSpawned ):$( rigSaid 'builder run rig-builder-ended ended without a handback' )" "0:1"

rigRunReset
rigItem task-builder-gave.md 'approved-by: human-owner' 'owner: magic-developer'
printf -- '---\nsession-id: rig-builder-gave\nspawn-id: rig-builder-gave\nstatus: spawn-succeeded\nstarted-at: 2026-11-01 10:00 +0000\nroutine: magic-team.epic-build.routine.md\nspawned-by: task-builder-gave\ndescription: Board item task-builder-gave.md, approved\noutput-file: %s\n---\n\n# rig\n' "$rigTmp/builder-gave.log" \
	| rigOwnerSpawnPut rig-builder-gave || rigRefuse "the record of the builder with a handback could not be written"
printf '📦 PostHandback\n' > "$rigTmp/builder-gave.log" || rigRefuse "the builder handback log could not be written"
rigOwnerSpawnRegistry || rigRefuse "the run registry of the builder handback could not be rebuilt"
rigRunPass
rigAssert "a builder handback lets the verify start" "$( rigSpawned ):$( awk '{ print $NF ; }' "$rigSpawnLog" )" "1:magic-developer"

rigRunReset
rigItem task-builder-latest.md 'approved-by: human-owner' 'owner: magic-developer'
printf -- '---\nsession-id: rig-builder-old\nspawn-id: rig-builder-old\nstatus: spawn-succeeded\nstarted-at: 2026-11-01 10:00 +0000\nroutine: magic-team.epic-build.routine.md\nspawned-by: task-builder-latest\ndescription: Board item task-builder-latest.md, approved\noutput-file: %s\n---\n\n# rig\n' "$rigTmp/builder-old.log" \
	| rigOwnerSpawnPut rig-builder-old || rigRefuse "the record of the older builder could not be written"
printf '📦 PostHandback\n' > "$rigTmp/builder-old.log" || rigRefuse "the older builder handback log could not be written"
printf -- '---\nsession-id: rig-builder-new\nspawn-id: rig-builder-new\nstatus: spawn-succeeded\nstarted-at: 2026-11-01 11:00 +0000\nroutine: magic-team.epic-build.routine.md\nspawned-by: task-builder-latest\ndescription: Board item task-builder-latest.md, approved\n---\n\n# rig\n' \
	| rigOwnerSpawnPut rig-builder-new || rigRefuse "the record of the newest builder could not be written"
rigOwnerSpawnRegistry || rigRefuse "the run registry of the newest builder could not be rebuilt"
rigRunPass
rigAssert "the newest finished builder decides: its missing handback holds the verify, though the older builder handed back" "$( rigSpawned ):$( rigSaid 'newest builder run rig-builder-new ended without a handback' )" "0:1"

rigRunReset
rigItem task-a.md 'approved-by: human-owner' 'owner: magic-developer'
rigRunPass
rigAssert "CONTROL: a pass with no running item starts its item and reads no live session at all" "$( rigSpawned ):$( [ -f "$rigLiveCalls" ] && echo read || echo unread )" "1:unread"

rigRunReset
rigRunning task-dead.md 'approved-by: human-owner' 'owner: magic-developer' 'execution-receipt: spawn:rig-dead-session:2026-12-01T10:00:00Z'
rigAged "$rigData/board/running/task-dead.md" 30
rigRunPass
rigAssert "REVIVE: a running item whose session is dead and which stood thirty minutes goes back to pending, and its start then picks it up" \
	"$( rigIn pending task-dead.md ):$( rigSpawned )" "present:1"
rigAssert "its approval and its owner are kept, and its receipt names the dead session it restored" \
	"$( rigHeader pending approved-by task-dead.md ):$( rigHeader pending owner task-dead.md ):$( rigHeader pending execution-receipt task-dead.md | cut -c1-26 )" \
	"human-owner:magic-developer:restored:rig-dead-session:"

rigRunReset
rigRunning task-live.md 'approved-by: human-owner' 'owner: magic-developer' 'execution-receipt: spawn:rig-live-session:2026-12-01T10:00:00Z'
rigAged "$rigData/board/running/task-live.md" 30
rigLiveSessions="rig-live-session"
rigRunPass
rigAssert "a running item whose session lives stays running" "$( rigIn running task-live.md ):$( rigIn pending task-live.md )" "present:gone"

rigRunReset
rigRunning task-fresh.md 'approved-by: human-owner' 'owner: magic-developer' 'execution-receipt: spawn:rig-fresh-session:2026-12-01T10:00:00Z'
rigAged "$rigData/board/running/task-fresh.md" 2
rigRunPass
rigAssert "a start still coming up, two minutes in, is no death" "$( rigIn running task-fresh.md )" "present"

rigRunReset
rigRunning task-own.md 'approved-by: human-owner' 'owner: magic-developer'
rigAged "$rigData/board/running/task-own.md" 30
rigRunPass
rigAssert "an item that names no session is its owner's own work and stays" "$( rigIn running task-own.md ):$( rigIn pending task-own.md )" "present:gone"

rigRunReset
rigRunning dispatch-rig-d.md 'tracks: task-d-target' 'session-id: rig-dispatch-live' 'owner: magic-coordinator'
rigRunning task-d-target.md 'approved-by: human-owner' 'owner: magic-developer'
rigAged "$rigData/board/running/task-d-target.md" 30
rigLiveSessions="rig-dispatch-live"
rigRunPass
rigAssert "a running dispatch names the item it tracks, so the item whose dispatch lives stays" "$( rigIn running task-d-target.md )" "present"
rigRunReset
rigRunning task-a-dies.md 'approved-by: human-owner' 'owner: magic-developer' 'execution-receipt: spawn:rig-a-dead:2026-12-01T10:00:00Z'
rigRunning task-z-own.md 'approved-by: human-owner' 'owner: magic-developer'
rigAged "$rigData/board/running/task-a-dies.md" 30
rigAged "$rigData/board/running/task-z-own.md" 30
rigRunPass
rigAssert "CONTROL: a later item naming no session is left alone, and takes nothing from a dead item read before it" "$( rigIn pending task-a-dies.md ):$( rigIn running task-z-own.md ):$( rigIn pending task-z-own.md )" "present:present:gone"
rigRunReset
rigRunning dispatch-rig-d.md 'tracks: task-d-target' 'session-id: rig-dispatch-dead' 'owner: magic-coordinator'
rigRunning task-d-target.md 'approved-by: human-owner' 'owner: magic-developer'
rigAged "$rigData/board/running/task-d-target.md" 30
rigRunPass
rigAssert "CONTROL: the same item, its dispatch dead, goes back to the queue and is then started, and the dispatch item itself is never moved" \
	"$( rigIn running task-d-target.md ):$( rigIn running dispatch-rig-d.md ):$( rigSpawned )" "gone:present:1"

rigRunReset
rigRunning dispatch-rig-record.md 'approved-by: human-owner' 'owner: magic-developer' 'session-id: rig-record-dead'
rigAged "$rigData/board/running/dispatch-rig-record.md" 30
rigRunPass
rigAssert "a dispatch- item is one run's own record and is never moved" "$( rigIn running dispatch-rig-record.md ):$( rigIn pending dispatch-rig-record.md )" "present:gone"

rigRunReset
rigRunning task-named.md 'approved-by: human-owner' 'owner: magic-developer' 'execution-receipt: spawn:rig-named-session:2026-12-01T10:00:00Z'
rigAged "$rigData/board/running/task-named.md" 30
printf -- '---\nspawn-id: rig-named-run\nstatus: spawn-started\nsession-id: rig-named-session\nhost: %s\nstarted-at: 2026-12-01 10:00 +0000\ndescription: Board item task-named.md, approved\n---\n\n# rig\n' "$( hostname -s 2> /dev/null )" \
	| rigOwnerSpawnPut rig-named-run || rigRefuse "the record of the live run could not be written"
rigOwnerSpawnRegistry || rigRefuse "the run registry could not be rebuilt"
rigLiveRuns="rig-named-run.spawn.md"
rigRunPass
rigAssert "a live run whose description names the item works it, so the item stays" "$( rigIn running task-named.md )" "present"

rigRunReset
rigRunning task-unreadable.md 'approved-by: human-owner' 'owner: magic-developer' 'execution-receipt: spawn:rig-unread-session:2026-12-01T10:00:00Z'
rigAged "$rigData/board/running/task-unreadable.md" 30
AgentsToolsFileMtime(){ printf -v "$1" '%s' "" ; return 1 ; }
rigRunPass
unset -f AgentsToolsFileMtime
rigAssert "an item whose age cannot be read is left running, and said once" "$( rigIn running task-unreadable.md ):$( printf '%s\n' "$rigOut" | grep -c 'its own age cannot be read' )" "present:1"

## WHILE THE SCHEDULE HOLDS, A DEAD RUN'S ITEM GOES TO BLOCKED AND IS NEVER RESPAWNED.
rigRunReset
rigHolding=yes
rigRunning task-held.md 'approved-by: human-owner' 'owner: magic-developer' 'execution-receipt: spawn:rig-held-session:2026-12-01T10:00:00Z'
rigAged "$rigData/board/running/task-held.md" 30
rigRunPass
rigAssert "HOLDING: a dead running item goes to blocked with a condition naming the hold and a recheck date, and is not started" \
	"$( rigIn blocked task-held.md ):$( rigHeader blocked condition task-held.md | cut -c1-25 ):$( rigHeader blocked recheck-date task-held.md | grep -c . ):$( rigIn running task-held.md ):$( rigSpawned )" \
	"present:the schedule holds, so th:1:gone:0"
rigRunReset
rigHolding=no
rigRunning task-held.md 'approved-by: human-owner' 'owner: magic-developer' 'execution-receipt: spawn:rig-held-session:2026-12-01T10:00:00Z'
rigAged "$rigData/board/running/task-held.md" 30
rigRunPass
rigAssert "CONTROL: the same item with the hold off goes back to pending instead" "$( rigIn pending task-held.md ):$( rigIn blocked task-held.md )" "present:gone"

if [ "$rigFails" -ne 0 ] ; then echo "⛔ START PENDING CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1 ; fi
echo "START_PENDING: OK ($rigPasses assertions, offline)"
