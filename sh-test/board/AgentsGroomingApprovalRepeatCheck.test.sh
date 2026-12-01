#!/usr/bin/env bash
## Behavioural check on the repeat guard of `--grooming-to-pending`. An approval writes an `approved-record:` header. A later approval of the same item
## is refused with a CORRECTION (rc 6) and nothing moves. That holds where a run was started since and the record is the same.
## A change of the record (a Decisions line, a handback, a body edit, the condition), an approval with no start between, and a first approval are given as before.
## A stated reason (`--reason`) gives a repeat once, as a line of the item's Decisions. The other grooming moves leave the item as they did.
## Offline: plain board-file writes in a temp data root.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsGroomingApprovalRepeatCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
mkdir -p "$rigTmp/ws"
rigFails=0 rigPasses=0 rigCalls=0 rigLast="" rigRc=""
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigGo(){ ## DistroAgentsTools.fn.sh arguments... -- the status is rigRc, the output file rigLast
	rigCalls=$(( rigCalls + 1 )) ; rigLast="$rigTmp/call-$rigCalls"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$rigLast" 2>&1 < "${rigIn:-/dev/null}"
	rigRc="$?"
}
rigApprove(){ ## item, from state, extra arguments... -- the grooming approval into pending
	local approveItem="$1" approveFrom="$2" ; shift 2
	rigGo --grooming-to-pending --team-member magic-coordinator "$approveItem" --from-state:"$approveFrom" --owner-header-value rig \
		'--header:upsert:approved-by:magic-coordinator (rig-session, 2026-01-01T00:00:00Z)' '--header:upsert:approved-at:2026-01-01 00:00 +0000' "$@"
}
rigStart(){ ## item, started-at -- the start pass's own move into running, with a fixed stamp
	rigGo --advance-to-running --team-member magic-coordinator "$1" --from-state:pending "--header:upsert:started-at:$2" \
		"--header:upsert:execution-receipt:spawn:rig-run-1:2026-12-01T08:01:00Z"
}
rigBack(){ ## item, from state -- the return to backlog
	rigGo --grooming-to-backlog --team-member magic-coordinator "$1" --from-state:"$2" --owner-header-value rig
}
rigWhere(){ ## item -- the board state that holds it
	local whereState
	for whereState in backlog pending running blocked parked processed archived ; do
		[ ! -f "$rigData/board/$whereState/$1" ] || { printf '%s' "$whereState" ; return 0 ; }
	done
	printf 'nowhere'
}
rigHeader(){ ## state, item, header -- the value of the first front matter line of that name
	LC_ALL=C awk -v key="$3" 'NR == 1 { next ; } $0 == "---" { exit ; } index( $0, key ": " ) == 1 { print substr( $0, length( key ) + 3 ) ; exit ; }' "$rigData/board/$1/$2" 2> /dev/null
}
rigSaid(){ ## text -- how many lines of the last call carry it
	LC_ALL=C grep -c -F -- "$1" "$rigLast" || :
}
rigItem(){ ## state, item filename, extra frontmatter lines
	rigOwnerBoardWrite "$1" "$2" -- '---\ntype: task\nowner: rig\n%s---\n\nrig item\n' "$3"
}
rigSum(){ ## state, item -- the checksum of the stored file
	cksum < "$rigData/board/$1/$2"
}

echo "-- a first approval: as before, and the item carries its approval record --"
rigItem backlog task-rig-repeat.md ''
rigApprove task-rig-repeat.md backlog
rigAssert "the first approval is given: rc 0, the item is in pending" "$rigRc:$( rigWhere task-rig-repeat.md )" "0:pending"
rigAssert "the item carries the record it was approved on, and no start yet" "$( rigHeader pending task-rig-repeat.md approved-record | LC_ALL=C sed 's/^[0-9][0-9]*-[0-9][0-9]* -$/record-and-no-start/' )" "record-and-no-start"

echo "-- approved, started, its run ended with nothing added, back in backlog: the second approval is refused --"
rigStart task-rig-repeat.md '2026-12-01 10:01 +0000'
rigAssert "the start moves the item into running" "$rigRc:$( rigWhere task-rig-repeat.md )" "0:running"
rigBack task-rig-repeat.md running
rigAssert "the run's item is back in backlog" "$rigRc:$( rigWhere task-rig-repeat.md )" "0:backlog"
rigRepeatSum="$( rigSum backlog task-rig-repeat.md )"
rigApprove task-rig-repeat.md backlog
rigAssert "the second approval is refused with rc 6" "$rigRc" 6
rigAssert "nothing was moved: the item is still in backlog" "$( rigWhere task-rig-repeat.md )" backlog
rigAssert "nothing was written: the stored file is as it was" "$( rigSum backlog task-rig-repeat.md )" "$rigRepeatSum"
rigAssert "the refusal is a CORRECTION that names the item" "$( rigSaid 'CORRECTION:' ):$( rigSaid 'task-rig-repeat was approved before, and its record has not changed since' )" "1:1"
rigAssert "the refusal names the three ways out" "$( rigSaid 'Close it with its outcome, block it on the one condition it waits for, or record what changed and approve it then.' )" 1
rigAssert "the refusal says that nothing was moved" "$( rigSaid 'Nothing was moved.' )" 1
rigAssert "the refusal names the run the item records, and when it was started" "$( rigSaid 'Its last run, session rig-run-1, was started at 2026-12-01 10:01 +0000.' )" 1

