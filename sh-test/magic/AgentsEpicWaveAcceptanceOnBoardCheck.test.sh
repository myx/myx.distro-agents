#!/usr/bin/env bash
## Behavioural check on S6.2 of the refactorings epic: THE BOARD IS THE RECORD OF EACH ACCEPTED FEATURE, and the epic carries no status line.
## The wave routine moves a feature to the epic's `## Done` only after its accepted apply; the acceptance itself is the `accept` verdict
## of magic-team.handback-review.routine.md, run with `--accept-review` on the item reviewed. Read over the package's own routines, and run once. Held:
##   1. control: the wave routine's `# Steps` region is read, and its set-status step is found after the step before it
##   2. the review routine's accept verdict names a `--claim-checked` for each claim, and the tooling takes the reviewed item by its file name
##   3. the wave's set-status step moves an item to the epic's `## Done` only after an accepted apply
##   4. the review routine runs the operation of the chosen verdict, which is the board's record of acceptance
##   5. the wave's local rules bar editing the epic by hand, and its set-status step keeps no status line on an open item
##   6. the review routine's tooling list names `--accept-review`, beside its owner `DistroAgentsItems`
##   7. control: copies with each of those lines removed find none of them, so no assertion above is always red
## Offline: the routine files and copies of them under this rig.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigRoutine="$rigOrigin/myx/myx.distro-agents/skillset/magic-team/magic-team/magic-team.epic-wave.routine.md"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigRoutine" ] || rigRefuse "the wave routine is not at the origin this workspace resolves: $rigRoutine"
rigReview="$rigOrigin/myx/myx.distro-agents/skillset/magic-team/magic-team/magic-team.handback-review.routine.md"
[ -f "$rigReview" ] || rigRefuse "the handback review routine is not at the origin this workspace resolves: $rigReview"
rigTmp="$( mkdir -p "${MMDAPP:?⛔ ERROR: MMDAPP is not set}/.local/temp" && mktemp -d "$MMDAPP/.local/temp/AgentsEpicWaveAcceptanceOnBoardCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The number of the step that carries a named step, in the `# Steps` region, or `none`.
rigStepNumber(){ ## routine file, step name
	LC_ALL=C awk -v wantName="$2" -f "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/AgentsRoutineStepNumber.awk" "$1"
}
## The lines of one numbered step region: the step's own line and its tabled sub-lines.
rigStepLines(){ ## routine file, step number
	LC_ALL=C awk -v wantStep="$2" -f "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/AgentsRoutineStepLines.awk" "$1"
}
## The lines of a named `# ` or `## ` section, its heading left out.
rigSectionLines(){ ## routine file, heading text
	awk -v wantHeading="$2" -f "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/AgentsRoutineSectionLines.awk" "$1"
}
## How many of a region's lines name a word.
rigCountIn(){ ## region lines, word
	printf '%s\n' "$1" | grep -c -F -- "$2"
}

echo "-- 1. control: the set-status step is found, after the step before it --"
rigSetStatus="$( rigStepNumber "$rigRoutine" set-status )"
rigRuleGaps="$( rigStepNumber "$rigRoutine" rule-gaps )"
rigAssert "the routine names its rule-gaps step" "$rigRuleGaps" 4
rigAssert "and its set-status step, after it" "$rigSetStatus" 6
rigSetLines="$( rigStepLines "$rigRoutine" "$rigSetStatus" )"
rigAssert "control: the set-status step carries lines of its own" \
	"$( printf '%s\n' "$rigSetLines" | grep -c -F -- '**set-status**' )" 1

echo "-- 2. the review routine's accept verdict, and the operation that records it --"
rigChooseStep="$( rigStepNumber "$rigReview" review-choose )"
rigAssert "the review routine names its review-choose step" "$rigChooseStep" 6
rigChooseLines="$( rigStepLines "$rigReview" "$rigChooseStep" )"
rigAssert "the accept verdict names --claim-checked once for each claim" \
	"$( rigCountIn "$rigChooseLines" 'Name `--claim-checked` once for each claim' )" 1
rigToolLines="$( rigSectionLines "$rigReview" "## Tooling operations" )"
rigAssert "and the tooling takes the reviewed item by its file name" \
	"$( rigCountIn "$rigToolLines" '--accept-review <item-filename>' )" 1
