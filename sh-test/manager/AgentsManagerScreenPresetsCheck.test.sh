#!/usr/bin/env bash
## Behavioural check on `CLI Presets and Tiers` of the Configuration of the manager screen (sh-lib/manager/AgentsManagerScreen.CliPresets.py), run through the stand-in terminal of the driver and a stand-in
## for the dispatcher that prints the fixture. Held: the feature stands in the Configuration with its folders `CLI Service Presets` and `Member Tier Assignments`; presets are listed by name with what each extends; Enter on a choice
## offers its list and saves through --manager-scope-set (scope and name as words, value on standard input alone); the CLI service of an extending preset is locked; `n` makes a preset through the wizard; `e` and Enter edit
## a preset (a name changed there renames it, its users following); the tiers list the team and the members, and Enter on a tier of the team offers the presets. Offline.
set -u
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
rigDriver="$rigFixtures/manager-screen.driver.py"
rigTools="$rigFixtures/manager-screen.tools.stub.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigScreen" ] && [ -f "$rigDriver" ] && [ -f "$rigTools" ] || rigRefuse "the screen, its driver or its stand-in is missing"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenPresetsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC
mkdir -p "$rigTmp/ws/.local/agents/scratch" ; export MMDAPP="$rigTmp/ws"
rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 )) ; fi
}
rigCase(){ ## name
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	{
		printf 'preset\tagents:preset-rig-base\tAgents:_preset-rig-base\t1\tyes\tyes\t/rig/preset-rig-base.agent.env\t-\tclaude\t-\t-\tpreset-rig-ext\n'
		printf 'preset\tagents:preset-rig-ext\tAgents:_preset-rig-ext\t2\tyes\tyes\t/rig/preset-rig-ext.agent.env\trig-base\tclaude\tlow\t-\tmagic-team\n'
	} > "$MANAGER_SCREEN_RIG/rows.--manager-preset-list"
	{
		printf 'scope\t%s\t%s\t%s\tyes\tyes\t/rig/%s.agent.env\n' agents:preset-rig-ext Agents:_preset-rig-ext 2 preset-rig-ext
		printf 'key\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' PRESET_EXTEND set rig-base setting Parent choice "rig-base=rig-base,rig-other=rig-other"
		printf 'key\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' PRESET_CLI_SERVICE missing - setting Service locked "it_extends_a_preset:_the_CLI_service_is_the_parents,_and_cannot_be_edited"
		printf 'key\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' PRESET_EFFORT missing - setting Effort choice "low=low,default=default,high=high"
		printf 'key\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' PRESET_CONTEXT_MAX_SIZE missing - setting Context number "1000..10000000"
		printf 'key\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' PRESET_EXTRA_SPAWN_LINE missing - setting Line text "-"
	} > "$MANAGER_SCREEN_RIG/rows.--manager-scope-read agents:preset-rig-ext"
	{
		printf 'tier\tagents:magic-team\tTeam\t3\tyes\tno\t/rig/magic-team.agent.env\trig-ext\trig-ext\t-\trig-ext\tset\trig-ext\tset\trig-ext\tuses_the_normal_tier,_used_for_all_tiers\n'
		printf 'tier\tagents:keeper-myx\tkeeper-myx\t0\tno\tno\t/rig/keeper-myx.agent.env\t-\t-\t-\trig-ext\tuses_the_team\x27s_normal_tier\trig-ext\tinherits_the_team\x27s\trig-ext\tuses_the_team\x27s_normal_tier\n'
	} > "$MANAGER_SCREEN_RIG/rows.--manager-preset-tiers"
	{
		printf 'scope\t%s\t%s\t%s\tyes\tyes\t/rig/%s.agent.env\n' agents:magic-team Agents:_magic-team 3 magic-team
		printf 'key\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' SPAWN_TIER_LOW set rig-ext:high setting Low tier "rig-base,rig-ext/low,normal,high"
		printf 'key\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' SPAWN_TIER_NORMAL set rig-ext setting Normal tier "rig-base,rig-ext/low,normal,high"
		printf 'key\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' SPAWN_TIER_HIGH missing - setting High tier "rig-base,rig-ext/low,normal,high"
	} > "$MANAGER_SCREEN_RIG/rows.--manager-scope-read agents:magic-team"
	{
		printf 'option\tpreset\trig-base\noption\tpreset\trig-ext\n'
		printf 'option\tcli-service\tclaude\noption\tcli-service\tcopilot\n'
		printf 'option\teffort\tlow\noption\teffort\tnormal\noption\teffort\thigh\n'
		## what each preset holds now, as the wizard reads it: an edit fills its form from these, and says the service (or the parent) is not changed
		printf 'preset\trig-base\tPRESET_CLI_SERVICE\tset\tclaude\n'
		printf 'preset\trig-base\tPRESET_MODEL_OR_MACRO\tset\tsonnet\n'
		printf 'preset\trig-ext\tPRESET_EXTEND\tset\trig-base\n'
		printf 'preset\trig-ext\tPRESET_EFFORT\tset\tlow\n'
	} > "$MANAGER_SCREEN_RIG/rows.--manager-wizard-read cli-service"
	: > "$MANAGER_SCREEN_RIG/calls" ; : > "$MANAGER_SCREEN_RIG/words" ; echo rows > "$MANAGER_SCREEN_RIG/mode"
}
rigScript(){ rigOut="$( { printf 'tools bash %s\nwall 2026-10-21 09:30 +0000\nsize 150 40\n' "$rigTools" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script 2>&1 )" ; }

