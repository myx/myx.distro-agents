#!/usr/bin/env bash
## Check of the manager screen's left pane of a session and an agent, run on a stand-in terminal and dispatcher. See MAGIC.md.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigScreen in "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib"/*/LocalManagerScreen.py ; do break ; done
rigDriver="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.driver.py"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.tools.stub.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigDriver" ] || rigRefuse "the driver of the screen tests is missing: $rigDriver"
[ -f "$rigTools" ] || rigRefuse "the stand-in for the dispatcher is missing: $rigTools"
command -v python3 > /dev/null || rigRefuse "no python3 on PATH"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenPaneCheck )" || exit 1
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
## one running session of four runs (founder waiting, tester working, keeper ended, one with no id) and one lone run
rigSessionOne=11111111-0000-4000-8000-000000000001 ; rigRunTwo=a2a2a2a2-0000-4000-8000-0000000000a2 ; rigRunThree=a3a3a3a3-0000-4000-8000-0000000000a3
rigSessionTwo=22222222-0000-4000-8000-000000000002
rigFixtureDir="$rigTmp/fixture" ; mkdir -p "$rigFixtureDir"
rigRowSessionOne(){ rigRow session "$rigSessionOne" daily_of_Monday running 2026-10-12_16:57_+0000 - 4 running=2,finished=2 ; }
rigRowDispatchOne(){ rigRow dispatch "$rigSessionOne" record magic-coordinator magic-coordinator.daily.routine.md dispatch-20261012T165700Z-daily-1 C0RIG:1791000000.000100 C0TRK:1791000000.000200 'The daily of Monday:\nwhat moved, what is stuck.' ; }
## a live run's state is the word the registry derives from its activity: `waiting`, `tool`
rigRowRunOne(){ rigRow run "$rigSessionOne" "$rigSessionOne" magic-coordinator spawn-started running waiting 2026-10-12_16:57_+0000 - rig-host ws-rig waiting ; }
rigRowRunTwo(){ rigRow run "$rigSessionOne" "$rigRunTwo" magic-tester spawn-started running tool 2026-10-12_17:05_+0000 - rig-host ws-rig working ; }
rigRowRunThree(){ rigRow run "$rigSessionOne" "$rigRunThree" keeper-myx spawn-succeeded no-process finished 2026-10-12_17:06_+0000 2026-10-12_18:00_+0000 rig-host ws-rig - ; }
rigRowRunFour(){ rigRow run "$rigSessionOne" - magic-developer spawn-failed no-spawn-id finished 2026-10-12_17:10_+0000 2026-10-12_17:11_+0000 rig-host ws-rig - ; }
rigRowStoreOne(){ rigRow header "$rigSessionOne" cli claude ; rigRow store "$rigSessionOne" store claude-opus-5 1200 4200000 310000 52000 q1,q2 - 2026-10-13T02:10:00Z 'wait going idle' 'slack:C0RIG:1791000000.000100:conversation' - "/rig/sessions/$rigSessionOne/session.log" /rig/audit/session-s1.log ; }
rigRowStoreTwo(){ rigRow header "$rigRunTwo" cli claude ; rigRow store "$rigRunTwo" store claude-sonnet-5 414 42780073 307896 0 - - 2026-10-13T02:29:00Z 'tool call' - - "/rig/sessions/$rigRunTwo/session.log" /rig/audit/session-r2.log ; }
rigRowStoreThree(){ rigRow header "$rigRunThree" cli copilot ; rigRow store "$rigRunThree" store gpt-rig 104 9185064 235484 75488 - dismissed,ended 2026-10-12T18:00:00Z end - magic-coordinator "/rig/sessions/$rigRunThree/session.log" - ; }
rigRowFeedTwo(){ ## count -- that many lines of the tester, a second apart
	local feedNumber=1
	while [ "$feedNumber" -le "$1" ] ; do
		rigRow feed "$( printf '2026-10-13T02:00:%02dZ' "$feedNumber" )" "$rigRunTwo" magic-tester member magic-tester "$( printf '💻 step %02d of the tester — execute job %d · 1 s' "$feedNumber" "$feedNumber" )"
		feedNumber=$(( feedNumber + 1 ))
	done
}
rigRowLogThree(){ rigRow log "$rigRunThree" keeper-myx 'starting keeper-myx' ; rigRow log "$rigRunThree" keeper-myx '  -> tool: read the index — Read' ; rigRow log "$rigRunThree" keeper-myx '  answering: done.' ; }
{
	rigRowSessionOne ; rigRowRunOne ; rigRowRunTwo ; rigRowRunThree ; rigRowRunFour
	rigRow session "$rigSessionTwo" - finished 2026-10-11_14:28_+0000 2026-10-11_14:51_+0000 1 finished=1
	rigRow run "$rigSessionTwo" "$rigSessionTwo" magic-devops spawn-succeeded no-process finished 2026-10-11_14:28_+0000 2026-10-11_14:51_+0000 rig-host ws-rig -
	rigRow counters 1 0 1 1 3 0.42
} > "$rigFixtureDir/rows"
## the token row: summed over the three runs that have a store, so far, the run with no id left out
{ rigRowSessionOne ; rigRowDispatchOne ; rigRow tokens "$rigSessionOne" 1718 56165137 853380 127488 3 2 so-far 1 ; rigRowRunOne ; rigRowStoreOne ; rigRowRunTwo ; rigRowStoreTwo ; rigRowRunThree ; rigRowStoreThree ; rigRowRunFour ; } > "$rigFixtureDir/rows.--manager-session-read --session-id $rigSessionOne"
{ rigRowSessionOne ; rigRowDispatchOne ; rigRowRunOne ; rigRowStoreOne ; } > "$rigFixtureDir/rows.--manager-session-read --session-id $rigSessionOne --run"
{ rigRowSessionOne ; rigRowDispatchOne ; rigRowRunTwo ; rigRowStoreTwo ; } > "$rigFixtureDir/rows.--manager-session-read --session-id $rigRunTwo --run"
{ rigRowSessionOne ; rigRowDispatchOne ; rigRowRunThree ; rigRowStoreThree ; } > "$rigFixtureDir/rows.--manager-session-read --session-id $rigRunThree --run"
{
	rigRow session "$rigSessionTwo" - finished 2026-10-11_14:28_+0000 2026-10-11_14:51_+0000 1 finished=1
	rigRow dispatch "$rigSessionTwo" no-record - - - - - -
	rigRow tokens "$rigSessionTwo" 90 0 0 10 1 0 final 0
	rigRow run "$rigSessionTwo" "$rigSessionTwo" magic-devops spawn-succeeded no-process finished 2026-10-11_14:28_+0000 2026-10-11_14:51_+0000 rig-host ws-rig -
} > "$rigFixtureDir/rows.--manager-session-read --session-id $rigSessionTwo"
{
	rigRow source "$rigSessionOne" magic-coordinator transcript /rig/audit/session-s1.log
	rigRow source "$rigRunTwo" magic-tester transcript /rig/audit/session-r2.log
	rigRow source "$rigRunThree" keeper-myx session-log "/rig/sessions/$rigRunThree/session.log"
	rigRowLogThree
	rigRow feed 2026-10-12T16:57:10Z "$rigSessionOne" magic-coordinator member magic-coordinator '🚀 start · claude-opus-5'
	rigRow feed 2026-10-12T17:05:30Z "$rigRunTwo" magic-tester member magic-tester '🧠 round 1 · in 2 · cache 334K · out 0'
	rigRow feed 2026-10-13T02:00:05Z "$rigSessionOne" magic-coordinator member magic-coordinator '✉️ to *magic-tester*: please run the named tests once more against live and say exactly which ones you ran, by name'
	rigRow feed 2026-10-13T02:00:40Z "$rigRunTwo" magic-tester member magic-tester '💻 run the named tests — execute job 7 · 31 s'
	rigRow feed 2026-10-13T02:10:00Z "$rigSessionOne" magic-coordinator member magic-coordinator '⏳ wait going idle'
} > "$rigFixtureDir/rows.--manager-session-transcript-read --session-id $rigSessionOne"
{ rigRow source "$rigSessionOne" magic-coordinator transcript /rig/audit/session-s1.log ; rigRow feed 2026-10-13T02:10:00Z "$rigSessionOne" magic-coordinator member magic-coordinator '⏳ wait going idle' ; } > "$rigFixtureDir/rows.--manager-session-transcript-read --session-id $rigSessionOne --run"
{ rigRow source "$rigRunTwo" magic-tester transcript /rig/audit/session-r2.log ; rigRowFeedTwo 40 ; } > "$rigFixtureDir/rows.--manager-session-transcript-read --session-id $rigRunTwo --run"
{ rigRow source "$rigRunTwo" magic-tester transcript /rig/audit/session-r2.log ; rigRowFeedTwo 42 ; } > "$rigFixtureDir/more.rows"
{
	rigRow source "$rigRunTwo" magic-tester session-log "/rig/sessions/$rigRunTwo/session.log"
	rigNumber=1 ; while [ "$rigNumber" -le 30 ] ; do rigRow log "$rigRunTwo" magic-tester "$( printf '  -> tool: log line %02d' "$rigNumber" )" ; rigNumber=$(( rigNumber + 1 )) ; done
} > "$rigFixtureDir/rows.--manager-session-transcript-read --session-id $rigRunTwo --run --log"
{ rigRow source "$rigRunThree" keeper-myx session-log "/rig/sessions/$rigRunThree/session.log" ; rigRowLogThree ; } > "$rigFixtureDir/rows.--manager-session-transcript-read --session-id $rigRunThree --run"
{
	rigRow source "$rigSessionOne" magic-coordinator session-log /rig/s1.log ; rigRow source "$rigRunTwo" magic-tester session-log /rig/r2.log ; rigRow source "$rigRunThree" keeper-myx none -
	rigRow log "$rigSessionOne" magic-coordinator 'coordinator log 1' ; rigRow log "$rigSessionOne" magic-coordinator 'coordinator log 2' ; rigRow log "$rigRunTwo" magic-tester 'tester log 1'
} > "$rigFixtureDir/rows.--manager-session-transcript-read --session-id $rigSessionOne --log"
{ rigRow source "$rigSessionTwo" magic-devops none - ; } > "$rigFixtureDir/rows.--manager-session-transcript-read --session-id $rigSessionTwo"
## a fresh rig for one case: a copy of the fixtures, no call noted yet
rigCase(){ ## name
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	cp "$rigFixtureDir"/* "$MANAGER_SCREEN_RIG/"
	: > "$MANAGER_SCREEN_RIG/calls"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
}
rigScript(){ ## the commands of the driver on standard input, after the ones that name the stand-in, the time and the size; what it printed is kept in rigOut
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize %s\nroot active-sessions\n' "$rigTools" "${rigSize:-120 40}" ; cat ; } | python3 -I -B "$rigDriver" "$rigScreen" script 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ ## name -- the value of the first `<name>=` line
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p
}
rigKeysNamed(){ ## cells name -- the row's own keys as the status line names them; PANE-KEYS-LINE where the pane has its own
	if rigVal "$1" | grep -q '^keys:' ; then printf 'PANE-KEYS-LINE' ; return 0 ; fi
	case "$( rigVal "${1}Status" ) " in *" k Kill "*) printf 'keys: k kill' ;; esac
}
rigPane(){ ## tag, line counted from 1 -- the left pane's part of that line of the screen, without the spaces at its end
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C sed -n "${2}p" | sed -e "s/^$1|//" -e 's/^┌\(─\)* \(.*\) \(─\)*┐.*$/ \2/' -e 's/^╔\(═\)* \(.*\) \(═\)*╗.*$/ \2/' -e 's/^│/ /' -e 's/^║/ /' -e 's/│.*$//' -e 's/║.*$//' -e 's/▲.*$//' -e 's/▼.*$//' -e 's/▒.*$//' -e 's/■.*$//' -e 's/  *$//'
}
rigPaneHolds(){ ## tag, text -- how many lines of the left pane of that screen hold the text
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1|//p" | sed -e 's/^│/ /' -e 's/^║/ /' -e 's/│.*$//' -e 's/║.*$//' -e 's/▲.*$//' -e 's/▼.*$//' -e 's/▒.*$//' -e 's/■.*$//' | grep -c -F -- "$2" || :
}
rigCalled(){ ## the arguments of a start -- how many times the stand-in was started with exactly those
	grep -c -x -F -- "$1" "$MANAGER_SCREEN_RIG/calls" || :
}
rigCalls(){ ## how many times the stand-in was started. The list of the locations, which every start of the screen reads, is not counted.
	grep -c -v -x -e '--manager-place-list' "$MANAGER_SCREEN_RIG/calls" || :
}

echo "-- a session selected: its status, its dispatch, its participants; it has the summary alone, no log of its own --"
rigCase session
rigScript <<RIGSCRIPT
at @activity active-sessions
turn 1
wait sessions 30
get before
keys DOWN
advance 1
turn
get asked
wait view 30
get s
show s
keys l
turn
get lKey
show sl
RIGSCRIPT
rigAssert "nothing of one session is read until one is selected"     "[$( rigVal before.reading )]" "[]"
rigAssert "selecting it reads its facts, as a call of its own, and l, the key of the log, changes nothing: a session has no log of its own, the Transcript of each of its agents has" "$( rigVal asked.reading ) $( rigVal lKey.reading ) $( rigVal s.viewMode ) $( rigVal lKey.viewMode )" "view:magic-team/activity/active-sessions|record:$rigSessionOne  summary summary"
rigAssert "by its id, once; no line of its log is read"               "$( rigCalled "--manager-session-read --session-id $rigSessionOne" ) $( rigCalled "--manager-session-transcript-read --session-id $rigSessionOne" ) $( rigCalls )" "1 0 2"
rigAssert "the summary shows its name, its state, the line of its control thread, of which these rows say nothing, and when it started" "[$( rigPane s 3 )][$( rigPane s 4 )][$( rigPane s 5 )][$( rigPane s 6 )]" "[ daily of Monday][  state    running][  control  -][  started  2026-10-12 16:57 +0000 (9h ago)]"
rigAssert "the tokens the session has eaten so far, summed by its read, and how many runs are not counted in them" "[$( rigPane s 7 )][$( rigPane s 8 )]" \
	"[  tokens   in 2K, cache read 56.2M, cache write 853K, out 127K, so far, 1 run not][           counted]"
rigAssert "its dispatch: by whom, the routine and the item" "[$( rigPane s 9 )][$( rigPane s 10 )]" \
	"[  founded  by magic-coordinator, routine magic-coordinator.daily.routine.md, item][           dispatch-20261012T165700Z-daily-1]"
rigAssert "its id is in the pane, and no thread of Slack: they tell nobody anything here" "$( rigPaneHolds s "$rigSessionOne" ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^s|' | grep -c -e 'C0TRK' -e 'C0RIG:1791000000.000100,' )" "1 0"
rigAssert "its agents as a table under a heading: one row for each participant, with its state, since when or until when, the tokens of its store, its CLI and its model" "[$( rigPane s 12 )][$( rigPane s 13 | LC_ALL=C tr -s ' ' )][$( rigPane s 14 | LC_ALL=C tr -s ' ' )][$( rigPane s 15 | LC_ALL=C tr -s ' ' )][$( rigPane s 16 | LC_ALL=C tr -s ' ' )][$( rigPane s 18 | LC_ALL=C tr -s ' ' )]" \
	"[ Agents][ MEMBER STATE SINCE TOKENS CLI MODEL][ magic-coordinator waiting 2026-10-12 16:57 +0000 4.6M claude claude-opus-5][ magic-tester tool 2026-10-12 17:05 +0000 43.1M claude claude-sonnet-5][ keeper-myx finished until 2026-10-12 18:00 9.5M copilot gpt-rig][ magic-developer finished until 2026-10-12 17:11 - - -]"
rigAssert "under them what it was started for, its dispatch, whole, under a heading" "[$( rigPane s 21 )][$( rigPane s 22 )][$( rigPane s 23 )]" "[ Dispatch][ The daily of Monday:][ what moved, what is stuck.]"
rigAssert "the summary holds no line of a log, and its title names no mode: it has none" "$( rigPaneHolds s 'wait going idle' ) $( rigPaneHolds s 'lines     ' ) [$( rigPane s 2 )] [$( rigPane sl 2 )]" "0 0 [ daily of Monday [wrap]] [ daily of Monday [wrap]]"

echo "-- an agent selected: its status, what it waits on, its model and tokens; its Transcript: its own lines only --"
rigCase agent
rigScript <<RIGSCRIPT
at @activity active-sessions $rigSessionOne
turn 1
wait sessions 30
keys DOWN
wait view 30
get f
show f
keys DOWN
wait view 30
get a
show a
at @activity active-sessions $rigSessionOne $rigRunTwo
turn
keys DOWN DOWN
wait view 30
keys l
wait feed 30
get al
show al
RIGSCRIPT
rigAssert "the founder's own run is read with --run, since its id is its session's; its lines are not read, the log is its Transcript's" "$( rigVal f.selected ) $( rigCalled "--manager-session-read --session-id $rigSessionOne --run" ) $( rigCalled "--manager-session-transcript-read --session-id $rigSessionOne --run" )" "$rigSessionOne 1 0"
rigAssert "the founder: what it waits on, and its open asks" "[$( rigPane f 7 )][$( rigPane f 8 )]" "[  waits on   slack:C0RIG:1791000000.000100:conversation for 20m][  asks       2 open: q1, q2]"
rigAssert "its model, its token counts and its last milestone" "[$( rigPane f 9 )][$( rigPane f 10 )][$( rigPane f 11 )]" "[  model      claude-opus-5, cli claude][  tokens     in 1K, cache read 4.2M, cache write 310K, out 52K][  last       wait going idle, 20m ago]"
rigAssert "the tester is read by its own id, with --run, once: a second look takes the answer already given" "$( rigVal a.selected ) $( rigCalled "--manager-session-read --session-id $rigRunTwo --run" )" "$rigRunTwo 1"
rigAssert "its status" "[$( rigPane a 3 )][$( rigPane a 4 )][$( rigPane a 5 )][$( rigPane a 6 )]" "[  state      tool][  status     spawn-started][  process    running][  started    2026-10-12 17:05 +0000 (9h ago)]"
rigAssert "its model and token counts, shortened for the eye" "[$( rigPane a 7 )][$( rigPane a 8 )][$( rigPane a 9 )]" "[  model      claude-sonnet-5, cli claude][  tokens     in 414, cache read 42.8M, cache write 308K, out 0][  last       tool call, 1m ago]"
rigAssert "l, at its Transcript, shows its log, whose head line says where its lines come from" "$( rigVal al.viewMode ) [$( rigPane al 2 )] [$( rigPane al 3 )] $( rigCalled "--manager-session-transcript-read --session-id $rigRunTwo --run" )" "log [ Transcript [log] [wrap]] [ lines     the feed, from its transcript] 1"
rigAssert "its own entries only, each under its head, the newest in view at the end" "[$( rigPane al 4 )][$( rigPane al 37 )][$( rigPane al 38 )] $( rigVal al.viewLines ) $( rigVal al.viewTop ) $( rigVal al.follow )" \
	"[          💻 step 23 of the tester — execute job 23 · 1 s][ 02:00:40 magic-tester:][          💻 step 40 of the tester — execute job 40 · 1 s] 81 46 yes"
rigAssert "no line of another member of the session"                 "$( rigPaneHolds al 'magic-coordinator' ) $( rigPaneHolds al 'wait going idle' )" "0 0"

echo "-- moving the selection replaces the pane; a run with no transcript; a run with no id --"
rigCase move
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions $rigSessionOne $rigRunTwo
turn 1
keys DOWN DOWN
wait view 30
wait feed 30
keys DOWN
get asked
show early
wait view 30
at @activity active-sessions $rigSessionOne $rigRunThree
turn
keys DOWN DOWN
wait view 30
wait feed 30
get k
show k
keys b
turn
show ks
at @activity active-sessions $rigSessionOne
turn
keys DOWN DOWN DOWN DOWN
turn 3
get d
show d
RIGSCRIPT
rigAssert "the selection moves on: at once nothing of the item before is left" "$( rigVal asked.selected ) $( rigVal asked.viewLines ) $( rigPaneHolds early 'step' ) $( rigPaneHolds early 'claude-sonnet-5' )" "permissions 0 0 0"
rigAssert "the Transcript of another agent is shown: its marks, and who dismissed it" "[$( rigPane ks 2 )][$( rigPane ks 7 )][$( rigPane ks 8 )][$( rigPane ks 9 )][$( rigPane ks 12 )]" "[ Transcript [summary] [wrap]][  ended      2026-10-12 18:00 +0000 (8h ago)][  took       54m][  model      gpt-rig, cli copilot][  marks      dismissed, ended (dismissed by magic-coordinator)]"
rigAssert "it has no transcript: its session log is shown, and the pane says so" "[$( rigPane k 3 )][$( rigPane k 4 )][$( rigPane k 5 )][$( rigPane k 6 )]" \
	"[ lines     its session log: this run has no transcript][ starting keeper-myx][   -> tool: read the index — Read][   answering: done.]"
rigAssert "a run with no id of its own is read by nothing"           "$( rigVal d.selected ) [$( rigVal d.reading )] $( grep -c -- '--session-id -' "$MANAGER_SCREEN_RIG/calls" || : )" "-3 [] 0"
rigAssert "it is no folder and has no log, so it shows its summary alone, whatever the mode: what the list holds of it, no line about lines, and no mode in its title" "$( rigVal d.viewMode ) [$( rigPane d 2 )] [$( rigPane d 3 )][$( rigPane d 4 )][$( rigPane d 5 )] $( rigPaneHolds d 'lines  ' )" "summary [ magic-developer [wrap]] [  state      finished][  status     spawn-failed][  process    no-spawn-id] 0"

echo "-- a late answer for another item is dropped --"
rigCase late
echo "sleep 2" > "$MANAGER_SCREEN_RIG/mode.--manager-session-transcript-read"
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions $rigSessionOne $rigRunTwo
turn 1
keys DOWN DOWN
advance 1
turn
get slow
keys DOWN
get moved
wait feed 30
get k
show k
RIGSCRIPT
rigAssert "the read of the tester's lines is slow, and the selection moves on before it ends" "$( rigVal slow.selected ) $( rigVal moved.selected ) $( rigVal moved.reading | LC_ALL=C tr ',' '\n' | grep -c "^feed:" )" "transcript permissions 1"
rigAssert "when the answers have come, the pane shows the item that is selected now" "[$( rigPane k 2 )] $( rigPaneHolds k 'step' ) $( rigPaneHolds k 'starting keeper-myx' )" "[ Permissions [wrap]] 0 0"

echo "-- new lines come into view at the end; a pane that was scrolled up stays where it is --"
rigCase follow
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions $rigSessionOne $rigRunTwo
turn 1
keys DOWN DOWN
wait view 30
wait feed 30
get a
copy $rigTmp/follow/more.rows $rigTmp/follow/rows.--manager-session-transcript-read --session-id $rigRunTwo --run
advance 11
wait feed 30
get b
show b
keys TAB UP UP UP
get up
show up
RIGSCRIPT
rigAssert "the pane shows the end of the feed"                       "$( rigVal a.viewLines ) $( rigVal a.viewTop ) $( rigVal a.follow )" "81 46 yes"
rigAssert "the next read brings two more entries, and the newest is in view at the end" "$( rigVal b.viewLines ) $( rigVal b.viewTop ) [$( rigPane b 37 )][$( rigPane b 38 )]" \
	"85 50 [ 02:00:42 magic-tester:][          💻 step 42 of the tester — execute job 42 · 1 s]"
rigAssert "with the focus on the pane, Up three times scrolls it up, and it follows no more" "$( rigVal up.focus ) $( rigVal up.viewTop ) $( rigVal up.follow ) [$( rigPane up 16 )]" "view 47 no [ 02:00:30 magic-tester:]"
rigCase stay
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions $rigSessionOne $rigRunTwo
turn 1
keys DOWN DOWN
wait view 30
wait feed 30
keys TAB UP UP UP
get up
copy $rigTmp/stay/more.rows $rigTmp/stay/rows.--manager-session-transcript-read --session-id $rigRunTwo --run
advance 11
wait feed 30
get b
show b
keys PGDN
get end
show end
RIGSCRIPT
rigAssert "the pane was scrolled up by three lines"                  "$( rigVal up.viewTop ) $( rigVal up.follow )" "43 no"
rigAssert "the next read brings two more entries: the lines in view do not move" "$( rigVal b.viewLines ) $( rigVal b.viewTop ) $( rigVal b.follow ) [$( rigPane b 16 )][$( rigPane b 38 )]" \
	"85 43 no [ 02:00:28 magic-tester:][ 02:00:39 magic-tester:]"
rigAssert "scrolled to its end it follows the newest line again"     "$( rigVal end.viewTop ) $( rigVal end.follow ) [$( rigPane end 38 )]" "50 yes [          💻 step 42 of the tester — execute job 42 · 1 s]"

echo "-- g switches the left pane to the raw log, and l back to the log --"
rigCase log
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions $rigSessionOne $rigRunTwo
turn 1
keys DOWN DOWN
wait view 30
wait feed 30
keys g
get pressed
show pressed
wait feed 30
get raw
show raw
keys l
wait feed 30
get back
show back
keys g
wait feed 30
keys UP
get other
wait feed 30
RIGSCRIPT
rigAssert "g on a Transcript takes the feed away at once, and asks for the raw log of that run, each time it is pressed for it" "$( rigVal pressed.rawLog ) $( rigVal pressed.viewLines ) $( rigPaneHolds pressed 'step' ) $( rigVal pressed.reading | LC_ALL=C tr ',' '\n' | grep -c '^feed:' ) $( rigCalled "--manager-session-transcript-read --session-id $rigRunTwo --run --log" )" "yes 0 0 1 2"
rigAssert "the pane shows the end of the raw log, and says what it shows" "$( rigVal raw.viewLines ) $( rigVal raw.follow ) [$( rigPane raw 2 )][$( rigPane raw 3 )][$( rigPane raw 33 )]" "30 yes [ Transcript [raw] [wrap]][ lines     the raw log, its session log][   -> tool: log line 30]"
rigAssert "l shows the feed again"                                   "$( rigVal back.rawLog ) [$( rigPane back 3 )][$( rigPane back 38 )]" "no [ lines     the feed, from its transcript][          💻 step 40 of the tester — execute job 40 · 1 s]"
rigAssert "the raw log is the choice of the user for the run of the screen: another item of the folder, which has no log, leaves it so" "$( rigVal other.selected ) $( rigVal other.rawLog )" "checklist.md yes"
rigCase sessionkeys
rigScript <<RIGSCRIPT
at @activity active-sessions
turn 1
wait sessions 30
keys DOWN g
turn
get s
RIGSCRIPT
rigAssert "g on a session or on an agent of it changes nothing: a raw log is a Transcript's" "$( rigVal s.selected ) $( rigVal s.rawLog ) $( rigVal s.viewMode )" "$rigSessionOne no summary"

echo "-- the left pane names the keys of the selected item --"
rigCase keys
rigScript <<RIGSCRIPT
at @activity active-sessions
turn 1
wait sessions 30
keys DOWN
wait view 30
get session
cells sessionKeys 37 1 83
cells sessionKeysStatus 39 0 120
handler kill
turn
cells builtKeys 37 1 83
cells builtKeysStatus 39 0 120
root launch
turn
get launch
cells launchKeys 37 1 83
at @activity closed-sessions
turn
wait sessions 30
keys DOWN
wait view 30
get lone
show lone
at @activity closed-sessions $rigSessionTwo $rigSessionTwo
turn
keys DOWN DOWN l
wait feed 30
show loneLog
RIGSCRIPT
rigAssert "a running session is selected: the pane names the key that acts on it, kill; the keys of the modes stand in the status line alone" "$( rigVal session.selected ) [$( rigKeysNamed sessionKeys )]" "$rigSessionOne [keys: k kill]"
rigAssert "and the same with another handler in the place of the kill" "[$( rigKeysNamed builtKeys )]" "[keys: k kill]"
rigAssert "Launchpad has neither"                               "$( rigVal launch.selected ) [$( rigVal launchKeys )]" "launch []"
rigAssert "a session a client founded says that its founder left no record, and the Transcript of its agent that it has no lines" "$( rigVal lone.selected ) $( rigPaneHolds lone 'founded  by a client, whose founder left no record' ) $( rigPaneHolds loneLog 'lines     none: this run has neither a transcript nor a session log' )" "$rigSessionTwo 1 1"
rigAssert "a finished session shows the total of the tokens it has eaten" "$( rigPaneHolds lone 'tokens   in 90, cache read 0, cache write 0, out 10, total' )" "1"

echo "-- a small pane: the head of a log is the line about its lines, and the summary scrolls --"
rigCase small
rigSize="120 16"
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions $rigSessionOne $rigSessionOne
turn 1
keys DOWN DOWN
wait view 30
wait feed 30
get s
show s
keys b
turn
get f
show f
keys TAB PGDN PGDN
get e
show e
RIGSCRIPT
rigSize=""
rigAssert "the pane has twelve lines, and the head of the log is the line about the lines alone, no more than half of it" "$( rigVal s.viewHeight ) $( rigVal s.viewHead )" "12 1"
rigAssert "the summary starts with the state of the agent, has no head, and scrolls down to what it was started for" "[$( rigPane f 3 )][$( rigPane f 4 )] $( rigVal f.viewHead ) $( rigPaneHolds f 'what moved, what is stuck.' ) $( rigPaneHolds e 'what moved, what is stuck.' )" "[  state      waiting][  status     spawn-started] 0 0 1"
rigAssert "and the newest line of the feed is in view under it"      "[$( rigPane s 5 )][$( rigPane s 6 )] $( rigVal s.follow ) $( rigVal s.spills )" "[ 02:10:00 magic-coordinator:][          ⏳ wait going idle] yes 0"

echo "-- the reads of one item wait until the selection has rested on it --"
rigCase rest
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions
turn 1
wait sessions 30
get up
at @activity active-sessions $rigSessionOne
turn
keys DOWN
get moved
advance 0.2
turn
get early
keys DOWN
advance 0.2
turn
get passed
advance 0.2
turn
get rested
wait view 30
wait feed 30
RIGSCRIPT
rigAssert "a row with nothing to read of it needs no rest"           "$( rigVal up.selected ) $( rigVal up.restLeft ) $( rigVal up.keyWait )" ".. 0.00 0.200"
rigAssert "the selection comes onto an agent: nothing of it is read yet, a quarter of a second is left" "$( rigVal moved.selected ) [$( rigVal moved.reading )] $( rigVal moved.restLeft )" "$rigSessionOne [] 0.25"
rigAssert "after a fifth of a second still nothing, and the screen waits for a key no longer than the rest lasts" "[$( rigVal early.reading )] $( rigVal early.restLeft ) $( rigVal early.keyWait )" "[] 0.05 0.055"
rigAssert "the selection moves on before the rest is over: the next item rests from then" "$( rigVal passed.selected ) [$( rigVal passed.reading )] $( rigVal passed.restLeft )" "$rigRunTwo [] 0.05"
rigAssert "once it has rested, its facts are read"                   "$( rigVal rested.reading ) $( rigVal rested.restLeft ) $( rigVal rested.keyWait )" "view:magic-team/activity/active-sessions/$rigSessionOne|record:$rigRunTwo 0.00 0.125"
rigAssert "the agent the selection ran over was never read"          "$( rigCalled "--manager-session-read --session-id $rigSessionOne --run" ) $( rigCalled "--manager-session-read --session-id $rigRunTwo --run" )" "0 1"
rigCase fro
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions $rigSessionOne
turn 1
wait sessions 30
keys DOWN DOWN DOWN UP DOWN UP DOWN UP
advance 0.2
turn
get back
advance 0.1
turn
get again
wait view 30
RIGSCRIPT
rigAssert "a selection that goes to and fro between two agents starts nothing while it moves" "$( rigVal back.selected ) [$( rigVal back.reading )] $( rigVal back.restLeft )" "$rigRunTwo [] 0.05"
rigAssert "where it comes to rest, that item is read"                "$( rigVal again.reading )" "view:magic-team/activity/active-sessions/$rigSessionOne|record:$rigRunTwo"
rigAssert "that one alone, once, for all those keys"                 "$( rigCalled "--manager-session-read --session-id $rigSessionOne --run" ) $( rigCalled "--manager-session-read --session-id $rigRunTwo --run" ) $( rigCalled "--manager-session-read --session-id $rigRunThree --run" ) $( rigCalls )" "0 1 0 2"

echo "-- an item selected again takes the answer it already gave within the period --"
rigCase again
rigScript <<RIGSCRIPT
mode log
at @activity active-sessions $rigSessionOne $rigSessionOne
turn 1
keys DOWN DOWN
wait view 30
wait feed 30
get first
keys DOWN
wait view 30
wait feed 30
get away
keys UP
get back
wait view 30
wait feed 30
get read
show r
advance 5
turn 3
wait feed 30
get later
RIGSCRIPT
rigAssert "a Transcript is selected and read, then the folder after it"  "$( rigVal first.selected ) $( rigVal first.viewLines ) $( rigVal away.selected )" "transcript 3 permissions"
rigAssert "the first is selected again, within the period of its read: its pane is new and empty" "$( rigVal back.selected ) $( rigVal back.viewLines )" "transcript 0"
rigAssert "it is read again at once, and shows its lines"            "$( rigVal read.viewLines ) $( rigPaneHolds r 'wait going idle' ) $( rigPaneHolds r 'lines     the feed, from its transcript' )" "3 1 1"
rigAssert "each read was asked once: the shared answer fills the pane again, and no more while it stays selected inside the period" "$( rigCalled "--manager-session-read --session-id $rigSessionOne --run" ) $( rigCalled "--manager-session-transcript-read --session-id $rigSessionOne --run" ) [$( rigVal later.reading )]" "1 1 []"

echo "-- a wider session row and a control row change nothing else the pane shows --"
## the wider forms: three more fields on each `session` row, and one `control` row after each `dispatch` row
rigWideDrawn(){ ## the case, "wide" for the wider rows -- what the screen draws of a session selected, then of an agent of it, then of a session with no record of its founder
	local widenFile
	rigCase "$1"
	for widenFile in "$MANAGER_SCREEN_RIG/rows" "$MANAGER_SCREEN_RIG"/rows.--manager-session-read* ; do
		[ "${2:-}" = "wide" ] && [ -f "$widenFile" ] || continue
		LC_ALL=C awk -F'\t' -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/manager/AgentsManagerScreenPaneWiden.awk" "$widenFile" > "$widenFile.wide" && mv -f "$widenFile.wide" "$widenFile"
	done
	rigScript <<RIGSCRIPT
at @activity active-sessions
turn 1
wait sessions 30
keys DOWN
advance 1
turn
wait view 30
wait feed 30
get s
show s
keys ENTER
keys DOWN DOWN
advance 1
turn
wait view 30
wait feed 30
get r
show r
at @activity closed-sessions
turn
keys DOWN
advance 1
turn
wait view 30
wait feed 30
get n
show n
RIGSCRIPT
	printf '%s\n' "$rigOut"
}
rigDrawnEight="$( rigWideDrawn eight )"
rigDrawnEleven="$( rigWideDrawn eleven wide )"
rigAssert "control: the fixtures of the second case hold the wider session rows and a control row in each read of a session, and the first holds none" \
	"$( cat "$rigTmp/eleven/rows" "$rigTmp/eleven"/rows.--manager-session-read* | awk -F'\t' '$1 == "session" { rowCount++ ; if ( NF == 11 ) wideCount++ ; } $1 == "control" && NF == 6 { controlCount++ ; } END { print rowCount + 0 ":" wideCount + 0 ":" controlCount + 0 ; }' ) $( cat "$rigTmp/eight/rows" "$rigTmp/eight"/rows.--manager-session-read* | awk -F'\t' '$1 == "session" && NF != 8 { wideCount++ ; } $1 == "control" { controlCount++ ; } END { print wideCount + 0 ":" controlCount + 0 ; }' )" "7:7:5 0:0"
rigAssert "control: the screen was driven through a session, an agent of it and a second session, read each, and drew each pane" "$( printf '%s\n' "$rigDrawnEight" | grep -c -e '^s|' -e '^r|' -e '^n|' | awk '{ print ( $1 >= 120 ) ? "drawn" : "not drawn: " $1 ; }' ) $( printf '%s\n' "$rigDrawnEight" | grep -c -F -- 'The daily of Monday:' | awk '{ print ( $1 >= 1 ) ? "read" : "not read" ; }' ) $( printf '%s\n' "$rigDrawnEight" | grep -c 'DRIVER-FAILED' )" "drawn read 0"
rigDrawnBut(){ ## a drawing -- without its control line, and without the puts and frames that line and the host clock change
	printf '%s\n' "$1" | LC_ALL=C grep -v -e '^[sn]|│ control  ' -e '^[srn]\.frames=' -e '^[srn]\.puts='
}
rigAssert "without them the line control of a session says - of what no row tells, and an agent has no such line" "$( printf '%s\n' "$rigDrawnEight" | grep -c -e '^s|│ control  -  ' ) $( printf '%s\n' "$rigDrawnEight" | grep -c -e '^n|│ control  -  ' ) $( printf '%s\n' "$rigDrawnEight" "$rigDrawnEleven" | grep -c -e '^r|│ control ' )" "1 1 0"
rigAssert "with them it says what the read of the session gave: a thread that lives with its pid, one that ended in order, and the state each stored" "$( printf '%s\n' "$rigDrawnEleven" | grep -c -F -e 's|│ control  alive, pid 4242; stored running, set 2026-10-12 16:58 +0000 (9h ago)  ' ) $( printf '%s\n' "$rigDrawnEleven" | grep -c -F -e 'n|│ control  none; stored finished, set 2026-10-11 14:51 +0000 (35h ago)  ' )" "1 1"
rigAssert "nothing else changes: but for that one line of the pane of a session, the screen asks the same reads and draws and reports cell for cell what it did without them" "$( [ "$( rigDrawnBut "$rigDrawnEleven" )" = "$( rigDrawnBut "$rigDrawnEight" )" ] && echo same || { echo differs ; diff <( rigDrawnBut "$rigDrawnEight" ) <( rigDrawnBut "$rigDrawnEleven" ) | sed -n 1,6p ; } ) $( cmp -s "$rigTmp/eight/calls" "$rigTmp/eleven/calls" && echo same-calls || { echo DIFF ; diff "$rigTmp/eight/calls" "$rigTmp/eleven/calls" | sed -n 1,6p | tr '\n' ';' ; } ) $( grep -c -e '--manager-session-read' "$rigTmp/eleven/calls" | awk '{ print ( $1 >= 3 ) ? "reads" : "no reads: " $1 ; }' )" "same same-calls reads"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PANE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PANE: OK (%d assertions, offline, stand-in terminal and stand-in dispatcher)\n' "$rigPassCount"
