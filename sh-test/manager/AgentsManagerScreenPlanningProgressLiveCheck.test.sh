#!/usr/bin/env bash
## Behavioural check on the console's Planning and Progress page: its live root and its Epics and sprints subsection.
## Held: the page is the root `magic-team/planning`, labelled Planning and Progress; its root lists only a live epic and
## a live planning document, never a closed or an unmarked one; the Epics and sprints subsection lists the epic and
## planning documents that are not closed; its rows come from --vault-item-list; and the old --epic-list is still read.
## Red before: at @planning answers no plugin, and the epic subsection declares no read.
## Offline: a rig workspace and team-data store of this check's own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenPlanningProgressLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC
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

rigOwnerVaultPut epic-blueprint-20261001T0000Z-rig-live.md <<'RIGLIVE' || rigRefuse "the live epic could not be written"
---
type: epic-blueprint
document-contract: vault-item.epic-blueprint
from: user-myx
date: 2026-10-01 10:00 +0200
status: running
---

# The rig's live epic

## Goal

A goal the check reads back.

## Scope

In: the rig.

## S1 - Rig live feature

1. First open item.
2. Second open item.

## Done

- S1.1: the first closed item.
RIGLIVE

rigOwnerVaultPut epic-blueprint-20261002T1000Z-rig-closed.md <<'RIGCLOSED' || rigRefuse "the closed epic could not be written"
---
type: epic-blueprint
document-contract: vault-item.epic-blueprint
from: user-myx
date: 2026-10-02 10:00 +0200
status: closed
---

# The rig's closed epic

## Goal

A closed goal.
RIGCLOSED

rigOwnerVaultPut epic-blueprint-20261005T1000Z-rig-unmarked.md <<'RIGUNMARKED' || rigRefuse "the unmarked epic could not be written"
---
type: epic-blueprint
document-contract: vault-item.epic-blueprint
from: user-myx
date: 2026-10-05 10:00 +0200
---

# The rig's unmarked epic

## Goal

No status stands here.
RIGUNMARKED

rigOwnerVaultPut planning-20261003T1000Z-rig-plan.md <<'RIGPLAN' || rigRefuse "the live plan could not be written"
---
type: planning
document-contract: vault-item.planning
from: magic-coordinator
date: 2026-10-03 10:00 +0200
status: preparing
---

# Rig plan

## Questions

- Q1. First open question? Interview.

## Done

- Q2: an earlier answer.
RIGPLAN

rigOwnerVaultPut planning-20261004T1000Z-rig-plan-closed.md <<'RIGPLANCLOSED' || rigRefuse "the closed plan could not be written"
---
type: planning
document-contract: vault-item.planning
from: magic-coordinator
date: 2026-10-04 10:00 +0200
status: closed
---

# Rig closed plan

## Questions

- Q1. A closed question? Interview.
RIGPLANCLOSED

rigIds(){ ## tag -- the ids the driver printed on its `<tag>=` line in this drive
	LC_ALL=C sed -n "s/^$1=//p" "$rigTmp/screen-where.out" | head -1
}
rigSorted(){ ## words -- the words one to a line, sorted, one line
	printf '%s\n' "$1" | LC_ALL=C tr ' ' '\n' | LC_ALL=C sort | LC_ALL=C grep -v '^$' | paste -s -d ' ' -
}

rigLiveWhere where
{
	printf 'turn\nturn\nturn\n'
	printf 'root magic-team\nturn\nget ROOT\n'
	printf 'at @planning\nwait planning-blueprint 120\nwait planning-plans 120\nwait epics 120\nturn\nget LIST\nrowids ids\nshow show\n'
	printf 'select epics\nkeys ENTER\nwait epics 120\nwait planning-blueprint 120\nwait planning-plans 120\nturn\nget EPICS\nrowids eids\nshow eshow\n'
} | rigLiveDrive

rigAssert "Planning and Progress stands at the Magic Team block and is the root" \
	"$( rigLiveVal LIST path where )" "magic-team/planning"
rigAssert "the root is labelled Planning and Progress" "$( rigLiveVal LIST title where )" "Planning and Progress [wrap]"
rigAssert "the root lists the live epic and the live plan, plus its Epics and sprints, Planning documents, Current goals, Backlogs, Proposals, Sketches and Archive folders" \
	"$( rigSorted "$( rigIds ids )" )" "$( rigSorted ".. epics plans goals backlogs proposals sketches archive epic-blueprint-20261001T0000Z-rig-live.md planning-20261003T1000Z-rig-plan.md" )"
rigAssert "the root excludes the closed epic, the unmarked epic and the closed plan" \
	"$( rigIds ids | LC_ALL=C grep -c -F -e 'rig-closed.md' -e 'rig-unmarked.md' -e 'rig-plan-closed.md' || : )" "0"
rigAssert "the root reads the typed list with its titles for each planning type" \
	"$( rigLiveCalls '^--vault-item-list epic-blueprint --with-title$' where ) $( rigLiveCalls '^--vault-item-list planning --with-title$' where )" "1 1"
rigAssert "the root names the live epic by its title, never by the name of its file" "$( rigLiveHolds where "The rig's live epic" ) $( LC_ALL=C grep -c '^show|.*rig-live' "$rigTmp/screen-where.out" )" "yes 0"
rigAssert "the root also reads the old epic list" "$( rigLiveCalls '^--epic-list$' where )" "1"
rigAssert "the root shows the live epic's main point" "$( rigLiveHolds where 'Rig live feature (2 open)' )" "yes"

rigAssert "the Epics and sprints subsection is entered under the page" \
	"$( rigLiveVal EPICS path where )" "magic-team/planning/epics"
rigAssert "it lists every epic blueprint and planning document that is not closed" \
	"$( rigSorted "$( rigIds eids )" )" "$( rigSorted ".. epic-blueprint-20261001T0000Z-rig-live.md epic-blueprint-20261005T1000Z-rig-unmarked.md planning-20261003T1000Z-rig-plan.md" )"
rigAssert "it leaves out the closed documents" \
	"$( rigIds eids | LC_ALL=C grep -c -F -e 'rig-closed.md' -e 'rig-plan-closed.md' || : )" "0"
rigAssert "no read failed and no failure box opened" "$( rigLiveVal EPICS failed where ) $( rigLiveVal EPICS dialogTitle where )" " "

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PLANNING PROGRESS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PLANNING_PROGRESS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
