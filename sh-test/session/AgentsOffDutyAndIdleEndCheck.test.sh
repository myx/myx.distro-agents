#!/usr/bin/env bash
## Behavioural check on the two rules by which the schedule ends a run that should no longer stand,
## in AgentsTools.DispatcherSchedule.decl.include, run rather than read. The decision rows drive the rule with the dismissal
## stubbed; the activity row runs the real gate with its mark function stubbed, so what is measured is the gate and never a post:
##   1. AN OFF-DUTY RUN ENDS once the flags allow a work-duty (AgentsToolsDispatcherScheduleOffDutyEnd): a record naming
##      `<member>.off-duty.routine.md` is told to go. THE CONTROL is the same record while the flags allow no work-duty: it stays,
##      and a rule that ended every duty would pass row 1 and fail that one.
##   2. THE OTHER CONTROL: a record naming `<member>.work-duty.routine.md` is left alone with the flags allowing a work-duty, so a
##      rule that read the flags alone and not the routine would pass row 1 and fail this.
##   3. A RUN THAT IS NO DUTY, idle with nothing pending on its own CheckList, is told to go (AgentsToolsDispatcherScheduleIdleNoWorkEnd).
##      This is the reported session: it sat with its list reading done and nothing ended it.
##   4. AND THE CONTROL FOR IT: the same run with one item still pending stays, and a duty with the same empty list is left to its
##      own lifetime rules. A rule that read only the list would pass row 3 and fail both.
##   5. AN OPEN ASK OF ITS OWN IS WORK: the same run with an unanswered question of its own and an empty list stays, and with that
##      question gone it is told to go again.
##   6. A ROOT-HARNESS SESSION IS NO FINISHED TASK: the same record with `start-context: root-harness` stays with an empty list.
##   7. AN ITEM OF ITS OWN IN REVIEW IS NOT FINISHED WORK: a run whose `spawns` item is in board-review stays.
##   8. THE WAITING GATE READS THE ACTIVITY WORD: a run whose activity says thinking stays, though its milestones still say wait
##      going idle; its activity says tool Wait, and it is told to go.
##   9. THE CHECKLIST IS LOCKED: an idle run whose list is being written is left for the next pass.
##  10. A LIVE CHILD SESSION BY parent-session-id ALONE HOLDS ITS PARENT: DismissHeld returns 0 and names the child.
##  11. A REVIEW ITEM WHOSE REVIEWER THIS RUN IS HOLDS IT: DismissHeld returns 0 and names the item, and the hold ends
##      when the item is gone.
##  12. ITS OWN HANDBACK IS NOT REVIEW WORK: an item whose spawn-id is the run stays no hold, though its reviewer is the run.
## Offline: the dismissal is a counter, the CheckList is a real file placed by the session store's own locator, and no tool is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include"
rigSpawnProxyClose="$rigPackage/sh-lib/spawn/AgentsTools.SpawnProxyClose.decl.include"
rigSeats="$rigPackage/sh-lib/session/AgentsTools.SessionSeats.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the schedule include is not in this tree: sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOffDutyAndIdleEndCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigTmp/home" "$rigData"
export MDAT_STARTED_RECORDS_SECONDS=0 MDAT_DUTY_RECORDS_SECONDS=0 MDAT_ROUTINE_RECORDS_SECONDS=0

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

## THE DECISION, ASKED OF THE REAL FUNCTIONS. The dismissal is a counter: the rule is what is measured, never the post. Every
## other helper the two rules call is the package's own, so a rule that reached a different reader would show here.
rigAsk(){ ## rule, record, [allowed] -- the rule's own rc, and the reason the dismissal carried
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		RIG_SAID="$rigTmp/said" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig MDSC_CMD=check bash -c '
			set +e
			. "$1" > /dev/null 2>&1
			## The dismissal is the rig’s own: it records the reason and ends the ask.
			AgentsToolsDispatcherScheduleDismiss(){ printf "DISMISSED %s\n" "$2" >> "$RIG_SAID" ; return 0 ; }
			: > "$RIG_SAID"
			case "$2" in
				off-duty) AgentsToolsDispatcherScheduleOffDutyEnd "$3" "${4:-}" ; printf "%s %s\n" "$?" "$( cat "$RIG_SAID" 2> /dev/null )" ;;
				idle) AgentsToolsDispatcherScheduleIdleNoWorkEnd "$3" ; printf "%s %s\n" "$?" "$( cat "$RIG_SAID" 2> /dev/null )" ;;
			esac
		' rig "$rigInclude" "$1" "$2" "${3:-}" 2> /dev/null
}

