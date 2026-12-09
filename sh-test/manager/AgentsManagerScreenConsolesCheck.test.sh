#!/usr/bin/env bash
## Behavioural check on the root `Consoles` of the manager screen (sh-lib/manager/LocalManagerScreen.py), run rather than read: the screen's own code runs through the stand-in terminal of the driver (check-fixtures/manager-screen.driver.py), and where it would call the dispatcher it calls a stand-in script (check-fixtures/manager-screen.tools.stub.sh) that notes each start and prints the fixture, rows in the form `--manager-console-list` prints (`console <key> <group> <label> <terminal> <directory> <word>...`).
## Held: the root list holds `Consoles` as a folder ahead of the settings, and `6` and the `Go` menu go there; its list is read only while it is shown; its rows stand in the order of the operation, each by its label with its group, a line that is no row left out; the left window shows what the folder holds and of the selected row its label, key, group, folder, command word by word and whether it needs a terminal; Enter gives the terminal to a child started from the words of the row as printed, in the row's folder with no shell, the status line says how it ended (status or signal) and the list is read again; a command that cannot be started says why in a box; the size the terminal has when the child has ended is the size the screen is drawn in; the three styles draw it.
## And on a pseudo-terminal, with the real screen and a stand-in console: before the child starts the screen has left its own mode (mouse not reported, the other screen left) and the child has the terminal in the shell's mode; while it runs the screen writes nothing; after a normal end, an end by a signal and a resize meanwhile, the screen is back, drawn whole in the size the terminal has then, with the mouse reported again, and at its own end the terminal is given back as it was. Offline: no operation of the real tooling is called, and no console of this machine is started.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigScreen in "$MDLT_ORIGIN"/myx/myx.distro-.local/sh-lib/*/LocalManagerScreen.py ; do break ; done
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
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenConsolesCheck )" || exit 1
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
## Four consoles in three groups, as the operation orders them, in a workspace whose path holds a blank: the shell (a word of its command holds blanks, another an underscore), a console of the agents, two of the distro (the second needs no terminal and has the words `-` and `_`), and two lines that are no row of a console (one of another name, one too short to hold a command).
rigRows="$rigTmp/fixture" ; mkdir -p "$rigRows"
{
	rigRow console bash shell Bash_Shell terminal "/rig/ws rig" /usr/bin/env "MMDAPP=/rig/ws rig" "REASON=the shell of the workspace, by its own name." /rig/sh_x --rcfile "/rig/ws rig/rc_file" -i
	rigRow console claude-native agents Claude_Native_Console terminal "/rig/ws rig" "/rig/ws rig/DistroAgentsConsole.sh" --cli claude-native
	rigRow console source distro Source_Console terminal "/rig/ws rig" "/rig/ws rig/DistroSourceConsole.sh"
	rigRow console plain distro Plain_Tool - "/rig/ws rig" /rig/tool_x - _
	rigRow other thing of another name
	rigRow console short distro Too_Short terminal "/rig/ws rig"
} > "$rigRows/rows.--manager-console-list"
rigRow counters 0 0 0 0 0 0.42 > "$rigRows/rows"
## A fresh rig for one case: a copy of the fixtures, no call noted yet.
rigCase(){ ## name
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	cp "$rigRows"/* "$MANAGER_SCREEN_RIG/"
	: > "$MANAGER_SCREEN_RIG/calls"
	: > "$MANAGER_SCREEN_RIG/words"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
}
rigScript(){ ## the commands of the driver on standard input, after the ones that name the stand-in, the time and the size; what it printed is kept in rigOut
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize %s\nroot active-sessions\n' "$rigTools" "${rigSize:-120 40}" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigPane(){ ## tag, line counted from 1 -- the left pane's part of that line of the screen, without the spaces at its end
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C sed -n "${2}p" | LC_ALL=C sed -e "s/^$1|//" -e 's/^┌\(─\)* \(.*\) \(─\)*┐.*$/ \2/' -e 's/^╔\(═\)* \(.*\) \(═\)*╗.*$/ \2/' -e 's/^│/ /' -e 's/^║/ /' -e 's/│.*$//' -e 's/║.*$//' -e 's/  *$//'
}

echo "-- Consoles is a root, a folder, and lists what the operation gives --"
rigCase list
rigScript <<'RIGSCRIPT'
root places
turn
wait sessions 30
show rootShown
root consoles
turn 3
advance 11
wait sessions 30
wait focus 30
get on
roles o
keys ENTER
wait list 30
turn
get in
border title 1 84 120
cells bar 0 0 40
cells row1 2 85 119
cells row2 3 85 119
cells row3 4 85 119
cells row4 5 85 119
cells row5 6 85 119
cells row6 7 85 119
show u
cells upStatus 39 0 120
keys BACKSPACE
turn
get root
keys 5
turn
get six
keys m
turn
show g
RIGSCRIPT
rigRootLine(){ ## text -- the number of the line of the screen, as first shown, that holds the text
	printf '%s\n' "$rigOut" | LC_ALL=C grep '^rootShown|' | LC_ALL=C grep -n -F -- "$1" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d: -f1
}
rigAssert "the root list holds it after the locations and ahead of the settings, as a folder, whatever other roots stand between" "$( [ "$( rigRootLine 'Locations (Places)' )" -lt "$( rigRootLine ' Consoles  ' )" ] && [ "$( rigRootLine ' Consoles  ' )" -lt "$( rigRootLine ' Settings  ' )" ] && echo in-that-order ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^rootShown|' | LC_ALL=C grep -F ' Consoles  ' | LC_ALL=C grep -c -F '►' )" "in-that-order 1"
rigAssert "not entered: its list is read once the selection has rested on its row, and the left window then holds what the folder holds" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^on.selected=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^on.reading=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^on.viewLines=//p" | LC_ALL=C sed -n 1p )" "consoles [] 12"
rigAssert "Enter enters it, and its list is read by the operation with no argument" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^in.path=//p" | LC_ALL=C sed -n 1p ) $( LC_ALL=C grep -c -x -F -- --manager-console-list "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -v -x -e '--manager-session-list' -e '--manager-console-list' -e '--manager-place-list' "$MANAGER_SCREEN_RIG/calls" || : )" "consoles 1 0"
rigAssert "its window is titled by its name, without the dots"       "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^title=//p" | LC_ALL=C sed -n 1p )]" "[Consoles]"
rigAssert "the rows stand in the order of the operation, each by its label with its group at the end" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^row1=//p" | LC_ALL=C sed -n 1p )][$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^row2=//p" | LC_ALL=C sed -n 1p )][$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^row3=//p" | LC_ALL=C sed -n 1p )][$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^row4=//p" | LC_ALL=C sed -n 1p )][$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^row5=//p" | LC_ALL=C sed -n 1p )]" \
	"[>..][ Bash Shell                  shell][ Claude Native Console      agents][ Source Console             distro][ Plain Tool                 distro]"
rigAssert "a line that is no row of a console, and one too short to hold a command, is left out" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^in.rows=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^row6=//p" | LC_ALL=C sed -n 1p )]" "5 []"
rigAssert "on the row that goes up the left window shows the folder itself: every one as a table, nothing above it, and no sentence of what Enter does" "[$( rigPane u 2 )][$( rigPane u 3 | LC_ALL=C sed 's/  */ /g' )]" \
	"[ Consoles [wrap]][ CONSOLE GROUP COMMAND]"
rigAssert "the menu Console is in the bar in this view"              "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^bar=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^upStatus=//p" | LC_ALL=C sed -n 1p )]" "[ ≡  Go  Console  View  Help] [ ENTER Open  BSP Up  a Active  / Filter  u Read  m Menu  ^X Exit  TAB Window  ? Help  w Cut  t Sort]"
rigAssert "Left goes back to the root, onto its row, and 5 goes there from anywhere" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^root.path=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^root.selected=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^six.path=//p" | LC_ALL=C sed -n 1p )]" "[] consoles [consoles]"
rigAssert "the Go menu holds it with its key"                        "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^g|" | LC_ALL=C grep -c -F -- '│ Consoles                 5 │' || : )" 1

