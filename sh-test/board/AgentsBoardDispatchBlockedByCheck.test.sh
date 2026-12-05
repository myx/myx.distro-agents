#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the start guard's predicate (AgentsToolsBoardBlockedByBlocker, sh-lib/board/AgentsTools.BoardDependencies.include):
## given a board item's name it reads that item's `blocked-by` and prints one row a finding, TAB-separated, `<kind><TAB><name>`:
## `blocker` for a name in an open state, `missing` for a well-formed name in no state folder, `malformed` for an entry that is no bare
## item name. It returns 0 when it printed a blocker or a malformed row, and 1 otherwise. Held against a rig board of its own:
##   1. a blocked-by naming an item in board-blocked prints a blocker row, and returns 0
##   2. a blocked-by naming a well-formed name in no state folder prints a missing row, and returns 1: the start is not refused on it
##   3. an item with no blocked-by prints nothing, and returns 1
##   4. of two names, the second of which holds, each entry has its own row in the list's own order, and the answer is 0
##   5. each of the board's nine states: the six open ones print a blocker row and answer 0, the three concluded ones print nothing and answer 1
##   6. an entry that is no bare item name prints a malformed row, and returns 0
## Red on the tree as it stood: the predicate took the item's text, knew board-blocked alone, and printed one bare name.
## Offline: a board of this check's own, one item a state, and nothing of a real workspace is read.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
blkInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardDependencies.include"
[ -f "$blkInclude" ] || { echo "⛔ ERROR: the dependencies include is not at the origin: $blkInclude" >&2 ; exit 1 ; }
blkTmp="$( mktemp -d "$MMDAPP/.local/temp/AgentsBoardDispatchBlockedByCheck.XXXXXX" )" || exit 1
trap 'rm -rf -- "$blkTmp" 2> /dev/null || :' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$blkTmp" rigOwnerData="$blkTmp"
rigOwnerBoardReady || exit 1
blkPasses=0 blkFails=0
blkAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; blkPasses=$(( blkPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; blkFails=$(( blkFails + 1 )) ; fi
}
blkPut(){ ## state, bare name -- one board item, in that state
	printf -- '---\ntype: task\nowner: magic-test\n---\n\n# %s\n' "$2" | rigOwnerBoardPut "$1" "$2.md" || exit 1
}
blkHold(){ ## holder's bare name, its blocked-by value -- the item the guard is asked about
	printf -- '---\ntype: task\nowner: magic-test\nblocked-by: %s\n---\n\n# %s\n' "$2" "$1" | rigOwnerBoardPut pending "$1.md" || exit 1
}
blkAnswer(){ ## the holder's bare name -- its rows in blkOut, its status in blkRc
	blkOut="$( MDAT_DATA_ROOT="$blkTmp" bash -c '. "'"$blkInclude"'" ; AgentsToolsBoardBlockedByBlocker "$1"' _ "$1" 2> /dev/null )"
	blkRc="$?"
}

blkPut blocked task-alpha
blkHold task-holder-1 'task-alpha'
blkAnswer task-holder-1
blkAssert "a blocked-by naming a blocked item prints a blocker row, and answers 0" \
	"$blkOut:$blkRc" "blocker"$'\t'"task-alpha:0"

blkHold task-holder-2 'task-beta'
blkAnswer task-holder-2
blkAssert "a blocked-by naming a name in no state folder prints a missing row, and answers 1" \
	"$blkOut:$blkRc" "missing"$'\t'"task-beta:1"

printf -- '---\ntype: task\nowner: magic-test\n---\n\n# no edge\n' | rigOwnerBoardPut pending task-holder-3.md || exit 1
blkAnswer task-holder-3
blkAssert "an item with no blocked-by prints nothing, and answers 1" \
	"[$blkOut]:$blkRc" "[]:1"

blkHold task-holder-4 'task-beta, task-alpha'
blkAnswer task-holder-4
blkAssert "of two names, the holding one and the absent one each keep their own kind" \
	"$( printf '%s\n' "$blkOut" | LC_ALL=C sort ):$blkRc" "$( printf '%s\n' "blocker"$'\t'"task-alpha" "missing"$'\t'"task-beta" | LC_ALL=C sort ):0"

for blkState in backlog pending running review blocked parked ; do
	blkPut "$blkState" "task-state-$blkState"
	blkHold "task-holder-$blkState" "task-state-$blkState"
	blkAnswer "task-holder-$blkState"
	blkAssert "a blocker in $blkState, an open state, holds the start: a blocker row, and 0" \
		"$blkOut:$blkRc" "blocker"$'\t'"task-state-$blkState:0"
done
for blkState in processed archived retained ; do
	blkPut "$blkState" "task-state-$blkState"
	blkHold "task-holder-$blkState" "task-state-$blkState"
	blkAnswer "task-holder-$blkState"
	blkAssert "a name in $blkState, a concluded state, prints nothing, and answers 1" \
		"[$blkOut]:$blkRc" "[]:1"
done

blkHold task-holder-5 'sub/task-beta'
blkAnswer task-holder-5
blkAssert "an entry with a slash is no bare item name: a malformed row, and 0" \
	"$blkOut:$blkRc" "malformed"$'\t'"sub/task-beta:0"

blkHold task-holder-6 '..'
blkAnswer task-holder-6
blkAssert "an entry that is a parent reference is no bare item name: a malformed row, and 0" \
	"$blkOut:$blkRc" "malformed"$'\t'"..:0"

blkHold task-holder-7 'task-alpha.md'
blkAnswer task-holder-7
blkAssert "an entry carrying .md is no malformed entry: it answers blocker, in the row's own name, and 0" \
	"$blkOut:$blkRc" "blocker"$'\t'"task-alpha.md:0"

if [ "$blkFails" -ne 0 ] ; then
	echo "⛔ BOARD DISPATCH BLOCKED-BY CHECK FAILED: $blkFails of $(( blkPasses + blkFails )) assertion(s)" >&2 ; exit 1
fi
echo "BOARD_DISPATCH_BLOCKED_BY: OK ($blkPasses assertions, offline)"
