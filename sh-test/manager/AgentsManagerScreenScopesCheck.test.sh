#!/usr/bin/env bash
## Behavioural check on the folder `Scope Settings` of the root `Settings` of the manager screen, run rather than read through the stand-in terminal of the driver (check-fixtures/manager-screen.driver.py)
## and a stand-in dispatcher (check-fixtures/manager-screen.tools.stub.sh) that notes each start and its standard input and prints the rows --manager-scope-list, --manager-scope-read <id> and --manager-scope-reveal <id> <key>.
## Held: the folder stands in Settings ahead of its subjects; entered, it lists the scopes by label; a scope selected shows its variables as a table (a credential in its one form); Enter edits a variable (value read whole, saved through --manager-scope-set with the value on standard input,
## nothing saved when unchanged); a credential reads its value whole only on Reveal; `d` asks first and calls --manager-scope-unset; `c` and `D` ask for the word `yes` and call --manager-scope-clear and --manager-scope-delete; each preset has its own folder. Offline: no operation of the real tooling is called.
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
rigTmp="$( rigTempDir AgentsManagerScreenScopesCheck )" || exit 1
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
rigSecret="Hd3mTyRIGSECRET31Vq7zKe"
rigShown="Hd3mT******************"
rigRows="$rigTmp/fixture" ; mkdir -p "$rigRows"
{
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' scope common:workspace Common:_workspace 2 yes no /rig/ws/.local/MDLT.settings.env
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' scope common:user-rig Common:_user-rig 1 yes no /rig/ws/.local/home/rig/MDLT.settings.env
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' scope remote:mdci01.rig.example Remote:_mdci01.rig.example 2 yes yes /rig/ws/remote/static/mdci01.rig.example.remote.env
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' scope agents:keeper-rig Agents:_keeper-rig 0 no yes /rig/ws/.local/.agents/keeper-rig.agent.env
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' scope agents:magic-team Agents:_magic-team 3 yes yes /rig/ws/.local/.agents/magic-team.agent.env
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' scope agents:preset-rig Agents:_preset-rig 2 yes yes /rig/ws/.local/.agents/preset-rig.agent.env
} > "$rigRows/rows.--manager-scope-list"
{
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' scope agents:magic-team Agents:_magic-team 3 yes yes /rig/ws/.local/.agents/magic-team.agent.env
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' key SPAWN_CLI_SERVICE set claude setting the_agent_CLI_this_workspace_starts
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' key SLACK_BOT_TOKEN secret-set "$rigShown" credential the_bot_token_of_Slack
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' key EMPTY_KEY missing - setting -
} > "$rigRows/rows.--manager-scope-read agents:magic-team"
printf 'claude\n' > "$rigRows/rows.--manager-scope-reveal agents:magic-team SPAWN_CLI_SERVICE"
printf '%s\n' "$rigSecret" > "$rigRows/rows.--manager-scope-reveal agents:magic-team SLACK_BOT_TOKEN"
{
	printf '%s\t%s\t%s\n' subject workspace 1
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' line workspace paths workspace-root set /rig/ws - - 'no:set_at_deployment:_a_wizard_will_change_it' - - - - - configuration
	printf '%s\t%s\t%s\n' subject scopes 1
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' line scopes magic-team SPAWN_CLI_SERVICE set claude - - no:set_at_deployment:_a_wizard_will_change_it - - - - - settings
	printf '%s\t%s\t%s\t%s\n' subject interface 1 Interface_Settings
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' line interface style MDLT_MANAGER_STYLE set tv-system Interface_Style 'How_the_manager_screen_is_drawn.' yes choice user default 'nu-system=Magic_-_System,tv-system=Turbo_Vision_-_System' /rig/ws/.local/home/rig/MDLT.settings.env settings
} > "$rigRows/rows.--manager-config-digest --full"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' counters 0 0 0 0 0 0.42 > "$rigRows/rows"
rigCase(){ ## name
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	cp "$rigRows"/* "$MANAGER_SCREEN_RIG/"
	: > "$MANAGER_SCREEN_RIG/calls" ; : > "$MANAGER_SCREEN_RIG/words"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
}
rigScript(){ ## the commands of the driver on standard input, after the ones that name the stand-in, the time and the size
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize %s\nroot active-sessions\n' "$rigTools" "${rigSize:-120 40}" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigPane(){ ## tag, line counted from 1 -- the left pane's part of that line of the screen
	printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1|" | LC_ALL=C sed -n "${2}p" | LC_ALL=C sed -e "s/^$1|//" -e 's/^┌\(─\)* \(.*\) \(─\)*┐.*$/ \2/' -e 's/^╔\(═\)* \(.*\) \(═\)*╗.*$/ \2/' -e 's/^│/ /' -e 's/^║/ /' -e 's/│.*$//' -e 's/║.*$//' -e 's/▲.*$//' -e 's/▼.*$//' -e 's/▒.*$//' -e 's/■.*$//' -e 's/  *$//'
}

echo "-- 1. the folder stands in Settings, not in Configuration --"
rigCase roots
rigScript <<'RIGSCRIPT'
at @settings
turn
wait list 30
rowids sids
at @configuration
rowids cids
at @configuration scopes
rowids lids
RIGSCRIPT
rigAssert "Settings holds Scope Settings among the rows it always holds, ahead of its subjects" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sids=//p" | LC_ALL=C sed -n 1p )" ".. scopes interface"
rigAssert "Configuration holds no folder of the scopes: its rows are its folders and its other subjects" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^cids=//p" | LC_ALL=C sed -n 1p | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x scopes || : ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^cids=//p" | LC_ALL=C sed -n 1p )" "0 / .. checker keys clipresets git harness subsystems diagnostics workspace"
rigAssert "the raw settings of a scope are no level of the Configuration: they stand in Settings, read by Member Settings" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^lids=//p" | LC_ALL=C sed -n 1p )" ".."

echo "-- 2, 3. entered, and what the left pane shows --"
rigCase entered
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
turn
rowids ids
show f
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
turn
show g
keys ENTER
wait list 30
turn
get in
rowids kids
keys DOWN
turn
show h
keys DOWN
turn
show i
keys DOWN
turn
show j
RIGSCRIPT
rigAssert "the scopes in the order of the operation, each a folder by its label: the common ones, the remote profile, the agents' scopes, the preset among them" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^ids=//p" | LC_ALL=C sed -n 1p )" ".. common:workspace common:user-rig remote:mdci01.rig.example agents:keeper-rig agents:magic-team agents:preset-rig"
rigAssert "the folder selected: a table of the scopes, each by its label, its variables and its file" "[$( rigPane f 3 | LC_ALL=C tr -s ' ' )][$( rigPane f 5 | LC_ALL=C tr -s ' ' )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^f|' | LC_ALL=C tr -s ' ' | LC_ALL=C grep -c -F -e 'Agents: keeper-rig 0 /rig/ws/.local/.agents/keeper-rig.agent.env' )" "[ SCOPE KEYS FILE][ Common: workspace 2 /rig/ws/.local/MDLT.settings.env] 1"
rigAssert "a scope selected: its variables as a table of name and value, a credential in its one form, one that holds nothing as -" "[$( rigPane g 3 | LC_ALL=C tr -s ' ' )][$( rigPane g 5 | LC_ALL=C tr -s ' ' )][$( rigPane g 7 | LC_ALL=C tr -s ' ' )][$( rigPane g 9 | LC_ALL=C tr -s ' ' )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^g|" | LC_ALL=C grep -c -F -- "$rigSecret" || : )" "[ NAME VALUE][ SPAWN_CLI_SERVICE claude][ SLACK_BOT_TOKEN $rigShown][ EMPTY_KEY -] 0"
rigAssert "entered, its variables are its rows, in the order of the file" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^in.path=//p" | LC_ALL=C sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^kids=//p" | LC_ALL=C sed -n 1p )" "settings/scopes/agents:magic-team / .. SPAWN_CLI_SERVICE SLACK_BOT_TOKEN EMPTY_KEY"
rigAssert "a variable selected: its name, its value and its type as the one row of that table, and its description under it" "[$( rigPane h 3 | LC_ALL=C tr -s ' ' )][$( rigPane h 5 | LC_ALL=C tr -s ' ' )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^h|" | LC_ALL=C grep -c -F -- 'the agent CLI this workspace starts' || : )" "[ NAME VALUE TYPE][ SPAWN_CLI_SERVICE claude setting] 1"
rigAssert "a credential selected shows its one form, never whole" "[$( rigPane i 5 | LC_ALL=C tr -s ' ' )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^i|" | LC_ALL=C grep -c -F -- "$rigSecret" || : )" "[ SLACK_BOT_TOKEN $rigShown credential] 0"
rigAssert "the status line names Edit and Delete for a variable (ENTER Open stays for the engine's own row)" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^j|' | LC_ALL=C tail -1 | LC_ALL=C grep -c -F -e 'ENTER Edit' -e 'd Delete' )" "1"
rigAssert "the status line names Clear and Delete on a scope" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^g|' | LC_ALL=C tail -1 | LC_ALL=C grep -c -F -e 'c Clear' -e 'D Delete' )" "1"

echo "-- 4. a variable edited --"
rigCase edit
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
keys DOWN
turn
keys ENTER
turn
get open
wait plan 30
turn
get loaded
keys BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE c o d e x
turn
get typed
keys ENTER
turn
wait action 30
turn 2
wait list 30
turn
get saved
RIGSCRIPT
rigAssert "Enter opens the form of the variable, titled by it, with the scope named" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^open.dialogTitle=//p" | LC_ALL=C sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^open.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F -e 'Agents: magic-team' ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^open.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F -e 'type: setting' -e 'the agent CLI this workspace starts' )" "Edit: SPAWN_CLI_SERVICE / 1 1"
rigAssert "its value is read whole for the field, by the operation that reads one value, and stands in the field" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^loaded.dialog=//p" | LC_ALL=C sed -n 1p ) / $( LC_ALL=C grep -c -x -F -- '--manager-scope-reveal agents:magic-team SPAWN_CLI_SERVICE' "$MANAGER_SCREEN_RIG/calls" || : )" "scope-edit:words|claude / 1"
rigAssert "the OK of the form saves what stands in the field, by the operation, with the scope and the name as its words and the value on the standard input alone" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^typed.dialog=//p" | LC_ALL=C sed -n 1p ) / $( LC_ALL=C grep -c -x -F -- '--manager-scope-set agents:magic-team SPAWN_CLI_SERVICE' "$MANAGER_SCREEN_RIG/calls" || : ) / [$( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null || : )] / $( LC_ALL=C grep -c -F -- 'codex' "$MANAGER_SCREEN_RIG/calls" || : )" "scope-edit:words|codex / 1 / [codex] / 0"
rigAssert "the form is closed, and the list is read again after the save" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^saved.dialog=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -x -F -- '--manager-scope-read agents:magic-team' "$MANAGER_SCREEN_RIG/calls" || : )" "[] 2"
rigCase editsame
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
keys DOWN
turn
keys ENTER
turn
wait plan 30
turn
keys ENTER
turn 3
get same
RIGSCRIPT
rigAssert "a field that holds what the variable held saves nothing, and the form closes" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^same.dialog=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "[] 0"
rigCase editearly
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
keys DOWN
turn
keys ENTER
keys ENTER
get early
RIGSCRIPT
rigAssert "before its value has been read the form saves nothing and says why, and stays" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^early.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^early.dialogSays=//p" | LC_ALL=C sed -n 1p ) / $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "scope-edit:words / nothing is saved yet: its value is still being read / 0"
rigCase editesc
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
keys DOWN
turn
keys ENTER
turn
wait plan 30
turn
keys x ESC
turn
get esc
RIGSCRIPT
rigAssert "Esc saves nothing" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^esc.dialog=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "[] 0"

echo "-- 4b. every variable is editable with Enter: a plain, an enum and a path one --"
rigCase kinds
{
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' scope agents:magic-team Agents:_magic-team 3 yes yes /rig/ws/.local/.agents/magic-team.agent.env
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' key SPAWN_CLI_SERVICE set claude setting the_agent_CLI_this_workspace_starts
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' key MDAT_KNOWLEDGE_STORE set off setting -
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' key TEAM_DATA_ROOT set /rig/ws/team-data setting the_folder_of_the_team_data
} > "$MANAGER_SCREEN_RIG/rows.--manager-scope-read agents:magic-team"
printf 'off\n' > "$MANAGER_SCREEN_RIG/rows.--manager-scope-reveal agents:magic-team MDAT_KNOWLEDGE_STORE"
printf '/rig/ws/team-data\n' > "$MANAGER_SCREEN_RIG/rows.--manager-scope-reveal agents:magic-team TEAM_DATA_ROOT"
{
	cat "$rigRows/rows.--manager-config-digest --full"
	printf '%s\t%s\t%s\t%s\n' subject knowledge 1 Knowledge_Store
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' line knowledge store MDAT_KNOWLEDGE_STORE set off Knowledge_Store_Switch 'Whether_the_team_keeps_a_vector_store.' yes choice user default 'off=Off,on=On' /rig/ws/.local/home/rig/MDLT.settings.env settings
} > "$MANAGER_SCREEN_RIG/rows.--manager-config-digest --full"
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
wait also 30
turn
keys DOWN ENTER
turn
get plain
wait plan 30
turn
get plainLoaded
keys ESC
turn
keys DOWN ENTER
turn
get enum
show enum
keys DOWN SPACE
turn
get enumPicked
keys ENTER
turn
wait action 30
turn 2
get enumSaved
keys DOWN ENTER
turn
get path
wait plan 30
turn
get pathLoaded
keys BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE / r i g / w s / n e w
turn
get pathTyped
keys ENTER
turn
wait action 30
turn 2
get pathSaved
RIGSCRIPT

rigAssert "Enter on a plain variable opens the form of a text, titled by it, and its value is read whole into the field" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^plain.dialog=//p" | LC_ALL=C sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^plainLoaded.dialog=//p" | LC_ALL=C sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^plain.dialogTitle=//p" | LC_ALL=C sed -n 1p )" "scope-edit:words| / scope-edit:words|claude / Edit: SPAWN_CLI_SERVICE"
rigAssert "one that the digest declares as a choice opens the form of a choice, both values offered, on the one it holds; its OK saves in that scope by the operation of the scope, the value on the standard input" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^enum.dialog=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^enum|" | LC_ALL=C grep -c -F -- 'Off' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^enum|" | LC_ALL=C grep -c -F -- ' On' || : ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^enumPicked.dialog=//p" | LC_ALL=C sed -n 1p ) / $( LC_ALL=C grep -c -x -F -- '--manager-scope-set agents:magic-team MDAT_KNOWLEDGE_STORE' "$MANAGER_SCREEN_RIG/calls" || : ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^enumSaved.dialog=//p" | LC_ALL=C sed -n 1p )]" "setting:choice|off 1 1 / setting:choice|on / 1 []"
rigAssert "a variable that holds a path is the form of a text, as any: its value read whole, typed over, and saved in its scope, the value on the standard input alone" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pathLoaded.dialog=//p" | LC_ALL=C sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pathTyped.dialog=//p" | LC_ALL=C sed -n 1p ) / $( LC_ALL=C grep -c -x -F -- '--manager-scope-set agents:magic-team TEAM_DATA_ROOT' "$MANAGER_SCREEN_RIG/calls" || : ) [$( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null || : )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^pathSaved.dialog=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -F -- '/rig/ws/new' "$MANAGER_SCREEN_RIG/calls" || : )" "scope-edit:words|/rig/ws/team-data / scope-edit:words|/rig/ws/new / 1 [on/rig/ws/new] [] 0"

echo "-- 5. a credential edited --"
rigCase cred
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
keys DOWN DOWN
turn
keys ENTER
turn 2
get open
RIGSCRIPT
rigAssert "Enter opens the form of a credential: its one form in the field, its value not read" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^open.dialogTitle=//p" | LC_ALL=C sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^open.dialog=//p" | LC_ALL=C sed -n 1p ) / $( LC_ALL=C grep -c -x -F -- "--manager-scope-reveal agents:magic-team SLACK_BOT_TOKEN" "$MANAGER_SCREEN_RIG/calls" || : )" "Edit: SLACK_BOT_TOKEN / scope-credential:words|$rigShown / 0"
rigCase credreveal
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
keys DOWN DOWN
turn
keys ENTER
turn
keys CTRL-r
turn
wait plan 30
turn
get revealed
show revealed
keys ENTER
turn 3
get unchanged
RIGSCRIPT
rigAssert "Reveal reads it whole, for as long as the form is open" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^revealed.dialog=//p" | LC_ALL=C sed -n 1p ) / $( LC_ALL=C grep -c -x -F -- "--manager-scope-reveal agents:magic-team SLACK_BOT_TOKEN" "$MANAGER_SCREEN_RIG/calls" || : )" "scope-credential:words|$rigSecret / 1"
rigAssert "Reveal also writes the value whole under the lines of the form, wrapped, as well as in its field" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^revealed|" | LC_ALL=C grep -c -F -- 'Its value, whole:' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^revealed|" | LC_ALL=C grep -c -F -- "$rigSecret" || : )" "1 2"
rigAssert "the OK of a form that holds the value it showed saves nothing, and the value whole is on the screen of no other view" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^unchanged.dialog=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "[] 0"
rigCase credtyped
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
keys DOWN DOWN
turn
keys ENTER
turn
keys BACKSPACE x y
keys ENTER
turn 3
get typed
RIGSCRIPT
rigAssert "a value typed over the form of a credential is saved through the operation, on its standard input" "$( LC_ALL=C grep -c -x -F -- '--manager-scope-set agents:magic-team SLACK_BOT_TOKEN' "$MANAGER_SCREEN_RIG/calls" || : ) / [$( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null || : )]" "1 / [${rigShown%?}xy]"
rigAssert "the credential whole was never asked for by a form that did not reveal" "$( LC_ALL=C grep -c -x -F -- "--manager-scope-reveal agents:magic-team SLACK_BOT_TOKEN" "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -F -- "$rigSecret" "$MANAGER_SCREEN_RIG/calls" || : )" "0 0"

echo "-- 6. a variable taken out --"
rigCase unset
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN
turn
wait focus 30
keys ENTER
wait list 30
keys DOWN
turn
keys d
turn
get asked
keys ESC
turn
get esc
keys d
turn
keys ENTER
turn 3
get done
RIGSCRIPT
rigAssert "d asks first, naming the scope and the variable" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^asked.dialogTitle=//p" | LC_ALL=C sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^asked.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F -e 'Agents: magic-team' ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^asked.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F -e 'SPAWN_CLI_SERVICE' )" "Delete: SPAWN_CLI_SERVICE / 1 / 1"
rigAssert "Esc calls nothing; the OK of the next call it with the scope and the name as its words, and no value" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^esc.dialog=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -x -F -- '--manager-scope-unset agents:magic-team SPAWN_CLI_SERVICE' "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "[] 1 1"

echo "-- 7. a scope cleared, a scope deleted --"
rigCase clear
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN DOWN
turn
keys c
turn
get asked
keys TAB ENTER
turn
get refused
RIGSCRIPT
rigAssert "c on a scope that holds variables asks first for the word typed whole, naming the scope" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^asked.dialogTitle=//p" | LC_ALL=C sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^asked.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F -e 'Agents: preset-rig' )" "Clear: Agents: preset-rig / 1"
rigAssert "without the word nothing is called and the dialog says so" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^refused.dialogSays=//p" | LC_ALL=C sed -n 1p ) / $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "nothing is cleared: the word typed is not yes / 0"
rigCase clearyes
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN DOWN DOWN DOWN
turn
keys c
turn
keys y e s ENTER
turn 3
get done
RIGSCRIPT
rigAssert "with it, the operation is called with the scope as its only word" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^done.dialog=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -x -F -- '--manager-scope-clear agents:preset-rig' "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "[] 1 1"
rigCase delete
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN DOWN DOWN
turn
keys D
turn
keys y e s ENTER
turn 3
get done
RIGSCRIPT
rigAssert "D on a scope of many, the remote profile, asks for the word and then calls the delete with the scope as its only word" "$( LC_ALL=C grep -c -x -F -- '--manager-scope-delete remote:mdci01.rig.example' "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "1 1"
rigCase refuse
rigScript <<'RIGSCRIPT'
root scopes
turn
keys ENTER
wait list 30
keys DOWN
turn
keys D
turn
get common
keys DOWN DOWN DOWN
turn
keys c
turn
get empty
RIGSCRIPT
rigAssert "the workspace's own scope is not deleted: D opens nothing, and the status line says it is cleared, never deleted" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^common.dialog=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^common.notice=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F -e 'cleared, never deleted' )" "[] 1"
rigAssert "a scope that holds nothing is not cleared: c opens nothing, and the status line says there is no variable to take out" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^empty.dialog=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^empty.notice=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F -e 'no variable to take out' ) $( LC_ALL=C grep -c -E '^--manager-scope-(set|unset|clear|delete) ' "$MANAGER_SCREEN_RIG/calls" || : )" "[] 1 0"

## the kinds of a value are a registry: .local names the kinds every scope has, and knows no subsystem's kind (the agents' `tier` is registered by the agents' own part)
rigLocal="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.Scopes.py"
rigAssert "the part of .local registers choice and number as kinds of a value and names no tier" "$( LC_ALL=C grep -c -e 'SCOPE_KIND_FORMS.setdefault("choice"' -e 'SCOPE_KIND_FORMS.setdefault("number"' "$rigLocal" ) $( LC_ALL=C grep -c '"tier"' "$rigLocal" || : )" "2 0"
rigAssert "the agents' part registers the tier kind" "$( LC_ALL=C grep -c 'SCOPE_KIND_FORMS", {})\["tier"\]' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsManagerScreen.CliPresets.py" )" "1"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
