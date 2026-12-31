#!/usr/bin/env bash
## Behavioural check on `--vault-item-list` (sh-lib/vault/AgentsTools.OpVaultItemList.exec.include). Held:
##   1. A registered type word lists one row per vault document of that type: name, type, status, done, total,
##      point count, then the main points.
##   2. An epic counts its `## Done` lines against open numbered items, and one point per feature carrying items.
##   3. A planning document counts its `## Done` lines against the `Q<n>` questions not in `## Done`.
##   4. A tracking document lists the numbered steps of `## Next` alone, with no done measure.
##   5. A word no contract registers is refused with all six registered words named.
## Offline: a temp team-data store, every call through the real dispatcher in this rig.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigItems="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigItems" ] || rigRefuse "the items tool is not at the origin: $rigItems"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsVaultListByTypeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data" rigVault="$rigData/vault" rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigSkills="$rigTmp/skills"
mkdir -p "$rigVault" "$rigWs/.local" "$rigHome" "$rigSkills" || rigRefuse "could not create the rig's folders"

cat > "$rigVault/epic-blueprint-20261102T0000Z-rig.md" <<'RIGEPIC'
---
document-contract: vault-item.epic-blueprint
type: epic-blueprint
from: magic-coordinator
date: 2026-11-02 00:00 +0000
status: running
---

# The rig epic

## Decisions

- One rule stands.

## S1 - First feature

1. First outcome.
2. Second outcome.
   - A note under the second.
3. Third outcome.

### Stage

4. Fourth outcome.

## S2 - Second feature

1. One more outcome.

## S3 - Empty feature

No item here.

## Done

- S1.1: the first outcome holds.
- S2.1: the second outcome holds.
RIGEPIC

cat > "$rigVault/epic-blueprint-20261103T0000Z-rig-empty.md" <<'RIGEMPTY'
---
document-contract: vault-item.epic-blueprint
type: epic-blueprint
from: magic-coordinator
date: 2026-11-03 00:00 +0000
status: preparing
---

# The empty rig epic

## Done
RIGEMPTY

cat > "$rigVault/planning-20261103T0000Z-rig-plan.md" <<'RIGPLAN'
---
document-contract: vault-item.planning
type: planning
from: magic-coordinator
date: 2026-11-03 00:00 +0000
status: preparing
---

# The rig planning

## Questions

- Q1. First open question? Interview.
- Q2 is settled: this one is answered. Evidence.
- Q3. Second open question? Assessment.

## Done

- Q2: this one is answered. Repositories: none.
- Q9: an older answer. Repositories: none.
RIGPLAN

cat > "$rigVault/tracking-20261104T0000Z-rig-track.md" <<'RIGTRACK'
---
type: tracking
from: magic-coordinator
date: 2026-11-04 00:00 +0000
status: running
---

# The rig tracking

## Next

1. First step.
2. Second step.

## Next step

1. This is prose, not a step.
RIGTRACK

cat > "$rigVault/adr-20261105T0000Z-rig.md" <<'RIGADR'
---
type: adr
from: magic-coordinator
date: 2026-11-05 00:00 +0000
status: accepted
---

# The rig ADR
RIGADR

cat > "$rigVault/investigation-20261105T0000Z-rig.md" <<'RIGINVESTIGATION'
---
type: investigation
from: magic-coordinator
date: 2026-11-05 00:00 +0000
status: final
---

# The rig investigation
RIGINVESTIGATION

cat > "$rigVault/verbatim-record-20261105T0000Z-rig.md" <<'RIGVERBATIM'
---
type: verbatim-record
from: magic-coordinator
date: 2026-11-05 00:00 +0000
---

# The rig verbatim record
RIGVERBATIM

rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigRun(){ ## the operation and its words -- rigOut, rigRc and rigErr
	rigRc=0
	env -i MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin" USER=rig LOGNAME=rig \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash "$rigItems" "$@" > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
	rigOut="$( < "$rigTmp/out" )"
	rigErr="$( < "$rigTmp/err" )"
}