## THE REAL WAITING GATE: the record's activity word decides; the mark function is a counter, so no post or session state is written.
rigGate(){ ## record -- dismissed|kept
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		RIG_SAID="$rigTmp/said" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig MDSC_CMD=check bash -c '
			set +e
			. "$1" > /dev/null 2>&1
			. "$2" > /dev/null 2>&1
			AgentsToolsRunDismiss(){ printf "DISMISSED %s\n" "$1" >> "$RIG_SAID" ; return 0 ; }
			: > "$RIG_SAID"
			gateSpawn="${3##*/}" ; gateSpawn="${gateSpawn%.spawn.md}"
			rm -f "$MMDAPP/.local/agents/schedule/dismissed/$gateSpawn"
			AgentsToolsDispatcherScheduleDismiss "$3" "test: state gate" > /dev/null 2>&1
			if [ -s "$RIG_SAID" ] ; then printf "dismissed\n" ; else printf "kept\n" ; fi
		' rig "$rigInclude" "$rigSpawnProxyClose" "$1" 2> /dev/null
}

rigRecord(){ ## run, routine, [start-context], [spawns] -- the run's own record, placed where the session store keeps it
	local rigContext="" rigSpawns=""
	mkdir -p "$rigWs/.local/agents/spawned/$1"
	[ -z "${3:-}" ] || rigContext="start-context: $3"$'\n'
	[ -z "${4:-}" ] || rigSpawns="spawns: $4"$'\n'
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: member-rig-idle\nroutine: %s\n%s%sstatus: spawn-started\nsession-thread: CRIG00001:1760000000.000001\n---\n\n# Spawn session\n' \
		"$1" "$1" "$2" "$rigContext" "$rigSpawns" > "$rigWs/.local/agents/spawned/$1/$1.spawn.md"
	printf '%s\n' "$rigWs/.local/agents/spawned/$1/$1.spawn.md"
}
rigList(){ ## run, item lines... -- the run's own CheckList, placed by the session store's own locator
	local listFile=""
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig bash -c '
			set +e
			. "$1" > /dev/null 2>&1
			AgentsSessionChecklistFileInto listFile "$2" member-rig-idle && printf "%s\n" "$listFile"
		' rig "$rigPackage/sh-lib/session/AgentsTools.CheckListSeed.decl.include" "$1" 2> /dev/null
}
rigChildRecord(){ ## run, session, parent session, [spawns], [status] -- a child record; no host field means alive
	local rigChildSpawns="" rigChildStatus="${5:-spawn-started}"
	mkdir -p "$rigWs/.local/agents/spawned/$2"
	[ -z "${4:-}" ] || rigChildSpawns="spawns: $4"$'\n'
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: member-rig-idle\nparent-session-id: %s\n%sstatus: %s\n---\n\n# Child session\n' \
		"$2" "$1" "$3" "$rigChildSpawns" "$rigChildStatus" > "$rigWs/.local/agents/spawned/$2/$1.spawn.md"
}
rigHeld(){ ## spawn record, [hold function] -- that function's rc, then the work that holds it
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		RIG_SAID="$rigTmp/said" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig MDSC_CMD=check bash -c '
			set +e
			. "$1" > /dev/null 2>&1
			. "${1%SessionSeats.decl.include}SessionDismissHeld.decl.include" > /dev/null 2>&1
			"$3" "$2" > "$RIG_SAID" 2> /dev/null
			printf "%s\n" "$?"
			cat "$RIG_SAID" 2> /dev/null
		' rig "$rigSeats" "$1" "${2:-AgentsToolsSessionDismissHeld}" 2> /dev/null
}
export RIG_SAID="$rigTmp/said"

echo "-- 1. an off-duty run ends once the flags allow a work-duty --"
rigOff="$( rigRecord rig-run-off magic-coordinator.off-duty.routine.md )"
rigWork="$( rigRecord rig-run-work magic-coordinator.work-duty.routine.md )"
rigAssert "off-duty, the flags allow a work-duty: told to go" \
	"$( rigAsk off-duty "$rigOff" yes | LC_ALL=C cut -d' ' -f1 )" "0"