echo "-- CLI Presets and Tiers, in the Configuration --"
rigCase feature
rigScript <<'RIGSCRIPT'
turn
at @configuration
turn
wait list 10
rowids top
keys DOWN DOWN DOWN
wait focus 10
turn
wait focus 10
turn
get on
show summary
keys ENTER
turn
wait list 10
rowids sub
RIGSCRIPT
rigAssert "the Configuration holds CLI Presets and Tiers, and no item of the CLI services" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^top=//p" | LC_ALL=C sed -n 1p )" ".. checker keys clipresets git harness subsystems diagnostics"
rigAssert "selected, it shows two compact tables: the presets, and the tiers that are assigned (the team's, and the number of members that use the defaults)" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^on.selectedLabel=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^summary|" | LC_ALL=C grep -c -F -- 'CLI Service Presets' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^summary|" | LC_ALL=C grep -c -F -- 'Member Tier Assignments' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^summary|" | LC_ALL=C grep -c -F -- 'PRESET    CLI SERVICE' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^summary|" | LC_ALL=C grep -c -F -- 'MEMBER  DEFAULT' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^summary|" | LC_ALL=C grep -c -F -- '1 more member uses the defaults.' || : )" "CLI Presets and Tiers 1 1 1 1 1"
rigAssert "the keys of its tasks stand in the status line: add a preset, assign a tier, configure, select the CLI" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^summary|" | LC_ALL=C grep -c -F -- ' n New  a Assign  c Configure  s Auto-select' || : )" "1"
rigAssert "opened, it holds its two folders" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sub=//p" | LC_ALL=C sed -n 1p )" ".. presets tiers"

echo "-- the folders and the presets --"
rigCase list
rigScript <<'RIGSCRIPT'
turn
at @settings
turn
wait list 10
rowids top
at @clipresets presets
turn
wait list 10
rowids rows
show p
RIGSCRIPT
rigAssert "Settings holds Scope Settings first and no presets or tiers: those are the Configuration's" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^top=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d' ' -f1-2 )" ".. scopes"
rigAssert "Presets lists the presets by their scope ids" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^rows=//p" | LC_ALL=C sed -n 1p )" ".. agents:preset-rig-base agents:preset-rig-ext"
rigAssert "the folder selected shows them as one table: the preset, what it extends, its CLI service, its model, its effort, and by whom it is used" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^p|" | LC_ALL=C grep -c -F -- 'PRESET' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^p|" | LC_ALL=C grep -c -F -- 'rig-ext   rig-base' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^p|" | LC_ALL=C grep -c -F -- 'claude' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^p|" | LC_ALL=C grep -c -F -- 'magic-team' || : )" "1 1 3 1"