echo "-- the same, but the run added a Decisions line, or a handback: approved --"
rigItem backlog task-rig-line.md ''
rigApprove task-rig-line.md backlog
rigStart task-rig-line.md '2026-12-01 10:01 +0000'
rigBack task-rig-line.md running
rigGo --intern-op-decisions-append magic-architect task-rig-line.md --kind answer --text "The rig run found one open point and answered it."
rigAssert "the Decisions line is recorded" "$rigRc" 0
rigApprove task-rig-line.md backlog
rigAssert "a Decisions line since the last approval: approved again" "$rigRc:$( rigWhere task-rig-line.md )" "0:pending"
rigItem backlog task-rig-handback.md ''
rigApprove task-rig-handback.md backlog
rigStart task-rig-handback.md '2026-12-01 10:01 +0000'
rigBack task-rig-handback.md running
rigGo --intern-op-decisions-append magic-architect task-rig-handback.md --kind handback --text "handback: the rig run handed back."
rigApprove task-rig-handback.md backlog
rigAssert "a handback since the last approval: approved again" "$rigRc:$( rigWhere task-rig-handback.md )" "0:pending"

echo "-- the same, but the body was edited: approved --"
rigItem backlog task-rig-body.md ''
rigApprove task-rig-body.md backlog
rigStart task-rig-body.md '2026-12-01 10:01 +0000'
rigBack task-rig-body.md running
printf '%s' '{ print ; } END { print "" ; print "A rig line the run added." ; }' > "$rigTmp/edit.awk"
rigIn="$rigTmp/edit.awk" rigGo --grooming-to-backlog --team-member magic-coordinator task-rig-body.md --from-state:backlog --owner-header-value rig --edit-script-from-stdin:awk
rigAssert "the body edit is written" "$rigRc:$( LC_ALL=C grep -c -F 'A rig line the run added.' "$rigData/board/backlog/task-rig-body.md" )" "0:1"
rigApprove task-rig-body.md backlog
rigAssert "a body edit since the last approval: approved again" "$rigRc:$( rigWhere task-rig-body.md )" "0:pending"

echo "-- the same, but the condition header changed: approved --"
rigItem backlog task-rig-condition.md ''
rigApprove task-rig-condition.md backlog
rigStart task-rig-condition.md '2026-12-01 10:01 +0000'
rigBack task-rig-condition.md running
rigApprove task-rig-condition.md backlog '--header:upsert:condition:met: 2026-12-01 10:05 +0000: the rig answer arrived'
rigAssert "a condition rewritten in the approving call: approved again" "$rigRc:$( rigWhere task-rig-condition.md )" "0:pending"

echo "-- approved twice with no start between: as before --"
rigItem backlog task-rig-plain.md ''
rigApprove task-rig-plain.md backlog
rigBack task-rig-plain.md pending
rigApprove task-rig-plain.md backlog
rigAssert "a plain re-grooming: approved again, rc 0, in pending" "$rigRc:$( rigWhere task-rig-plain.md )" "0:pending"
rigBack task-rig-plain.md pending
rigApprove task-rig-plain.md backlog
rigAssert "and a third time" "$rigRc:$( rigWhere task-rig-plain.md )" "0:pending"

echo "-- a same-state call on a pending item is no approval --"
rigApprove task-rig-plain.md pending
rigAssert "pending to pending: given" "$rigRc:$( rigWhere task-rig-plain.md )" "0:pending"
rigStart task-rig-plain.md '2026-12-01 10:01 +0000'
rigBack task-rig-plain.md running
rigGo --grooming-to-pending --team-member magic-coordinator task-rig-plain.md --from-state:backlog --owner-header-value rig
rigAssert "a started item returned to backlog is refused again, whatever headers the call carries" "$rigRc" 6