echo "-- 3. and the wave moves an item to ## Done only after an accepted apply --"
rigAcceptAt="$( printf '%s\n' "$rigSetLines" | awk -v wantWord='After each accepted apply' '{ atIndex = index( $0, wantWord ) ; if ( atIndex > 0 ) { print atIndex ; exit ; } ; }' )"
rigDoneAt="$( printf '%s\n' "$rigSetLines" | awk -v wantWord='--epic-update' '{ atIndex = index( $0, wantWord ) ; if ( atIndex > 0 ) { print atIndex ; exit ; } ; }' )"
rigAcceptFirst=no
[ -n "$rigAcceptAt" ] && [ -n "$rigDoneAt" ] && [ "$rigAcceptAt" -lt "$rigDoneAt" ] && rigAcceptFirst=yes
rigAssert "the accepted apply comes before the Done move" "$rigAcceptFirst" yes

echo "-- 4. and the chosen verdict is run as an operation, which is the board's record of acceptance --"
rigApplyStep="$( rigStepNumber "$rigReview" review-apply )"
rigAssert "the review routine names its review-apply step, after review-choose" "$rigApplyStep" 7
rigAssert "the step runs the operation of each chosen verdict" \
	"$( rigCountIn "$( rigStepLines "$rigReview" "$rigApplyStep" )" 'Run the operation of each chosen verdict' )" 1

echo "-- 5. the wave's local rules bar editing the epic by hand, and an open item keeps no status line --"
rigRuleLines="$( rigSectionLines "$rigRoutine" "# Routine's local rules" )"
rigAssert "the local rules are read" \
	"$( rigCountIn "$rigRuleLines" 'Never edit the epic by hand' )" 1
rigAssert "the set-status step keeps on an open item only its open work and owner" \
	"$( rigCountIn "$rigSetLines" 'An open item keeps only its open work and owner' )" 1

echo "-- 6. the tooling lists name the operations and their owners --"
rigWaveToolLines="$( rigSectionLines "$rigRoutine" "## Tooling operations" )"
rigAssert "the wave's tooling list is read" \
	"$( rigCountIn "$rigWaveToolLines" '--epic-update' )" 2
rigAssert "the review's list names --accept-review" \
	"$( printf '%s\n' "$rigToolLines" | grep -c -F -- '--accept-review' )" 1
rigAssert "and the line that names it names its owner" \
	"$( printf '%s\n' "$rigToolLines" | LC_ALL=C grep -F -- '--accept-review' | grep -c -F -- 'DistroAgentsItems' )" 1

echo "-- 7. control: copies with each line removed find none of them --"
LC_ALL=C grep -v -F -- '--accept-review' "$rigReview" > "$rigTmp/no-accept.md"
LC_ALL=C grep -v -F -- 'Name `--claim-checked` once for each claim' "$rigReview" > "$rigTmp/no-claims.md"
LC_ALL=C grep -v -F -- 'An open item keeps only its open work and owner' "$rigRoutine" > "$rigTmp/no-open.md"
LC_ALL=C grep -v -F -- 'Never edit the epic by hand' "$rigRoutine" > "$rigTmp/no-rule.md"
rigAssert "control: the copy without the accept line names no such tooling" \
	"$( rigCountIn "$( rigSectionLines "$rigTmp/no-accept.md" "## Tooling operations" )" '--accept-review' )" 0
rigAssert "control: the copy without the claims line carries no claim-checked in the accept verdict" \
	"$( rigCountIn "$( rigStepLines "$rigTmp/no-claims.md" 6 )" 'Name `--claim-checked` once for each claim' )" 0
rigAssert "control: the copy without the open-item line says nothing of an open item" \
	"$( rigCountIn "$( rigStepLines "$rigTmp/no-open.md" 6 )" 'An open item keeps only its open work and owner' )" 0
rigAssert "control: the copy without the rule bars no hand edit" \
	"$( rigCountIn "$( rigSectionLines "$rigTmp/no-rule.md" "# Routine's local rules" )" 'Never edit the epic by hand' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	printf 'RESULT: FAIL (%s passed, %s failed)\n' "$rigPassCount" "$rigFailCount" ; exit 1
fi
printf 'RESULT: PASS (%s assertions)\n' "$rigPassCount"
