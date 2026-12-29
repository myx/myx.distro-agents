#!/usr/bin/env bash
## Behavioural check on the left panes of the manager screen (sh-lib/manager/LocalManagerScreen.py) by the owner's rule:
## structured, padded, coloured, compact, what matters first, nothing unimportant, and a folder never shows less than the
## list on the right. Run rather than read, through the stand-in terminal of the driver
## (check-fixtures/manager-screen.driver.py) and the stand-in for the dispatcher (check-fixtures/manager-screen.tools.stub.sh).
## Held, view by view: Sessions (a bold caption; every session of the list in one table of the left pane, its state in the
## colour of what is well, to look at, or over; `e` and the title where the pane holds fewer); a session (its agents as a
## table under a heading, no thread ids, its id last); Launchpad (every routine, its start in its colour); Pending
## (every ask as a table, a gone asker in red); an ask (its question ahead of its facts, no Slack ids, no hint); Team Data
## (Items, Git, Board, Main loop as headings, no hint); Operations (a table); Locations (every location with its path); a
## location (what stands in it under its path, what lies outside whole; its members as one table, an unregistered one in
## the colour of what to look at); Consoles (a table); Settings and Configuration (a table with what each subject is, the
## folders of Configuration among its rows); a subject (a table, a missing value in its colour, no hint); Config Checker
## (every check, the worst first, in its colour); Server Keys (a public line whole); Tooling Commands (a table, a command
## a row, its name and its path). Offline:
## no operation of the real tooling is called.
## The folders of Activity and Team Data are put at with `at`, and the number keys of the roots are 2 Pending Questions, 4 Locations (Places) and 5 Consoles.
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
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenLeftPanesCheck )" || exit 1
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
export MANAGER_SCREEN_RIG="$rigTmp/rig"
mkdir -p "$MANAGER_SCREEN_RIG"
cd "$MANAGER_SCREEN_RIG" || exit 1
rigTabChar=$'\t'
## the fixtures, one read each, as the operations print them
{
	printf 'block\tteam-data\tTeam_Data\t6\n'
	printf 'figure\tteam-data\t%s\n' "root${rigTabChar}Team_Data_Root${rigTabChar}/rig/td${rigTabChar}-${rigTabChar}-${rigTabChar}-" "present${rigTabChar}Team_Data_Present${rigTabChar}yes${rigTabChar}-${rigTabChar}ok${rigTabChar}-" \
		"size${rigTabChar}Team_Data_Size${rigTabChar}1048576${rigTabChar}bytes${rigTabChar}-${rigTabChar}-" "audit-items${rigTabChar}Audit_Items${rigTabChar}7${rigTabChar}count${rigTabChar}-${rigTabChar}-" \
		"board-running${rigTabChar}Board_Items_Running${rigTabChar}2${rigTabChar}count${rigTabChar}-${rigTabChar}-" "board-review${rigTabChar}Board_Items_Review${rigTabChar}1${rigTabChar}count${rigTabChar}-${rigTabChar}-"
} > "rows.--manager-dashboard-read"
{
	cat "rows.--manager-dashboard-read"
	printf 'block\tteam-data-git\tTeam_Data_Git\t4\n'
	printf 'figure\tteam-data-git\t%s\n' "repository${rigTabChar}Team_Data_Repository${rigTabChar}yes${rigTabChar}-${rigTabChar}-${rigTabChar}-" "branch${rigTabChar}Team_Data_Branch${rigTabChar}main${rigTabChar}-${rigTabChar}-${rigTabChar}-" \
		"upstream${rigTabChar}Team_Data_Upstream${rigTabChar}origin/main${rigTabChar}-${rigTabChar}-${rigTabChar}-" "ahead${rigTabChar}Commits_Ahead${rigTabChar}2${rigTabChar}count${rigTabChar}warn${rigTabChar}-"
	printf 'block\tloop\tMain_Loop\t1\nfigure\tloop\tmain-loop-outcome\tMain_Loop_Last_Outcome\tfailed\t-\tbad\t-\n'
} > "rows.--manager-dashboard-read team-data team-data-git loop"
{
	printf 'session\tS-alpha\talpha_work\trunning\t2026-10-14_17:00_+0000\t2026-10-14_17:00_+0000\t1\trunning=1\trunning\t2026-10-14_17:00_+0000\talive\t5000\t-\t-\t-\tactive\n'
	printf 'run\tS-alpha\tS-alpha\tkeeper-rig\tactive\trunning\trunning\t2026-10-14_17:00_+0000\t-\trig-host\t/rig/ws\tworking\n'
	printf 'session\tS-beta\tbeta_work\tunclosed\t2026-10-13_10:00_+0000\t2026-10-13_11:00_+0000\t1\tunclosed=1\trunning\t2026-10-13_10:00_+0000\tgone\t900\t-\t-\t-\tactive\n'
	printf 'run\tS-beta\tS-beta\tmagic-tester\tactive\tno-process\tunclosed\t2026-10-13_10:00_+0000\t-\trig-host\t/rig/ws\t-\n'
	printf 'session\tS-gamma\tgamma_work\tfinished\t2026-10-12_10:00_+0000\t2026-10-12_11:00_+0000\t1\tfinished=1\tfinished\t2026-10-12_11:00_+0000\tnone\t100\t-\t-\t-\tclosed\n'
	printf 'run\tS-gamma\tS-gamma\tkeeper-rig\tactive\tno-process\tfinished\t2026-10-12_10:00_+0000\t2026-10-12_11:00_+0000\trig-host\t/rig/ws\t-\n'
	for rigNo in $( seq -w 1 40 ) ; do
		printf 'session\tS-old%s\told_%s\tfinished\t2026-10-01_10:00_+0000\t2026-10-01_11:00_+0000\t0\t-\tfinished\t-\tnone\t-\t-\t-\t-\tclosed\n' "$rigNo" "$rigNo"
	done
	printf 'counters\t1\t0\t1\t0\t2\t0.50\trig-host\n'
} > "rows.--manager-session-list"
{
	printf 'dispatch\tS-alpha\tfounder\tmagic-coordinator\t-\titem-1\t1790000000.000100\t1790000000.000200\tWork on alpha.\n'
	printf 'control\tS-alpha\trunning\t2026-10-14_17:00_+0000\talive\t4242\n'
	printf 'run\tS-alpha\tS-alpha\tkeeper-rig\tactive\trunning\trunning\t2026-10-14_17:00_+0000\t-\trig-host\t/rig/ws\tworking\n'
} > "rows.--manager-session-read --session-id S-alpha"
printf 'routine\tkeeper-rig.alpha-gap.routine.md\tkeeper-rig\tstartable\tkeeper-rig\t-\t-\tAlpha_gap\t-\nroutine\tkeeper-rig.beta-gap.routine.md\tkeeper-rig\tnot-startable\t-\t-\t-\tBeta_gap\tno_executors\n' > "rows.--manager-routine-list"
cat > "rows.--read-pending-reply --team-member magic-coordinator --any-owner" <<'RIGASKS'
PENDING-REPLY: A-one
status: reply-pending
owner: keeper-gone
kind: decision
channel: C0RIGCHAN01
question-ts: 1790852505.651369
thread-ts: 1790849290.896079
address-to: human-owner
session-id: 56a396d9-0000-4000-8000-0000000000a1
asked-at: 2026-10-10 14:00 +0000
asker-live: no-process
question: Which way is right for the first ask?

