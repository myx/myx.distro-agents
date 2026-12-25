#!/usr/bin/env bash
## Behavioural check on the Planning and Progress kind subsections: Planning documents lists only planning-type vault
## documents that are not closed, Current goals lists only the dated daily and grooming state notes, Backlogs and
## Sketches list only their unclosed files, Proposals lists only the proposal items from the vault, and Archive lists
## the closed vault planning documents.
## Offline: a rig workspace and team-data store of this check's own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenPlanningProgressRowsLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
rigOwnerWs="$rigWs" rigOwnerData="$rigStore" rigOwnerHome="$rigHome" rigOwnerOrigin="$MDLT_ORIGIN"
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigOwnerVaultPut epic-blueprint-20261203T1000Z-rig-other.md <<'RIGOTHER' || rigRefuse "the other-kind document could not be written"
---
type: epic-blueprint
document-contract: vault-item.epic-blueprint
from: user-myx
date: 2026-12-03 10:00 +0200
status: running
---

# The rig other-kind epic
RIGOTHER

rigOwnerVaultPut epic-blueprint-20261203T1100Z-rig-epic-closed.md <<'RIGEPICCLOSED' || rigRefuse "the closed epic could not be written"
---
type: epic-blueprint
document-contract: vault-item.epic-blueprint
from: user-myx
date: 2026-12-03 11:00 +0200
status: closed
---

# The closed rig epic
RIGEPICCLOSED

rigOwnerVaultPut planning-20261203T0900Z-rig-plan-live.md <<'RIGPLANLIVE' || rigRefuse "the live planning document could not be written"
---
type: planning
document-contract: vault-item.planning
from: magic-coordinator
date: 2026-12-03 09:00 +0200
status: preparing
---

# The live rig plan

## Questions

- Q1. An open question? Interview.
RIGPLANLIVE

rigOwnerVaultPut planning-20261203T1100Z-rig-plan-closed.md <<'RIGPLANCLOSED' || rigRefuse "the closed planning document could not be written"
---
type: planning
document-contract: vault-item.planning
from: magic-coordinator
date: 2026-12-03 11:00 +0200
status: closed
---

# The closed rig plan

## Questions

- Q1. A closed question? Interview.
RIGPLANCLOSED

rigOwnerVaultPut proposal-20261203T1000Z-rig-proposal.md <<'RIGPROPOSAL' || rigRefuse "the rig proposal could not be written"
---
type: proposal
document-contract: board-item.proposal
from: magic-coordinator
date: 2026-12-03 10:00 +0200
owner: human-owner
---

# The rig proposal

The proposal the page lists.
RIGPROPOSAL

rigOwnerVaultPut proposal-20261203T1200Z-rig-proposal-closed.md <<'RIGPROPOSALCLOSED' || rigRefuse "the closed proposal could not be written"
---
type: proposal
document-contract: board-item.proposal
from: magic-coordinator
date: 2026-12-03 12:00 +0200
owner: human-owner
status: closed
---

# The closed rig proposal
RIGPROPOSALCLOSED

rigOwnerInboxPut magic-coordinator note-20261203T0800Z-daily-state-and-lock.md <<'RIGDAILY' || rigRefuse "the daily current-goals note could not be written"
---
type: note
from: magic-coordinator
date: 2026-12-03 08:00 +0200
state: daily-finished
---

# The rig daily goals

The daily's **most important** goals.
RIGDAILY

rigOwnerInboxPut magic-coordinator note-20261203T0815Z-grooming-state-and-lock.md <<'RIGGROOMING' || rigRefuse "the grooming current-goals note could not be written"
---
type: note
from: magic-coordinator
date: 2026-12-03 08:15 +0200
state: grooming-finished
---

# The rig grooming goals

The grooming's nearest goals.
RIGGROOMING

rigOwnerInboxPut magic-coordinator note-20261203T0900Z-heartbeat-state-and-lock.md <<'RIGHEARTBEAT' || rigRefuse "the other state note could not be written"
---
type: note
from: magic-coordinator
date: 2026-12-03 09:00 +0200
---

# The other state note
RIGHEARTBEAT

rigBacklogFolder="$rigWs/source/myx/todo-sketchpad/magic-team-scratchpad/backlog"
mkdir -p "$rigBacklogFolder" || rigRefuse "the sketchpad backlog folder could not be made"
cat > "$rigBacklogFolder/20261203-rig-backlog.backlog.md" <<'RIGBACKLOG' || rigRefuse "the backlog file could not be written"
---
type: backlog
---

# The rig backlog

The unclosed backlog the page lists.
RIGBACKLOG
cat > "$rigBacklogFolder/20261203-rig-backlog-closed.backlog.md" <<'RIGBACKLOGCLOSED' || rigRefuse "the closed backlog file could not be written"
---
type: backlog
status: closed
---

# The closed rig backlog
RIGBACKLOGCLOSED
cat > "$rigBacklogFolder/20261203-rig-other.sketch.md" <<'RIGSKETCH' || rigRefuse "the other-kind planning file could not be written"
---
type: sketch
---

