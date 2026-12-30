#!/usr/bin/env bash
## Behavioural check on the configuration wizards of the manager screen, run rather than read: the screen's own code runs through the stand-in terminal of the driver (check-fixtures/manager-screen.driver.py), and where it would call the dispatcher it calls a stand-in script (check-fixtures/manager-screen.tools.stub.sh) that notes each start and what came on its standard input, and prints the fixture rows of --manager-wizard-read <wizard> and --manager-keys-list.
## Held: the wizards are declared by the features that have them (`Git Settings` a folder, its three settings its rows); the CLI-service wizard opens the preset, service and endpoint, model and effort, credentials and tier steps in order, Back goes back, Cancel and Esc apply nothing, and Finish runs `--manager-wizard-apply cli-service --preset <name>` with the changed answers alone on standard input; `s` on the CLI services runs `--owner-setup-cli-auto --check` in the output dialog and offers `Apply` only after status 0; the git settings' wizard applies what was changed; the server keys' generate, regenerate and delete sit behind their warning and the typed word, a host key taking none. Offline: no operation of the real tooling is called.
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
rigTmp="$( rigTempDir AgentsManagerScreenWizardsCheck )" || exit 1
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
rigRow(){ local rowText="$1" ; shift ; while [ $# -gt 0 ] ; do rowText="$rowText"$'\t'"$1" ; shift ; done ; printf '%s\n' "$rowText" ; }
rigSecret="Hd3mTyRIGSECRET31Vq7zKe"
## the endpoint a service with no leg of its own is reached at, typed whole in the form
rigEndpoint="https://api.rig.example/v1"
rigShown="Hd3mT******************"
rigRows="$rigTmp/fixture" ; mkdir -p "$rigRows"
{
	rigRow subject cli 1 CLI_Services
	rigRow line cli workspace SPAWN_CLI_SERVICE set claude Spawn_CLI_Service 'The_agent_CLI.' 'no:set_at_deployment:_a_wizard_will_change_it' - - - - - configuration
} > "$rigRows/rows.--manager-config-digest --full"
rigCli(){ ## the rows the CLI wizard's read prints, the tiers given as arguments: low normal high
	for rigOne in claude copilot grok gemini scaleway universal deepseek claude-native copilot-native grok-native ; do rigRow option cli-service "$rigOne" "$rigOne" ; done
	for rigOne in low default normal high hard ; do rigRow option effort "$rigOne" "$rigOne" ; done
	for rigOne in local-one local-two ; do rigRow option local-model "$rigOne" "$rigOne" ; done
	rigRow credential claude ANTHROPIC_API_KEY ; rigRow credential claude CLAUDE_CODE_OAUTH_TOKEN ; rigRow credential grok XAI_API_KEY
	rigRow option preset base base ; rigRow option preset ext ext
	rigRow preset base PRESET_CLI_SERVICE set claude
	rigRow preset base PRESET_ENDPOINT_URL set "$rigEndpoint"
	rigRow preset base PRESET_MODEL_OR_MACRO set normal
	rigRow preset base ANTHROPIC_API_KEY secret-set "$rigShown"
	rigRow preset ext PRESET_EXTEND set base
	rigRow team SPAWN_TIER_LOW "${1:-missing}" "${2:--}"
	rigRow team SPAWN_TIER_NORMAL missing -
	rigRow team SPAWN_TIER_HIGH missing -
}
rigCli > "$rigRows/rows.--manager-wizard-read cli-service"
rigCli set base > "$rigTmp/cli-with-tier"
{
	rigRow preset agents:preset-base Agents:_preset-base 2 yes yes /rig/preset-base.agent.env - claude normal - preset-ext
	rigRow preset agents:preset-ext Agents:_preset-ext 1 yes yes /rig/preset-ext.agent.env base claude - - -
} > "$rigRows/rows.--manager-preset-list"
{
	rigRow current user.name Rig_Person
	rigRow current user.email rig@rig.example
	rigRow current ssh-key /rig/home/.ssh/id_ed25519
	rigRow option ssh-key /rig/home/.ssh/id_ed25519 Deploy_Key_To_Add_To_Git
	rigRow option ssh-key /rig/home/.ssh/id_work Work_Key
} > "$rigRows/rows.--manager-wizard-read git-settings"
rigFull='ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIabcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123 mdci@rig-host'
rigKeyRow(){ rigRow key "$1" "$2" "$3" "$4" "$5" "$6" SHORT-never-shown "$7" "$8" "${9:--}" ; }
{
	rigRow group add-to-git 2 Keys_To_Add_To_Git -
	rigRow group trust-on-connect 1 Keys_To_Trust_When_Connecting -
	rigKeyRow deploy Deploy_Key add-to-git 'for_git' ssh-ed25519 SHA256:abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ /rig/home/.ssh/id_ed25519.pub present "${rigFull// /_}"
	rigKeyRow generated Generated_Key add-to-git 'a_key' - - /rig/home/.ssh/id_other.pub absent -
	rigKeyRow host-ed25519 Host_Key_ED25519 trust-on-connect 'a_host_key' ssh-ed25519 SHA256:ZYXWVUTSRQPONMLKJIHGFEDCBAzyxwvutsrqponmlkj /rig/etc/ssh/ssh_host_ed25519_key.pub present "rig-host_ssh-ed25519_AAAAC3NzaC1lZDI1NTE5AAAAIhost"
} > "$rigRows/rows.--manager-keys-list"
rigRow counters 0 0 0 0 0 0.42 > "$rigRows/rows"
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
## the first part of every script: to the CLI services in the configuration, `c`, to the first step
rigToCli='at @configuration clipresets
turn
wait list 30
keys DOWN
turn
'

echo "-- the wizards are declared by their features; Git Settings is a folder --"
rigCase folder
rigScript <<'RIGSCRIPT'
at @configuration
turn
wait list 30
rowids ids
root git
turn
wait focus 30
turn
keys ENTER
wait list 30
turn
rowids kids
get in
RIGSCRIPT
rigAssert "the folder stands in the configuration, after CLI Presets and Tiers and ahead of the subsystems; entered, its rows are the three settings" "$( printf '%s\n' "$rigOut" | sed -n "s/^ids=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^kids=//p" | sed -n 1p )" ".. checker keys clipresets git harness subsystems diagnostics / .. user.name user.email ssh-key"

echo "-- the CLI service's wizard --"
rigCase cli1
rigScript <<RIGSCRIPT
$rigToCli
get row
keys c
turn
wait plan 30
turn
get s1
RIGSCRIPT
rigAssert "c on the CLI services reads the form of the wizard once, by the operation, and opens the service form of a new preset: the name field first, empty" "$( printf '%s\n' "$rigOut" | sed -n "s/^row.selected=//p" | sed -n 1p ) / $( grep -c -x -F -- '--manager-wizard-read cli-service' "$MANAGER_SCREEN_RIG/calls" || : ) / $( printf '%s\n' "$rigOut" | sed -n "s/^s1.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^s1.dialog=//p" | sed -n 1p )" "presets / 1 / Configure CLI Service: a new preset / wizard:cli-service:0:name|"
rigAssert "the service page lists the supported service types and no user preset" "$( printf '%s\n' "$rigOut" | sed -n "s/^s1.dialogOptions=//p" | sed -n 1p )" "service=claude,copilot,grok,gemini,scaleway,universal,deepseek,claude-native,copilot-native,grok-native / effort=,low,default,normal,high,hard / cache= / images=,on,off"
rigCase cli2
rigScript <<RIGSCRIPT
$rigToCli
keys c
turn
wait plan 30
turn
keys f r e s h
turn
keys TAB
keys DOWN DOWN SPACE
turn
keys TAB
get endpoint
keys $(printf '%s' "$rigEndpoint" | sed 's/./& /g')
turn
keys TAB TAB
keys DOWN DOWN DOWN DOWN SPACE
turn
keys ENTER
turn
get s3
show s3screen
keys $(printf '%s' "$rigSecret" | sed 's/./& /g')
turn
keys ENTER
turn 2
get applying
wait follow 30
turn
get ended
RIGSCRIPT
rigAssert "a new preset is named in its one form, and Next opens the credentials of the service chosen: the key it reads" "$( printf '%s\n' "$rigOut" | sed -n "s/^s3.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^s3screen|' | grep -c -F XAI_API_KEY )" "Configure CLI Service: the credentials of grok / 1"
rigAssert "the service's own form asks for the endpoint of that service, the field after it: the service URL the preset is reached at, as the universal form asks for its own" "$( printf '%s\n' "$rigOut" | sed -n "s/^endpoint.dialog=//p" | sed -n 1p | LC_ALL=C cut -d'|' -f1 )" "wizard:cli-service:0:endpoint"
rigAssert "the last step is the credentials; Finish runs the operation with the preset's name as its words, in the output dialog" "$( printf '%s\n' "$rigOut" | sed -n "s/^applying.dialogTitle=//p" | sed -n 1p ) / $( grep -c -x -F -- '--manager-wizard-apply cli-service --preset fresh' "$MANAGER_SCREEN_RIG/calls" || : )" "Configure CLI Service: fresh / 1"
rigAssert "what is changed is on its standard input, a line a key: the service, that service's endpoint, the effort, the credential; the tiers are assigned elsewhere" "$( LC_ALL=C tr '\n\t' '/ ' < "$MANAGER_SCREEN_RIG/stdin.--manager-wizard-apply" 2> /dev/null || : )" "PRESET_CLI_SERVICE grok/PRESET_ENDPOINT_URL $rigEndpoint/PRESET_EFFORT high/XAI_API_KEY $rigSecret/"
rigAssert "no value of an answer is a word of any call, and the credential is in the standard input alone" "$( grep -c -F -e "$rigSecret" -e 'fresh:high' "$MANAGER_SCREEN_RIG/calls" || : ) $( grep -c -F -- "$rigSecret" "$MANAGER_SCREEN_RIG/words" || : )" "0 0"
rigAssert "the wizard ends in the output dialog, which closes on OK; the presets are read again afterwards" "$( [ "$( grep -c -x -F -- '--manager-preset-list' "$MANAGER_SCREEN_RIG/calls" || : )" -ge 3 ] && echo again || echo once )" "again"
rigCase cli3
rigScript <<RIGSCRIPT
$rigToCli
keys n
turn
get chooser
keys DOWN SPACE
turn
keys ENTER
turn
wait plan 30
turn
get uni
keys TAB
turn
get endpoint
RIGSCRIPT
rigAssert "n offers the forms apart; choosing the universal one opens its form, the name field first" "$( printf '%s\n' "$rigOut" | sed -n "s/^chooser.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^chooser.dialogHolds=//p" | sed -n 1p | grep -c -F 'universal preset' ) / $( printf '%s\n' "$rigOut" | sed -n "s/^uni.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^uni.dialog=//p" | sed -n 1p | LC_ALL=C cut -d'|' -f1 )" "New preset / 1 / Configure CLI Service: a new preset / wizard:cli-service-universal:0:name"
rigAssert "the next field of the universal form is the endpoint URL: the service URL the preset is reached at" "$( printf '%s\n' "$rigOut" | sed -n "s/^endpoint.dialog=//p" | sed -n 1p | LC_ALL=C cut -d'|' -f1 )" "wizard:cli-service-universal:0:endpoint"
rigAssert "the universal page lists every universal harness setting" "$( printf '%s\n' "$rigOut" | sed -n "s/^uni.dialogControls=//p" | sed -n 1p )" "about,name,endpoint,model,effort,cache,images,context"
rigCase cli4
rigScript <<RIGSCRIPT
$rigToCli
keys n
turn
keys DOWN DOWN SPACE
turn
keys ENTER
turn
wait plan 30
turn
get ext
keys ESC
turn
get esc
RIGSCRIPT
rigAssert "choosing the extending form opens it: a name and the preset it extends, and no service and no credential" "$( printf '%s\n' "$rigOut" | sed -n "s/^ext.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^ext.dialog=//p" | sed -n 1p | LC_ALL=C cut -d: -f1-2 )" "Configure CLI Service: a new preset / wizard:cli-service-extend"
rigAssert "the extending page has no a new one choice" "$( printf '%s\n' "$rigOut" | sed -n "s/^ext.dialogOptionWords=//p" | sed -n 1p | LC_ALL=C grep -c -i -F 'a new one' || : )" "0"
rigAssert "Esc leaves the wizard: no dialog is left, nothing is applied" "[$( printf '%s\n' "$rigOut" | sed -n "s/^esc.dialog=//p" | sed -n 1p )] $( grep -c -E '^--manager-(wizard-apply|keys-(generate|regenerate|delete)) ' "$MANAGER_SCREEN_RIG/calls" || : )" "[] 0"
rigCase cli6
{
	rigRow part setup.feature-local-ai local-one installed 2497280256 2913493632 yes - - - part=chat
	rigRow part setup.feature-local-ai local-two installed 2497280256 2913493632 yes - - - part=chat
} > "$MANAGER_SCREEN_RIG/rows.--manager-feature-list"
rigScript <<RIGSCRIPT
$rigToCli
keys n
turn
get chooser
keys DOWN DOWN DOWN SPACE
turn
keys ENTER
turn
wait plan 30
turn
get loc
keys TAB
turn
get locname
RIGSCRIPT
rigAssert "the local form is offered among the preset forms" "$( printf '%s\n' "$rigOut" | sed -n "s/^chooser.dialogOptionWords=//p" | sed -n 1p | LC_ALL=C grep -c -F 'a local preset' )" "1"
rigAssert "choosing the local form opens its own form, the installed models first" "$( printf '%s\n' "$rigOut" | sed -n "s/^loc.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^loc.dialog=//p" | sed -n 1p | LC_ALL=C cut -d'|' -f1 )" "New local preset / preset-local:model"
rigAssert "the local model choice lists the installed chat models, and its next field names the preset" "$( printf '%s\n' "$rigOut" | sed -n "s/^loc.dialogOptionWords=//p" | sed -n 1p | LC_ALL=C grep -c -F 'local-one,local-two' ) / $( printf '%s\n' "$rigOut" | sed -n "s/^locname.dialog=//p" | sed -n 1p | LC_ALL=C cut -d'|' -f1 )" "1 / preset-local:name"
rigCase cli5
rigScript <<RIGSCRIPT
at @clipresets presets
turn
wait list 30
turn
keys DOWN
turn
get on
keys e
turn
wait plan 30
turn
get edit
keys TAB
turn
get ep
RIGSCRIPT
rigAssert "e on a preset opens its form directly: the name in its field, and no preset to pick again" "$( printf '%s\n' "$rigOut" | sed -n "s/^on.selected=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^edit.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^edit.dialog=//p" | sed -n 1p | LC_ALL=C cut -d'|' -f1-2 )" "agents:preset-base / Configure CLI Service: base / wizard:cli-service:0:name|base"
rigAssert "the endpoint a preset that is there holds stands in its field, so the preset of a service with no leg of its own is pointed at one by editing it" "$( printf '%s\n' "$rigOut" | sed -n "s/^ep.dialog=//p" | sed -n 1p )" "wizard:cli-service:0:endpoint|$rigEndpoint"
rigAssert "its CLI service is said in the form, and is not asked again" "$( printf '%s\n' "$rigOut" | sed -n "s/^edit.dialogHolds=//p" | sed -n 1p | grep -c -F 'Its CLI service is claude' )" "1"

echo "-- Auto-select CLI...: the owner's check in the output dialog, and the apply offered from it --"
rigCase auto1
printf 'SPAWN_CLI_AUTO: OK\n  pick: claude-native, the first that works\n' > "$MANAGER_SCREEN_RIG/rows.--owner-setup-cli-auto --check"
printf 'RIG-AUTO-APPLIED\n' > "$MANAGER_SCREEN_RIG/rows.--owner-setup-cli-auto --apply"
rigScript <<RIGSCRIPT
$rigToCli
get row
keys s
turn
get running
wait follow 30
turn
get ended
keys TAB
get second
keys ENTER
turn 2
get applying
wait follow 30
turn
get applied
RIGSCRIPT
rigAssert "s on the CLI services runs the owner's check, and only that, in the output dialog, titled by the command, the way a command of a workspace is run" "$( printf '%s\n' "$rigOut" | sed -n "s/^row.selected=//p" | sed -n 1p ) / $( grep -c -x -F -- '--owner-setup-cli-auto --check' "$MANAGER_SCREEN_RIG/calls" || : ) / $( printf '%s\n' "$rigOut" | sed -n "s/^running.dialogTitle=//p" | sed -n 1p ) / $( grep -c -x -F -- '--owner-setup-cli-auto --apply' "$MANAGER_SCREEN_RIG/calls" || : )" "presets / 1 / Auto-select CLI / 1"
rigAssert "what the check wrote is in the dialog as it wrote it, and the result line is its status" "$( printf '%s\n' "$rigOut" | sed -n "s/^ended.dialogHolds=//p" | sed -n 1p | grep -c -F -e 'SPAWN_CLI_AUTO: OK' -e 'pick: claude-native' -e 'Ended with status 0' )" "1"
rigAssert "it ended with status 0, so the dialog offers the apply beside OK, OK first" "$( printf '%s\n' "$rigOut" | sed -n "s/^ended.dialog=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^second.dialog=//p" | sed -n 1p )" "output:ok| / output:then|"
rigAssert "the apply is run by the operation and no word of the screen's own, in a dialog titled by it; the apply is not run before it is chosen" "$( printf '%s\n' "$rigOut" | sed -n "s/^applying.dialogTitle=//p" | sed -n 1p ) / $( grep -c -x -F -- '--owner-setup-cli-auto --apply' "$MANAGER_SCREEN_RIG/calls" || : ) / $( printf '%s\n' "$rigOut" | sed -n "s/^applied.dialogHolds=//p" | sed -n 1p | grep -c -F -e 'RIG-AUTO-APPLIED' -e 'Ended with status 0' )" "Auto-select CLI: apply / 1 / 1"
rigCase auto2
printf 'SPAWN_CLI_AUTO: FAIL\n' > "$MANAGER_SCREEN_RIG/rows.--owner-setup-cli-auto --check"
printf 'fail' > "$MANAGER_SCREEN_RIG/mode.--owner-setup-cli-auto --check"
rigScript <<RIGSCRIPT
$rigToCli
keys s
turn
wait follow 30
turn
get ended
keys TAB
get second
keys ENTER
turn 2
get closed
RIGSCRIPT
rigAssert "a check that ends with another status offers nothing: OK alone, and the apply is never run" "$( printf '%s\n' "$rigOut" | sed -n "s/^ended.dialog=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^second.dialog=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^closed.dialogTitle=//p" | sed -n 1p ) / $( grep -c -x -F -- '--owner-setup-cli-auto --apply' "$MANAGER_SCREEN_RIG/calls" || : )" "output:ok| / output:ok| /  / 0"
rigCase auto3
rigScript <<RIGSCRIPT
$rigToCli
keys ENTER
turn
wait list 30
turn
keys DOWN
turn
get line
keys s
turn
get lineopen
RIGSCRIPT
rigAssert "s on a line inside the CLI services is the line's own: nothing is run, and no dialog opens; the item of the CLI services is where it is offered" "$( printf '%s\n' "$rigOut" | sed -n "s/^line.path=//p" | sed -n 1p ) / $( grep -c -x -F -- '--owner-setup-cli-auto --check' "$MANAGER_SCREEN_RIG/calls" || : ) / $( printf '%s\n' "$rigOut" | sed -n "s/^lineopen.dialogTitle=//p" | sed -n 1p )" "configuration/clipresets/presets / 0 / "
rigCase auto4
rigScript <<'RIGSCRIPT'
at @configuration
turn
wait list 30
keys DOWN DOWN DOWN DOWN
turn
get onGit
keys s
turn
get nope
RIGSCRIPT
rigAssert "s anywhere else in the configuration (on the Git Settings) selects nothing: no check is run, no dialog is opened" "$( printf '%s\n' "$rigOut" | sed -n "s/^onGit.selected=//p" | sed -n 1p ) / $( grep -c -x -F -- '--owner-setup-cli-auto --check' "$MANAGER_SCREEN_RIG/calls" || : ) / $( printf '%s\n' "$rigOut" | sed -n "s/^nope.dialogTitle=//p" | sed -n 1p )" "git / 0 / "

echo "-- the git settings' wizard --"
rigCase git
rigScript <<'RIGSCRIPT'
root git
turn
wait focus 30
turn
keys c
turn
wait plan 30
turn
get s1
keys BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE
turn
get cleared
keys TAB
keys BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE
keys b a c k @ r i g . e x a m p l e
turn
keys ENTER
turn 2
wait follow 30
turn
RIGSCRIPT
rigAssert "c on the folder reads the form and opens its one step, titled by the wizard, the name in its field as it stands" "$( [ "$( grep -c -x -F -- '--manager-wizard-read git-settings' "$MANAGER_SCREEN_RIG/calls" || : )" -ge 1 ] && echo read ) / $( printf '%s\n' "$rigOut" | sed -n "s/^s1.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^s1.dialog=//p" | sed -n 1p )" "read / Configure Git Settings / wizard:git-settings:0:name|Rig Person"
rigAssert "Finish applies what was changed alone: the email, on the standard input; the name, which was emptied to be retyped, is not sent" "$( grep -c -x -F -- '--manager-wizard-apply git-settings' "$MANAGER_SCREEN_RIG/calls" || : ) / [$( LC_ALL=C tr '\n\t' '/ ' < "$MANAGER_SCREEN_RIG/stdin.--manager-wizard-apply" 2> /dev/null || : )]" "1 / [user.email back@rig.example/]"
rigCase gitnone
rigScript <<'RIGSCRIPT'
root git
turn
wait focus 30
turn
keys c
turn
wait plan 30
turn
keys ENTER
turn 2
wait follow 30
turn
RIGSCRIPT
rigAssert "a form left as it is applies nothing: the operation is called with an empty standard input" "$( grep -c -x -F -- '--manager-wizard-apply git-settings' "$MANAGER_SCREEN_RIG/calls" || : ) / [$( LC_ALL=C tr '\n\t' '/ ' < "$MANAGER_SCREEN_RIG/stdin.--manager-wizard-apply" 2> /dev/null || : )]" "1 / []"

echo "-- Enter on an item that takes no Enter of its own runs its main action : on a setting of the Git Settings it is c Configure --"
rigCase gitenter
rigScript <<'RIGSCRIPT'
at @configuration git
wait list 30
turn
keys DOWN
turn
get row
keys ENTER
turn
wait plan 30
turn
get entered
RIGSCRIPT
rigAssert "Enter on a setting of the Git Settings opens the wizard, as c does: titled by it, on its one step" "$( printf '%s\n' "$rigOut" | sed -n "s/^row.path=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^entered.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^entered.dialog=//p" | sed -n 1p | LC_ALL=C cut -d: -f1-2 )" "configuration/git / Configure Git Settings / wizard:git-settings"

echo "-- the server keys --"
rigCase keygen
rigScript <<'RIGSCRIPT'
root keys
turn
keys ENTER
wait list 30
turn
rowids ids
keys DOWN DOWN DOWN
turn
get on
keys n
turn
get gen
keys ENTER
turn 2
wait follow 30
turn
RIGSCRIPT
rigAssert "n on a key that is not there asks first, with its warning, and no word to type; Generate runs the generation of that key alone" "$( printf '%s\n' "$rigOut" | sed -n "s/^gen.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^gen.dialog=//p" | sed -n 1p | LC_ALL=C cut -d'|' -f1 ) / $( grep -c -x -F -- '--manager-keys-generate generated' "$MANAGER_SCREEN_RIG/calls" || : ) $( grep -c -E '^--manager-(wizard-apply|keys-(generate|regenerate|delete)) ' "$MANAGER_SCREEN_RIG/calls" || : )" "Generate: Generated Key / wizard:server-key-generate:0:finish / 1 1"
rigCase keyreplace
rigScript <<'RIGSCRIPT'
root keys
turn
keys ENTER
wait list 30
turn
keys DOWN DOWN
turn
get on
keys R
turn
get asked
keys TAB ENTER
turn
get refused
keys r e g e n e r a t e ENTER
turn 2
wait follow 30
turn
RIGSCRIPT
rigAssert "R on a key that is there asks first, with its warning, for the word typed whole" "$( printf '%s\n' "$rigOut" | sed -n "s/^on.selected=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^asked.dialogTitle=//p" | sed -n 1p ) / $( printf '%s\n' "$rigOut" | sed -n "s/^asked.dialogHolds=//p" | sed -n 1p | grep -c -F 'WARNING' )" "deploy / Regenerate: Deploy Key / 1"
rigAssert "without the word nothing is run and the dialog says so; with it the operation is called for that key alone" "$( printf '%s\n' "$rigOut" | sed -n "s/^refused.dialogSays=//p" | sed -n 1p ) / $( grep -c -x -F -- '--manager-keys-regenerate deploy' "$MANAGER_SCREEN_RIG/calls" || : ) $( grep -c -E '^--manager-(wizard-apply|keys-(generate|regenerate|delete)) ' "$MANAGER_SCREEN_RIG/calls" || : )" "nothing is done: the word typed is not regenerate / 1 1"
rigCase keydelete
rigScript <<'RIGSCRIPT'
root keys
turn
keys ENTER
wait list 30
turn
keys DOWN DOWN
turn
keys d
turn
get asked
keys d e l e t e ENTER
turn 2
wait follow 30
turn
RIGSCRIPT
rigAssert "d asks for the word delete, and then removes that key alone" "$( printf '%s\n' "$rigOut" | sed -n "s/^asked.dialogTitle=//p" | sed -n 1p ) / $( grep -c -x -F -- '--manager-keys-delete deploy' "$MANAGER_SCREEN_RIG/calls" || : ) $( grep -c -E '^--manager-(wizard-apply|keys-(generate|regenerate|delete)) ' "$MANAGER_SCREEN_RIG/calls" || : )" "Delete: Deploy Key / 1 1"
rigCase keyhost
rigScript <<'RIGSCRIPT'
root keys
turn
keys ENTER
wait list 30
turn
keys DOWN DOWN DOWN DOWN DOWN
turn
get on
keys n
turn
get g
keys R
turn
get r
keys d
turn
get d
RIGSCRIPT
rigAssert "a host key of the server takes none of them: nothing opens, nothing runs" "$( printf '%s\n' "$rigOut" | sed -n "s/^on.selected=//p" | sed -n 1p ) / [$( printf '%s\n' "$rigOut" | sed -n "s/^g.dialog=//p" | sed -n 1p )][$( printf '%s\n' "$rigOut" | sed -n "s/^r.dialog=//p" | sed -n 1p )][$( printf '%s\n' "$rigOut" | sed -n "s/^d.dialog=//p" | sed -n 1p )] $( grep -c -E '^--manager-(wizard-apply|keys-(generate|regenerate|delete)) ' "$MANAGER_SCREEN_RIG/calls" || : )" "host-ed25519 / [][][] 0"
rigAssert "and the status line says it is the system's" "$( printf '%s\n' "$rigOut" | sed -n "s/^d.notice=//p" | sed -n 1p | grep -c -F "the system's" )" "1"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