PENDING-REPLY: A-two
status: reply-pending
owner: keeper-live
kind: question
channel: C0RIGCHAN02
question-ts: 1791830000.000200
thread-ts: 1791820000.000100
address-to: magic-coordinator
session-id: 59056eb9-0000-4000-8000-0000000000b2
asked-at: 2026-10-14 17:30 +0000
asker-live: running
question: May the second ask go on?

PENDING-REPLIES: 2
RIGASKS
printf 'place\trig-ws\tRig_Ws\tworkspace\tread-write\t/rig/ws\tpresent\tyes\t3\nplace\trig-far\tRig_Far\tdirectory\tread-only\t/rig/far-ENDPATH\tnot-present\tno\t-\n' > "rows.--manager-place-list"
{
	printf 'info\tdeclared-by\tbuilt-in\n'
	printf 'stands\tsettings\tMDLT\t/rig/ws/.local/MDLT.settings.env\nstands\tlink\tskills\t/elsewhere/skills\n'
	printf 'member\tkeeper-rig\tkeeper\t/rig/ws\there\t/rig/ws/.local/agents/keeper-rig\nmember\tstray-one\tkeeper\t/x\tnot-in-registry\t/other/stray\n'
} > "rows.--manager-place-read rig-ws"
printf 'console\trig-shell\tshell\tRig_Shell\tterminal\t/rig/ws\t/bin/bash\t-i\nconsole\trig-tool\ttools\tRig_Tool\tterminal\t/rig/ws\t/rig/tool.sh\n' > "rows.--manager-console-list"
{
	printf 'subject\tinterface\t1\tInterface_Settings\n'
	printf 'line\tinterface\tstyle\tRIG_STYLE\tset\tplain\tInterface_Style\tHow_it_looks\tyes\t-\tuser\tuser\t-\t-\tsettings\n'
	printf 'subject\tcli\t2\tCLI_Services\n'
	printf 'line\tcli\tservice\tRIG_CLI_A\tmissing\t-\tCli_A\tWhich_cli\tno:deployed\t-\t-\tenvironment\t-\t-\tconfiguration\n'
	printf 'line\tcli\tservice\tRIG_CLI_B\tset\tclaude\tCli_B\t-\tno:deployed\t-\t-\tdefault\t-\t-\tconfiguration\n'
} > "rows.--manager-config-digest --full"
printf 'check\tinstall\tcore\tbash\tBash_Version\tok\t-\t-\ncheck\tinstall\tcore\tgit\tGit_Remote\tfail\tno_answer\tssh_-T\nsummary\t2\t1\t0\t1\t0\t3\n' > "rows.--manager-check-run"
printf 'group\tg1\t1\tKeys_To_Trust\t-\nkey\tk1\tRig_Key\tg1\tthe_rig_key\tssh-ed25519\tSHA256:rigprint\tshort\t/rig/k1.pub\tpresent\n' > "rows.--manager-keys-list"
printf 'paste\tssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK3WPzg7i8YabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789ENDKEY rig@host\n' > "rows.--manager-keys-read k1"
printf 'CmdOne.fn.sh\nCmdTwo.fn.sh\nCmdThree.fn.sh\nCmdFour.fn.sh\nCmdFive.fn.sh\n' > "rows.--manager-command-list"
: > "$MANAGER_SCREEN_RIG/calls"
: > "$MANAGER_SCREEN_RIG/words"
echo rows > "$MANAGER_SCREEN_RIG/mode"

