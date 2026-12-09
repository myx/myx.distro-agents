#!/usr/bin/env bash
## Check of the folders of `Configuration` of the manager screen, on stand-in terminal and dispatcher. See MAGIC.md.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen=( "$MDLT_ORIGIN"/myx/myx.distro-.local/sh-lib/*/LocalManagerScreen.py )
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
rigTmp="$( rigTempDir AgentsManagerScreenConfigurationCheck )" || exit 1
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
rigFixtureRows="$rigTmp/fixture" ; mkdir -p "$rigFixtureRows"
## Fixture rows: one subject of the configuration, and the checks with their summary as `--manager-check-run` prints them.
rigFull='ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123 mdci@rig-host'
{
	rigRow subject workspace 1 Workspace_Paths
	rigRow line workspace paths workspace-root set /rig/ws_rig Workspace_Root - 'no:set_at_deployment:_a_wizard_will_change_it' - - - - - configuration
} > "$rigFixtureRows/rows.--manager-config-digest"
{
	rigRow check copilot - COPILOT_HARNESS_INSTALLED Copilot_Harness_Installed ok - -
	rigRow check grok - GROK_CREDENTIAL Grok_Credential fail 'XAI_API_KEY_is_not_set,_and_it_is_required' '/rig/ws_rig/DistroAgentsTools.fn.sh --owner-setup-grok --apply'
	rigRow check slack workspace_rig SLACK_TOKEN Slack_Token warn the_token_is_old -
	rigRow check scaleway - - Scaleway_Check skipped the_check_did_not_end_within_40_seconds -
	rigRow summary 4 1 1 1 1 42
} > "$rigFixtureRows/rows.--manager-check-run"
rigHostFull='rig-host ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIhostHOSThostHOSThostHOSThostHOSThostHOSThostHOSThost'
rigOursFull='ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIoursOURSoursOURSoursOURSoursOURSoursOURSoursOURSours mdci@rig-host'
rigKeyRow(){ ## key, label, group, purpose, type, fingerprint, file, state, the whole line or nothing -- a `key` row, the line with `_` for a blank; its <short> is a text the screen must never show
	if [ $# -ge 9 ] ; then rigRow key "$1" "$2" "$3" "$4" "$5" "$6" SHORT-never-shown "$7" "$8" "${9// /_}" ; else rigRow key "$1" "$2" "$3" "$4" "$5" "$6" SHORT-never-shown "$7" "$8" ; fi
}
## The keys list: four named groups out of alphabetic order, one unknown to the screen, whose key cannot be read.
{
	rigRow group trust-on-connect 1 Keys_To_Trust_When_Connecting -
	rigRow group add-to-git 2 Keys_To_Add_To_Git -
	rigRow group add-to-authorized-keys 1 Our_Key_For_Targets_That_Welcome_Us -
	rigRow group kept-for-the-rig 1 Keys_Of_The_Rig no_public_key_can_be_read_at_/rig/kept.pub
	rigKeyRow kept Kept_Key kept-for-the-rig 'a_key_of_a_group_no_screen_knows' - - /rig/kept.pub absent -
	rigKeyRow deploy Deploy_Key add-to-git 'the_deploy_key_of_this_server,_to_list_on_each_git_repository_it_reads' ssh-ed25519 SHA256:abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ /rig/mdci/deploy-keys/mdci.pub present "$rigFull"
	rigKeyRow host-ed25519 Host_Key_ED25519 trust-on-connect 'an_ssh_host_key_of_this_server,_for_the_known_hosts_of_those_who_connect_to_it' ssh-ed25519 SHA256:ZYXWVUTSRQPONMLKJIHGFEDCBAzyxwvutsrqponmlkj /rig/etc/ssh/ssh_host_ed25519_key.pub present "$rigHostFull"
	rigKeyRow generated Generated_Key add-to-git 'the_key_made_for_this_server' - - /rig/mdci/.ssh/id_ed25519.pub absent -
	rigKeyRow ours Our_Key add-to-authorized-keys 'our_own_key,_for_the_authorized_keys_of_a_target_that_welcomes_us' ssh-ed25519 SHA256:oursOURSoursOURSoursOURSoursOURSoursOURSour /rig/mdci/.ssh/ours.pub present "$rigOursFull"
} > "$rigFixtureRows/rows.--manager-keys-list"
## The same keys as an older tooling lists them: no row of a group, and no whole line at the end of a row.
{
	rigKeyRow deploy Deploy_Key add-to-git 'the_deploy_key_of_this_server' ssh-ed25519 SHA256:abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ /rig/mdci/deploy-keys/mdci.pub present
	rigKeyRow host-ed25519 Host_Key_ED25519 trust-on-connect 'an_ssh_host_key_of_this_server' ssh-ed25519 SHA256:ZYXWVUTSRQPONMLKJIHGFEDCBAzyxwvutsrqponmlkj /rig/etc/ssh/ssh_host_ed25519_key.pub present
} > "$rigTmp/older.keys"
## What the read of one key prints: the line to paste, and for the deploy key two repositories.
{
	rigRow paste "$rigFull"
	rigRow register myx/myx.common git@github.com:myx/myx.common.git
	rigRow register myx/myx.distro-agents git@github.com:myx/myx.distro-agents.git
} > "$rigFixtureRows/rows.--manager-keys-read deploy"
rigRow paste "$rigHostFull" > "$rigFixtureRows/rows.--manager-keys-read host-ed25519"
rigRow paste "$rigOursFull" > "$rigFixtureRows/rows.--manager-keys-read ours"
## `--manager-command-list` rows: in a workspace project, in no location, resolving to no file, in a plain folder.
printf '%s\t%s\n' DistroAgentsTools.fn.sh /rig/Workspaces/ws-one/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh \
	JumpRig.fn.sh /rig/elsewhere/sh-scripts/JumpRig.fn.sh ScreenTo.fn.sh - PlaceRig.fn.sh /rig/tools/pkg/sh-scripts/PlaceRig.fn.sh > "$rigFixtureRows/rows.--manager-command-list"
rigRow counters 0 0 0 0 0 0.42 > "$rigFixtureRows/rows"
## A fresh rig for one case: a copy of the fixtures, no call noted yet.
rigCase(){ ## name
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	cp "$rigFixtureRows"/* "$MANAGER_SCREEN_RIG/"
	: > "$MANAGER_SCREEN_RIG/calls"
	: > "$MANAGER_SCREEN_RIG/words"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
}
rigScript(){ ## the commands of the driver on standard input, after the ones that name the stand-in, the time and the size; what it printed is kept in rigOut
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize %s\nroot active-sessions\n' "$rigTools" '120 40' ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ ## name -- the value of the first `<name>=` line
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p
}
rigPane(){ ## tag, line counted from 1 -- the left pane's part of that line of the screen, without the spaces at its end
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C sed -n "${2}p" | LC_ALL=C sed -e "s/^$1|//" -e 's/^┌\(─\)* \(.*\) \(─\)*┐.*$/ \2/' -e 's/^╔\(═\)* \(.*\) \(═\)*╗.*$/ \2/' -e 's/^│/ /' -e 's/^║/ /' -e 's/│.*$//' -e 's/║.*$//' -e 's/  *$//'
}
rigPaneHolds(){ ## tag, text -- how many lines of the left pane of that screen are exactly the text, the spaces at their ends aside
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C sed -e "s/^$1|//" -e 's/^┌\(─\)* \(.*\) \(─\)*┐.*$/ \2/' -e 's/^╔\(═\)* \(.*\) \(═\)*╗.*$/ \2/' -e 's/^│/ /' -e 's/^║/ /' -e 's/│.*$//' -e 's/║.*$//' -e 's/  *$//' | LC_ALL=C grep -c -x -F -- "$2" || :
}
rigScreenHolds(){ ## tag, text -- how many lines of that whole screen hold the text anywhere
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C grep -c -F -- "$2" || :
}
rigCalled(){ ## the arguments of a start -- how many times the stand-in was started with exactly those
	LC_ALL=C grep -c -x -F -- "$1" "$MANAGER_SCREEN_RIG/calls" || :
}
rigJoined(){ ## tag -- the left pane of that screen as one text with no blank in it: its lines one after another, so a text holds whatever the wrap
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C sed -e "s/^$1|//" -e 's/^│//' -e 's/^║//' -e 's/│.*$//' -e 's/║.*$//' | LC_ALL=C tr -d ' \n'
}
rigColumnJoined(){ ## tag, the head of a column -- that column of the table of the left pane as one text with no blank in it: its cells one after another, so a text holds whatever the wrap
	printf '%s\n' "$rigOut" | "$rigPython" -I -B -c '
import sys
tagName, headText = sys.argv[1:3]
paneLines = [shownLine[len(tagName) + 1:] for shownLine in sys.stdin.read().split("\n") if shownLine.startswith(tagName + "|")]
paneLines = [paneLine[1:paneLine.find("│", 1)] if "│" in paneLine[1:] else paneLine[1:] for paneLine in paneLines]
headAt = [paneLine.find(headText) for paneLine in paneLines]
headRows = [rowNumber for rowNumber, headPlace in enumerate(headAt) if headPlace >= 0]
print("".join(paneLine[headAt[headRows[0]]:].replace(" ", "") for paneLine in paneLines[headRows[0] + 1:]) if headRows else "")
' "$1" "$2"
}
rigSqHolds(){ ## tag, text -- how many lines of that screen hold the text, every run of blanks in them as one
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C tr -s ' ' | LC_ALL=C grep -c -F -- "$2" || :
}
rigCell(){ ## name -- the cells of that name, without the spaces at their end and with every run of spaces as one
	rigVal "$1" | LC_ALL=C sed -e 's/  *$//' -e 's/   */ ~ /g'
}

echo "-- Configuration holds its two folders ahead of its subjects --"
rigCase root
rigScript <<'RIGSCRIPT'
turn
keys 9
wait list 30
turn
get in
cells row2 3 85 119
cells row3 4 85 119
cells row4 5 85 119
cells row5 6 85 119
cells rowH 7 85 119
cells rowD 8 85 119
cells row6 10 85 119
keys DOWN
turn
show c
keys DOWN
turn
show k
advance 11
turn 3
RIGSCRIPT
rigAssert "Config Checker and Server Keys stand under the row that goes up, each a row that is entered, then the subjects" "$( rigVal in.rows ) [$( rigCell row2 )][$( rigCell row3 )][$( rigCell row4 )][$( rigCell row5 )][$( rigCell rowH )][$( rigCell rowD )][$( rigCell row6 )]" "9 [ Config Checker ~ ►][ Server Keys ~ ►][ CLI Presets and Tiers ~ ►][ Git Settings ~ ►][ Configure Harness ~ ►][ Installed Subsystems ~ ►][]"
rigAssert "on Config Checker the left window says that the checks were not run, and which key runs them" "[$( rigPane c 2 )][$( rigPane c 3 )][$( rigPane c 4 )]" "[ Config Checker [wrap]][ The checks were not run yet in this run of the screen.][ r runs them. It is the read-only diagnosis of each part of the installation: it]"
rigAssert "the checks are not run before their folder is entered, whatever time passes; the keys are listed once the selection has rested on their folder" "$( rigCalled --manager-check-run ) $( rigCalled --manager-keys-list ) [$( rigPane k 2 )]" "0 1 [ Server Keys [wrap]]"

echo "-- Config Checker: the checks are run on demand alone --"
rigCase checker
printf 'sleep 1\n' > "$MANAGER_SCREEN_RIG/mode.--manager-check-run"
rigScript <<'RIGSCRIPT'
turn
keys 9
wait list 30
keys DOWN ENTER
advance 11
turn 3
keys u
advance 11
turn 3
get in
show in
cells inRun 3 85 119
cells inStatus 39 0 120
keys r
turn
get asked
keys r
get twice
wait check 30
turn
get done
cells row2 3 85 119
cells row3 4 85 119
cells row4 5 85 119
cells row5 6 85 119
cells row6 7 85 119
cells row7 8 85 119
show u
advance 11
turn 3
keys DOWN DOWN DOWN
turn
get g
show g
cells gStatus 39 0 120
keys ENTER
get enter
keys DOWN
turn
show s
keys BACKSPACE
turn
get up
show f
keys ENTER
advance 11
turn 3
get back
RIGSCRIPT
rigAssert "entering it runs nothing, nor does time, nor does the key that reads now: the list holds the row that goes up and the row that runs the checks, nothing is populating, and the status line names the key that runs them" "$( rigVal in.path ) $( rigVal in.rows ) $( rigVal in.reading | LC_ALL=C grep -c -F checker ) $( rigScreenHolds in 'Populating' ) [$( rigCell inRun )] [$( rigVal inStatus | sed 's/  *$//' )]" "configuration/checker 2 0 0 [ Run Config Checker...] [ ENTER Open  BSP Up  a Active  u Read  m Menu  ^X Exit  r Run  TAB Window  ? Help  w Cut]"
rigAssert "r asks for the run, and the status line says so"          "[$( rigVal asked.notice )] $( rigVal asked.reading | LC_ALL=C grep -c -F 'list:configuration/checker' )" "[Run the checks: asked of the tooling, it takes up to a minute] 1"
rigAssert "r while it runs asks for no second run"                   "[$( rigVal twice.notice )]" "[Run the checks: it is running]"
rigAssert "when it has answered the checks are listed in the order of the operation, each with its state at the end of its row" "$( rigVal done.rows ) [$( rigVal done.notice )] [$( rigCell row2 )][$( rigCell row4 )][$( rigCell row5 )][$( rigCell row6 )][$( rigCell row7 )]" "6 [] [ Run Config Checker...][ Copilot Harness Installed ~ ok][ Grok Credential ~ fail][ Slack Token ~ warn][ Scaleway Check ~ skipped]"
rigAssert "on the row that goes up the left window is every check as a table, the worst first, nothing above it; how many in the frame" "[$( rigPane u 3 | LC_ALL=C tr -s ' ' )][$( rigPane u 5 | LC_ALL=C tr -s ' ' )] $( rigScreenHolds u '4 checks' ) $( rigScreenHolds u ' 4 rows ' )" "[ CHECK STATE DOMAIN REASON][ Grok Credential fail grok XAI API KEY is not set, and it is required] 0 1"
rigAssert "a check selected: its state first, why, and its remedy as it is printed" "$( rigVal g.selectedLabel ) [$( rigPane g 2 )][$( rigPane g 3 )][$( rigPane g 5 )][$( rigPane g 7 )]" "Grok Credential [ Grok Credential [wrap]][  state  fail][ XAI API KEY is not set, and it is required][  remedy  /rig/ws_rig/DistroAgentsTools.fn.sh --owner-setup-grok --apply]"
rigAssert "then where it is from, and that the screen runs no remedy" "[$( rigPane g 8 )][$( rigPane g 9 )] $( rigPaneHolds g ' The remedy is a command for a console: the screen runs none.' ) $( rigPaneHolds s '  section  workspace_rig' )" "[  domain  grok][  key     GROK_CREDENTIAL] 1 1"
rigAssert "Enter on a check opens nothing, and calls nothing"        "[$( rigVal enter.dialog )] [$( rigVal enter.notice )] $( rigVal enter.path )" "[] [Open: this row has nothing to open] configuration/checker"
rigAssert "left and entered again it holds what the run gave, its table first: it was run once, by its key alone, with no argument" "$( rigVal up.path ) $( rigVal up.selected ) [$( rigPane f 3 | LC_ALL=C sed 's/[0-9][0-9]:[0-9][0-9]:[0-9][0-9]/HH:MM:SS/' )] $( rigVal back.rows ) $( rigCalled --manager-check-run ) $( LC_ALL=C grep -c -e '--manager-check-run' "$MANAGER_SCREEN_RIG/calls" )" "configuration checker [  CHECK                 STATE   DOMAIN   REASON] 6 1 1"

echo "-- a run of the checks that fails says so in a box --"
rigCase checkfails
printf 'fail\n' > "$MANAGER_SCREEN_RIG/mode.--manager-check-run"
rigScript <<'RIGSCRIPT'
turn
keys 9
wait list 30
keys DOWN ENTER r
wait check 30
turn
get failed
RIGSCRIPT
rigAssert "what the operation wrote stands whole in a box"            "[$( rigVal failed.dialogTitle )] [$( rigVal failed.dialogHolds )] [$( rigVal failed.notice )]" "[A read failed] [operation: --manager-check-run / rig-tools: a line that is no error / rig-tools: ⛔ ERROR: the rig said fail] []"

echo "-- Server Keys: the groups from the rows, every key whole --"
rigCase keys
rigScript <<'RIGSCRIPT'
turn
keys 9
wait list 30
keys DOWN DOWN ENTER
wait list 30
turn
wait plan 30
turn
wait plan 30
turn
wait plan 30
turn
get in
cells row2 3 85 119
cells row3 4 85 119
cells row4 5 85 119
cells row5 6 85 119
cells row6 7 85 119
cells row7 8 85 119
cells row8 9 85 119
show u
advance 11
turn 3
get aged
keys DOWN
turn
get g
show g
keys DOWN DOWN DOWN
turn
get d
show d
cells dStatus 39 0 120
style bw
show dbw
style magic
show dmagic
style tv
keys f
get asked
wait plan 30
turn
box b
keys ENTER
get closed
keys DOWN
turn
show a
keys f
get absent
keys DOWN f
get gf
RIGSCRIPT
rigAssert "entering it reads the list once, and each key that can be read once by its name, the deploy key once more for its box below; no period reads any again" "$( rigVal in.path ) $( rigVal in.rows ) $( rigCalled --manager-keys-list ) $( rigCalled '--manager-keys-read deploy' ) $( rigCalled '--manager-keys-read host-ed25519' ) $( rigCalled '--manager-keys-read ours' ) $( rigCalled '--manager-keys-read generated' ) $( rigVal aged.reading | LC_ALL=C grep -c -F keys )" "configuration/keys 10 1 2 1 1 0 0"
rigAssert "the groups stand in the order of the operation, each by the label its row gives, its keys under it" "[$( rigCell row2 )][$( rigCell row3 )][$( rigCell row4 )][$( rigCell row5 )][$( rigCell row6 )][$( rigCell row7 )][$( rigCell row8 )]" "[ Keys To Trust When Connecting][ ~ Host Key ED25519][ Keys To Add To Git][ ~ Deploy Key][ ~ Generated Key ~ absent][ Our Key For Targets That Welcome…][ ~ Our Key]"
rigAssert "on the row that goes up: one table, each group under its label, each key with its type and its whole public line" "[$( rigPane u 3 | LC_ALL=C tr -s ' ' )][$( rigPane u 4 | LC_ALL=C tr -s ' ' )][$( rigPane u 5 | LC_ALL=C tr -s ' ' )] $( rigColumnJoined u 'PUBLIC LINE' | LC_ALL=C grep -c -F 'rig-hostssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAIhostHOSThostHOSThostHOSThostHOSThostHOSThostHOSThost' )" \
	"[ KEY TYPE PUBLIC LINE][ Keys To Trust When Connecting][ Host Key ssh-ed25519 rig-host ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIhostHOSTh] 1"
rigAssert "a key that cannot be read says so, and the key of ours for a target stands whole as the others" "$( rigScreenHolds u 'absent: /rig/mdci/.ssh/id_ed25519.pub' ) $( rigPaneHolds u '  Our Key For Targets That Welcome Us' ) $( rigColumnJoined u 'PUBLIC LINE' | LC_ALL=C grep -c -F 'ssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAIoursOURSoursOURSoursOURSoursOURSoursOURSoursOURSoursmdci@rig-host' ) $( rigColumnJoined u 'PUBLIC LINE' | LC_ALL=C grep -c -F 'ssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAIabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123mdci@rig-host' )" "1 1 1 1"
rigAssert "a group the screen was never told of stands as the others, by its row, with the note of that row under its label" "$( rigPaneHolds u '  Keys Of The Rig' ) $( rigSqHolds u '│ - - no public key can be read at /rig/kept.pub' ) $( rigSqHolds u '│ Kept Key - absent: /rig/kept.pub' )" "1 1 1"
rigAssert "a group selected: the left window shows that group alone, and the key of a key says it is not for it" "$( rigVal g.selected ) [$( rigPane g 2 )][$( rigPane g 4 )] $( rigPaneHolds g '  Keys To Add To Git' ) [$( rigVal gf.selected )] [$( rigVal gf.notice )] [$( rigVal gf.dialog )]" "group trust-on-connect [ Keys To Trust When Connecting [wrap]][  Keys To Trust When Connecting] 0 [group add-to-authorized-keys] [Full public line: for a server key, not for what is selected] []"
rigAssert "a key selected: what it is for, its type, its fingerprint, its file, its group as the row named it" "$( rigVal d.selected ) [$( rigPane d 2 )][$( rigPane d 3 )][$( rigPane d 5 )][$( rigPane d 6 )][$( rigPane d 7 )][$( rigPane d 8 )]" \
	"deploy [ Deploy Key [wrap]][ the deploy key of this server, to list on each git repository it reads][  type         ssh-ed25519][  fingerprint  SHA256:abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ][  file         /rig/mdci/deploy-keys/mdci.pub][  group        Keys To Add To Git]"
rigAssert "then its whole public line, as it is pasted, what goes on set further in" "[$( rigPane d 12 )][$( rigPane d 13 )] $( rigPane d 14 | LC_ALL=C grep -c '^       AAAAC3NzaC1lZDI1NTE5AAAAIabc' ) $( rigJoined d | LC_ALL=C grep -c -F 'ssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAIabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123mdci@rig-host' )" "[ Its public line, whole, as it is pasted:][   ssh-ed25519] 1 1"
rigAssert "where it is to be registered; no sentence names the key that shows it alone: the status line names it" "$( rigPaneHolds d ' It is to be registered on each of these repositories:' ) $( rigPaneHolds d '   myx/myx.common git@github.com:myx/myx.common.git' ) $( rigPaneHolds d '   myx/myx.distro-agents git@github.com:myx/myx.distro-agents.git' ) $( rigPaneHolds d ' f shows it alone, in a box to copy.' ) [$( rigVal dStatus | sed 's/  *$//' )]" "1 1 1 0 [ f Full  R Regenerate  d Delete  ENTER Full  BSP Up  a Active  / Filter  u Read  m Menu  ^X Exit  TAB Window  ? Help]"
rigAssert "it is whole in Basic B/W and in Magic too"                "$( rigJoined dbw | LC_ALL=C grep -c -F 'ssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAIabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123mdci@rig-host' ) $( rigJoined dmagic | LC_ALL=C grep -c -F 'ssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAIabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123mdci@rig-host' )" "1 1"
rigAssert "the shortened key of a row is nowhere on the screen, and no line of the left window is cut" "$( rigScreenHolds u 'SHORT-never' ) $( rigScreenHolds g 'SHORT-never' ) $( rigScreenHolds d 'SHORT-never' ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep -e '^u|' -e '^d|' | LC_ALL=C sed -e 's/│║.*$//' | LC_ALL=C grep -c -F '…' )" "0 0 0 0"
rigAssert "f opens the box of that key alone, which says that its line is being read" "[$( rigVal asked.dialog )] [$( rigVal asked.dialogTitle )] [$( rigVal asked.dialogHolds )]" "[keyline:ok|] [Deploy Key] [Its public line is being read.]"
rigAssert "it is read anew for the box, by the name of the key, and stands whole there, broken only where the box is full" "$( rigCalled '--manager-keys-read deploy' ) $( rigScreenHolds b '║    ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIabcdefghijklmnopqrstuvwxyzABCDEFGHIJ   ║' ) $( rigScreenHolds b '║   KLMNOPQRSTUVWXYZ0123 mdci@rig-host' ) $( rigScreenHolds b ' »OK« ▅' )" "2 1 1 1"
rigAssert "with its group, its type and its fingerprint, and where it is to be registered" "$( rigScreenHolds b 'group     Keys To Add To Git' ) $( rigScreenHolds b 'type      ssh-ed25519' ) $( rigScreenHolds b 'fingerprint SHA256:abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ' ) $( rigScreenHolds b '  myx/myx.common  git@github.com:myx/myx.common.git' ) $( rigScreenHolds b '  myx/myx.distro-agents  git@github.com:myx/myx.distro-agents.git' )" "1 1 1 1 1"
rigAssert "Enter closes the box"                                     "[$( rigVal closed.dialog )]" "[]"
rigAssert "a key that cannot be read says so, and f opens no box and reads nothing" "$( rigPaneHolds a ' No public key can be read at its file.' ) $( rigPaneHolds a '  state  absent' ) [$( rigVal absent.dialog )] [$( rigVal absent.notice )] $( LC_ALL=C grep -c -e '--manager-keys-read' "$MANAGER_SCREEN_RIG/calls" )" "1 1 [] [Full public line: no public key can be read there] 4"

echo "-- Config Checker: its row runs the checks like the key, and a run goes on when its folder is left --"
rigCase checkrow
printf 'sleep 2\n' > "$MANAGER_SCREEN_RIG/mode.--manager-check-run"
rigScript <<'RIGSCRIPT'
turn
keys 9
wait list 30
keys DOWN ENTER
turn 3
keys DOWN ENTER
turn
get asked
keys ENTER
get twice
turn
keys BACKSPACE
turn
get left
show left
keys ENTER
turn
get back
show back
wait check 30
turn
get done
RIGSCRIPT
rigAssert "Enter on the row Run Config Checker asks for the run, as the key does: once, with the same words" "[$( rigVal asked.notice )] $( rigVal asked.reading | LC_ALL=C grep -c -F 'list:configuration/checker' ) [$( rigVal twice.notice )]" "[Run Config Checker: asked of the tooling, it takes up to a minute] 1 [Run Config Checker: it is running]"
rigAssert "the folder left while they run: its row says that they run, the folder entered again says it and its list is populating as it is, and nothing starts the run anew" "$( rigVal left.path | LC_ALL=C sed 's/^$/-/' ) [$( rigVal left.selectedLabel )] $( rigScreenHolds left 'They are running now' ) $( rigVal back.path ) $( rigScreenHolds back 'They are running now' ) $( rigScreenHolds back 'Populating' ) $( rigCalled --manager-check-run )" "configuration [Config Checker] 1 configuration/checker 1 1 1"
rigAssert "the run that went on answered: the checks stand in the folder, still by the one run" "$( rigVal done.rows ) $( rigCalled --manager-check-run )" "6 1"

echo "-- Server Keys, as the list names its two groups now: ours, of several kinds, and the keys we trust --"
rigTrustedFull='ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAItrustedTRUSTEDtrustedTRUSTEDtrustedTRUSTEDtrusted laptop@rig'
{
	rigRow group ours 2 Our_Keys_To_Trust -
	rigKeyRow deploy Deploy_Key add-to-git 'the_deploy_key_of_this_server' ssh-ed25519 SHA256:abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ /rig/mdci/deploy-keys/mdci.pub present "$rigFull"
	rigKeyRow host-ed25519 Host_Key_ED25519 trust-on-connect 'an_ssh_host_key_of_this_server' ssh-ed25519 SHA256:ZYXWVUTSRQPONMLKJIHGFEDCBAzyxwvutsrqponmlkj /rig/etc/ssh/ssh_host_ed25519_key.pub present "$rigHostFull"
	rigRow group trusted 1 Keys_We_Trust -
	rigKeyRow trusted-1 laptop@rig trusted 'a_key_this_account_trusts' ssh-ed25519 SHA256:trustedTRUSTEDtrustedTRUSTEDtrustedTRUSTEDtru /rig/mdci/.ssh/authorized_keys present "$rigTrustedFull"
} > "$rigTmp/groups.keys"
rigCase groups
cp "$rigTmp/groups.keys" "$MANAGER_SCREEN_RIG/rows.--manager-keys-list"
rigRow paste "$rigTrustedFull" > "$MANAGER_SCREEN_RIG/rows.--manager-keys-read trusted-1"
rigScript <<'RIGSCRIPT'
turn
keys 9
wait list 30
keys DOWN DOWN ENTER
wait list 30
turn
wait plan 30
turn
wait plan 30
turn
wait plan 30
turn
get in
cells row2 3 85 119
cells row3 4 85 119
cells row4 5 85 119
cells row5 6 85 119
cells row6 7 85 119
show u
RIGSCRIPT
rigAssert "two groups, each by the label its row gives, the keys under the row ahead of them whatever each is for, the keys we trust last" "$( rigVal in.rows ) [$( rigCell row2 )][$( rigCell row3 )][$( rigCell row4 )][$( rigCell row5 )][$( rigCell row6 )]" "6 [ Our Keys To Trust][ ~ Deploy Key][ ~ Host Key ED25519][ Keys We Trust][ ~ laptop@rig]"
rigAssert "a key we trust is read by its name as the others are, and its whole line stands in its row" "$( rigCalled '--manager-keys-read trusted-1' ) $( rigColumnJoined u 'PUBLIC LINE' | LC_ALL=C grep -c -F 'ssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAItrustedTRUSTEDtrusted' )" "1 1"

echo "-- an older tooling: no row of a group and no whole line in the list --"
rigCase older
cp "$rigTmp/older.keys" "$MANAGER_SCREEN_RIG/rows.--manager-keys-list"
rigScript <<'RIGSCRIPT'
turn
keys 9
wait list 30
keys DOWN DOWN ENTER
wait list 30
turn
wait plan 30
turn
wait plan 30
turn
get in
cells row2 3 85 119
cells row3 4 85 119
cells row4 5 85 119
cells row5 6 85 119
show u
RIGSCRIPT
rigAssert "a group shows by its word, the dashes as blanks, capitalised, in the order its keys come" "$( rigVal in.rows ) [$( rigCell row2 )][$( rigCell row3 )][$( rigCell row4 )][$( rigCell row5 )]" "5 [ Add to git][ ~ Deploy Key][ Trust on connect][ ~ Host Key ED25519]"
rigAssert "the whole line of each key is read by its name, once, and stands in its row" "$( rigCalled '--manager-keys-read deploy' ) $( rigCalled '--manager-keys-read host-ed25519' ) $( rigColumnJoined u 'PUBLIC LINE' | LC_ALL=C grep -c -F 'ssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAIabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123mdci@rig-host' ) $( rigColumnJoined u 'PUBLIC LINE' | LC_ALL=C grep -c -F 'rig-hostssh-ed25519AAAAC3NzaC1lZDI1NTE5AAAAIhostHOSThostHOSThostHOSThostHOSThostHOSThostHOSThost' ) $( rigScreenHolds u 'SHORT-never' )" "1 1 1 1 0"

echo "-- a key whose line cannot be read: its place says so, and so does its box --"
rigCase keyfails
cp "$rigTmp/older.keys" "$MANAGER_SCREEN_RIG/rows.--manager-keys-list"
printf 'fail\n' > "$MANAGER_SCREEN_RIG/mode.--manager-keys-read"
rigScript <<'RIGSCRIPT'
turn
keys 9
wait list 30
keys DOWN DOWN ENTER
wait list 30
turn
wait plan 30
turn
wait plan 30
turn
get in
show u
keys DOWN DOWN
turn
keys f
wait plan 30
turn
get failed
RIGSCRIPT
rigAssert "under each key the folder says that its line could not be read, and no box opens of itself" "[$( rigVal in.dialog )] $( rigColumnJoined u 'PUBLIC LINE' | LC_ALL=C grep -o -F 'Itspubliclinecouldnotberead:rig-tools:⛔ERROR:therigsaid' | LC_ALL=C awk 'END { print NR ; }' )" "[] 2"
rigAssert "its own box says that it could not be read, and no other box opens" "[$( rigVal failed.dialog )] [$( rigVal failed.dialogHolds )] $( rigVal failed.waiting )" "[keyline:ok|] [Its public line could not be read: / rig-tools: ⛔ ERROR: the rig said fail] 0"

echo "-- inside a subject the lines stand group by group, where its groups hold lines of one name --"
rigCase groups
rigGroupLine(){ ## subject, group, key, state, value, label -- a line of the configuration as `--full` prints one
	rigRow line "$1" "$2" "$3" "$4" "$5" "$6" - 'no:set_at_deployment:_a_wizard_will_change_it' - - - - - configuration
}
{
	rigRow subject cli 8 CLI_Services
	rigRow group cli workspace 1 Workspace_Defaults
	rigGroupLine cli workspace SPAWN_CLI_SERVICE set claude Spawn_CLI_Service
	rigRow group cli claude 2 claude
	rigGroupLine cli claude usable set yes CLI_Usable
	rigGroupLine cli claude RIG_CLI_KEY secret-set 'sk-n**********' CLI_Key
	rigGroupLine cli grok usable missing no CLI_Usable
	rigRow group cli copilot 1 -
	rigGroupLine cli copilot usable set yes CLI_Usable
	rigRow group cli claude-native 2 claude-native
	rigGroupLine cli claude-native present set /rig/bin/claude CLI_Present
	rigGroupLine cli claude-native usable set yes CLI_Usable
	rigRow subject loop 2 Loop_State
	rigGroupLine loop main-loop running set no Running
	rigGroupLine loop main-loop recheck set soon Recheck
} > "$MANAGER_SCREEN_RIG/rows.--manager-config-digest"
rigScript <<'RIGSCRIPT'
turn
at @configuration cli
turn
wait list 30
turn
get in
cells r1 3 85 119
cells r2 4 85 119
cells r3 5 85 119
cells r4 6 85 119
cells r5 7 85 119
cells r6 8 85 119
cells r7 9 85 119
cells r8 10 85 119
cells r9 11 85 119
cells r10 12 85 119
keys DOWN DOWN
turn
border wtitle 1 0 84
keys DOWN
turn
get head
show hc
keys ENTER
get entered
keys DOWN DOWN DOWN DOWN
turn
get line
border title 1 0 84
show u
at @configuration loop
turn
wait list 30
turn
get one
cells o1 3 85 119
cells o2 4 85 119
cells o3 5 85 119
RIGSCRIPT
rigTrim(){ ## name -- the cells of that name without the spaces at their end
	rigVal "$1" | LC_ALL=C sed -e 's/  *$//'
}
rigAssert "a subject with groups of lines of one name: a heading for each group, and each line under its own, set in by two" "$( rigVal in.path ) $( rigVal in.rows ) [$( rigTrim r1 )][$( rigTrim r2 )][$( rigTrim r3 )][$( rigTrim r4 )][$( rigTrim r5 )][$( rigTrim r6 )][$( rigTrim r7 )][$( rigTrim r8 )][$( rigTrim r9 )][$( rigTrim r10 )]" "configuration/cli 13 [ Workspace Defaults][   Spawn CLI Service][ claude][   CLI Usable][   CLI Key...][ grok][   CLI Usable][ copilot][   CLI Usable][ claude-native]"
rigAssert "a heading is the label the row of its group gives, and a line under it is titled with that label; a group whose row gives none, and one that has no row, as a digest of before prints it, keep their own word" "[$( rigTrim r1 )] [$( rigVal wtitle )] [$( rigTrim r3 )] [$( rigTrim r6 )] [$( rigTrim r8 )]" "[ Workspace Defaults] [Workspace Defaults: Spawn CLI Service [wrap]] [ claude] [ grok] [ copilot]"
rigAssert "a heading selected: the left window shows that group alone, a table CLI KEY VALUE, each line by its CLI and its key with what it reads as, of a secret only its state" "[$( rigVal head.selected )] [$( rigPane hc 2 )][$( rigPane hc 3 | LC_ALL=C tr -s ' ' )][$( rigPane hc 4 | LC_ALL=C tr -s ' ' )][$( rigPane hc 5 | LC_ALL=C tr -s ' ' )][$( rigPane hc 6 | LC_ALL=C tr -s ' ' )][$( rigPane hc 7 | LC_ALL=C tr -s ' ' )] $( rigScreenHolds hc sk-never-shown ) $( rigScreenHolds hc SETTING )" "[group claude] [ claude [wrap]][ KEY VALUE][][ usable yes][][ RIG_CLI_KEY sk-n**********] 0 0"
rigAssert "Enter on a heading does nothing: the status line says that the row has nothing to open" "[$( rigVal entered.path )] [$( rigVal entered.selected )] [$( rigVal entered.notice )] [$( rigVal entered.dialog )]" "[configuration/cli] [group claude] [Open: this row has nothing to open] []"
rigAssert "a line selected: its window is titled with its group ahead of its label, a missing one is read as it is, and its facts name the group" "[$( rigVal line.selected )] [$( rigVal title )] $( rigPaneHolds u '  group   grok' ) $( rigPaneHolds u '  key     usable' )" "[grok usable] [grok: CLI Usable [wrap]] 1 1"
rigAssert "a subject with one group shows no heading: its lines alone, as they come" "$( rigVal one.path ) $( rigVal one.rows ) [$( rigTrim o1 )][$( rigTrim o2 )][$( rigTrim o3 )]" "configuration/loop 3 [ Running][ Recheck][]"

echo "-- Tooling Commands, in Manuals (Help): the commands the completion gathers, by the names a user types, each with its file, and the help of each --"
rigCase commands
## One command's help stands, another's is empty; a place makes a path show by its key.
printf 'place\tws-one\tWs_One\tworkspace\tread-write\t/rig/Workspaces/ws-one\tpresent\tyes\t2\nplace\ttools-dir\tTools_Dir\tdirectory\tread-only\t/rig/tools\tpresent\tno\t-\n' > "$MANAGER_SCREEN_RIG/rows.--manager-place-list"
printf '📘 syntax: DistroAgentsTools.fn.sh --only-in-the-include\n📘 syntax: DistroAgentsTools.fn.sh <rig-arg>\n\n##  Summary:\n\n\t\tDoes the rig thing, `with_code` and **strong**.\n\n##  Options:\n\n\t\t--rig-option <value>\n\t\t\tWhat the option does, a long sentence that goes on and on, so that it is broken across the width of the left window, and ENDWORD.\n' > "$MANAGER_SCREEN_RIG/rows.--manager-help-read DistroAgentsTools.fn.sh"
: > "$MANAGER_SCREEN_RIG/rows.--manager-help-read JumpRig.fn.sh"
rigScript <<'RIGSCRIPT'
turn
root manuals
keys ENTER
wait list 30
keys DOWN DOWN
wait focus 30
turn
get on
show t
keys ENTER
wait list 30
turn
get in
cells row2 3 85 119
cells row3 4 85 119
cells row4 5 85 119
keys DOWN
wait view 30
turn
get help
show h
roles hr
keys g
turn
get raw
show r
keys b TAB w
turn
get cut
show c
keys w TAB DOWN
wait view 30
turn
get none
show n
RIGSCRIPT
rigAssert "on its row the left window is a table of each name and where it is, nothing above it, how many in the frame, once the selection has rested there" "$( rigVal on.selectedLabel ) [$( rigPane t 2 )][$( rigPane t 3 )] $( rigScreenHolds t '4 commands' ) $( rigScreenHolds t ' 4 rows ' )" "Tooling Commands [ Tooling Commands [wrap]][  NAME                     PATH] 0 1"
rigAssert "PATH is where the command is located, its project as workspace:project path, under the source folder of the workspace, no file name, no sh-scripts, no source; a folder in no workspace's source by the place: form, in no location as it is, and a dash where nothing resolves, in the order the operation gives" "$( rigColumnJoined t PATH | LC_ALL=C cut -c1-56 ) $( rigColumnJoined t PATH | LC_ALL=C grep -c -F -e '.fn.sh' -e 'sh-scripts' -e 'source/' )" "ws-one:myx/myx.distro-agents/rig/elsewhere-tools-dir:pkg 0"
rigAssert "it is read by the one operation, with no argument, once" "$( rigCalled --manager-command-list ) $( LC_ALL=C grep -c -e '--manager-command-list' "$MANAGER_SCREEN_RIG/calls" )" "1 1"
rigAssert "inside, each command is a row of its own, by its name" "$( rigVal in.path ) $( rigVal in.rows ) [$( rigCell row2 )][$( rigCell row3 )][$( rigCell row4 )]" "manuals/commands 5 [ DistroAgentsTools.fn.sh][ JumpRig.fn.sh][ ScreenTo.fn.sh]"
rigAssert "a command selected: its help is read by the help read with its name, once, and the left window shows it rendered, its title says so" "$( rigVal help.selected ) $( rigCalled '--manager-help-read DistroAgentsTools.fn.sh' ) [$( rigPane h 2 )] $( rigPaneHolds h ' 📘 syntax: DistroAgentsTools.fn.sh --only-in-the-include' ) $( rigPaneHolds h '  Summary:' ) $( rigScreenHolds h '##' ) $( rigScreenHolds h '**' ) $( rigScreenHolds h '`' )" "DistroAgentsTools.fn.sh 1 [ DistroAgentsTools.fn.sh [markdown] [wrap]] 1 1 0 0 0"
rigAssert "its option heads its text, set in as the help sets it, plain as --help prints it, and a long sentence is broken to the window" "$( rigPaneHolds h '         --rig-option <value>' ) $( printf '%s\n' "$rigOut" | "$rigPython" -I -c '
import sys
shownTag, rolesTag, wantText = sys.argv[1:4]
allLines = sys.stdin.read().split("\n")
textLines = [oneLine[len(shownTag) + 1:] for oneLine in allLines if oneLine.startswith(shownTag + "|")]
letterLines = [oneLine[len(rolesTag) + 1:] for oneLine in allLines if oneLine.startswith(rolesTag + "|")]
for rowNumber, textLine in enumerate(textLines):
    if wantText in textLine and rowNumber < len(letterLines):
        textAt = textLine.index(wantText)
        print(letterLines[rowNumber][textAt:textAt + len(wantText)])
        break
else:
    print("none")
' h hr '--rig-option <value>' ) $( rigScreenHolds h 'ENDWORD' ) $( rigScreenHolds h 'What the option does, a long sentence that goes on and on, so that it is broken across the width of the left window, and ENDWORD.' )" "1 .................... 1 0"
rigAssert "g shows it as it is, b renders it again, and w cuts each line instead of breaking it" "$( rigVal raw.textMode ) $( rigPaneHolds r ' ##  Summary:' ) $( rigVal cut.textMode ) $( rigScreenHolds c 'What the option does, a long sentence that goes on and on, so that' ) $( rigScreenHolds c 'ENDWORD' ) $( rigScreenHolds c '[cut]' )" "raw 1 summary 1 0 1"
rigAssert "a command whose help read gives nothing says plainly that it has no help file, and only the selected commands were read" "$( rigVal none.selected ) $( rigPaneHolds n ' JumpRig.fn.sh has no help file beside it.' ) $( LC_ALL=C grep -c -e '^--manager-help-read' "$MANAGER_SCREEN_RIG/calls" ) $( rigCalled '--manager-help-read ScreenTo.fn.sh' )" "JumpRig.fn.sh 1 2 0"

echo "-- Diagnostics: the resolved context of the tooling, read-only, a name and a value, and the team-data checkout diagnosis --"
rigCase diag
printf 'team-member: user-rig\nsession-id: \nselect-workspace: /rig/ws_rig\nMDAT_SLACK_BOT_TOKEN: xoxb-12**********\nMDAT_DATA_ROOT: /rig/ws_rig/.local/team-data\n' > "$MANAGER_SCREEN_RIG/rows.--intern-context-show"
printf 'TEAM-DATA-CHECKOUT: /rig/ws/team-data branch main is 3 local commit(s) ahead of origin/main and 1 behind it\nTEAM-DATA-LOCAL-COMMIT: 1a88232 local one\nTEAM-DATA-REMOTE-COMMIT: 9dd65d9 elsewhere\nTEAM-DATA-TRIAL-MERGE: clean\nTEAM-DATA-REPAIR-OFFER: to keep the local commits merged: DistroAgentsItems.fn.sh --repair-team-data-checkout --team-member magic-coordinator --keep-merged\nTEAM-DATA-REPAIR-OFFER: to set the local commits aside and take the remote: DistroAgentsItems.fn.sh --repair-team-data-checkout --team-member magic-coordinator --take-remote\n' > "$MANAGER_SCREEN_RIG/rows.--repair-team-data-checkout --team-member magic-coordinator"
rigScript <<'RIGSCRIPT'
at @configuration diagnostics
wait list 30
turn
get in
rowids ids
show up
keys DOWN
turn
get co
show co
keys DOWN
turn
get one
show one
keys DOWN DOWN DOWN
turn
get tok
show tok
RIGSCRIPT
rigAssert "the folder lists each name of what the operation printed, the checkout folder ahead of them, one read of it, and it is a folder of the Configuration" "$( rigVal in.path ) / $( rigVal ids ) / $( rigCalled --intern-context-show )" "configuration/diagnostics / .. checkout team-member session-id select-workspace MDAT_SLACK_BOT_TOKEN MDAT_DATA_ROOT / 1"
rigAssert "the checkout folder stands ahead of the names, and nothing of it is read until it is asked" "$( rigVal co.selectedLabel ) $( rigCalled '--repair-team-data-checkout --team-member magic-coordinator' )" "Team Data Checkout 0"
rigAssert "on the row that goes up the left pane is the table of name and value, a value left empty as a dash" "$( rigPaneHolds up '  team-member           user-rig' ) $( rigPaneHolds up '  session-id            -' ) $( rigPaneHolds up '  MDAT_DATA_ROOT        /rig/ws_rig/.local/team-data' )" "1 1 1"
rigAssert "a name selected: its name and its value, as a parameter" "$( rigVal one.selected ) [$( rigPane one 3 )]" "team-member [ team-member = user-rig]"
rigAssert "a credential is shown in the one form the operation printed it in, and nothing more" "$( rigVal tok.selected ) $( rigScreenHolds tok 'xoxb-12**********' ) $( rigScreenHolds tok 'xoxb-12345' )" "MDAT_SLACK_BOT_TOKEN 1 0"

echo "-- the real screen on a pseudo-terminal: it starts, shows Configuration with its folders, and Ctrl-X ends it --"
rigCase pty
mkdir -p "$rigTmp/ws-rig"
printf '#!/bin/sh\nexec bash "%s" "$@"\n' "$rigTools" > "$rigTmp/tools"
chmod +x "$rigTmp/tools"
rigOut="$( MANAGER_SCREEN_PTY_TRACE='checker=Config Checker|keys=Server Keys' "$rigPython" -I -B "$rigDriver" "$rigScreen" pty 100 30 "Magic-Team (Agents)" '9\p\aServer Keys\a\x18' 60 -- "$rigPython" -I -B "$rigScreen" --workspace "$rigTmp/ws-rig" --tools "$rigTmp/tools" 2>&1 )"
rigAssert "it draws the folder and ends with status 0, the terminal given back: its folders stand in the list, and in the table of the left pane (where Config Checker wraps in its narrow column)" "$( rigVal pty.frame ) $( rigVal pty.rc ) $( rigVal pty.left ) $( rigVal pty.errorAfterLeft ) $( rigVal pty.modeBack ) [$( rigVal pty.trace )]" "yes 0 yes none yes [checker keys keys]"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN CONFIGURATION CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_CONFIGURATION: OK (%d assertions, offline, stand-in terminal, stand-in dispatcher and one pseudo-terminal)\n' "$rigPassCount"
