#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the kept list of the active items (sh-lib/board/AgentsTools.BoardActiveItemsRowsInto.decl.include): the two
## board sections of the work-duty scan, the documents due a round (AgentsToolsBoardRecheckDueSection) and the review items
## of a routine (AgentsToolsReviewFlowReviewItemsForRoutine), read the list and no item while the board stands.
##   1. Two scans with no write between them: the first reads every active item, the second reads none, and both answer alike.
##   2. A write through the board's owner between two scans is in the second's answer: the due line and the review line.
##   3. A write in the second the list was kept in is never served from that list.
##   4. The two rename sweeps, which rewrite every item that cites the renamed one, write it aside and rename it: the next
##      scan reads the rewritten citation, though the renamed item stands in no active state.
## The instrument: awk, sed, grep, cat, head and tail first on the scan's PATH, each logging every board item it is given.
## Offline: a temp workspace, a data root, a HOME and a skillset of this check's own, no git.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigScanLib="$( grep -l '^AgentsToolsBoardRecheckDueSection()' "$rigOrigin"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigScanLib" ] || rigRefuse "no include of the package defines AgentsToolsBoardRecheckDueSection"
rigReviewLib="$( grep -l '^AgentsToolsReviewFlowReviewItemsForRoutine()' "$rigOrigin"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigReviewLib" ] || rigRefuse "no include of the package defines AgentsToolsReviewFlowReviewItemsForRoutine"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBoardActiveKeptCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigSkills="$rigTmp/skills" rigHome="$rigTmp/home"
mkdir -p "$rigTmp/shim" "$rigHome" "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigData" || rigRefuse "could not create the rig"
for rigMember in magic-coordinator keeper-rig ; do
	mkdir -p "$rigSkills/$rigMember"
	printf 'rig\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
	printf 'rig\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
done
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerBoardReady || rigRefuse "the board's owner could not make the board ready"
rigKept="$rigWs/.local/agents/board/active-items.kept"

## The instrument: each tool a reader opens a file with, logging every board item among its arguments, then the real tool.
for rigTool in awk sed grep cat head tail ; do
	rigReal="$( PATH=/usr/bin:/bin command -v "$rigTool" )" || rigRefuse "no $rigTool on /usr/bin:/bin"
	printf '#!/bin/bash\nfor rigArg in "$@" ; do case "$rigArg" in "$RIG_BOARD"/*/*.md) printf "%%s\\n" "$rigArg" >> "$RIG_READS" ;; esac ; done\nexec %q "$@"\n' "$rigReal" > "$rigTmp/shim/$rigTool"
	chmod +x "$rigTmp/shim/$rigTool"
done

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One board item of this rig, through the board's owner: <state> <name> <frontmatter lines...>.
rigItem(){ ## state, name, frontmatter lines...
	local itemState="$1" itemName="$2" ; shift 2
	{ printf -- '---\ntype: task\nowner: keeper-rig\n' ; printf '%s\n' "$@" ; printf -- '---\n\nrig item\n' ; } | rigOwnerBoardPut "$itemState" "$itemName" \
		|| rigRefuse "the board's owner could not write $itemState/$itemName"
}
## One operation of the tooling in the rig's own environment, through the owner's call: <what failed> <operation words...>.
rigTool(){ ## what failed, operation words...
	local toolWhat="$1" toolCall='bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"' toolWord
	shift
	for toolWord in "$@" ; do toolCall="$toolCall $( printf '%q' "$toolWord" )" ; done
	rigOwnerWrap "$toolCall" "$toolWhat"
}
## One date-time, shaped as the tooling's own stamp writes it, `n` seconds from now.
rigStamp(){ ## seconds from now (may be negative)
	date -u -r "$(( $( date +%s ) + $1 ))" +"%Y-%m-%d %H:%M +0000" 2> /dev/null \
		|| date -u -d "@$(( $( date +%s ) + $1 ))" +"%Y-%m-%d %H:%M +0000"
}
## Waits for the clock to pass into the next second, so the writes before it are of an earlier second than what follows.
rigNextSecond(){
	local nextStart
	nextStart="$( date +%s )"
	while [ "$( date +%s )" = "$nextStart" ] ; do sleep 0.2 ; done
}
## One scan of the two sections, in the tooling's shell, with the instrument first on PATH: <output file>.
rigScan(){ ## output file
	: > "$rigTmp/reads"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/shim:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigSkills" \
		RIG_BOARD="$rigData/board" RIG_READS="$rigTmp/reads" RIG_SCAN_LIB="$rigScanLib" RIG_REVIEW_LIB="$rigReviewLib" \
		bash -c '
			. "$RIG_SCAN_LIB" || exit 90
			. "$RIG_REVIEW_LIB" || exit 90
			AgentsToolsBoardRecheckDueSection
			printf "\n%s\n\n" "## review items addressed to advance.routine"
			AgentsToolsReviewFlowReviewItemsForRoutine advance
		' rig > "$1" 2>&1 < /dev/null
	printf '%s' "$?" > "$1.rc"
}
## How many board items the last scan gave a tool, counted once per item.
rigReadItems(){ LC_ALL=C sort -u "$rigTmp/reads" | awk 'END { print NR + 0 ; }' ; }
rigHas(){ ## file, whole line -- yes|no
	grep -q -x -F -- "$2" "$1" && printf yes || printf no
}