## each view: what it shows (show <tag>) and the looks of its cells by their roles (roles <tag>r)
rigOut="$( "$rigPython" -I -B "$rigDriver" "$rigScreen" script 2>&1 <<RIGSCRIPT
tools bash $rigTools
wall 2026-10-14 18:30 +0000
size 120 40
root dashboard
turn
wait list 10
at @activity
## taller than the rest: the session states stand whole under the folders
size 120 50
turn
wait list 10
show sessions
roles sessionsr
size 120 40
## Launchpad is a section of Magic-Team of its own, not a row of Activity
at @magic-team launch
turn
wait list 10
show launch
roles launchr
at @activity active-sessions
turn
keys DOWN
wait view 10
show session
roles sessionr
keys 2
wait list 10
show pending
roles pendingr
keys DOWN
wait view 10
show ask
at @teamdata
advance 0.3
turn
wait list 10
show teamdata
keys DOWN
wait focus 10
show operations
roles operationsr
keys 4
wait list 10
show places
roles placesr
keys DOWN
wait view 10
show place
roles placer
keys 5
wait list 10
show consoles
keys 8
wait list 10
show settings
keys DOWN DOWN
wait focus 10
show subject
keys 9
wait list 10
show configuration
keys DOWN
wait focus 10
keys r
wait check 30
advance 0.3
turn
show checker
roles checkerr
keys DOWN
wait focus 10
wait plan 10
advance 0.3
turn
show keys
root manuals
turn
keys ENTER
wait list 10
keys DOWN DOWN
wait focus 10
show commands
style bw
advance 0.3
turn
show commandsBw
style magic
turn
show commandsMagic
style tv
turn
RIGSCRIPT
)"
rigPane(){ ## tag -- the lines of the left pane of that screen, without its frame
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | sed -n '3,$p' | sed -E -e "s/^$1\|(│|║)//" -e 's/(│|║|▲|▼|▒|■).*$//'
}
rigTitle(){ ## tag -- the top border of the left pane
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | sed -n '2p'
}
rigHas(){ ## tag, text -- 1 where the left pane holds the text, else 0
	rigPane "$1" | grep -c -F -- "$2" | awk '{ print ( $1 > 0 ) ; }'
}
rigRoles(){ ## tag, text -- the looks, by their roles, of the first line of the left pane that holds the text
	printf '%s\n' "$rigOut" | "$rigPython" -I -B -c '
import sys
tag, text = sys.argv[1:3]
lines = sys.stdin.read().split("\n")
shown = [line for line in lines if line.startswith(tag + "|")]
roles = [line for line in lines if line.startswith(tag + "r|")]
for number, line in enumerate(shown):
    ## the left pane alone: up to its right frame
    edges = [at for at, mark in enumerate(line) if mark in "│║"] + [len(line), len(line)]
    if text in line[:edges[1]] and number < len(roles):
        print(roles[number][len(tag) + 2:edges[1] + 1]) ; break
' "$1" "$2"
}
rigRole(){ ## tag, text, role letter -- 1 where the line that holds the text has a cell of that look
	rigRoles "$1" "$2" | grep -c -F -- "$3" | awk '{ print ( $1 > 0 ) ; }'
}
rigHeading(){ ## tag, text -- 1 where a line of the left pane is that text alone, else 0
	rigPane "$1" | sed 's/  *$//' | grep -c -x -F -- "$2" | awk '{ print ( $1 > 0 ) ; }'
}
rigFirstHas(){ ## tag, pattern -- 1 where the first line of the left pane holds it (an extended expression), else 0
	rigPane "$1" | sed -n 1p | LC_ALL=C grep -c -E -- "$2" | awk '{ print ( $1 > 0 ) ; }'
}
rigCountAt(){ ## tag, text -- where the text stands on that screen: bottom:<how many lines hold it> where every line that does is the bottom border of the left frame, a corner of it first, else the lines that hold it, or none
	local countAll countBottom
	countAll="$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | grep -c -F -- "$2" )"
	countBottom="$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C grep -E "^$1\|(╚|└|▁)" | grep -c -F -- "$2" )"
	if [ "$countAll" = 0 ] ; then echo none ; elif [ "$countAll" = "$countBottom" ] ; then echo "bottom:$countAll" ; else echo "lines:$countAll" ; fi
}
rigLineOf(){ ## tag, text -- the number of the line of the left pane that holds the text, or 0
	rigPane "$1" | LC_ALL=C grep -n -F -- "$2" | sed -n 1p | sed 's/:.*//' | awk '{ print $1 + 0 ; } END { if ( NR == 0 ) print 0 ; }'
}