echo "-- the left window shows the selected console --"
rigCase shown
rigScript <<'RIGSCRIPT'
turn
keys 5
wait list 30
keys DOWN
turn
show c
border cTitle 1 0 84
cells cKeys 37 1 83
cells cStatus 39 0 120
get c
keys m RIGHT
turn
show m
keys ESC DOWN DOWN DOWN
turn
show p
RIGSCRIPT
rigAssert "its title is its label, and under it its label as its head, its key and its group" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^cTitle=//p" | LC_ALL=C sed -n 1p )][$( rigPane c 3 )][$( rigPane c 4 )][$( rigPane c 5 )]" "[Bash Shell [wrap]][ Bash Shell][  key        bash][  group      shell]"
rigAssert "the folder it is started in, as it is written"            "[$( rigPane c 6 )]" "[  directory  /rig/ws rig]"
rigAssert "its command as it will be run, word by word: a word with a blank stands between quotes" "[$( rigPane c 7 )][$( rigPane c 8 )][$( rigPane c 9 )]" \
	"[  command    /usr/bin/env 'MMDAPP=/rig/ws rig' 'REASON=the shell of the workspace,][             by its own name.' /rig/sh_x --rcfile '/rig/ws rig/rc_file' -i][  terminal   yes, on its input and its output]"