echo "-- a variable by its kind --"
rigCase kinds
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets agents:preset-rig-ext
turn
wait list 10
rowids keys
keys DOWN DOWN
wait focus 10
turn
keys ENTER
turn
get locked
keys DOWN
wait focus 10
turn
keys ENTER
turn
get choice
show choice
keys DOWN SPACE
turn
get picked
keys ENTER
turn
wait action 30
turn 2
keys DOWN
wait focus 10
turn
keys ENTER
turn
get number
RIGSCRIPT
rigAssert "the variables the preset holds and those it does not, in the order of the operation" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^keys=//p" | LC_ALL=C sed -n 1p )" ".. PRESET_EXTEND PRESET_CLI_SERVICE PRESET_EFFORT PRESET_CONTEXT_MAX_SIZE PRESET_EXTRA_SPAWN_LINE"
rigAssert "the CLI service of a preset that extends is locked: no form opens, and the status line says why" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^locked.dialog=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^locked.notice=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -c1-80 )" "[] PRESET_CLI_SERVICE cannot be edited: it extends a preset: the CLI service is the"
rigAssert "the effort, a parameter the preset did not hold, opens a form of a choice, titled by it, with its list" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^choice.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^choice.dialogTitle=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^choice|" | LC_ALL=C grep -c -F -- 'default' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^choice|" | LC_ALL=C grep -c -F -- 'high' || : )" "setting:choice PRESET_EFFORT 1 1"
rigAssert "its OK saves in that scope by --manager-scope-set, the scope and the name as words and the value alone on the standard input" "$( LC_ALL=C grep -c -x -F -- '[--manager-scope-set][agents:preset-rig-ext][PRESET_EFFORT]' "$MANAGER_SCREEN_RIG/words" || : ) $( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null )" "1 default"
rigAssert "a whole number is asked as a number, in its range" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^number.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^number.dialogTitle=//p" | LC_ALL=C sed -n 1p )" "setting-number:number PRESET_CONTEXT_MAX_SIZE"

echo "-- a preset made --"
rigCase made
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys n
turn
get dialog
show dialog
RIGSCRIPT
rigAssert "n opens the chooser of the three forms a preset can take" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^dialog.dialogTitle=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^dialog|" | LC_ALL=C grep -c -F -- 'a service preset' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^dialog|" | LC_ALL=C grep -c -F -- 'a universal preset' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^dialog|" | LC_ALL=C grep -c -F -- 'an extending preset' || : )" "New preset 1 1 1"
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys n
turn
keys DOWN DOWN SPACE ENTER
turn
wait plan 30
turn
keys r i g - n e w
turn
keys ENTER
turn
wait action 30
turn 2
RIGSCRIPT
rigAssert "its OK applies through the wizard: the new name and the form as words" "$( LC_ALL=C grep -c -x -F -- '[--manager-wizard-apply][cli-service][--preset][rig-new]' "$MANAGER_SCREEN_RIG/words" || : )" "1"

echo "-- the keys of a preset --"
rigCase keys
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys DOWN
wait focus 10
turn
show keys
RIGSCRIPT
rigAssert "a preset's keys are n New and e Edit, and Enter edits it too, not Enter opening it" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^keys|" | LC_ALL=C grep -c -F -- ' n New  e Edit' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^keys|" | LC_ALL=C grep -c -F -- 'ENTER Edit' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^keys|" | LC_ALL=C grep -c -F -- 'ENTER Open' || : )" "1 1 0"

echo "-- a preset edited --"
## On edit the preset is already the subject: no page asks which preset, the name field holds its own, and neither its form nor what it extends is offered again.
rigCase edit
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys DOWN DOWN
wait focus 10
turn
keys e
turn
wait plan 30
turn
get wiz
keys TAB
turn
get next
RIGSCRIPT
rigAssert "e edits the preset selected, its own name already in the name field: no page asks which preset" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^wiz.dialogTitle=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^wiz.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f2 )" "Configure CLI Service: rig-ext rig-ext"
rigAssert "an extending preset's form offers neither a service nor what it extends: after its name comes its model, and it says the parent stays" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^next.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^wiz.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F 'It extends rig-base: what a preset extends is not changed when it is edited.' )" "wizard:cli-service-extend:0:model 1"
rigCase editenter
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys DOWN
wait focus 10
turn
keys ENTER
turn
wait plan 30
turn
get wiz
keys TAB
turn
get next
RIGSCRIPT
rigAssert "Enter on a preset edits it as e does, its own name already in the name field" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^wiz.dialogTitle=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^wiz.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f2 )" "Configure CLI Service: rig-base rig-base"
rigAssert "a service preset's form offers no CLI service when it is edited: after its name comes its endpoint, and it says the service stays" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^next.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^wiz.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F 'Its CLI service is claude: a service preset' )" "wizard:cli-service:0:endpoint 1"
rigCase rename
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys DOWN
wait focus 10
turn
keys e
turn
wait plan 30
turn
keys BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE
keys r i g - b a s e 2
turn
keys ENTER
turn
wait action 30
turn 2
RIGSCRIPT
rigAssert "a name typed in the name field renames the preset, and the tooling is asked to take its users along" "$( LC_ALL=C grep -c -x -F -- '[--manager-wizard-apply][cli-service][--preset][rig-base2][--rename-from][rig-base]' "$MANAGER_SCREEN_RIG/words" || : )" "1"