echo "-- Sessions, Launchpad, a session --"
rigAssert "Sessions: the Activity root is the table every root draws, its subsections and what each holds, and no session row" \
	"$( rigHas sessions 'FOLDER' ) $( rigFirstHas sessions 'FOLDER' ) $( rigHas sessions 'Active Sessions' ) $( rigHas sessions 'Closed Agents' ) $( rigHas sessions 'alpha work' ) $( rigHas sessions '43 sessions' )" \
	"1 1 1 1 1 0"
rigAssert "Sessions: what is alive stands in the same table under STATE: the open sessions, the agents running and waiting, and the newest" \
	"$( rigHas sessions 'STATE' ) $( rigHas sessions 'Open sessions' ) $( rigHas sessions 'Agents' ) $( rigHas sessions 'running' ) $( rigHas sessions 'Newest session' )" \
	"1 1 1 1 1"
rigAssert "Sessions: the session states are explained under the folder table, starting before the agent runs" \
	"$( rigHas sessions 'Session states' ) $( rigHas sessions 'its agent has not run yet' ) $( rigHas sessions 'awaiting-review' ) $( rigHas sessions 'its runs have ended' ) $( rigHas sessions 'ready' ) $( rigHas sessions 'waiting for watched input to continue' )" \
	"1 1 1 1 1 1"
rigAssert "Sessions: the table is all the root shows -- no count of rows above it, and no title claiming rows" \
	"$( rigHas sessions 'more' ) $( rigTitle sessions | grep -c -E 'rows\]' )" \
	"0 0"
rigAssert "Launchpad: every routine as a table, its start in its colour" \
	"$( rigHas launch 'ROUTINE' ) $( rigHas launch 'alpha-gap' ) $( rigHas launch 'beta-gap' ) $( rigRole launch 'alpha-gap' k ) $( rigRole launch 'beta-gap' X )" "1 1 1 1 1"