rigAssert "no sentence of what Enter does: its key stands in the status line, and the pane has no keys line of its own" "[$( rigPane c 10 )][$( rigPane c 11 )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^cKeys=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^cStatus=//p" | LC_ALL=C sed -n 1p )]" \
	"[][] [] [ ENTER Start  BSP Up  a Active  / Filter  u Read  m Menu  ^X Exit  TAB Window  ? Help  w Cut]"
rigAssert "nothing was read for it but the list, and nothing spills" "$( LC_ALL=C grep -c -x -F -- --manager-console-list "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -v -x -e '--manager-session-list' -e '--manager-console-list' -e '--manager-place-list' "$MANAGER_SCREEN_RIG/calls" || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^c.spills=//p" | LC_ALL=C sed -n 1p )" "1 0 0"
rigAssert "the menu Console holds the start, with its key"           "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^m|" | LC_ALL=C grep -c -F -- '│ Start  ENTER │' || : )" 1
rigAssert "one that needs no terminal says so, and its words stand as they are" "[$( rigPane p 7 )][$( rigPane p 8 )]" "[  command    /rig/tool_x - _][  terminal   no]"

echo "-- Enter gives the terminal to a child, started from the words of the row as they are --"
rigCase enter
rigScript <<'RIGSCRIPT'
turn
keys 5
wait list 30
keys DOWN
turn
get before
child 3
keys ENTER
get a
said aLine
wait list 30
turn
get after
RIGSCRIPT
rigAssert "until Enter no child is started"                          "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^before.children=//p" | LC_ALL=C sed -n 1p )" 0
rigAssert "Enter starts one child, from the words as they were printed: a word with a blank is one word" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.children=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.childWords=//p" | LC_ALL=C sed -n 1p )" \
	"1 [/usr/bin/env][MMDAPP=/rig/ws rig][REASON=the shell of the workspace, by its own name.][/rig/sh_x][--rcfile][/rig/ws rig/rc_file][-i]"
rigAssert "in the folder of the row, as it was printed"              "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.childDirectory=//p" | LC_ALL=C sed -n 1p )]" "[/rig/ws rig]"
rigAssert "how it ended stands above the command line, by its status" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.notice=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.dialog=//p" | LC_ALL=C sed -n 1p )]" "[Bash Shell: ended with status 3] []"
rigAssert "the selection stays, and the list is read again"          "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^after.selected=//p" | LC_ALL=C sed -n 1p ) $( LC_ALL=C grep -c -x -F -- --manager-console-list "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -v -x -e '--manager-session-list' -e '--manager-console-list' -e '--manager-place-list' "$MANAGER_SCREEN_RIG/calls" || : )" "bash 2 0"
rigCase ends
rigScript <<'RIGSCRIPT'
turn
keys 5
wait list 30
keys DOWN DOWN DOWN DOWN
child 0
keys ENTER
get plain
said plainLine
keys UP UP
child -15
keys ENTER
get b
said bLine
RIGSCRIPT
rigAssert "words that are - and _ are given as they are"             "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^plain.childWords=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^plain.notice=//p" | LC_ALL=C sed -n 1p )]" "[/rig/tool_x][-][_] [Plain Tool: ended with status 0]"
rigAssert "a child that a signal ended: the outcome says which, and the screen lives on" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^b.children=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^b.notice=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^b.quit=//p" | LC_ALL=C sed -n 1p )" "2 [Claude Native Console: ended by signal 15 (SIGTERM)] no"