echo "-- the tasks: use a preset for a member, assign a tier --"
rigCase use
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys DOWN
wait focus 10
turn
keys f
turn
get who
show who
keys ENTER
turn
get editor
show editor
keys ENTER
wait action 30
turn 2
RIGSCRIPT
rigAssert "f on a preset asks for whom and which tier, naming the preset" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^who.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^who.dialogTitle=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^who|" | LC_ALL=C grep -c -F -- 'Team' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^who|" | LC_ALL=C grep -c -F -- 'keeper-myx' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^who|" | LC_ALL=C grep -c -F -- 'Low' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^who|" | LC_ALL=C grep -c -F -- 'High' || : )" "tier-who:who [Use rig-base for] 1 1 1 1"
rigAssert "Next opens the two selectors of that tier, the preset chosen being the one selected" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^editor.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^editor.dialogTitle=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^editor|" | LC_ALL=C grep -c -F -- 'Preset' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^editor|" | LC_ALL=C grep -c -F -- 'Effort' || : )" "setting-tier:preset [SPAWN_TIER_NORMAL] 2 1"
rigAssert "OK saves the value in the scope of the team by --manager-scope-set" "$( LC_ALL=C grep -c -x -F -- '[--manager-scope-set][agents:magic-team][SPAWN_TIER_NORMAL]' "$MANAGER_SCREEN_RIG/words" || : ) $( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null )" "1 rig-base"
rigCase assign
rigScript <<'RIGSCRIPT'
turn
at @clipresets tiers
turn
wait list 10
keys a
turn
get ask
keys DOWN DOWN SPACE TAB DOWN SPACE
turn
keys ENTER
turn
get editor
## the preset selector opens on "unset" (an override must be removable where it was set): rig-base is one step down, rig-ext two
keys DOWN DOWN SPACE TAB DOWN DOWN SPACE
turn
keys ENTER
wait action 30
turn 2
RIGSCRIPT
rigAssert "a on the tiers asks for whom and which tier; the member and the tier chosen come to the two selectors, and the choice is saved as <preset>:<effort> in that member's scope" "[$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^ask.dialogTitle=//p" | LC_ALL=C sed -n 1p )] [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^editor.dialogTitle=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -x -F -- '[--manager-scope-set][agents:keeper-myx][SPAWN_TIER_HIGH]' "$MANAGER_SCREEN_RIG/words" || : ) $( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null )" "[Assign a tier] [SPAWN_TIER_HIGH] 1 rig-ext:normal"

