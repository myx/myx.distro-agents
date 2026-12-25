#!/usr/bin/env bash
## Behavioural check on the board census at the root of the Planning and Progress page.
## Held: the root shows one board census by state below its document table; the nine state words are its rows, with
## a state whose folder is absent read as 0; its unit is the board item, a Markdown file directly in the state folder
## whose name does not begin with a dot; the board read is taken for it; and the Team Data board folder still renders.
## Offline: a rig workspace and team-data store of this check's own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenPlanningProgressCensusLiveCheck )" || exit 1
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

rigOwnerVaultPut epic-blueprint-20261201T1000Z-rig-census.md <<'RIGCENSUS' || rigRefuse "the live epic could not be written"
---
type: epic-blueprint
document-contract: vault-item.epic-blueprint
from: user-myx
date: 2026-12-01 10:00 +0200
status: running
---

# The rig census epic

## S1 - Rig census feature

1. First open item.
2. Second open item.

## Done

- S1.1: the closed item.
RIGCENSUS

rigOwnerBoardWrite running task-20261201T1100Z-rig-one.md -- '---\ntype: task\n---\n\n# Rig board one\n' || rigRefuse "a running board item could not be written"
rigOwnerBoardWrite running task-20261201T1101Z-rig-two.md -- '---\ntype: task\n---\n\n# Rig board two\n' || rigRefuse "a running board item could not be written"
rigOwnerBoardWrite running epic-rig-no-suffix -- 'not a board item, with no Markdown suffix\n' || rigRefuse "the non-Markdown file could not be written"
printf 'a dot Markdown file is not a board item\n' > "$rigStore/board/running/.rig-hidden.md" || rigRefuse "the dot file could not be written"
rigOwnerBoardWrite review task-20261201T1102Z-rig-three.md -- '---\ntype: task\n---\n\n# Rig board three\n' || rigRefuse "the review board item could not be written"
rigOwnerBoardWrite odd-state task-20261201T1103Z-rig-odd.md -- '---\ntype: task\n---\n\n# Rig board outside the state words\n' || rigRefuse "the odd-state board item could not be written"

rigViewText(){ ## tag, drive -- the lines inside the left window frame, its borders left out
	LC_ALL=C sed -n "s/^$1|│//p" "$rigTmp/screen-$( rigLiveTag "$2" ).out" | LC_ALL=C sed -e 's/│.*$//' -e 's/[[:space:]]*$//'
}
rigCensusNames(){ ## drive -- the state words of the board census, in their printed order
	rigViewText CENSUS "$1" | LC_ALL=C awk '
		/^Board items by state[[:space:]]*$/ { censusSeen = 1 ; next ; }
		censusSeen && $2 ~ /^[0-9]+$/ { printf "%s%s", sepText, $1 ; sepText = " " ; }
		END { print "" ; }'
}
rigCensusMeasures(){ ## drive -- every census row as state=count, in their printed order
	rigViewText CENSUS "$1" | LC_ALL=C awk '
		/^Board items by state[[:space:]]*$/ { censusSeen = 1 ; next ; }
		censusSeen && $2 ~ /^[0-9]+$/ { printf "%s%s=%s", sepText, $1, $2 ; sepText = " " ; }
		END { print "" ; }'
}
rigPaneLineCount(){ ## tag, drive, text -- how many lines of the left window hold the text
	rigViewText "$1" "$2" | LC_ALL=C grep -c -F -x -- "$3" || :
}

rigLiveWhere census
{
	printf 'turn\nwait list 10\nroot magic-team\nturn\nget ROOT\n'
	printf 'at @planning\nwait planning-blueprint 120\nwait planning-plans 120\nwait epics 120\nwait also 120\nturn\nget CENSUS\nshow CENSUS\n'
	printf 'select epics\nkeys ENTER\nwait epics 120\nwait planning-blueprint 120\nwait planning-plans 120\nturn\nget EPICS\nshow EPICS\n'
} | rigLiveDrive

rigAssert "the census is shown at the Planning and Progress page root" \
	"$( rigLiveVal CENSUS path census )" "magic-team/planning"
rigAssert "the root carries one board-items-by-state census" \
	"$( rigPaneLineCount CENSUS census 'Board items by state' )" "1"
rigAssert "the census's rows are the nine board state words, in their order" \
	"$( rigCensusNames census )" "running review blocked pending backlog parked retained processed archived"
rigAssert "the census counts board items: two Markdown files in running, one in review, and 0 where the state has no folder" \
	"$( rigCensusMeasures census )" "running=2 review=1 blocked=0 pending=0 backlog=0 parked=0 retained=0 processed=0 archived=0"
rigAssert "the census read is taken through the board store read" \
	"$([ "$( rigLiveCalls '^--manager-team-data-read board$' census )" -gt 0 ] && echo yes || echo no)" "yes"
rigAssert "the document row keeps its own done measure" \
	"$( rigViewText CENSUS census | LC_ALL=C grep -c -F '1/3' || : )" "1"
rigAssert "the census is not drawn in the Epics and sprints subsection" \
	"$( rigPaneLineCount EPICS census 'Board items by state' ) $( rigLiveCalls '^--manager-team-data-read board$' census )" "0 1"
rigAssert "the census read did not fail and no failure box opened" \
	"$( rigLiveVal CENSUS failed census ) $( rigLiveVal CENSUS dialogTitle census )" " "

rigLiveWhere teamdata
{
	printf 'turn\nwait list 10\nroot magic-team\nturn\n'
	printf 'at @teamdata\nturn\nwait list 10\nkeys DOWN DOWN\nwait focus 10\nget BOARD\nshow BOARD\n'
} | rigLiveDrive

rigAssert "the Team Data root's own board folder still renders its table" \
	"$( rigLiveVal BOARD path teamdata ) $( rigLiveVal BOARD selectedLabel teamdata ) $( rigViewText BOARD teamdata | LC_ALL=C grep -c -E '^ *FOLDER +ITEMS *$' || : )" \
	"magic-team/teamdata Board 1"
rigAssert "the board folder still counts the two running board items from its one read" \
	"$( rigViewText BOARD teamdata | LC_ALL=C awk '$1 == "running" && $2 == "2" { print "yes" ; exit ; }' )" "yes"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PLANNING PROGRESS CENSUS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PLANNING_PROGRESS_CENSUS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