echo "-- a command that cannot be started says why in a box; the size the terminal has afterwards is taken --"
rigCase fails
rigScript <<'RIGSCRIPT'
turn
keys 5
wait list 30
keys DOWN DOWN
child missing
keys ENTER
get m
box x
keys ENTER
get closed
child 0 90 24
keys ENTER
get sized
show s
said sLine
keys TAB ENTER
get tab
RIGSCRIPT
rigAssert "a box says it whole: what, where, the command, and why"   "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^m.dialogTitle=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^m.dialogHolds=//p" | LC_ALL=C sed -n 1p )]" \
	"[It did not start] [console: Claude Native Console / directory: /rig/ws rig / command: '/rig/ws rig/DistroAgentsConsole.sh' --cli claude-native / [Errno 2] No such file or directory: '/rig/ws rig/DistroAgentsConsole.sh']"
rigAssert "and the status line says nothing of an end"               "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^m.notice=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^closed.dialog=//p" | LC_ALL=C sed -n 1p )]" "[] []"
rigAssert "the terminal was resized while the child ran: the screen is drawn in the size it has now" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sized.columns=//p" | LC_ALL=C sed -n 1p )x$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sized.lines=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sized.layout=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sized.spills=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '^s|' ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sized.notice=//p" | LC_ALL=C sed -n 1p )]" \
	"90x24 ok 0 24 [Claude Native Console: ended with status 0]"
rigAssert "with the keys on the left window Enter starts nothing"    "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sized.children=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^tab.children=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^tab.focus=//p" | LC_ALL=C sed -n 1p )" "2 2 view"

echo "-- the three styles draw it --"
for rigStyle in tv bw magic ; do
	rigCase "style-$rigStyle"
	rigScript <<RIGSCRIPT
style $rigStyle
turn
keys 5
wait list 30
keys DOWN
turn
show c
child 5
keys ENTER
get a
RIGSCRIPT
	rigAssert "$rigStyle: the list, the left window, and Enter starts the child" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^c|" | LC_ALL=C grep -c -F -- ' Claude Native Console ' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^c|" | LC_ALL=C grep -c -F -- 'directory  /rig/ws rig' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.children=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.notice=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.spills=//p" | LC_ALL=C sed -n 1p )" \
		"1 1 1 [Bash Shell: ended with status 5] 0"
done

echo "-- on a pseudo-terminal: the real screen gives the terminal to a stand-in console and takes it back --"
## The stand-in console notes what it was started with and what it found, says that it is up, and ends as its first word says: `exit` after a line was typed to it, with status 7; `signal`, by a signal it raises on itself; `resize` after a line was typed to it, with status 0, noting the size the terminal has then.
cat > "$rigTmp/standin.py" <<'RIGSTANDIN'
import os, signal, sys, termios
standHow, standFacts = sys.argv[1], sys.argv[2]
standMode = termios.tcgetattr(0)[3]
with open(standFacts, "w") as standOut:
    standOut.write("argv=%s\n" % "".join("[%s]" % standWord for standWord in sys.argv[3:]))
    standOut.write("cwd=%s\n" % os.getcwd())
    standOut.write("tty=%s\n" % ("yes" if os.isatty(0) and os.isatty(1) else "no"))
    standOut.write("cooked=%s\n" % ("yes" if standMode & termios.ICANON and standMode & termios.ECHO else "no"))
    standOut.write("size=%dx%d\n" % tuple(os.get_terminal_size(1)))