rigAssert "a session: its agents as a table under a heading, its state in its colour; no thread ids; its id last" \
	"$( rigHeading session 'Agents' ) $( rigRole session 'MEMBER' u ) $( rigRole session 'state ' k ) $( rigHas session '1790000000' ) $( rigHas session 'threads' ) $( [ "$( rigLineOf session 'S-alpha' )" -gt "$( rigLineOf session 'Work on alpha' )" ] && echo last )" \
	"1 1 1 0 0 last"

echo "-- Pending Questions and an ask --"
rigAssert "Pending: every ask as a table with its question, nothing above it; a gone asker in the look of what is bad; its count in the frame" \
	"$( rigHas pending '2 asks wait' ) $( rigFirstHas pending 'QUESTION' ) $( rigHas pending 'first ask' ) $( rigHas pending 'second ask' ) $( rigRole pending 'keeper-gone' X ) $( rigRole pending 'keeper-live' X ) $( rigCountAt pending '2 rows' )" \
	"0 1 1 1 1 0 bottom:1"
rigAssert "an ask: its question ahead of its facts; no channel, thread or session of Slack; no hint" \
	"$( [ "$( rigLineOf ask 'second ask' )" -lt "$( rigLineOf ask 'asked by' )" ] && echo first ) $( rigHas ask 'C0RIGCHAN02' ) $( rigHas ask '59056eb9' ) $( rigHas ask 'answered where it was posted' )" \
	"first 0 0 0"

echo "-- Team Data, Operations --"
rigAssert "Team Data: Items, Git, Board and the main loop under headings; no hint" \
	"$( rigHeading teamdata 'Items' ) $( rigHeading teamdata 'Git' ) $( rigHeading teamdata 'Board' ) $( rigHas teamdata 'Main loop' ) $( rigHas teamdata 'Enter opens it' )" "1 1 1 1 0"
rigAssert "Operations: a table, whether each runs here in its colour; no sentence under it" \
	"$( rigHas operations 'OPERATION' ) $( rigRole operations 'Purge The Cleanup Folder' k ) $( rigHas operations 'Each is asked first' )" "1 1 0"

echo "-- Locations and a location --"
rigAssert "Locations: every location as a table with its path, the one not present in its colour; no sentence" \
	"$( rigHas places 'PATH' ) $( rigHas places 'ENDPATH' ) $( rigRole places 'rig-far' X ) $( rigHas places 'In the other views' )" "1 1 1 0"
rigAssert "a location: what stands in it under its path, what lies outside whole; its members as one table, an unregistered one in its colour" \
	"$( rigHas place 'What stands in it' ) $( rigHas place '.local/MDLT.settings.env' ) $( rigHas place '/rig/ws/.local/MDLT' ) $( rigHas place '/elsewhere/skills' ) $( rigHas place 'SETUP' ) $( rigRole place 'stray-one' W )" \
	"1 1 0 1 1 1"

echo "-- Consoles, Settings, Configuration --"
rigAssert "Consoles: every console as a table with its command; no sentence" \
	"$( rigHas consoles 'CONSOLE' ) $( rigHas consoles 'Rig Tool' ) $( rigHas consoles '/rig/tool.sh' ) $( rigHas consoles 'Enter starts one' )" "1 1 1 0"
rigAssert "Settings: its subjects as a table with what each holds; Configuration: its folders among them" \
	"$( rigHas settings 'WHAT' ) $( rigHas settings 'how this console looks' ) $( rigHas configuration 'Checker' ) $( rigHas configuration 'Server Keys' )" "1 1 1 1"
rigAssert "a subject: its lines as a table; no hint" \
	"$( rigHas subject 'SETTING' ) $( rigHas subject 'Enter opens it' )" "1 0"
rigAssert "Config Checker: every check as a table, the worst first, in its colour" \
	"$( rigHas checker 'CHECK' ) $( [ "$( rigLineOf checker 'Git Remote' )" -lt "$( rigLineOf checker 'Bash Version' )" ] && echo worst ) $( rigRole checker 'Git Remote' X )" "1 worst 1"
