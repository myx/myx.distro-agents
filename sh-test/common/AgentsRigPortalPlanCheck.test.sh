#!/usr/bin/env bash
## AgentsRigPortalPlanCheck -- the epics, plans, proposals, backlogs, sketches and current goals of the team in the Hub, run on a scratch workspace: they are listed with their state and what is open, and one is read.
## The cases are in AgentsRigPortalPlanCheck.py, beside this file. This part makes the workspace and its team data, each document through the vault’s own writer. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalPlanCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/home" "$rigTmp/skills/magic-coordinator" "$rigTmp/data/vault" "$rigTmp/none/vault" || exit 1
printf '%s\n' '---' 'name: magic-coordinator' 'description: rig' '---' '# magic-coordinator' > "$rigTmp/skills/magic-coordinator/SKILL.md" || exit 1
rigDistroWorkspace "$rigTmp/ws" rigrepo || rigRefuse "the rig workspace could not be made"
rigVaultPut(){ ## kind, item name, its text on stdin
	env -i MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" USER=rig LOGNAME=rig MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash "$rigPackage/sh-scripts/DistroAgentsItems.fn.sh" "--upsert-vault-$1" --team-member magic-coordinator "$2" --upsert-from-stdin > "$rigTmp/put.log" 2>&1 || { cat "$rigTmp/put.log" >&2 ; rigRefuse "the vault did not take $2" ; }
}
rigVaultPut epic-blueprint epic-blueprint-20261102T0000Z-rig.md <<'RIGEPIC'
---
document-contract: vault-item.epic-blueprint
type: epic-blueprint
from: magic-coordinator
date: 2026-11-02 00:00 +0000
status: running
---

# The "rig" \ epic

## Decisions

- One rule stands.

## S1 - First feature

1. First outcome.
2. Second outcome.

## Done

- S1.3: the third outcome holds.
RIGEPIC
rigVaultPut epic-blueprint epic-blueprint-20261103T0000Z-rig-old.md <<'RIGOLD'
---
document-contract: vault-item.epic-blueprint
type: epic-blueprint
from: magic-coordinator
date: 2026-11-03 00:00 +0000
status: closed
---

# The old epic

## Done

- S1.1: the first outcome holds.
RIGOLD
rigVaultPut planning planning-20261103T0000Z-rig-plan.md <<'RIGPLAN'
---
document-contract: vault-item.planning
type: planning
from: magic-coordinator
date: 2026-11-03 00:00 +0000
---

# The rig planning

## Goal

- One plan stands.

## Questions

- Q1. First open question? Interview.

## Done

- Q2: this one is answered. Repositories: none.
RIGPLAN
rigVaultPut item note-20261103T0000Z-rig-secret.md <<'RIGNOTE'
---
type: note
from: magic-coordinator
date: 2026-11-03 00:00 +0000
---

# What only the team reads
RIGNOTE
rigVaultPut item proposal-20261104T0000Z-rig-lamps.md <<'RIGPROPOSAL'
---
type: proposal
from: magic-coordinator
date: 2026-11-04 00:00 +0000
status: closed
---

# Proposal: more lamps

One lamp more.
RIGPROPOSAL
rigVaultPut item proposal-20261105T0000Z-rig-yard.md <<'RIGPROPOSAL'
---
type: proposal
from: magic-coordinator
date: 2026-11-05 00:00 +0000
---

# Proposal: a yard
RIGPROPOSAL
rigInboxPut(){ ## item name, its text on stdin
	env -i MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" USER=rig LOGNAME=rig MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash "$rigPackage/sh-scripts/DistroAgentsItems.fn.sh" --upsert-inbox-note --team-member magic-coordinator "$1" > "$rigTmp/put.log" 2>&1 || { cat "$rigTmp/put.log" >&2 ; rigRefuse "the inbox did not take $1" ; }
}
rigInboxPut note-20261106T0000Z-daily-state-and-lock.md <<'RIGGOALS'
---
type: note
from: magic-coordinator
date: 2026-11-06 00:00 +0000
---

# The goals of the day

- Light the hall.
RIGGOALS
rigInboxPut note-20261106T0000Z-other-state-and-lock.md <<'RIGOTHER'
---
type: note
from: magic-coordinator
date: 2026-11-06 00:00 +0000
---

# The state of another round
RIGOTHER
## the backlogs and sketches are source files, with no writer of their own
mkdir -p "$rigTmp/ws/source/myx/todo-sketchpad/magic-team-scratchpad/backlog" || exit 1
printf '%s\n' '# Backlog of the lamps' '' '- A lamp for the attic.' > "$rigTmp/ws/source/myx/todo-sketchpad/magic-team-scratchpad/backlog/rig-lamps.backlog.md" || exit 1
printf '%s\n' '# Sketch of the hall' > "$rigTmp/ws/source/myx/todo-sketchpad/magic-team-scratchpad/backlog/20261101-hall.sketch.md" || exit 1
printf '%s\n' '# A spec of the team' > "$rigTmp/ws/source/myx/todo-sketchpad/magic-team-scratchpad/backlog/team.spec.md" || exit 1
cd "$rigTmp/ws" || exit 1
env -i HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalPlanCheck.py" "$rigPackage" "$rigTmp/none"
