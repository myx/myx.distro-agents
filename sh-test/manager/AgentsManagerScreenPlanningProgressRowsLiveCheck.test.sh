#!/usr/bin/env bash
## Behavioural check on the first Planning and Progress kind subsection: Planning documents lists only planning-type
## vault documents that are not closed, under its own row beside Epics and sprints.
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

rigLiveWhere rows
{
	printf 'turn\nwait list 10\nroot magic-team\nturn\n'
	printf 'at @planning\nwait planning-blueprint 120\nwait planning-plans 120\nwait epics 120\nwait also 120\nturn\nrowids rootids\n'
	printf 'at @planning plans\nwait planning-plans 120\nturn\nrowids planids\nget PLANS\nshow PLANS\n'
	printf 'select planning-20261203T0900Z-rig-plan-live.md\nwait view 20\nget PLANVIEW\nshow PLANVIEW\n'
} | rigLiveDrive

rigIds(){ ## tag -- the ids the driver printed on its `<tag>=` line
	LC_ALL=C sed -n "s/^$1=//p" "$rigTmp/screen-rows.out" | sed -n 1p
}
rigSorted(){ ## words -- the words one to a line, sorted, one line
	printf '%s\n' "$1" | LC_ALL=C tr ' ' '\n' | LC_ALL=C sort | LC_ALL=C awk '{ if ( $0 != "" ) { printf "%s%s", sep, $0 ; sep = " " } }'
}

rigAssert "Planning documents stands beside Epics and sprints under Planning and Progress" \
	"$( rigSorted "$( rigIds rootids )" )" "$( rigSorted ".. epics plans epic-blueprint-20261203T1000Z-rig-other.md planning-20261203T0900Z-rig-plan-live.md" )"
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

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PLANNING PROGRESS ROWS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PLANNING_PROGRESS_ROWS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
