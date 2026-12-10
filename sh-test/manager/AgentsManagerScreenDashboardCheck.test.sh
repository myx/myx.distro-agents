#!/usr/bin/env bash
## Check on the root `Dashboard (Monitor)` of the manager screen (LocalManagerScreen.py), run through the stand-in terminal of the driver (check-fixtures/manager-screen.driver.py) and a stand-in dispatcher (check-fixtures/manager-screen.tools.stub.sh) that prints rows `block <block> <label> <figures>` and `figure <block> <figure> <label> <value> <unit> <level> <share>`.
## Held: the dashboard is the first row of the root and is read on the period while its root is selected or opened; each block is a box with its label in its border and a line a figure; values show short, in the palette entry of their level or by a mark and bold; shares have a bar; blocks stand side by side or one under another; Enter opens the blocks as rows; a submenu holds panels; panels have no cut mode; an operation that gives no block or fails says so.
## Offline: no operation of the real tooling is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigScreen in "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib"/*/LocalManagerScreen.py ; do break ; done
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/*/LocalManagerScreen.py"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.driver.py" ] || rigRefuse "the driver of the screen tests is missing: $MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.driver.py"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.tools.stub.sh" ] || rigRefuse "the stand-in for the dispatcher is missing: $MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.tools.stub.sh"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenDashboardCheck )" || exit 1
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
## Three blocks no tooling prints, with figures of every level, unknown units and extra fields, a value too long for a line, and three lines that are no row of the dashboard.
rigRowsDir="$rigTmp/fixture" ; mkdir -p "$rigRowsDir"
{
	printf '%s\t%s\t%s\t%s\n' block alpha Alpha_Block 4
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure alpha a-plain Plain_Count 1234567 count - -
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure alpha a-ok Good_One yes - ok -
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure alpha a-warn Warned_Size 129011712 bytes warn -
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure alpha a-bad Bad_Age 8863 seconds bad -
	printf '%s\t%s\t%s\t%s\n' block beta Beta_Block 3
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure beta b-share Share_Used 663234043904 bytes ok 70
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure beta b-long A_Figure_With_A_Long_Label 12 count - 33
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure beta b-odd Odd_Unit 3.5 furlongs strange - one-field-more
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure ghost g-one Of_No_Block 1 count - -
	printf '%s\t%s\t%s\t%s\t%s\n' other thing of another name
	printf '%s\t%s\t%s\t%s\t%s\n' block gamma Gamma_Block 1 one-field-more
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure gamma c-path Root_Path /rig/some/where/far/away/a/long/path/that/fits/no/small/box/END - - -
	printf '%s\t%s\n' block short
} > "$rigRowsDir/rows.--manager-dashboard-read"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' counters 3 1 2 4 5 0.42 righost > "$rigRowsDir/rows"
## A fresh rig for one case: a copy of the fixtures, no call noted yet.
rigCase(){ ## name
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	cp "$rigRowsDir"/* "$MANAGER_SCREEN_RIG/"
	: > "$MANAGER_SCREEN_RIG/calls"
	: > "$MANAGER_SCREEN_RIG/words"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
}
rigScript(){ ## the commands of the driver on standard input, after the ones that name the stand-in, the time and the size -- what the driver printed
	{ printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize %s\nroot dashboard\n' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.tools.stub.sh" "${rigSize:-120 40}" ; cat ; } | "$rigPython" -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.driver.py" "$rigScreen" script 2>&1 || printf 'DRIVER-FAILED rc=%s\n' "$?"
}
rigLookAt(){ ## tag of the screen as text, tag of the same screen as looks, text -- how the cells that text stands in are drawn, on the first line that holds it
	RIG_OUT="$rigOut" "$rigPython" -I -B -c '
import os, sys
showTag, looksTag, wantText = sys.argv[1:4]
outLines = os.environ["RIG_OUT"].split("\n")
shownLines = [screenLine[len(showTag) + 1:] for screenLine in outLines if screenLine.startswith(showTag + "|")]
drawnLines = [screenLine[len(looksTag) + 1:] for screenLine in outLines if screenLine.startswith(looksTag + "|")]
for lineNo, screenLine in enumerate(shownLines):
    textAt = screenLine.find(wantText)
    if textAt >= 0:
        print(drawnLines[lineNo][textAt:textAt + len(wantText)])
        break
' "$1" "$2" "$3"
}

echo "-- the screen starts on the dashboard: the first row of the root, read at once, drawn as blocks"
rigCase start
rigOut="$( rigScript <<'EOF'
workspace /rig/ws-rig
turn
get first
wait list 5
wait sessions 5
show a
roles ar
get a
border title 1 0 84
border leftFoot 38 0 84
border listFoot 38 84 120
EOF
)"
rigAssert "the screen starts on the first row of the root, which is the dashboard" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^first.index=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^first.selected=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^first.selectedLabel=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^first.path=//p" | LC_ALL=C sed -n 1p )]" "0 dashboard [Dashboard (Monitor)] []"
rigAssert "its operation is called at once, with no argument, though the root is not opened" "$( LC_ALL=C grep -c -x -F -- --manager-dashboard-read "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -- '^--manager-dashboard-read' "$MANAGER_SCREEN_RIG/calls" | LC_ALL=C grep -c -v -x -- '--manager-dashboard-read' || : )" "1 0"
rigAssert "the left window is titled by it, and nothing failed" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^title=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.failed=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.dialog=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.spills=//p" | LC_ALL=C sed -n 1p )" "[Dashboard (Monitor) [wrap]] [] [] 0"
rigAssert "a block is a box with its label in its top border" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '┌─ Alpha Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '┌─ Beta Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '┌─ Gamma Block ─' || : )" "1 1 1"
rigAssert "a figure is a line of its box: its label at the left, its value at the right" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '│ Plain Count ' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- ' 1.2M │' || : )" "1 1"
rigAssert "a count, a size and a span of time show short; a word shows as it is" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -F -- 'Plain Count' | LC_ALL=C grep -c -F -- ' 1.2M │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -F -- 'Warned Size' | LC_ALL=C grep -c -F -- ' 123.0M │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -F -- 'Bad Age' | LC_ALL=C grep -c -F -- ' 2h 27m │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -F -- 'Good One' | LC_ALL=C grep -c -F -- ' yes │' || : )" "1 1 1 1"
rigAssert "a value of a unit nobody declared shows as it is printed, and a row with a field more is taken" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -F -- 'Odd Unit' | LC_ALL=C grep -c -F -- ' 3.5 │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- 'one-field-more' || : )" "1 0"
rigAssert "a figure of a block that was not printed, a line of another name and a block too short are left out" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- 'Of No Block' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- 'another name' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- 'short' || : )" "0 0 0"
rigAssert "a share has a bar of ten cells and its hundredths beside its value" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -F -- 'Share Used' | LC_ALL=C grep -c -F -- ' 617.7G ■■■■■■■▒▒▒  70% │' || : )" "1"
rigAssert "where they have no room beside the value, the bar stands under the figure, as wide as the box" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -F -- 'A Figure With A Long Label' | LC_ALL=C grep -c -F -- ' 12 │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '│ ■■■■■■■■■■▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒  33% │' || : )" "1 1"
rigAssert "a value longer than a line stands under its label whole, on as many lines as it takes, and nothing of it is cut" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '│ Root Path  ' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '│ /rig/some/where/far/away/a/long/path │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '│ /that/fits/no/small/box/END  ' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '…' || : )" "1 1 1 0"
rigAssert "the label of a block stands out, and a value with no level too" "$( rigLookAt a ar 'Alpha Block' ) $( rigLookAt a ar '1.2M' )" "BBBBBBBBBBB BBBB"
rigAssert "a value stands in the palette entry of its level: well, to look at, bad" "$( rigLookAt a ar 'yes' ) $( rigLookAt a ar '123.0M' ) $( rigLookAt a ar '2h 27m' )" "kkk WWWWWW XXXXXX"
rigAssert "the bar of a share is drawn in the level of its figure, and what is left of it of less weight" "$( rigLookAt a ar '■■■■■■■▒▒▒' )" "kkkkkkkDDD"
rigAssert "with colours no mark stands ahead of a value" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '! 123.0M' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^a|" | LC_ALL=C grep -c -F -- '+ yes' || : )" "0 0"
rigAssert "the borders of the two windows are plain: no counters, no load, though the row of counters was read" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^leftFoot=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^listFoot=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^a.counters=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c 'load=0.42' )" "[] [] 1"

echo "-- with no colours a mark and bold tell the level"
rigCase bw
rigOut="$( rigScript <<'EOF'
style bw
turn
wait list 5
show b
looks bl
get b
EOF
)"
rigAssert "the mark of its level stands ahead of a value" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^b|" | LC_ALL=C grep -F -- 'Good One' | LC_ALL=C grep -c -F -- ' + yes │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^b|" | LC_ALL=C grep -F -- 'Warned Size' | LC_ALL=C grep -c -F -- ' ! 123.0M │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^b|" | LC_ALL=C grep -F -- 'Bad Age' | LC_ALL=C grep -c -F -- ' !! 2h 27m │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^b|" | LC_ALL=C grep -F -- 'Plain Count' | LC_ALL=C grep -c -F -- '  1.2M │' || : )" "1 1 1 1"
rigAssert "and bold tells it: one to look at is bold, a bad one bold in reverse, one that is well plain" "$( rigLookAt b bl '! 123.0M' ) $( rigLookAt b bl '!! 2h 27m' ) $( rigLookAt b bl '+ yes' ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^b.spills=//p" | LC_ALL=C sed -n 1p )" "BBBBBBBB HHHHHHHHH ..... 0"

echo "-- a grid that fills the window: side by side where it is wide, one under another where it is narrow"
rigCase wide
rigOut="$( rigSize="160 40" rigScript <<'EOF'
turn
wait list 5
show w
get w
EOF
)"
rigAssert "in a wide window the three blocks stand side by side" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^w|" | LC_ALL=C grep -F -- '┌─ Alpha Block ─' | LC_ALL=C grep -c -F -- '┌─ Beta Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^w|" | LC_ALL=C grep -F -- '┌─ Beta Block ─' | LC_ALL=C grep -c -F -- '┌─ Gamma Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^w.spills=//p" | LC_ALL=C sed -n 1p )" "1 1 0"
rigAssert "and the last box ends where the window ends, less one cell" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^w|' | LC_ALL=C grep -c -F -- '─┐ │║' )" "1"
rigCase narrow
rigOut="$( rigSize="80 24" rigScript <<'EOF'
turn
wait list 5
show n
get n
style magic
turn
show c
get c
EOF
)"
rigAssert "in a narrow one they stand one under another, and nothing is drawn past the window" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^n|" | LC_ALL=C grep -F -- '┌─ Alpha Block ─' | LC_ALL=C grep -c -F -- '┌─ Beta Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^n|" | LC_ALL=C grep -c -F -- '┌─ Alpha Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^n.spills=//p" | LC_ALL=C sed -n 1p )" "0 1 0"
rigAssert "Magic draws the same blocks, a level in its colours" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^c|" | LC_ALL=C grep -c -F -- '┌─ Alpha Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^c|" | LC_ALL=C grep -F -- 'Warned Size' | LC_ALL=C grep -c -F -- ' 123.0M │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^c.spills=//p" | LC_ALL=C sed -n 1p )" "1 1 0"

echo "-- Enter opens it: the blocks are its rows; the row that goes up shows it whole, a block's row that block"
rigCase opened
rigOut="$( rigScript <<'EOF'
turn
wait list 5
keys ENTER
turn
get in
show in
border inTitle 1 0 84
keys DOWN
turn
get alpha
show alpha
border alphaTitle 1 0 84
keys DOWN DOWN
turn
show gamma
get gamma
keys BACKSPACE
turn
get out
EOF
)"
rigAssert "Enter opens the root: the row that goes up, then a row a block, in the order of the operation" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^in.path=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^in.rows=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^in.selected=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^in|' | LC_ALL=C sed -n -e 's/^.*║.\(Alpha Block\).*$/\1/p' -e 's/^.*║.\(Beta Block\).*$/\1/p' -e 's/^.*║.\(Gamma Block\).*$/\1/p' | LC_ALL=C tr '\n' ',' )" "dashboard 4 .. Alpha Block,Beta Block,Gamma Block,"
rigAssert "a block's row ends with the worst level of its figures, where one is worse than well" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^in|' | LC_ALL=C grep -c 'Alpha Block  *bad║' ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^in|' | LC_ALL=C grep -c 'Beta Block  *║' )" "1 1"
rigAssert "on the row that goes up the left window shows the dashboard itself, whole" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^inTitle=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^in|" | LC_ALL=C grep -c -F -- '┌─ Alpha Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^in|" | LC_ALL=C grep -c -F -- '┌─ Beta Block ─' || : )" "[Dashboard (Monitor) [wrap]] 1 1"
rigAssert "on the row of a block it shows that block alone, as wide as the window" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^alpha.selected=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^alphaTitle=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^alpha|" | LC_ALL=C grep -c -F -- '┌─ Alpha Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^alpha|" | LC_ALL=C grep -c -F -- '┌─ Beta Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^alpha.viewLines=//p" | LC_ALL=C sed -n 1p )" "alpha [Alpha Block [wrap]] 1 0 6"
rigAssert "there a long value has the room to stand beside its label" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^gamma.selected=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^gamma|" | LC_ALL=C grep -F -- '│ Root Path ' | LC_ALL=C grep -c -F -- ' /rig/some/where/far/away/a/long/path/that/fits/no/small/box/END │' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^gamma.spills=//p" | LC_ALL=C sed -n 1p )" "gamma 1 0"
rigAssert "Backspace goes back to the root, onto its row" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^out.path=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^out.selected=//p" | LC_ALL=C sed -n 1p )" "[] dashboard"

echo "-- a submenu a subsystem registers: a row of the Dashboard after its blocks, which opens a level of its own"
rigCase submenu
{
	cat "$rigRowsDir/rows.--manager-dashboard-read"
	printf '%s\t%s\t%s\t%s\n' group tokens Agents:_Tokens 2
	printf '%s\t%s\n' group nameless
} > "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read"
{
	printf '%s\t%s\t%s\t%s\n' block delta Delta_Block 1
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure delta d-one Delta_Figure 7 count - -
	printf '%s\t%s\t%s\t%s\n' block epsilon Epsilon_Block 1
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure epsilon e-one Epsilon_Figure 9 count - -
} > "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read --group tokens"
rigOut="$( rigScript <<'EOF'
turn
wait list 5
keys ENTER
turn
get in
show in
keys DOWN DOWN DOWN DOWN
turn
wait focus 5
get sub
show sub
border subTitle 1 0 84
keys ENTER
turn
wait list 5
get dive
show dive
## nine rows down to the block: the seven views of the tokens, then the rows of the submenu
keys DOWN DOWN DOWN DOWN DOWN DOWN DOWN DOWN DOWN DOWN
turn
get blk
show blk
border blkTitle 1 0 84
keys BACKSPACE
turn
get out
EOF
)"
rigAssert "the rows of the Dashboard: the row that goes up, the blocks in the order of the operation, then the submenu, whose line says how many panels it holds; the line of a submenu with no panels is none" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^in.path=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^in.rows=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^in|' | LC_ALL=C sed -n -e 's/^.*║.\(Alpha Block\).*$/\1/p' -e 's/^.*║.\(Beta Block\).*$/\1/p' -e 's/^.*║.\(Gamma Block\).*$/\1/p' -e 's/^.*║.\(Agents: Tokens\)  *\(2 panels\).*$/\1 \2/p' | LC_ALL=C tr '\n' ',' )" "dashboard 5 Alpha Block,Beta Block,Gamma Block,Agents: Tokens 2 panels,"
rigAssert "selected, the submenu shows its panels in the left window, read for it with its key; the blocks of the Dashboard are not among them" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sub.selected=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^subTitle=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^sub|" | LC_ALL=C grep -c -F -- '┌─ Delta Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^sub|" | LC_ALL=C grep -c -F -- '┌─ Epsilon Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^sub|" | LC_ALL=C grep -c -F -- '┌─ Alpha Block ─' || : ) $( LC_ALL=C grep -c -x -F -- '--manager-dashboard-read --group tokens' "$MANAGER_SCREEN_RIG/calls" || : )" "tokens [Agents: Tokens [wrap]] 1 1 0 1"
rigAssert "Enter opens it: the row that goes up, the six views of the tokens that stand in this submenu alone, then a row a block of the submenu" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^dive.path=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^dive.rows=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^dive|' | LC_ALL=C sed -n -e 's/^.*║.\(Delta Block\).*$/\1/p' -e 's/^.*║.\(Epsilon Block\).*$/\1/p' | LC_ALL=C tr '\n' ',' )" "dashboard/tokens 12 Delta Block,Epsilon Block,"
rigAssert "on the row of a block of the submenu that block alone is shown, as wide as the window" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^blk.selected=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^blkTitle=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^blk|" | LC_ALL=C grep -c -F -- '┌─ Delta Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^blk|" | LC_ALL=C grep -c -F -- '┌─ Epsilon Block ─' || : )" "delta [Delta Block [wrap]] 1 0"
rigAssert "Backspace goes back to the Dashboard, onto the row of the submenu" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^out.path=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^out.selected=//p" | LC_ALL=C sed -n 1p )" "[dashboard] tokens"
rigAssert "the Dashboard was read with no argument, whatever else was asked" "$( LC_ALL=C grep -c -x -F -- --manager-dashboard-read "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -- '^--manager-dashboard-read' "$MANAGER_SCREEN_RIG/calls" | LC_ALL=C grep -c -v -x -- '--manager-dashboard-read' || : )" "1 1"

echo "-- it is read on the period only while its root is selected or opened"
rigCase period
rigOut="$( rigScript <<'EOF'
turn
wait list 5
advance 11
turn
wait list 5
get again
keys DOWN
turn
advance 11
turn
wait list 5
advance 11
turn
wait list 5
get away
keys 1
turn
wait list 5
get back
advance 11
turn
wait list 5
get inside
EOF
)"
rigAssert "while its row is selected at the root it is read again when the period has passed" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^again.selected=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '^DRIVER-FAILED' )" "dashboard 0"
rigAssert "while another root is selected it is not read, however long; 8 goes into it, and it is read again, and on the period while it is open" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^away.selected=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^back.path=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^inside.path=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -x -F -- --manager-dashboard-read "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -- '^--manager-dashboard-read' "$MANAGER_SCREEN_RIG/calls" | LC_ALL=C grep -c -v -x -- '--manager-dashboard-read' || : )" "pending [dashboard] [dashboard] 4 0"

echo "-- the borders stay plain in another view"
rigCase borders
rigOut="$( rigScript <<'EOF'
turn
wait list 5
wait sessions 5
at @activity active-sessions
turn
turn
wait sessions 5
get s
border leftFoot 38 0 84
border listFoot 38 84 120
style bw
turn
border leftFootBw 38 0 84
border listFootBw 38 84 120
EOF
)"
rigAssert "in the list of the sessions too, with the counters read, in both styles that have frames" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^s.path=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^s.counters=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c 'running=3' ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^leftFoot=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^listFoot=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^leftFootBw=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^listFootBw=//p" | LC_ALL=C sed -n 1p )]" "[magic-team/activity/active-sessions] 1 [] [] [] []"

echo "-- panels have no cut mode: with the lines cut elsewhere, a view of panels is drawn as wrapped, and w is refused there"
rigCase panels
rigOut="$( rigSize="176 49" rigScript <<'EOF'
style tv-blue
turn
wait list 5
show pw
keys DOWN TAB w TAB UP
wait list 5
turn
get pc
show pc
keys ENTER
wait list 5
keys DOWN
turn
get pa
show pa
keys DOWN DOWN
turn
show pg
keys UP UP UP
turn
get pu
show pu
keys BACKSPACE TAB
turn
cells pvStatus 48 0 176
keys RIGHT RIGHT
turn
get pr
keys ALT-v
turn
show pm
roles pmr
keys ESC w
turn
get pw2
keys TAB DOWN
turn
show ps
keys TAB
turn
cells psStatus 48 0 176
keys ALT-v
turn
show sm
roles smr
EOF
)"
rigAssert "cut set on another view, the dashboard is drawn exactly as wrapped, titled so, and the setting stays cut" "$( [ "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pw|//p" )" = "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pc|//p" )" ] && echo same || echo differs ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pc|" | LC_ALL=C grep -c -F -- 'Dashboard (Monitor) [wrap]' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pc|" | LC_ALL=C grep -c -F -- '…' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pc.wrap=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pc.spills=//p" | LC_ALL=C sed -n 1p )" "same 1 0 no 0"
rigAssert "there w is not named in the status line, and does nothing but say why" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pvStatus=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c ' w ' ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pw2.wrap=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pw2.notice=//p" | LC_ALL=C sed -n 1p )]" "0 no [Wrap or cut long lines: not for what is selected]"
rigAssert "Left and Right are refused as where lines are wrapped" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pr.viewLeft=//p" | LC_ALL=C sed -n 1p ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pr.notice=//p" | LC_ALL=C sed -n 1p )]" "0 [Scroll: the lines are wrapped, none is cut]"
rigAssert "in View, w is greyed there, and not on another view" "$( rigLookAt pm pmr 'Wra' ) $( rigLookAt sm smr 'Wra' | LC_ALL=C grep -c x )" "xxx 0"
rigAssert "a block's row: the block as wide as the window, its value at its right, nothing cut, titled [wrap]" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pa.selected=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pa|" | LC_ALL=C grep -c -F -- 'Alpha Block [wrap]' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pa|" | LC_ALL=C grep -c -F -- '─┐ │║' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pa|" | LC_ALL=C grep -F -- 'Plain Count' | LC_ALL=C grep -c -F -- ' 1.2M │ │║' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pa|" | LC_ALL=C grep -c -F -- '…' || : )" "alpha 1 1 1 0"
rigAssert "a long value has the room to stand beside its label there" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pg|" | LC_ALL=C grep -F -- '│ Root Path ' | LC_ALL=C grep -c -F -- '/box/END │ │║' || : )" "1"
rigAssert "the row that goes up shows the dashboard whole, as wrapped" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pu.selected=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pu|" | LC_ALL=C grep -c -F -- 'Dashboard (Monitor) [wrap]' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pu|" | LC_ALL=C grep -F -- '┌─ Alpha Block ─' | LC_ALL=C grep -c -F -- '┌─ Beta Block ─' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^pu|" | LC_ALL=C grep -c -F -- '…' || : )" ".. 1 1 0"
rigAssert "another view stays cut, and offers w" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^ps|" | LC_ALL=C grep -c -F -- 'Pending Questions [cut]' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^psStatus=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c 'w Wrap' )" "1 1"
rigCase teamdataPanels
{
	printf '%s\t%s\t%s\t%s\n' block team-data Store_Of_Data 2
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure team-data present Data_Present yes - ok -
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' figure team-data root Data_Root /rig/data - - -
} > "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read"
cp "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read" "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read team-data team-data-git loop"
rigOut="$( rigSize="176 49" rigScript <<'EOF'
style tv-blue
turn
wait list 5
keys DOWN TAB w TAB
at @teamdata
turn
wait list 5
turn
get td
show td
keys DOWN DOWN DOWN DOWN DOWN
turn
get tb
show tb
EOF
)"
rigAssert "Team Data's own summary stays cut; its block's row is drawn as wrapped, as wide as the window" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^td.path=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^td|" | LC_ALL=C grep -c -F -- 'Team Data [cut]' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^tb.selected=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^tb|" | LC_ALL=C grep -c -F -- 'Store Of Data [wrap]' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^tb|" | LC_ALL=C grep -c -F -- '─┐ │║' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^tb|" | LC_ALL=C grep -F -- 'Data Present' | LC_ALL=C grep -c -F -- ' yes │ │║' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^tb|" | LC_ALL=C grep -c -F -- '…' || : )" "magic-team/teamdata 1 team-data 1 1 1 0"

echo "-- an operation that gives no block, and one that fails"
rigCase none
: > "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read"
rigOut="$( rigScript <<'EOF'
turn
wait list 5
show e
get e
EOF
)"
rigAssert "no block: the left window says so" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^e|" | LC_ALL=C grep -c -F -- 'Nothing to show here: the operation gave no block.' || : ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^e.dialog=//p" | LC_ALL=C sed -n 1p )]" "1 []"
rigCase failing
echo fail > "$MANAGER_SCREEN_RIG/mode.--manager-dashboard-read"
rigOut="$( rigScript <<'EOF'
turn
wait list 5
get f
EOF
)"
rigAssert "a read that fails says so in a box, whole" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^f.dialogTitle=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^f.failed=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^f.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F -- 'operation: --manager-dashboard-read' )" "[A read failed] [list:dashboard] 1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN DASHBOARD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_DASHBOARD: OK (%d assertions, offline, stand-in terminal and stand-in dispatcher)\n' "$rigPassCount"
