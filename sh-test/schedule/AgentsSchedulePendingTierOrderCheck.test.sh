#!/usr/bin/env bash
## Behavioural check on the queue's tier order (S16 stage 4 item 2, the urgent tier): `sh-lib/schedule/AgentsSchedulePendingOrder.awk`,
## the program `AgentsToolsDispatcherScheduleStartPending` ranks its board-pending queue with. It is an awk program with no side effect, so it runs
## here over files of this rig and nothing else runs at all. A row is `<tier> TAB <rank> TAB <stamp> TAB <path>`, which the caller sorts as C text.
##   5. INSIDE A TIER THE HIGHER EFFECTIVE PRIORITY COMES FIRST, before age: an item's own score (Profit / (Cost + Time + Dependencies)), or the
##      value the dependency pass kept for it, which adds what the item gates. An item with neither keeps its place by stamp.
## HELD, each row beside the control that must come out the other way:
##   1. THE TWO ENDS THE PROGRAM ALREADY HAS. `mark: emergency` ranks 0 and `mark: urgent` ranks 1, and they differ, so the instrument is
##      seen to read the field rather than answer one number for every file.
##   2. THE MIDDLE AND THE TAIL. `mark: important` ranks 2; an item carrying no `mark:` line ranks 3; an item whose `mark:` is a word
##      outside the enum ranks 3 as well.
##   3. THE STAMP IS THE UTC STAMP IN THE NAME, PADDED TO SIX DIGITS. `task-20261203T0320Z-x.md` stamps `20261203T032000`, a name already
##      carrying six digits stamps as it stands, and a name carrying none takes `~`, which sorts after every digit.
##   4. THE ORDER THE CALLER SORTS THE WHOLE QUEUE INTO, which is what the queue actually is: emergency, then urgent (its stamped items by
##      stamp, then its unstamped one), then important, then the two tail items by stamp.
## WHAT IT DOES NOT ASSERT: whether a `mark:` line inside the body is read. The program reads the front matter alone, and that rule belongs
## to the front-matter reader rather than to this tier.
## RED RECIPE, one edit of the awk program per row, on the base tree:
##   - Rows 5, 6, 7 and 11 red until the tier table separates `important` from the rest: on the base tree `important`, a file with no mark
##     and an unknown mark all take 2, and the two tail items sort before the important one.
##   - Rows 1 to 4 and 8 to 10 stay green, which is the control that the program was run and its two ends were read.
## Offline: awk over this rig's own files only. Nothing is written outside them.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
orderAwk="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsSchedulePendingOrder.awk"
[ -f "$orderAwk" ] || { echo "⛔ ERROR: the queue order program is not at the origin: $orderAwk" >&2 ; exit 1 ; }
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
orderTmp="$( rigTempDir AgentsSchedulePendingTierOrderCheck )" || exit 1
orderTmp="$( cd "$orderTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$orderTmp"' EXIT
orderFails=0 orderPasses=0
orderAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; orderPasses=$(( orderPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; orderFails=$(( orderFails + 1 )) ; fi
}
orderItem(){ ## file name, mark (empty for none) -- one item of this rig's queue
	if [ -z "$2" ] ; then printf -- '---\ntype: task\nowner: magic-developer\n---\n\n# a rig item\n'
	else printf -- '---\ntype: task\nowner: magic-developer\nmark: %s\n---\n\n# a rig item\n' "$2" ; fi > "$orderTmp/$1"
}
orderRowOf(){ ## file name, the field wanted -- the value the program gives that file
	local rowName="$2"
	LC_ALL=C awk -f "$orderAwk" "$orderTmp/$1" 2> /dev/null | awk -F '\t' -v wantPath="$orderTmp/$1" -v fieldIndex="$rowName" '$4 == wantPath { print $fieldIndex ; }'
}
orderNamesOf(){ ## the file words -- those files' names in the order the caller sorts their rows into
	LC_ALL=C awk -f "$orderAwk" "$@" 2> /dev/null | LC_ALL=C sort | awk -F '\t' '{ sub( /^.*\//, "", $4 ) ; sub( /^task-/, "", $4 ) ; printf "%s ", $4 ; }'
}

echo "-- 1 and 2. the tier each mark takes --"
orderItem task-20261203T0300Z-emergency.md emergency
orderItem task-20261203T0400Z-urgent.md urgent
orderItem task-20261203T0200Z-important.md important
orderItem task-20261203T0100Z-unmarked.md ''
orderItem task-20261203T0500Z-sideways.md sideways
orderAssert "the row is <tier> TAB <rank> TAB <stamp> TAB <path> for every file, so the program read all five" "$( LC_ALL=C awk -f "$orderAwk" "$orderTmp"/*.md 2> /dev/null | awk -F '\t' 'NF == 4 { rowCount++ ; } END { print rowCount + 0 ; }' )" "5"
orderAssert "the two ends the program already has: emergency ranks 0 and urgent ranks 1, and they differ" "$( orderRowOf task-20261203T0300Z-emergency.md 1 ):$( orderRowOf task-20261203T0400Z-urgent.md 1 )" "0:1"
orderAssert "an item marked important ranks 2" "$( orderRowOf task-20261203T0200Z-important.md 1 )" "2"
orderAssert "an item carrying no mark ranks 3" "$( orderRowOf task-20261203T0100Z-unmarked.md 1 )" "3"
orderAssert "an item whose mark is a word outside the enum ranks 3 as well" "$( orderRowOf task-20261203T0500Z-sideways.md 1 )" "3"
orderAssert "and the two of them differ from important, so row 6 is a tier and not the program's default" "$( orderRowOf task-20261203T0200Z-important.md 1 ):$( orderRowOf task-20261203T0100Z-unmarked.md 1 )" "2:3"

echo "-- 3. the stamp is the UTC stamp in the name, padded to six digits --"
orderItem task-20261203T0320Z-padded.md urgent
orderItem task-20261203T032045Z-exact.md urgent
orderItem task-unstamped.md urgent
orderAssert "a four-digit time is padded to six digits" "$( orderRowOf task-20261203T0320Z-padded.md 3 )" "20261203T032000"
orderAssert "a name already carrying six digits stamps as it stands" "$( orderRowOf task-20261203T032045Z-exact.md 3 )" "20261203T032045"
orderAssert "a name carrying no stamp takes ~, which sorts after every digit" "$( orderRowOf task-unstamped.md 3 )" "~"
orderAssert "and the three stamps are three different values, so the row above is a reading and not a constant" \
	"$( printf '%s\n' "$( orderRowOf task-20261203T0320Z-padded.md 3 )" "$( orderRowOf task-20261203T032045Z-exact.md 3 )" "$( orderRowOf task-unstamped.md 3 )" | LC_ALL=C sort -u | wc -l | LC_ALL=C tr -d ' ' )" "3"

echo "-- 4. the order the caller sorts the whole queue into --"
orderAssert "the queue runs emergency, then the urgent items by stamp and their unstamped one last, then important, then the two tail items" \
	"$( orderNamesOf "$orderTmp"/task-20261203T0300Z-emergency.md "$orderTmp"/task-20261203T0400Z-urgent.md "$orderTmp"/task-20261203T0200Z-important.md "$orderTmp"/task-20261203T0100Z-unmarked.md "$orderTmp"/task-20261203T0500Z-sideways.md "$orderTmp"/task-20261203T0320Z-padded.md "$orderTmp"/task-20261203T032045Z-exact.md "$orderTmp"/task-unstamped.md )" \
	"20261203T0300Z-emergency.md 20261203T0320Z-padded.md 20261203T032045Z-exact.md 20261203T0400Z-urgent.md unstamped.md 20261203T0200Z-important.md 20261203T0100Z-unmarked.md 20261203T0500Z-sideways.md "
orderAssert "CONTROL: the whole queue without the two tail items keeps the order above, so row 11 is about the tail" \
	"$( orderNamesOf "$orderTmp"/task-20261203T0300Z-emergency.md "$orderTmp"/task-20261203T0400Z-urgent.md "$orderTmp"/task-20261203T0200Z-important.md "$orderTmp"/task-20261203T0320Z-padded.md "$orderTmp"/task-20261203T032045Z-exact.md "$orderTmp"/task-unstamped.md )" \
	"20261203T0300Z-emergency.md 20261203T0320Z-padded.md 20261203T032045Z-exact.md 20261203T0400Z-urgent.md unstamped.md 20261203T0200Z-important.md "
orderAssert "the tier column of the sorted whole queue is non-decreasing, which is the order the caller relies on" \
	"$( LC_ALL=C awk -f "$orderAwk" "$orderTmp"/task-20261203T0300Z-emergency.md "$orderTmp"/task-20261203T0400Z-urgent.md "$orderTmp"/task-20261203T0200Z-important.md "$orderTmp"/task-20261203T0100Z-unmarked.md "$orderTmp"/task-20261203T0500Z-sideways.md "$orderTmp"/task-20261203T0320Z-padded.md "$orderTmp"/task-20261203T032045Z-exact.md "$orderTmp"/task-unstamped.md 2> /dev/null | LC_ALL=C sort | awk -F '\t' '{ printf "%s ", $1 ; }' )" "0 1 1 1 1 2 3 3 "

echo "-- 5. inside a tier the higher effective priority comes first, before age --"
orderScored(){ ## file name, profit -- an unmarked item scored profit / ( 0.10 + 0.10 + 0.10 )
	printf -- '---\ntype: task\nowner: magic-developer\nrice-profit: %s\nrice-cost: 0.10\nrice-time: 0.10\nrice-dependencies: 0.10\n---\n\n# a rig item\n' "$2" > "$orderTmp/$1"
}
orderScored task-20261204T0100Z-low.md 0.30
orderScored task-20261204T0200Z-high.md 0.90
orderItem task-20261204T0300Z-plain.md ''
orderFive=( "$orderTmp"/task-20261204T0100Z-low.md "$orderTmp"/task-20261204T0200Z-high.md "$orderTmp"/task-20261204T0300Z-plain.md )
orderAssert "the higher own score starts first though it is younger, and an item with no score comes after both" "$( orderNamesOf "${orderFive[@]}" )" "20261204T0200Z-high.md 20261204T0100Z-low.md 20261204T0300Z-plain.md "
printf 'task-20261204T0300Z-plain\t7.00\n' > "$orderTmp/kept.priority"
orderAssert "a value the dependency pass kept for an item wins over its own: the unscored item that gates much starts first" \
	"$( LC_ALL=C awk -v priorityFile="$orderTmp/kept.priority" -f "$orderAwk" "${orderFive[@]}" 2> /dev/null | LC_ALL=C sort | awk -F '\t' '{ sub( /^.*\//, "", $4 ) ; sub( /^task-/, "", $4 ) ; printf "%s ", $4 ; }' )" "20261204T0300Z-plain.md 20261204T0200Z-high.md 20261204T0100Z-low.md "
orderAssert "CONTROL: a tier still comes before any score" "$( orderNamesOf "$orderTmp"/task-20261204T0200Z-high.md "$orderTmp"/task-20261203T0200Z-important.md )" "20261203T0200Z-important.md 20261204T0200Z-high.md "

if [ "$orderFails" -ne 0 ] ; then echo "⛔ SCHEDULE PENDING TIER ORDER CHECK FAILED: $orderFails of $(( orderPasses + orderFails )) assertion(s)" >&2 ; exit 1 ; fi
printf 'SCHEDULE_PENDING_TIER_ORDER: OK (%d assertions, offline, rig tree only)\n' "$orderPasses"
