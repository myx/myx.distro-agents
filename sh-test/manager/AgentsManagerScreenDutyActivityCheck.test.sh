#!/usr/bin/env bash
## Behavioural check on what a session's summary says of a run at work (sh-lib/manager/AgentsManagerScreen.Sessions.py,
## sessionLines and runLines), run rather than read. The screen's own code runs through the stand-in terminal of the driver
## (check-fixtures/manager-screen.driver.py), with the stand-in for the dispatcher (check-fixtures/manager-screen.tools.stub.sh)
## printing the rows the rig keeps for each operation.
## The case is a duty session: two members at work, neither of them keeping a CheckList, and the founder's provider-refusal flag
## long since gone by. A pane that showed only a state line and an agents row was read as a hang.
## Held, at the rig's clock of 20:00Z:
##   1. WHAT EACH RUN DOES NOW: its activity word, the round that wrote it and how long ago.
##   2. HOW LONG SINCE ITS LAST TOOL CALL, from the last tool line of its feed.
##   3. WHAT A RUN IN A WAIT WAITS ON, and for how long, counted from the second that wait last changed.
##   4. THE LAST FIVE EVENTS of a run, with their ages; a live run whose feed holds no line says so.
##   5. AN EMPTY CHECKLIST IS SAID IN WORDS, in the member's own name, in the session's summary as in the participant's.
##   6. A PROVIDER-REFUSAL FLAG ITS RUN HAS GONE ON PAST IS DROPPED. One that still holds is shown with the time it was set.
##   7. THE SECOND LOOK SHOWS THE SAME LINES as the first: a refresh never drops a section the first view showed.
##   8. A SESSION THAT WAS LAUNCHED AND NEVER BEGAN SAYS SO, in place of a missing CheckList a member; one with an event has begun.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
rigDriver="$rigFixtures/manager-screen.driver.py"
rigTools="$rigFixtures/manager-screen.tools.stub.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigDriver" ] || rigRefuse "the driver of the screen tests is missing: $rigDriver"
[ -f "$rigTools" ] || rigRefuse "the stand-in for the dispatcher is missing: $rigTools"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenDutyActivityCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRow(){ ## the fields of one row, joined by TAB
	local rowText="$1" ; shift
	while [ $# -gt 0 ] ; do rowText="$rowText"$'\t'"$1" ; shift ; done
	printf '%s\n' "$rowText"
}

## The rig's clock is 2026-12-04 20:00Z. The founder waits on its stored wait, written at 18:00Z, and last called a tool at
## 19:40Z. The second member works, last called a tool at 19:58Z, and keeps no feed line at all. Neither keeps a CheckList.
## The session's row keeps the refusal wording of the founder, whose flag was written at 15:00Z while its run went on to 19:40Z.
rigSessionOne=dddddddd-0000-4000-8000-00000000000d
rigRunOne=eeeeeeee-0000-4000-8000-00000000000e
rigRunTwo=ffffffff-0000-4000-8000-00000000000f
rigLimit='stopped on the provider usage limit: reopens 2026-12-04 15:00 UTC'
rigFixtureDir="$rigTmp/fixture" ; mkdir -p "$rigFixtureDir"
rigSessionRow(){ rigRow session "$rigSessionOne" duty_of_keeper-ae3 running 2026-12-04_18:00_+0000 - 2 running=2 - - alive 1500000 "$rigLimit" - - active ; }
rigRunRowOne(){ rigRow run "$rigSessionOne" "$rigRunOne" keeper-ae3 spawn-started running waiting 2026-12-04_18:00_+0000 - rig-host ws-rig waiting ; }
rigRunRowTwo(){ rigRow run "$rigSessionOne" "$rigRunTwo" keeper-ndm spawn-started running tool 2026-12-04_18:05_+0000 - rig-host ws-rig working ; }
rigStoreRowOne(){ rigRow store "$rigRunOne" store deepseek-v4 1200 4200000 310000 52000 - - 2026-12-04T18:00:00Z 'wait going idle' 'slack:C0RIG:1791000000.000100:conversation' - "/rig/sessions/$rigRunOne/session.log" - 'tool Wait' 41 1796407200 1796407200 1796396400 ; }
rigStoreRowTwo(){ rigRow store "$rigRunTwo" store deepseek-v4 500 900000 8000 900 - - 2026-12-04T19:58:00Z 'tool call' - - "/rig/sessions/$rigRunTwo/session.log" - 'tool Bash' 36 1796414280 - - ; }
rigEventRowOne(){ rigRow event "$rigRunOne" '2026-12-04T19:30:00Z TOOL Glob g=*.md -> ok 10B/1L' ; rigRow event "$rigRunOne" '2026-12-04T19:40:00Z TOOL Read path=/rig/a -> ok 40B/2L' ; }
{
	rigSessionRow ; rigRunRowOne ; rigRunRowTwo
	rigRow counters 1 0 1 1 0 0.42
} > "$rigFixtureDir/rows.--manager-session-active-list"
{
	rigSessionRow
	rigRow dispatch "$rigSessionOne" record magic-coordinator magic-team.work-duty.routine.md - C0RIG:1791000000.000100 C0TRK:1791000000.000200 'The duty of keeper-ae3.'
	rigRow tokens "$rigSessionOne" 1718 56165137 853380 127488 2 2 so-far 0
	rigRunRowOne ; rigRow header "$rigRunOne" cli deepseek ; rigStoreRowOne ; rigEventRowOne
	rigRow tool "$rigRunOne" '2026-12-04T19:40:00Z TOOL Read path=/rig/a -> ok 40B/2L'
	rigRunRowTwo ; rigRow header "$rigRunTwo" cli deepseek ; rigStoreRowTwo
	rigRow tool "$rigRunTwo" '2026-12-04T19:58:00Z TOOL Bash cmd="make" -> ok 90B/3L'
} > "$rigFixtureDir/rows.--manager-session-read"
{
	rigSessionRow
	rigRow dispatch "$rigSessionOne" record magic-coordinator magic-team.work-duty.routine.md - C0RIG:1791000000.000100 C0TRK:1791000000.000200 'The duty of keeper-ae3.'
	rigRunRowOne ; rigRow header "$rigRunOne" cli deepseek ; rigStoreRowOne ; rigEventRowOne
	rigRow tool "$rigRunOne" '2026-12-04T19:40:00Z TOOL Read path=/rig/a -> ok 40B/2L'
} > "$rigFixtureDir/rows.--manager-session-read --session-id $rigRunOne --run"

rigCase(){ ## name
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	cp "$rigFixtureDir"/* "$MANAGER_SCREEN_RIG/"
	: > "$MANAGER_SCREEN_RIG/calls"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
}
rigScript(){ ## the commands of the driver on standard input, after the ones that name the stand-in, the time and the size
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-12-04 20:00 +0000\nsize 120 60\nroot active-sessions\n' "$rigTools" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ ## name -- the value of the first `<name>=` line
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p
}
rigPaneHolds(){ ## tag, text -- how many lines of the left pane of that screen hold the text
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1|//p" | sed -e 's/^│/ /' -e 's/^║/ /' -e 's/│.*$//' -e 's/║.*$//' -e 's/▲.*$//' -e 's/▼.*$//' -e 's/▒.*$//' -e 's/■.*$//' | grep -c -F -- "$2" || :
}

echo "-- 1. a duty session's summary says what each run does now --"
rigCase summary
rigScript <<RIGSCRIPT
at @activity active-sessions
wait sessions 30
keys DOWN
wait view 30
get s
show s
RIGSCRIPT
rigAssert "the summary of the duty session is in the pane at all: its dispatch, its state and its agents (the control of this check)" \
	"$( rigPaneHolds s 'The duty of keeper-ae3.' ) $( rigPaneHolds s ' state    running' ) $( rigPaneHolds s 'keeper-ndm  tool' )" "1 1 1"
rigAssert "each run at work says what it does: its activity word, the round that wrote it and how long ago" \
	"$( rigPaneHolds s 'keeper-ae3 tool Wait, round 41, 2h ago' ) $( rigPaneHolds s 'keeper-ndm tool Bash, round 36, 2m ago' )" "1 1"
rigAssert "and how long ago each last called a tool, from the last tool line of its feed" \
	"$( rigPaneHolds s 'keeper-ae3 called 20m ago' ) $( rigPaneHolds s 'keeper-ndm called 2m ago' )" "1 1"
rigAssert "a run in a Wait says what it waits on, and for how long, counted from the second that wait last changed" \
	"$( rigPaneHolds s 'keeper-ae3 slack:C0RIG:1791000000.000100:conversation for 2h' )" "1"
rigAssert "the last events of a run stand under the summary, with their ages" \
	"$( rigPaneHolds s '19:40:00 TOOL Read path=/rig/a -> ok 40B/2L, 20m ago' ) $( rigPaneHolds s '19:30:00 TOOL Glob g=*.md -> ok 10B/1L, 30m ago' )" "1 1"
rigAssert "a live run whose feed holds no line says so, in its own name" "$( rigPaneHolds s 'keeper-ndm kept no events.' )" "1"
rigAssert "an empty CheckList is a heading and a sentence, in the member's own name, not a section left out" \
	"$( rigPaneHolds s 'CheckList of keeper-ae3' ) $( rigPaneHolds s 'keeper-ae3 has no checklist in this session.' ) $( rigPaneHolds s 'CheckList of keeper-ndm' )" "1 1 1"
rigAssert "a provider-refusal flag its run has gone on past is dropped: neither the wording nor a flag line is in the pane" \
	"$( rigPaneHolds s 'stopped on the provider usage limit' ) $( rigPaneHolds s 'flag' )" "0 0"

echo "-- 2. a participant's own Summary says the same of it --"
rigCase participant
rigScript <<RIGSCRIPT
at @activity active-sessions $rigSessionOne
turn
wait sessions 30
keys DOWN
wait view 30
get f
show f
RIGSCRIPT
rigAssert "the participant's Summary says what it does now, how long since its last tool call, and what it waits on" \
	"$( rigPaneHolds f 'work       tool Wait, round 41, 2h ago' ) $( rigPaneHolds f 'called 20m ago' ) $( rigPaneHolds f 'waits on' )" "1 1 1"
rigAssert "it holds its last events, and no sentence about a CheckList of its own" \
	"$( rigPaneHolds f '19:40:00 TOOL Read path=/rig/a -> ok 40B/2L, 20m ago' ) $( rigPaneHolds f 'keeper-ae3 has no checklist in this session.' )" "1 1"

echo "-- 2a. a session that was launched and never began --"
rigUnbegun(){ ## name, whether its run has an event -- the page of a session that is starting
	rigCase "$1"
	local unbegunSession unbegunRun
	unbegunSession="$( rigRow session "$rigSessionOne" launched_alone starting 2026-12-04_18:00_+0000 - 1 starting=1 - - - - - - - active )"
	unbegunRun="$( rigRow run "$rigSessionOne" "$rigRunOne" keeper-ae3 spawn-started - starting 2026-12-04_18:00_+0000 - rig-host ws-rig starting )"
	printf '%s\n' "$unbegunSession" "$unbegunRun" "$( rigRow counters 0 0 0 0 0 0.10 )" > "$MANAGER_SCREEN_RIG/rows.--manager-session-active-list"
	{ printf '%s\n' "$unbegunSession" "$unbegunRun" ; [ "$2" = no ] || rigEventRowOne ; } > "$MANAGER_SCREEN_RIG/rows.--manager-session-read"
	rigScript <<RIGSCRIPT
at @activity active-sessions
wait sessions 30
keys DOWN
wait view 30
get s
show s
RIGSCRIPT
}
rigUnbegun unbegun no
rigAssert "it says that it was launched and has not begun, once, and tells of no missing CheckList" \
	"$( rigPaneHolds s ' state    starting' ) $( rigPaneHolds s 'has not begun' ) $( rigPaneHolds s 'has no checklist' ) $( rigPaneHolds s 'CheckList of' )" "1 1 0 0"
rigUnbegun begun yes
rigAssert "one whose run has an event has begun, and its member with no CheckList is told" \
	"$( rigPaneHolds s ' state    starting' ) $( rigPaneHolds s 'has not begun' ) $( rigPaneHolds s 'has no checklist' )" "1 0 1"

echo "-- 3. a second look shows the same, and nothing is dropped on a refresh --"
rigCase second
rigScript <<RIGSCRIPT
at @activity active-sessions
wait sessions 30
keys DOWN
wait view 30
get f
show f
keys UP
wait view 30
keys DOWN
wait view 30
get g
show g
RIGSCRIPT
rigAssert "the selection was on the session both times, having gone up and come back" "$( rigVal f.selected ) $( rigVal g.selected )" "$rigSessionOne $rigSessionOne"
rigAssert "the first look holds the activity lines of the session" \
	"$( rigPaneHolds f 'work  keeper-ae3 tool Wait, round 41, 2h ago' ) $( rigPaneHolds f 'CheckList of keeper-ae3' ) $( rigPaneHolds f 'keeper-ndm kept no events.' )" "1 1 1"
rigAssert "the second look, back on the session, holds the same lines" \
	"$( rigPaneHolds g 'work  keeper-ae3 tool Wait, round 41, 2h ago' ) $( rigPaneHolds g 'CheckList of keeper-ae3' ) $( rigPaneHolds g 'keeper-ndm kept no events.' )" "1 1 1"

echo "-- 4. a provider-refusal flag that still holds is shown, with the time it was set --"
rigCase held
awk -F'\t' 'BEGIN { OFS = "\t" ; } $1 == "store" && $2 == "'"$rigRunOne"'" { $21 = "1796410800" ; } { print; }' \
	"$rigFixtureDir/rows.--manager-session-read" > "$MANAGER_SCREEN_RIG/rows.--manager-session-read"
rigScript <<RIGSCRIPT
at @activity active-sessions
wait sessions 30
keys DOWN
wait view 30
get h
show h
RIGSCRIPT
rigAssert "the flag stands with the time it was set, where its run has not gone on since" \
	"$( rigPaneHolds h 'stopped on the provider usage limit' ) $( rigPaneHolds h '2026-12-04 19:00 +0000 (1h ago)' )" "1 1"

printf '%s: %s passed, %s failed\n' "${0##*/}" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