rigAssert "Server Keys: a table, a public line whole; Tooling Commands: a table alone, a command a row with its path" \
	"$( rigHas keys 'PUBLIC LINE' ) $( rigHas keys 'rig@host' ) $( rigPane keys | sed 's/  *$//' | grep -c '…$' ) $( rigHas commands '5 commands.' ) $( rigFirstHas commands 'NAME  *PATH' ) $( rigPane commands | grep -c 'CmdOne.fn.sh  *Cmd' ) $( rigPane commands | grep -c 'CmdOne.fn.sh  *-' )" "1 1 0 0 1 0 1"

echo "-- the rule of every table of the left pane: all its rows, nothing above it, its count once, at the bottom right of the frame, in each style --"
rigAssert "the count of rows stands once, in the bottom border of the left frame at its right, in tv, bw and Magic alike, and nowhere else" \
	"$( rigCountAt commands '5 rows' ) $( rigCountAt commandsBw '5 rows' ) $( rigCountAt commandsMagic '5 rows' ) $( rigCountAt places '2 rows' ) $( rigCountAt subject ' row' )" "bottom:1 bottom:1 bottom:1 bottom:1 bottom:1"
rigAssert "a view that is no table has no count: an ask, a session, a location" "$( rigCountAt ask ' rows ' ) $( rigCountAt session ' rows ' ) $( rigCountAt place ' rows ' )" "none none none"
rigAssert "Locations and a subject: the header the first line, nothing above it" "$( rigFirstHas places 'PLACE' ) $( rigFirstHas subject 'SETTING' ) $( rigHas places 'locations:' )" "1 1 0"
rigAssert "nothing was drawn past a pane" "$( printf '%s\n' "$rigOut" | grep -c 'DRIVER-FAILED\|Traceback' || : )" "0"

echo "-- Closed Sessions: the older pages --"
export MANAGER_SCREEN_RIG="$rigTmp/older"
mkdir -p "$MANAGER_SCREEN_RIG"
echo rows > "$MANAGER_SCREEN_RIG/mode"
: > "$MANAGER_SCREEN_RIG/rows.--manager-session-active-list"
## one closed session as the operation prints it: a `-` run for each of its lines of the closed index, so a session closed twice has two and stands in one row
rigClosed(){ ## id, name, index lines, state of one further agent (none where empty)
	printf 'session\tS-%s\t%s\tfinished\t2026-10-01_10:00_+0000\t2026-10-01_11:00_+0000\t%s\t-\tfinished\t-\tnone\t-\t-\t-\t-\tclosed\n' "$1" "$2" "$3"
	for rigLine in $( seq 1 "$3" ) ; do
		printf 'run\tS-%s\tS-%s\t-\tspawn-succeeded\tgone\tfinished\t2026-10-01_10:00_+0000\t2026-10-01_11:00_+0000\trig-host\t-\t-\n' "$1" "$1"
	done
	[ -z "${4:-}" ] || printf 'run\tS-%s\tagent-%s\tkeeper-rig\tspawn-succeeded\tgone\t%s\t2026-10-01_10:00_+0000\t2026-10-01_11:00_+0000\trig-host\t/rig/ws\t-\n' "$1" "$1" "$4"
}
## page 0: 40 lines of the index, 39 sessions, since the first was closed twice
{ rigClosed c01 closed_01 2 ; for rigNo in $( seq -f %02g 2 39 ) ; do rigClosed "c$rigNo" "closed_$rigNo" 1 ; done ; } > "$MANAGER_SCREEN_RIG/page0"
## page 0 read again after one more session closed: the last one of it has moved on to page 1
{ rigClosed n00 newest 1 ; rigClosed c01 closed_01 2 ; for rigNo in $( seq -f %02g 2 38 ) ; do rigClosed "c$rigNo" "closed_$rigNo" 1 ; done ; } > "$MANAGER_SCREEN_RIG/page0later"
{ rigClosed c39 stale_39 1 ; rigClosed p01 past_01 1 failed ; for rigNo in $( seq -f %02g 2 5 ) ; do rigClosed "p$rigNo" "past_$rigNo" 1 ; done ; } > "$MANAGER_SCREEN_RIG/page1short"
{ for rigNo in $( seq -f %02g 1 40 ) ; do rigClosed "p$rigNo" "past_$rigNo" 1 ; done ; } > "$MANAGER_SCREEN_RIG/page1full"
printf 'cat "$MANAGER_SCREEN_RIG/page1short"\n[ -f "$MANAGER_SCREEN_RIG/asked" ] && exit 0\n: > "$MANAGER_SCREEN_RIG/asked"\necho "rig-tools: ERROR: the rig said fail once" >&2\nexit 1\n' > "$MANAGER_SCREEN_RIG/failsonce.sh"
printf 'if [ -f "$MANAGER_SCREEN_RIG/asked0" ] ; then cat "$MANAGER_SCREEN_RIG/page0later" ; else : > "$MANAGER_SCREEN_RIG/asked0" ; cat "$MANAGER_SCREEN_RIG/page0" ; fi\n' > "$MANAGER_SCREEN_RIG/grows.sh"
rigPage="$MANAGER_SCREEN_RIG/rows.--manager-session-closed-list"
rigOlderRun(){ ## the further commands of the driver on standard input, after the list of the closed sessions has answered
	rm -f "$MANAGER_SCREEN_RIG/asked" "$MANAGER_SCREEN_RIG/asked0"
	: > "$MANAGER_SCREEN_RIG/calls"
	rigOut="$( { printf 'tools bash %s\nsize 120 60\nroot dashboard\nat @activity closed-sessions\nwait closed-sessions 10\n' "$rigTools" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ ## name -- the value of the first `<name>=` line
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p
}
rigIds(){ ## prefix, first, last -- ids of the fixtures, each after a space
	for rigNo in $( seq -f %02g "$2" "$3" ) ; do printf ' S-%s%s' "$1" "$rigNo" ; done
}
rigAsked(){ ## page -- how many times that page was asked for
	grep -c -x -F -- "--manager-session-closed-list --page $1" "$MANAGER_SCREEN_RIG/calls" || :
}

