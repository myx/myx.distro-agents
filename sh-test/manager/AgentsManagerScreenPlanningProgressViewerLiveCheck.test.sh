#!/usr/bin/env bash
## Behavioural check on the Planning and Progress viewer: a selected planning row opens its own vault document,
## rendered as Markdown, at the page root and in the Epics and sprints subsection.
## Offline: a rig workspace and team-data store of this check's own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenPlanningProgressViewerLiveCheck )" || exit 1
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

rigOwnerVaultPut epic-blueprint-20261202T1000Z-rig-view.md <<'RIGVIEW' || rigRefuse "the viewable epic could not be written"
---
type: epic-blueprint
document-contract: vault-item.epic-blueprint
from: user-myx
date: 2026-12-02 10:00 +0200
status: running
---

# Rig view epic

## S1 - Rig view feature

1. First open item.

## Done

- S1.1: the closed item.
RIGVIEW

rigOwnerVaultPut planning-20261202T1100Z-rig-view.md <<'RIGVIEWPLAN' || rigRefuse "the viewable planning document could not be written"
---
type: planning
document-contract: vault-item.planning
from: magic-coordinator
date: 2026-12-02 11:00 +0200
status: preparing
---

# Rig view plan

## Questions

- Q1. An open question? Interview.

## Done

- Q2: an earlier answer.
RIGVIEWPLAN

rigLiveWhere viewer
{
	printf 'turn\nwait list 10\nroot magic-team\nturn\nget ROOT\n'
	printf 'at @planning\nwait planning-blueprint 120\nwait planning-plans 120\nwait epics 120\nwait also 120\nturn\n'
	printf 'select epic-blueprint-20261202T1000Z-rig-view.md\nwait view 20\nget ROOTVIEW\nshow ROOTVIEW\n'
	printf 'select epics\nkeys ENTER\nwait epics 120\nwait planning-blueprint 120\nwait planning-plans 120\nturn\n'
	printf 'select planning-20261202T1100Z-rig-view.md\nwait view 20\nget EPICVIEW\nshow EPICVIEW\n'
} | rigLiveDrive

rigAssert "a selected root row is its own document: the epic's text is shown" \
	"$( rigLiveHolds viewer 'Rig view epic' )" "yes"
rigAssert "the root row reads that document whole through --get-vault-item" \
	"$( rigLiveCalls '^--get-vault-item epic-blueprint-20261202T1000Z-rig-view\.md$' viewer )" "1"
rigAssert "the root document is rendered as Markdown: its heading text, not its source" \
	"$( rigLiveHolds viewer 'Rig view epic' ) $( rigLiveHolds viewer '## Rig view epic' ) $( rigLiveHolds viewer '[markdown]' )" "yes no yes"
rigAssert "a selected Epics and sprints row is its own document: the plan's text is shown" \
	"$( rigLiveHolds viewer 'Rig view plan' )" "yes"
rigAssert "the Epics and sprints row reads that document whole through --get-vault-item" \
	"$( rigLiveCalls '^--get-vault-item planning-20261202T1100Z-rig-view\.md$' viewer )" "1"
rigAssert "that document is rendered as Markdown: its heading text, not its source" \
	"$( rigLiveHolds viewer 'Rig view plan' ) $( rigLiveHolds viewer '## Rig view plan' ) $( rigLiveHolds viewer '[markdown]' )" "yes no yes"
rigAssert "no read failed" "$( rigLiveVal ROOTVIEW failed viewer ) $( rigLiveVal EPICVIEW failed viewer )" " "

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PLANNING PROGRESS VIEWER LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PLANNING_PROGRESS_VIEWER_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