echo "-- a stated reason gives a repeat once --"
rigApprove task-rig-repeat.md backlog --reason "the first run was killed before it read the item"
rigAssert "the repeat with a reason is given: rc 0, in pending" "$rigRc:$( rigWhere task-rig-repeat.md )" "0:pending"
rigAssert "the reason is a line of the item's Decisions" "$( LC_ALL=C grep -c -E '^- [0-9TZ:-]+ [^ ]+ approval: approved again with its record unchanged: the first run was killed before it read the item$' "$rigData/board/pending/task-rig-repeat.md" )" 1
rigStart task-rig-repeat.md '2026-12-01 10:02 +0000'
rigBack task-rig-repeat.md running
rigApprove task-rig-repeat.md backlog
rigAssert "the next repeat, with no reason: refused again" "$rigRc:$( rigWhere task-rig-repeat.md )" "6:backlog"
rigApprove task-rig-repeat.md backlog --reason "the second run was killed too"
rigAssert "a new reason gives it once more" "$rigRc:$( rigWhere task-rig-repeat.md )" "0:pending"

echo "-- an empty reason is refused --"
rigStart task-rig-repeat.md '2026-12-01 10:03 +0000'
rigBack task-rig-repeat.md running
rigApprove task-rig-repeat.md backlog --reason ""
rigAssert "an empty reason: refused, rc 1, the item stays in backlog" "$rigRc:$( rigWhere task-rig-repeat.md )" "1:backlog"
rigAssert "the refusal says the reason needs a value" "$( rigSaid -- '--reason: value required' )" 1

echo "-- controls: the other grooming moves leave the item as they did --"
rigControlFixture=$'approved-by: human-owner\napproved-at: 2026-09-29 10:00 +0000\napproved-record: 1-1 -\nstarted-at: 2026-09-29 10:00 +0000\n'
rigControl(){ ## target state, item name -- the item after a move from pending, without the stamps that carry the clock
	rigItem pending "$2" "$rigControlFixture"
	rigGo --grooming-to-"$1" --team-member magic-coordinator "$2" --from-state:pending --owner-header-value rig
	printf '%s:' "$rigRc"
	LC_ALL=C grep -v -E '^(groomed-at|processed-at|execution-receipt):' "$rigData/board/$1/$2" | LC_ALL=C sed -E 's/^- [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}Z /- <time> /' | LC_ALL=C tr '\n' '|'
}
rigAssert "to backlog: approval cleared, the record header untouched" "$( rigControl backlog task-rig-c-backlog.md )" \
	"0:---|type: task|owner: rig|approved-record: 1-1 -|started-at: 2026-09-29 10:00 +0000|groomed-from: pending|track: true|---||rig item|"
rigAssert "to blocked: no record stamp" "$( rigControl blocked task-rig-c-blocked.md )" \
	"0:---|type: task|owner: rig|approved-by: human-owner|approved-at: 2026-09-29 10:00 +0000|approved-record: 1-1 -|started-at: 2026-09-29 10:00 +0000|groomed-from: pending|track: true|---||rig item|"
rigAssert "to parked: no record stamp" "$( rigControl parked task-rig-c-parked.md )" \
	"0:---|type: task|owner: rig|approved-by: human-owner|approved-at: 2026-09-29 10:00 +0000|approved-record: 1-1 -|started-at: 2026-09-29 10:00 +0000|groomed-from: pending|track: true|---||rig item|"
rigAssert "to processed: no record stamp" "$( rigControl processed task-rig-c-processed.md )" \
	"0:---|type: task|owner: rig|approved-by: human-owner|approved-at: 2026-09-29 10:00 +0000|approved-record: 1-1 -|started-at: 2026-09-29 10:00 +0000|groomed-from: pending|track: true|---||rig item|"
rigAssert "to archived: no record stamp" "$( rigControl archived task-rig-c-archived.md )" \
	"0:---|type: task|owner: rig|approved-by: human-owner|approved-at: 2026-09-29 10:00 +0000|approved-record: 1-1 -|started-at: 2026-09-29 10:00 +0000|groomed-from: pending|track: true|---||rig item||## Decisions|<!-- decisions-of: task-rig-c-archived -->||- <time> magic-coordinator dismissed: archived: not done: no spawn record found for task-rig-c-archived.md (spawn-id -) (no-session)|"
rigAssert "a reason given where no repeat is in question leaves no Decisions line" \
	"$( rigItem pending task-rig-c-same.md "$rigControlFixture" ; rigGo --grooming-to-pending --team-member magic-coordinator task-rig-c-same.md --from-state:pending --owner-header-value rig --reason "no repeat" ; printf '%s:%s' "$rigRc" "$( LC_ALL=C grep -c 'approval:' "$rigData/board/pending/task-rig-c-same.md" )" )" "0:0"

if [ "$rigFails" -ne 0 ] ; then echo "⛔ GROOMING APPROVAL REPEAT CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1 ; fi
echo "GROOMING_APPROVAL_REPEAT: OK ($rigPasses assertions, offline, rig tree only)"