rigAssert "and the reason says why" \
	"$( rigAsk off-duty "$rigOff" yes | grep -c -F 'the flags allow a work-duty now' )" "1"

echo "-- 2. the two controls --"
rigAssert "CONTROL: off-duty, the flags allow no work-duty: it stays" \
	"$( rigAsk off-duty "$rigOff" no | LC_ALL=C cut -d' ' -f1 )" "1"
rigAssert "CONTROL: a work-duty, the flags allow a work-duty: it stays" \
	"$( rigAsk off-duty "$rigWork" yes | LC_ALL=C cut -d' ' -f1 )" "1"

echo "-- 3. a run that is no duty, idle with nothing pending, ends --"
rigIdle="$( rigRecord rig-run-idle magic-team.coworking.routine.md )"
rigIdleList="$( rigList rig-run-idle )"
[ -n "$rigIdleList" ] || rigRefuse "the session store placed no CheckList for the idle run, so nothing below would be measured"
printf -- '- [x] the work it was given\n- [x] the report it gave\n' > "$rigIdleList"
rigAssert "its list holds nothing pending: told to go" \
	"$( rigAsk idle "$rigIdle" | LC_ALL=C cut -d' ' -f1 )" "0"
rigAssert "and the reason names the empty list" \
	"$( rigAsk idle "$rigIdle" | grep -c -F 'its list holds nothing pending' )" "1"

echo "-- 4. the controls for it --"
printf -- '- [x] the work it was given\n- [ ] the question it still owes\n' > "$rigIdleList"
rigAssert "CONTROL: one item still pending: it stays" \
	"$( rigAsk idle "$rigIdle" | LC_ALL=C cut -d' ' -f1 )" "1"
printf -- '- [x] the work it was given\n' > "$rigIdleList"
rigAssert "CONTROL: a duty with the same empty list is left to its own rules" \
	"$( rigAsk idle "$rigWork" | LC_ALL=C cut -d' ' -f1 )" "1"

echo "-- 5. an open ask of its own is work --"
mkdir -p "$rigWs/.local/agents/pending"
printf -- '---\ntype: ask\nsession-id: rig-run-idle\n---\n\n# Question\n' > "$rigWs/.local/agents/pending/ask-20261120T000000Z-rig.md"
rigAssert "the same run with an open ask of its own, its list empty: it stays, its question ends that wait" \
	"$( rigAsk idle "$rigIdle" | LC_ALL=C cut -d' ' -f1 )" "1"
rm -f "$rigWs/.local/agents/pending/ask-20261120T000000Z-rig.md"
rigAssert "and with the ask answered and the list still empty: it is told to go again" \
	"$( rigAsk idle "$rigIdle" | LC_ALL=C cut -d' ' -f1 )" "0"

echo "-- 6. a root-harness session is a live conversation, not a finished task --"
rigRoot="$( rigRecord rig-run-root "" root-harness )"
rigRootList="$( rigList rig-run-root )"
[ -n "$rigRootList" ] || rigRefuse "the session store placed no CheckList for the root-harness run, so nothing below would be measured"
printf -- '- [x] the work it was given\n' > "$rigRootList"
rigAssert "a root-harness session with nothing pending stays" \
	"$( rigAsk idle "$rigRoot" | LC_ALL=C cut -d' ' -f1 )" "1"

echo "-- 7. a run whose own item is in review waits for its verdict --"
mkdir -p "$rigData/board/review"
: > "$rigData/board/review/rig-review-item.md"
rigReview="$( rigRecord rig-run-review magic-team.coworking.routine.md "" rig-review-item )"
rigReviewList="$( rigList rig-run-review )"
[ -n "$rigReviewList" ] || rigRefuse "the session store placed no CheckList for the review run, so nothing below would be measured"
printf -- '- [x] the work it was given\n' > "$rigReviewList"
rigAssert "the item is in review: the run stays" \
	"$( rigAsk idle "$rigReview" | LC_ALL=C cut -d' ' -f1 )" "1"
rm -f "$rigData/board/review/rig-review-item.md"