rigStampBehind="$( rigStamp -600 )"
rigStampAhead="$( rigStamp 3600 )"
rigItem running task-20261201T0100Z-rig-due.md "recheck-date: $rigStampBehind"
rigItem running task-20261201T0101Z-rig-ahead.md "recheck-date: $rigStampAhead"
rigItem pending task-20261201T0102Z-rig-plain.md
rigItem review task-20261201T0103Z-rig-routine.md "review-by: magic-coordinator.advance.routine"
rigItem review task-20261201T0104Z-rig-human.md "review-by: human-owner"
rigItem backlog task-20261201T0105Z-rig-backlog.md
rigActiveItems="$( find "$rigData/board" -mindepth 2 -maxdepth 2 -name '*.md' | awk '$0 !~ /\/backlog\// { activeCount++ ; } END { print activeCount + 0 ; }' )"
rigDueLine="- running/task-20261201T0100Z-rig-due.md recheck-date $rigStampBehind last-round-at -"
rigAheadLine="- running/task-20261201T0101Z-rig-ahead.md recheck-date $rigStampBehind last-round-at -"
rigRoutineLine="- task-20261201T0103Z-rig-routine [review-by: magic-coordinator.advance.routine]"
rigHumanLine="- task-20261201T0104Z-rig-human [review-by: magic-coordinator.advance.routine]"

echo "-- 1. two scans with no write between them: the second reads no item --"
rigNextSecond
rigScan "$rigTmp/scan1"
rigAssert "control: the first scan ran" "$( cat "$rigTmp/scan1.rc" )" 0
rigAssert "control: it answered, the due item and the routine's review item listed" \
	"$( rigHas "$rigTmp/scan1" "$rigDueLine" ):$( rigHas "$rigTmp/scan1" "$rigRoutineLine" )" "yes:yes"
rigAssert "control: the first scan read each active item, the instrument sees a read" "$( rigReadItems )" "$rigActiveItems"
rigScan "$rigTmp/scan2"
rigAssert "the second scan, with no write between, reads no item" "$( awk 'END { print NR + 0 ; }' "$rigTmp/reads" )" 0
rigAssert "and it answers exactly as the first" "$( cmp -s "$rigTmp/scan1" "$rigTmp/scan2" && printf same || printf differs )" same
rigAssert "the list is kept beside the store's data, under .local/agents" "$( [ -f "$rigKept" ] && printf kept || printf absent )" kept