cp "$MANAGER_SCREEN_RIG/page0" "$rigPage"
cp "$MANAGER_SCREEN_RIG/page1short" "$rigPage --page 1"
echo 'sleep 2' > "$MANAGER_SCREEN_RIG/mode.--manager-session-closed-list --page 1"
rigOlderRun <<'RIGSCRIPT'
rowids before
keys PGDN
get on
cells onRow 42 85 119
cells onKeys 59 0 120
keys ENTER
turn
cells readingRow 42 85 119
keys ENTER
wait older 10
get after
rowids after
cells staleRow 41 85 119
RIGSCRIPT
rigAssert "a full page 0, 40 lines of the index for its 39 sessions, gives a last row under the sessions" "$( rigVal before ) [$( rigVal onRow )] $( rigVal on.selected )" ".. $( rigIds c 01 39 | cut -c2- ) older [>Older sessions…] older"
rigAssert "the status line names Enter on that row" "$( rigVal onKeys | grep -c -F ' ENTER Older ' )" 1
rigAssert "while the page is read the row says so, and a second Enter asks nothing more" "[$( rigVal readingRow )] $( rigAsked 1 )" "[>Reading older sessions…] 1"
rigAssert "page 1 stands below, each session once, and a short page takes the row away" "$( rigVal after )" ".. $( rigIds c 01 39 | cut -c2- )$( rigIds p 01 05 )"
rigAssert "of a session on both pages the newer page's row stands" "[$( rigVal staleRow )]" "[ closed 39       finished      - ►]"
rigAssert "the selection keeps its place, on the first row that came, and the keys stay in the list" "$( rigVal after.index ) $( rigVal after.selected ) $( rigVal after.focus )" "$( rigVal on.index ) S-p01 list"

echo "script failsonce.sh" > "$MANAGER_SCREEN_RIG/mode.--manager-session-closed-list --page 1"
rigOlderRun <<'RIGSCRIPT'
keys PGDN ENTER
wait older 10
get failed
cells failedRow 42 85 119
keys ENTER
wait older 10
rowids again
at @activity failed-agents
turn
rowids failed
RIGSCRIPT
rigAssert "a read that failed is said on the row, with no box, the selection on it" "[$( rigVal failedRow )] [$( rigVal failed.dialog )] $( rigVal failed.selected )" "[>Not read — Enter asks again] [] older"
rigAssert "and Enter asks again" "$( rigAsked 1 ) $( rigVal again )" "2 .. $( rigIds c 01 39 | cut -c2- )$( rigIds p 01 05 )"
rigAssert "Failed Agents shows the agent of an older page once it is read" "$( rigVal failed )" ".. agent-p01"