# The rig sketch

The unclosed sketch the page lists.
RIGSKETCH
cat > "$rigBacklogFolder/20261203-rig-sketch-closed.sketch.md" <<'RIGSKETCHCLOSED' || rigRefuse "the closed sketch file could not be written"
---
type: sketch
status: closed
---

# The closed rig sketch
RIGSKETCHCLOSED

rigLiveWhere rows
{
	printf 'turn\nwait list 10\nroot magic-team\nturn\n'
	printf 'at @planning\nwait planning-blueprint 120\nwait planning-plans 120\nwait epics 120\nwait also 120\nturn\nrowids rootids\n'
	printf 'at @planning archive\nwait planning-blueprint 120\nwait planning-plans 120\nwait planning-backlogs 120\nwait planning-sketches 120\nwait planning-proposals 120\nturn\nrowids archiveids\nget ARCHIVE\nshow ARCHIVE\n'
	printf 'select planning-20261203T1100Z-rig-plan-closed.md\nwait view 20\nget ARCHIVEVIEW\nshow ARCHIVEVIEW\n'
	printf 'select 20261203-rig-backlog-closed.backlog.md\nwait view 20\nget ARCHIVEFILEVIEW\nshow ARCHIVEFILEVIEW\n'
	printf 'at @planning plans\nwait planning-plans 120\nturn\nrowids planids\nget PLANS\nshow PLANS\n'
	printf 'select planning-20261203T0900Z-rig-plan-live.md\nwait view 20\nget PLANVIEW\nshow PLANVIEW\n'
	printf 'at @planning goals\nwait planning-goals 120\nturn\nrowids goalids\nget GOALS\nshow GOALS\n'
	printf 'select note-20261203T0800Z-daily-state-and-lock.md\nwait view 20\nget GOALVIEW\nshow GOALVIEW\n'
	printf 'at @planning backlogs\nwait planning-backlogs 120\nturn\nrowids backlogids\nget BACKLOGS\nshow BACKLOGS\n'
	printf 'select 20261203-rig-backlog.backlog.md\nwait view 20\nget BACKLOGVIEW\nshow BACKLOGVIEW\n'
	printf 'at @planning proposals\nwait planning-proposals 120\nturn\nrowids proposalids\nget PROPOSALS\nshow PROPOSALS\n'
	printf 'select proposal-20261203T1000Z-rig-proposal.md\nwait view 20\nget PROPOSALVIEW\nshow PROPOSALVIEW\n'
	printf 'at @planning sketches\nwait planning-sketches 120\nturn\nrowids sketchids\nget SKETCHES\nshow SKETCHES\n'
	printf 'select 20261203-rig-other.sketch.md\nwait view 20\nget SKETCHVIEW\nshow SKETCHVIEW\n'
} | rigLiveDrive

rigIds(){ ## tag -- the ids the driver printed on its `<tag>=` line
	LC_ALL=C sed -n "s/^$1=//p" "$rigTmp/screen-rows.out" | sed -n 1p
}
rigSorted(){ ## words -- the words one to a line, sorted, one line
	printf '%s\n' "$1" | LC_ALL=C tr ' ' '\n' | LC_ALL=C sort | LC_ALL=C awk '{ if ( $0 != "" ) { printf "%s%s", sepText, $0 ; sepText = " " ; } ; }'
}

rigAssert "Planning documents stands beside Epics and sprints under Planning and Progress" \
	"$( rigSorted "$( rigIds rootids )" )" "$( rigSorted ".. epics plans goals backlogs proposals sketches archive epic-blueprint-20261203T1000Z-rig-other.md planning-20261203T0900Z-rig-plan-live.md" )"
rigAssert "Planning documents is the subsection magic-team/planning/plans" \
	"$( rigLiveVal PLANS path rows )" "magic-team/planning/plans"
rigAssert "it lists every planning document that is not closed, and no document of another kind" \
	"$( rigSorted "$( rigIds planids )" )" "$( rigSorted ".. planning-20261203T0900Z-rig-plan-live.md" )"
rigAssert "the closed planning document is left out" \
	"$( rigIds planids | LC_ALL=C grep -c -F 'rig-plan-closed.md' || : )" "0"
rigAssert "its row table still shows the planning row's done measure" \
	"$( rigLiveHolds rows '0/1' )" "yes"
rigAssert "a selected Planning documents row opens its document rendered as Markdown" \
	"$( rigLiveHolds rows 'The live rig plan' ) $( rigLiveHolds rows '# The live rig plan' ) $( rigLiveHolds rows '[markdown]' )" "yes no yes"
rigAssert "the Planning documents viewer read calls --get-vault-item for that document" \
	"$( rigLiveCalls '^--get-vault-item planning-20261203T0900Z-rig-plan-live\.md$' rows )" "1"
rigAssert "Current goals is the subsection magic-team/planning/goals" \
	"$( rigLiveVal GOALS path rows )" "magic-team/planning/goals"