echo "-- 8. the waiting gate reads the run's activity word, not its last milestone --"
rigGateRun="$( rigRecord rig-run-gate magic-team.coworking.routine.md )"
mkdir -p "$rigWs/.local/agents/sessions/rig-run-gate"
printf '2026-01-01T00:00:00Z start\n2026-01-01T00:00:01Z wait going idle\n' > "$rigWs/.local/agents/sessions/rig-run-gate/milestones"
printf '1 1 thinking\n' > "$rigWs/.local/agents/sessions/rig-run-gate/activity"
rigAssert "its milestones say wait, its activity says thinking: it stays" "$( rigGate "$rigGateRun" )" "kept"
printf '1 1 tool Wait\n' > "$rigWs/.local/agents/sessions/rig-run-gate/activity"
rigAssert "its activity says tool Wait: told to go" "$( rigGate "$rigGateRun" )" "dismissed"

echo "-- 9. the checklist is locked: the idle-end leaves the run for the next pass --"
mkdir -p "$rigIdleList.lock"
rigAssert "a list lock held: it stays, no decision on a list being written" \
	"$( rigAsk idle "$rigIdle" | LC_ALL=C cut -d' ' -f1 )" "1"
rmdir "$rigIdleList.lock"

echo "-- 10. a live child session by parent-session-id alone holds its parent --"
rigHoldParent="$( rigRecord rig-hold-parent magic-team.coworking.routine.md )"
mkdir -p "$rigWs/.local/agents/sessions/rig-hold-parent" "$rigWs/.local/agents/sessions/rig-hold-child"
rigChildRecord rig-hold-child rig-hold-child rig-hold-parent
rigHeldOut="$( rigHeld "$rigHoldParent" )"
rigAssert "a live child of the parent session, naming nothing: it holds" "$( printf '%s\n' "$rigHeldOut" | head -1 )" "0"
rigAssert "and the hold names the child" "$( printf '%s\n' "$rigHeldOut" | grep -c -x -F 'rig-hold-child' )" "1"

echo "-- 11. an item in review whose reviewer this run is holds it after the child has ended --"
rigReviewItem="rig-hold-review-item.md"
mkdir -p "$rigData/board/review"
printf -- '---\ntype: dispatch\nreview-by: member-rig-idle\n---\n\n# rig review item\n' > "$rigData/board/review/$rigReviewItem"
rigHoldReviewer="$( rigRecord rig-hold-reviewer magic-team.coworking.routine.md )"
mkdir -p "$rigWs/.local/agents/sessions/rig-hold-reviewer"
rigChildRecord rig-hold-review-child rig-hold-review-child rig-hold-reviewer "${rigReviewItem%.md}" spawn-failed
rigHeldOut="$( rigHeld "$rigHoldReviewer" )"
rigAssert "its reviewer has an item in review: it holds" "$( printf '%s\n' "$rigHeldOut" | head -1 )" "0"
rigAssert "and the hold names the review item" "$( printf '%s\n' "$rigHeldOut" | grep -c -x -F "review:$rigReviewItem" )" "1"
rigAssert "the review-wait limit also waits while its review item waits" \
	"$( rigHeld "$rigHoldReviewer" AgentsToolsSessionLimitHeld | head -1 )" "0"
rm -f "$rigData/board/review/$rigReviewItem"
rigAssert "the item is settled: the hold is gone" "$( rigHeld "$rigHoldReviewer" | head -1 )" "1"
rigAssert "the item is settled: the limit hold is gone" "$( rigHeld "$rigHoldReviewer" AgentsToolsSessionLimitHeld | head -1 )" "1"

echo "-- 12. an item whose spawn-id is this run is its own handback, not review work for it --"
mkdir -p "$rigData/board/review"
printf -- '---\ntype: dispatch\nreview-by: member-rig-idle\nspawn-id: rig-own-reviewer\n---\n\n# own handback\n' > "$rigData/board/review/rig-own-review-item.md"
rigOwnReviewer="$( rigRecord rig-own-reviewer magic-team.coworking.routine.md "" rig-own-review-item )"
mkdir -p "$rigWs/.local/agents/sessions/rig-own-reviewer"
rigAssert "an item of its own in review is not review work for it" "$( rigHeld "$rigOwnReviewer" | head -1 )" "1"
rm -f "$rigData/board/review/rig-own-review-item.md"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ OFF-DUTY AND IDLE END CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'OFF_DUTY_AND_IDLE_END: OK (%d assertions, offline)\n' "$rigPassCount"