rm -f "$MANAGER_SCREEN_RIG/mode.--manager-session-closed-list --page 1"
cp "$MANAGER_SCREEN_RIG/page1full" "$rigPage --page 1"
: > "$rigPage --page 2"
rigOlderRun <<'RIGSCRIPT'
keys PGDN ENTER
wait older 10
rowids one
keys PGDN PGDN ENTER
wait older 10
rowids two
RIGSCRIPT
rigAssert "a full page 1 leaves the row, and an empty page 2 takes it away" "$( rigVal one )|$( rigVal two ) $( rigAsked 2 )" ".. $( rigIds c 01 39 | cut -c2- )$( rigIds p 01 40 ) older|.. $( rigIds c 01 39 | cut -c2- )$( rigIds p 01 40 ) 1"

## What Is Stuck leads to one session that the first page holds, one of an older page and one the rig holds no more
printf 'session\tS-%s\t%s\tunclosed\t1793000000\t-\t0\t-\tS-%s\t\n' c05 closed_05 c05 p30 past_30 p30 gone lost gone > "$MANAGER_SCREEN_RIG/rows.--manager-stuck-list"
rigClosed p30 past_30 1 > "$MANAGER_SCREEN_RIG/rows.--manager-session-read --session-id S-p30"
printf 'fail\n' > "$MANAGER_SCREEN_RIG/mode.--manager-session-read --session-id S-gone"
rigOlderRun <<'RIGSCRIPT'
at @activity stuck
wait stuck 10
turn
keys DOWN ENTER
turn
turn
get heldAt
at @activity stuck
turn
keys HOME DOWN DOWN ENTER
turn
wait wanted 10
turn
get wantedAt
rowids wantedRows
keys END ENTER
wait older 10
turn
rowids wantedPaged
at @activity stuck
turn
keys HOME DOWN DOWN DOWN ENTER
turn
wait wanted 10
turn
get goneAt
RIGSCRIPT
rigAssert "a session of the first page is selected there" "$( rigVal heldAt.path ) $( rigVal heldAt.selected )" "magic-team/activity/closed-sessions S-c05"
rigAssert "one of an older page stands under the first page, selected, and the older sessions may still be asked for" "$( rigVal wantedAt.selected ) $( rigVal wantedRows )" "S-p30 .. $( rigIds c 01 39 | cut -c2- ) S-p30 older"
rigAssert "the older page then brings each session once" "$( rigVal wantedPaged | tr ' ' '\n' | sort | uniq -d | wc -l | tr -d ' ' ) $( rigVal wantedPaged | tr ' ' '\n' | grep -c '^S-p' )" "0 40"
rigAssert "one the rig holds no more is said in a box" "$( rigVal goneAt.dialog )" "message:ok|"

{ rigClosed c01 closed_01 1 ; for rigNo in $( seq -f %02g 2 39 ) ; do rigClosed "c$rigNo" "closed_$rigNo" 1 ; done ; } > "$rigPage"
rigOlderRun <<'RIGSCRIPT'
rowids short
RIGSCRIPT
rigAssert "a page 0 that is not full gives no row" "$( rigVal short )" ".. $( rigIds c 01 39 | cut -c2- )"

{ for rigNo in $( seq -f %02g 2 6 ) ; do rigClosed "p$rigNo" "past_$rigNo" 1 ; done ; } > "$rigPage --page 1"
echo 'script grows.sh' > "$MANAGER_SCREEN_RIG/mode.--manager-session-closed-list"
## the mode of the first page would answer the older ones too
echo rows > "$MANAGER_SCREEN_RIG/mode.--manager-session-closed-list --page 1"
rigOlderRun <<'RIGSCRIPT'
keys PGDN ENTER
wait older 10
keys UP UP UP
get held
advance 600
turn
wait closed-sessions 10
get later
rowids later
RIGSCRIPT
rigAssert "page 0 read again on its period keeps the pages read below it, and the session that moved off it" "$( rigVal later )" ".. S-n00 $( rigIds c 01 39 | cut -c2- )$( rigIds p 02 06 )"
rigAssert "and the selection stays on its session" "$( rigVal held.selected ) $( rigVal later.selected )" "S-c37 S-c37"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN LEFT PANES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_LEFT_PANES: OK (%d assertions, offline)\n' "$rigPassCount"