echo "-- 2. a write through the owner between two scans is in the next answer --"
rigItem running task-20261201T0101Z-rig-ahead.md "recheck-date: $rigStampBehind"
rigItem review task-20261201T0104Z-rig-human.md "review-by: magic-coordinator.advance.routine"
rigScan "$rigTmp/scan3"
rigAssert "the item whose recheck-date the write moved behind is due now" "$( rigHas "$rigTmp/scan3" "$rigAheadLine" )" yes
rigAssert "the item whose review-by the write gave the routine is listed now" "$( rigHas "$rigTmp/scan3" "$rigHumanLine" )" yes
rigAssert "and the answers it had before stand" "$( rigHas "$rigTmp/scan3" "$rigDueLine" ):$( rigHas "$rigTmp/scan3" "$rigRoutineLine" )" "yes:yes"

echo "-- 3. a write in the second the list was kept in is never served from that list --"
rigNextSecond
rigScan "$rigTmp/scan4"
rigAssert "control: before the write the due item is listed, from a list kept now" \
	"$( rigHas "$rigTmp/scan4" "$rigDueLine" ):$( [ -f "$rigKept" ] && printf kept || printf absent )" "yes:kept"
rigItem running task-20261201T0100Z-rig-due.md "recheck-date: $rigStampAhead"
## The write's folder is given the list's own second, the mtime a write made in that second leaves it.
if [ -f "$rigKept" ] ; then
	touch -r "$rigKept" "$rigData/board/running" || rigRefuse "could not give the running folder the list's own second"
fi
rigScan "$rigTmp/scan5"
rigAssert "the item the write moved ahead is no longer due" "$( rigHas "$rigTmp/scan5" "$rigDueLine" )" no
rigAssert "the scan read the items again to answer it" "$( rigReadItems )" "$rigActiveItems"

echo "-- 4. the rename sweeps write a citing item aside: the next scan reads the rewritten citation --"
## The renamed item stands in backlog, which the list does not guard, so only the citing item's own rewrite in review makes the list stale.
rigItem backlog task-20261201T0120Z-rig-board-old.md
rigItem review task-20261201T0121Z-rig-board-cites.md "review-by: task-20261201T0120Z-rig-board-old.md magic-coordinator.advance.routine"
rigItem backlog task-20261201T0122Z-rig-item-old.md
rigItem review task-20261201T0123Z-rig-item-cites.md "review-by: task-20261201T0122Z-rig-item-old.md magic-coordinator.advance.routine"
rigNextSecond
rigScan "$rigTmp/scan6"
rigAssert "control: both citations are listed as they stand, from a list kept now" \
	"$( rigHas "$rigTmp/scan6" "- task-20261201T0121Z-rig-board-cites [review-by: task-20261201T0120Z-rig-board-old.md magic-coordinator.advance.routine]" ):$( rigHas "$rigTmp/scan6" "- task-20261201T0123Z-rig-item-cites [review-by: task-20261201T0122Z-rig-item-old.md magic-coordinator.advance.routine]" ):$( [ -f "$rigKept" ] && printf kept || printf absent )" "yes:yes:kept"
rigTool "rename the board item" --intern-op-board-rename task-20261201T0120Z-rig-board-old.md task-20261201T0120Z-rig-board-new.md --do-not-track --context rig \
	|| rigRefuse "the board rename did not run"
rigScan "$rigTmp/scan7"
rigAssert "after a board rename the citing item reads the new name" \
	"$( rigHas "$rigTmp/scan7" "- task-20261201T0121Z-rig-board-cites [review-by: task-20261201T0120Z-rig-board-new.md magic-coordinator.advance.routine]" )" yes
rigTool "rename the item" --intern-op-item-rename "$rigData/board/backlog/task-20261201T0122Z-rig-item-old.md" task-20261201T0122Z-rig-item-new.md --context rig \
	|| rigRefuse "the item rename did not run"
rigScan "$rigTmp/scan8"
rigAssert "after an item rename the citing item reads the new name" \
	"$( rigHas "$rigTmp/scan8" "- task-20261201T0123Z-rig-item-cites [review-by: task-20261201T0122Z-rig-item-new.md magic-coordinator.advance.routine]" )" yes

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BOARD ACTIVE KEPT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'BOARD_ACTIVE_KEPT: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