echo "-- the tiers --"
rigCase tiers
rigScript <<'RIGSCRIPT'
turn
at @clipresets tiers
turn
wait list 10
rowids rows
show t
at @clipresets tiers
turn
wait list 10
keys DOWN ENTER
turn
wait list 10
keys DOWN DOWN
wait focus 10
turn
keys ENTER
turn
get tier
show tier
RIGSCRIPT
rigAssert "the tiers list the team and every member by their scope ids" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^rows=//p" | LC_ALL=C sed -n 1p )" ".. agents:magic-team agents:keeper-myx"
rigAssert "the folder selected shows who has which tier" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^t|" | LC_ALL=C grep -c -F -- 'MEMBER' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^t|" | LC_ALL=C grep -c -F -- 'Team' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^t|" | LC_ALL=C grep -c -F -- 'rig-ext' || : )" "1 2 3"
rigAssert "Enter on a tier of the team opens a form of two selectors, the preset and the effort: the presets alone, no list of presets multiplied by efforts" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^tier.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^tier.dialogTitle=//p" | LC_ALL=C sed -n 1p ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^tier|" | LC_ALL=C grep -c -F -- 'rig-base' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^tier|" | LC_ALL=C grep -c -F -- 'rig-ext:high' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^tier|" | LC_ALL=C grep -c -F -- 'Preset' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^tier|" | LC_ALL=C grep -c -F -- 'Effort' || : )" "setting-tier:preset SPAWN_TIER_HIGH 1 0 1 1"
rigScript <<'RIGSCRIPT'
turn
at @clipresets tiers
turn
wait list 10
keys DOWN ENTER
turn
wait list 10
keys DOWN DOWN
wait focus 10
turn
keys ENTER
turn
## the preset list starts with "unset — inherit the team's", so rig-ext is one step further
keys DOWN DOWN SPACE TAB DOWN DOWN DOWN SPACE
turn
get picked
show picked
keys ENTER
wait action 30
turn 2
RIGSCRIPT
rigAssert "the effort offers unset, low, normal and high; the two chosen are saved as one value, <preset>:<effort>, alone on the standard input of --manager-scope-set" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep "^picked|" | LC_ALL=C grep -c -F -- 'unset' || : ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep "^picked|" | LC_ALL=C grep -c -F -- 'high' || : ) $( LC_ALL=C grep -c -x -F -- '[--manager-scope-set][agents:magic-team][SPAWN_TIER_HIGH]' "$MANAGER_SCREEN_RIG/words" || : ) $( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null )" "3 1 1 rig-ext:high"
rigCase tier2
rigScript <<'RIGSCRIPT'
turn
at @clipresets tiers
turn
wait list 10
keys DOWN ENTER
turn
wait list 10
keys DOWN DOWN DOWN
wait focus 10
turn
keys ENTER
turn
keys ENTER
wait action 30
turn 2
RIGSCRIPT
rigAssert "a tier that is <preset>:<effort> opens with both chosen, and OK as it stands saves the same value" "$( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null )" "rig-ext"
rigCase tier3
rigScript <<'RIGSCRIPT'
turn
at @clipresets tiers
turn
wait list 10
keys DOWN ENTER
turn
wait list 10
keys DOWN
wait focus 10
turn
keys ENTER
turn
keys ENTER
wait action 30
turn 2
RIGSCRIPT
rigAssert "a preset with no effort stays so: the effort selector on unset saves the preset alone" "$( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null )" "rig-ext"

echo "-- deleting a preset --"
rigCase delinuse
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys DOWN
wait focus 10
turn
keys D
turn
get sw
show sw
keys ENTER
wait action 30
turn 2
RIGSCRIPT
rigAssert "D on a preset still in use opens the switch, naming the preset, its users and the other presets to switch to" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sw.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sw.dialogTitle=//p" | LC_ALL=C sed -n 1p )] $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sw.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F 'used by: rig-ext' ) $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^sw.dialogHolds=//p" | LC_ALL=C sed -n 1p | LC_ALL=C grep -c -F 'preset: rig-base' )" "preset-switch:switch [Delete: rig-base] 1 1"
rigAssert "choosing the first other preset rewrites its users to it and deletes, in one operation" "$( LC_ALL=C grep -c -x -F -- '--manager-preset-delete rig-base --switch rig-ext' "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -x -F -- '[--manager-preset-delete][rig-base][--switch][rig-ext]' "$MANAGER_SCREEN_RIG/words" || : )" "1 1"
rigCase delfree
printf 'preset\tagents:preset-rig-free\tAgents:_preset-rig-free\t1\tyes\tyes\t/rig/preset-rig-free.agent.env\t-\tgrok\t-\t-\t-\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-preset-list"
rigScript <<'RIGSCRIPT'
turn
at @clipresets presets
turn
wait list 10
keys DOWN DOWN DOWN
wait focus 10
turn
keys D
turn
get del
keys y e s ENTER
wait action 30
turn 2
RIGSCRIPT
rigAssert "D on a preset nothing uses asks for the word, then deletes it in one operation" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^del.dialog=//p" | LC_ALL=C sed -n 1p | LC_ALL=C cut -d'|' -f1 ) [$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^del.dialogTitle=//p" | LC_ALL=C sed -n 1p )] $( LC_ALL=C grep -c -x -F -- '--manager-preset-delete rig-free' "$MANAGER_SCREEN_RIG/calls" || : ) $( LC_ALL=C grep -c -x -F -- '[--manager-preset-delete][rig-free]' "$MANAGER_SCREEN_RIG/words" || : )" "preset-delete:word [Delete: rig-free] 1 1"

if [ "$rigFailCount" -ne 0 ] ; then echo "⛔ MANAGER SCREEN PRESETS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1 ; fi
echo "MANAGER_SCREEN_PRESETS: OK ($rigPassCount assertions, offline, stand-in terminal and stand-in dispatcher)"