sys.stdout.write("STANDIN-UP\n")
sys.stdout.flush()
if standHow == "signal":
    sys.stdout.write("STANDIN-END\n")
    sys.stdout.flush()
    signal.raise_signal(signal.SIGTERM)
sys.stdin.readline()
with open(standFacts, "a") as standOut:
    standOut.write("sizeAtEnd=%dx%d\n" % tuple(os.get_terminal_size(1)))
sys.stdout.write("STANDIN-END\n")
sys.stdout.flush()
sys.exit(7 if standHow == "exit" else 0)
RIGSTANDIN
mkdir -p "$rigTmp/ws rig"
printf '#!/usr/bin/env bash\nexec bash %q "$@"\n' "$rigTools" > "$rigTmp/tools" ; chmod +x "$rigTmp/tools"
rigPtyCase(){ ## name, how the stand-in ends
	rigCase "$1"
	rigRow console standin alpha_bravo_charlie_delta_echo_foxtrot_golf_hotel_india_juliet_kilo_lima_mike_november_oscar_papa_quebec_romeo Rig_Standin terminal "$rigTmp/ws rig" "$rigPython" -I -B "$rigTmp/standin.py" "$2" "$MANAGER_SCREEN_RIG/facts" "a word" _ - > "$MANAGER_SCREEN_RIG/rows.--manager-console-list"
}
rigPty(){ ## the keys -- what the driver says of the run is kept in rigOut
	rigOut="$( MANAGER_SCREEN_PTY_TRACE="$rigTrace" "$rigPython" -I -B "$rigDriver" "$rigScreen" pty 100 30 "Consoles" "$1" 60 -- "$rigPython" -I -B "$rigScreen" --workspace "$rigTmp/ws rig" --tools "$rigTmp/tools" 2>&1 )"
}
## What the trace says of a run, by where the stand-in said it was up and that it ends: how the mouse and the other screen stood when it came up, how many times the screen wrote either while it ran, what came after its end (the other screen entered, the mouse reported, the status line, the left window broken as 100 columns or 70 break it), and how the two stood at the very end.
rigTraced(){
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.trace=//p" | LC_ALL=C sed -n 1p | LC_ALL=C awk '{
		for ( fieldNo = 1 ; fieldNo <= NF ; fieldNo++ ) {
			if ( $fieldNo == "up" ) { phaseNo = 1 ; beforeText = mouseState "/" otherState ; continue ; }
			if ( $fieldNo == "end" ) { phaseNo = 2 ; continue ; }
			if ( $fieldNo == "on" || $fieldNo == "off" ) { mouseState = $fieldNo ; if ( phaseNo == 1 ) { duringCount++ ; } if ( phaseNo == 2 && $fieldNo == "on" ) { afterOnSeen = 1 ; } ; }
			if ( $fieldNo == "in" || $fieldNo == "out" ) { otherState = $fieldNo ; if ( phaseNo == 1 ) { duringCount++ ; } if ( phaseNo == 2 && $fieldNo == "in" ) { afterInSeen = 1 ; } ; }
			if ( phaseNo == 2 && afterInSeen && ( $fieldNo == "said" || $fieldNo == "wide" || $fieldNo == "narrow" ) ) { afterText = afterText " " $fieldNo ; }
		}
		print "up at " beforeText ", " duringCount + 0 " while it ran, then" ( afterInSeen ? " in" : "" ) ( afterOnSeen ? " on" : "" ) afterText ", at the end " mouseState "/" otherState ;
	}'
}
rigTrace='on=1000h|off=1000l|in=\e[?1049h|out=\e[?1049l|up=STANDIN-UP|end=STANDIN-END|said=ended with status 7|wide=echo foxtrot golf|narrow=hotel india juliet'
rigPtyCase pty-exit exit
rigPty '5\p\aStandin\a\eOB\p\r\p\aSTANDIN-UP\ago\r\p\aended with status 7\a\x18'
rigAssert "a normal end: the screen came up, ended by its own key with status 0, and gave the terminal back as it was" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.frame=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.rc=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.left=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.modeBack=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.errorAfterLeft=//p" | LC_ALL=C sed -n 1p )" "yes 0 yes yes none"
rigAssert "the child was started from its words as they are, in its folder, with no shell" "$( LC_ALL=C sed -n "s/^argv=//p" "$MANAGER_SCREEN_RIG/facts" 2> /dev/null | LC_ALL=C sed -n 1p ) [$( LC_ALL=C sed -n "s/^cwd=//p" "$MANAGER_SCREEN_RIG/facts" 2> /dev/null | LC_ALL=C sed -n 1p )]" "[a word][_][-] [$rigTmp/ws rig]"
rigAssert "it had the terminal, in the shell's mode, in its size"    "$( LC_ALL=C sed -n "s/^tty=//p" "$MANAGER_SCREEN_RIG/facts" 2> /dev/null | LC_ALL=C sed -n 1p ) $( LC_ALL=C sed -n "s/^cooked=//p" "$MANAGER_SCREEN_RIG/facts" 2> /dev/null | LC_ALL=C sed -n 1p ) $( LC_ALL=C sed -n "s/^size=//p" "$MANAGER_SCREEN_RIG/facts" 2> /dev/null | LC_ALL=C sed -n 1p )" "yes yes 100x30"
rigAssert "the screen had left its mode before the child came up, wrote nothing while it ran, and was drawn whole after it with its status" "$( rigTraced )" "up at off/out, 0 while it ran, then in on wide said, at the end off/out"
rigAssert "and the list was read again after it"                     "$( [ "$( LC_ALL=C grep -c -x -F -- --manager-console-list "$MANAGER_SCREEN_RIG/calls" || : )" -ge 2 ] && echo yes || echo "no ($( LC_ALL=C grep -c -x -F -- --manager-console-list "$MANAGER_SCREEN_RIG/calls" || : ))" )" "yes"
rigTrace='on=1000h|off=1000l|in=\e[?1049h|out=\e[?1049l|up=STANDIN-UP|end=STANDIN-END|said=ended by signal 15'
rigPtyCase pty-signal signal
rigPty '5\p\aStandin\a\eOB\p\r\p\aended by signal 15\a\x18'
rigAssert "an end by a signal: the screen does not end with its child, and gives the terminal back at its own end" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.frame=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.rc=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.left=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.modeBack=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.errorAfterLeft=//p" | LC_ALL=C sed -n 1p )" "yes 0 yes yes none"
rigAssert "it is back after the child, and says which signal ended it" "$( rigTraced )" "up at off/out, 0 while it ran, then in on said, at the end off/out"
rigTrace='on=1000h|off=1000l|in=\e[?1049h|out=\e[?1049l|up=STANDIN-UP|end=STANDIN-END|said=ended with status 0|wide=echo foxtrot golf|narrow=hotel india juliet'
rigPtyCase pty-resize resize
rigPty '5\p\aStandin\a\eOB\p\r\p\aSTANDIN-UP\a\z70x24\pgo\r\p\aended with status 0\a\x18'
rigAssert "a terminal resized while the child ran: the child saw both sizes, and the screen ended as ever" "$( LC_ALL=C sed -n "s/^size=//p" "$MANAGER_SCREEN_RIG/facts" 2> /dev/null | LC_ALL=C sed -n 1p ) $( LC_ALL=C sed -n "s/^sizeAtEnd=//p" "$MANAGER_SCREEN_RIG/facts" 2> /dev/null | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.rc=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.left=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pty.modeBack=//p" | LC_ALL=C sed -n 1p )" "100x30 70x24 0 yes yes"
rigAssert "the screen is back in the size the terminal has now: its left window breaks as 70 columns break it" "$( rigTraced )" "up at off/out, 0 while it ran, then in on narrow said, at the end off/out"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN CONSOLES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_CONSOLES: OK (%d assertions, offline, stand-in terminal, stand-in dispatcher and a stand-in console on a pseudo-terminal)\n' "$rigPassCount"