echo "-- 1. the epic rows, with done, total and the features carrying open items --"
rigRun --vault-item-list epic-blueprint --team-member magic-developer
rigAssert "the epic list ends 0" "$rigRc" 0
rigAssert "one row per epic of this type" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c . )" 2
rigAssert "the first epic row is exact" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -F 'epic-blueprint-20261102T0000Z-rig.md	' )" \
	"$( printf 'epic-blueprint-20261102T0000Z-rig.md\tepic-blueprint\trunning\t2\t7\t2\tS1 - First feature (4 open)\tS2 - Second feature (1 open)' )"
rigAssert "the empty epic reads 0 0 and no point" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -F 'epic-blueprint-20261103T0000Z-rig-empty.md	' )" \
	"$( printf 'epic-blueprint-20261103T0000Z-rig-empty.md\tepic-blueprint\tpreparing\t0\t0\t0' )"
rigAssert "no field beyond name, type, status, done, total and count is empty" \
	"$( printf '%s\n' "$rigOut" | awk -F'\t' 'NF < 6 { shortCount++ ; } $2 == "epic-blueprint" && NF == 6 + $6 { goodCount++ ; } END { printf "%d:%d", goodCount + 0, shortCount + 0 ; }' )" "2:0"

echo "-- 2. the planning row counts its questions and keeps its open ones as points --"
rigRun --vault-item-list planning --team-member magic-developer
rigAssert "the planning list ends 0" "$rigRc" 0
rigAssert "the planning row is exact" "$rigOut" \
	"$( printf 'planning-20261103T0000Z-rig-plan.md\tplanning\tpreparing\t2\t4\t2\tQ1. First open question? Interview.\tQ3. Second open question? Assessment.' )"

rigRun --vault-item-list planning --with-title --team-member magic-developer
rigAssert "with its title asked for, the row ends with the first heading of the document" "$rigOut" \
	"$( printf 'planning-20261103T0000Z-rig-plan.md\tplanning\tpreparing\t2\t4\t2\tQ1. First open question? Interview.\tQ3. Second open question? Assessment.\tThe rig planning' )"
rigRun --vault-item-list planning --with-titles --team-member magic-developer
rigAssert "another word after the type is refused" "$rigRc $rigOut" "1 "

echo "-- 3. the tracking row lists the numbered steps of Next, and has no done measure --"
rigRun --vault-item-list tracking --team-member magic-developer
rigAssert "the tracking list ends 0" "$rigRc" 0
rigAssert "the tracking row is exact" "$rigOut" \
	"$( printf 'tracking-20261104T0000Z-rig-track.md\ttracking\trunning\t-\t-\t2\tFirst step.\tSecond step.' )"

echo "-- 4. every registered word is taken, and each list holds only its own type --"
for rigWord in adr epic-blueprint investigation planning tracking verbatim-record ; do
	rigRun --vault-item-list "$rigWord" --team-member magic-developer
	rigAssert "the registered word $rigWord is accepted" "$rigRc" 0
done
rigRun --vault-item-list adr --team-member magic-developer
rigAssert "an unmeasured type has no points and no done measure" "$rigOut" \
	"$( printf 'adr-20261105T0000Z-rig.md\tadr\taccepted\t-\t-\t0' )"
rigRun --vault-item-list investigation --team-member magic-developer
rigAssert "the investigation type is listed as itself" "$( printf '%s\n' "$rigOut" | LC_ALL=C cut -f2 )" "investigation"
rigRun --vault-item-list verbatim-record --team-member magic-developer
rigAssert "a type with no status reads unknown" "$( printf '%s\n' "$rigOut" | LC_ALL=C cut -f3 )" "unknown"

echo "-- 5. a word no contract registers is refused, and the refusal names all six --"
rigRun --vault-item-list product-card --team-member magic-developer
rigAssert "the unknown word exits 1" "$rigRc" 1
rigAssert "it prints no row" "$rigOut" ""
rigAssert "the refusal names every registered word" \
	"$( for rigWord in adr epic-blueprint investigation planning tracking verbatim-record ; do printf '%s ' "$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c -F -- "$rigWord" )" ; done )" "1 1 1 1 1 1 "
rigRun --vault-item-list decision-record --team-member magic-developer
rigAssert "a kind suffix that is no type word is refused" "$rigRc" 1
rigRun --vault-item-list --team-member magic-developer
rigAssert "a missing type word is refused" "$rigRc" 1

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ VAULT LIST BY TYPE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'VAULT_LIST_BY_TYPE: OK (%d assertions, offline, rig team-data store)\n' "$rigPass"