rigAssert "it lists the daily's and the grooming's dated current-goals notes only" \
	"$( rigSorted "$( rigIds goalids )" )" "$( rigSorted ".. note-20261203T0800Z-daily-state-and-lock.md note-20261203T0815Z-grooming-state-and-lock.md" )"
rigAssert "another state-and-lock note is left out" "$( rigIds goalids | LC_ALL=C grep -c -F 'heartbeat' || : )" "0"
rigAssert "a selected Current goals row opens its note rendered as Markdown" \
	"$( rigLiveHolds rows 'The rig daily goals' ) $( rigLiveHolds rows '**most important**' )" "yes no"
rigAssert "the Current goals viewer read calls the inbox read for that note" \
	"$( rigLiveCalls '^--manager-team-data-read inboxes magic-coordinator note-20261203T0800Z-daily-state-and-lock\.md$' rows )" "1"
rigAssert "Backlogs is the subsection magic-team/planning/backlogs" \
	"$( rigLiveVal BACKLOGS path rows )" "magic-team/planning/backlogs"
rigAssert "it lists only the unclosed backlog file and no other kind" \
	"$( rigSorted "$( rigIds backlogids )" )" "$( rigSorted ".. 20261203-rig-backlog.backlog.md" )"
rigAssert "a selected Backlogs row opens its document rendered as Markdown" \
	"$( rigLiveHolds rows 'The rig backlog' ) $( rigLiveHolds rows '# The rig backlog' )" "yes no"
rigAssert "the Backlogs viewer read calls --epic-read for that backlog file" \
	"$( rigLiveCalls '^--epic-read .*20261203-rig-backlog\.backlog\.md$' rows )" "1"
rigAssert "the Backlogs and Sketches lists use one --planning-read of the sketchpad folder" \
	"$( rigLiveCalls '^--planning-read .*/todo-sketchpad/.*/backlog$' rows )" "1"
rigAssert "Proposals is the subsection magic-team/planning/proposals" \
	"$( rigLiveVal PROPOSALS path rows )" "magic-team/planning/proposals"
rigAssert "it lists the proposal vault item and no other vault item" \
	"$( rigSorted "$( rigIds proposalids )" )" "$( rigSorted ".. proposal-20261203T1000Z-rig-proposal.md" )"
rigAssert "a selected Proposals row opens its proposal rendered as Markdown" \
	"$( rigLiveHolds rows 'The rig proposal' ) $( rigLiveHolds rows '# The rig proposal' )" "yes no"
rigAssert "the Proposals viewer read calls --get-vault-item for that proposal" \
	"$( rigLiveCalls '^--get-vault-item proposal-20261203T1000Z-rig-proposal\.md$' rows )" "1"
rigAssert "Sketches is the subsection magic-team/planning/sketches" \
	"$( rigLiveVal SKETCHES path rows )" "magic-team/planning/sketches"
rigAssert "it lists only the unclosed sketch file and no other kind" \
	"$( rigSorted "$( rigIds sketchids )" )" "$( rigSorted ".. 20261203-rig-other.sketch.md" )"
rigAssert "a selected Sketches row opens its document rendered as Markdown" \
	"$( rigLiveHolds rows 'The rig sketch' ) $( rigLiveHolds rows 'The unclosed sketch the page lists.' ) $( rigLiveHolds rows '# The rig sketch' )" "yes yes no"
rigAssert "the Sketches viewer read calls --epic-read for that sketch file" \
	"$( rigLiveCalls '^--epic-read .*20261203-rig-other\.sketch\.md$' rows )" "1"
rigAssert "Archive is the subsection magic-team/planning/archive" \
	"$( rigLiveVal ARCHIVE path rows )" "magic-team/planning/archive"
rigAssert "it lists every closed planning document of each kind and no live document" \
	"$( rigSorted "$( rigIds archiveids )" )" "$( rigSorted ".. 20261203-rig-backlog-closed.backlog.md 20261203-rig-sketch-closed.sketch.md epic-blueprint-20261203T1100Z-rig-epic-closed.md planning-20261203T1100Z-rig-plan-closed.md proposal-20261203T1200Z-rig-proposal-closed.md" )"
rigAssert "a selected Archive row opens its document rendered as Markdown" \
	"$( rigLiveHolds rows 'The closed rig plan' ) $( rigLiveHolds rows '# The closed rig plan' )" "yes no"
rigAssert "the Archive viewer read calls --get-vault-item for that closed plan" \
	"$( rigLiveCalls '^--get-vault-item planning-20261203T1100Z-rig-plan-closed\.md$' rows )" "1"
rigAssert "a selected Archive backlog row opens its file rendered as Markdown" \
	"$( rigLiveHolds rows 'The closed rig backlog' ) $( rigLiveHolds rows '# The closed rig backlog' )" "yes no"
rigAssert "the Archive file viewer calls --epic-read for that closed backlog" \
	"$( rigLiveCalls '^--epic-read .*20261203-rig-backlog-closed\.backlog\.md$' rows )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PLANNING PROGRESS ROWS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PLANNING_PROGRESS_ROWS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
