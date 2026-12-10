#!/usr/bin/env bash
## Behavioural check on the tier presets: the team defaults and each member configure SPAWN_TIER_LOW, SPAWN_TIER_NORMAL and SPAWN_TIER_HIGH as `<preset>[:<effort>]`, the preset is resolved to a harness tier (light, normal or heavy) before it reaches the harness, and the spawn settings (CLI service, credentials, harness tier, model of the tier) are answered from the resolved preset where tier settings exist, and from the team's own settings where none does.
## Held: the settings accepted or refused by form; the catalogue; the preset-to-tier macros and effort; the preset a spawner chooses (the member's setting, else the team's, else the default tier); the spawn settings answered from the preset, a credential of no use to its CLI service never taken from the team's, a broken tier setting said; the paying workspace's presets read; a CLI service named by the caller (MDAT_SPAWN_PRESET=-<service>).
## Offline, against a rig workspace with MMDAPP at the rig; no secret is printed: a value is compared inside this check and said to be `same` or `differs`.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
[ -f "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: the dispatcher is not at the origin this workspace resolves: $rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTierPresetCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigPayer="$rigTmp/payer"
mkdir -p "$rigWs/.local/.agents" "$rigPayer/.local/.agents" "$rigWs/.local/agents" "$rigTmp/home/.agents/magic-team" "$rigTmp/skills" "$rigTmp/bin"
[ "$rigWs" != "${MMDAPP%/}" ] || { echo "⛔ ERROR: the rig workspace is the real one -- refusing to report a result" >&2 ; exit 1 ; }
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" ; chmod +x "$rigTmp/bin/curl"
printf '%s\n' "$rigPayer" > "$rigTmp/home/.agents/magic-team/known-workspaces.registry"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
: > "$rigTmp/all.out"
rigPreset=""
rigRun(){ ## arguments of the dispatcher -- output in run.out/run.err, returns its status; MDAT_SPAWN_PRESET as rigPreset says
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" ${rigPreset:+MDAT_SPAWN_PRESET="$rigPreset"} bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ) > "$rigTmp/run.out" 2> "$rigTmp/run.err" < /dev/null
	local runStatus=$?
	[ -n "${rigRead:-}" ] || cat "$rigTmp/run.out" "$rigTmp/run.err" >> "$rigTmp/all.out"
	return "$runStatus"
}
rigRunStdin(){ ## value, arguments
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "${@:2}" ) > "$rigTmp/run.out" 2> "$rigTmp/run.err" <<< "$1"
	local stdinStatus=$?
	cat "$rigTmp/run.out" "$rigTmp/run.err" >> "$rigTmp/all.out"
	return "$stdinStatus"
}
rigFn(){ ## a function of the include and its arguments -- output and ` rc=<rc>`
	local rigFnOut rigFnRc
	rigFnOut="$( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDSC_CMD=rig-check ${rigPreset:+MDAT_SPAWN_PRESET="$rigPreset"} bash -c '
		. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.Preset.include && "$@"
	' rig "$@" 2>&1 )"
	rigFnRc=$?
	printf '%s rc=%s' "$rigFnOut" "$rigFnRc"
}
rigSecretA="sk-RIGtierCRED-Qw7ZpL3xV9tR2mBk4Hs8NfD1"
rigSecretB="oauth-RIGtierCRED-5yTgHn0LcX6aVu3PqZ8w"
rigSecretC="scwRIGtierCRED-9aB3cD5eF7gH1jKdeepseek"
rigOldKey="sk-RIGOLDteamCRED-1a2b3c4d5e6f7g8h9i0j"
rigOldDeep="sk-RIGOLDdeepCRED-0j9i8h7g6f5e4d3c"
printf '%s\n' "PRESET_CLI_SERVICE=claude" "ANTHROPIC_API_KEY=$rigSecretA" "CLAUDE_CODE_OAUTH_TOKEN=$rigSecretB" > "$rigWs/.local/.agents/preset-rig-claude.agent.env"
printf '%s\n' "PRESET_EXTEND=rig-claude" "PRESET_MODEL_OR_MACRO=low" > "$rigWs/.local/.agents/preset-rig-haiku.agent.env"
printf '%s\n' "PRESET_EXTEND=rig-claude" "PRESET_MODEL_OR_MACRO=claude-sonnet-5-5" > "$rigWs/.local/.agents/preset-rig-sonnet.agent.env"
printf '%s\n' "PRESET_EXTEND=rig-claude" "PRESET_MODEL_OR_MACRO=high" > "$rigWs/.local/.agents/preset-rig-opus.agent.env"
printf '%s\n' "PRESET_CLI_SERVICE=scaleway" "SCALEWAY_API_KEY=$rigSecretC" "PRESET_MODEL_OR_MACRO=normal" > "$rigWs/.local/.agents/preset-rig-scw.agent.env"
printf '%s\n' "PRESET_MODEL_OR_MACRO=low" > "$rigWs/.local/.agents/preset-rig-nocli.agent.env"
## The old way: the team's own spawn settings, which no tier setting yet replaces.
printf 'SPAWN_CLI_SERVICE=claude-native\nANTHROPIC_API_KEY=%s\nDEEPSEEK_API_KEY=%s\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_ROUND_SECONDS=120\n' "$rigOldKey" "$rigOldDeep" > "$rigWs/.local/.agents/magic-team.agent.env"
printf '# member\n' > "$rigWs/.local/.agents/keeper-rig.agent.env"
chmod 770 "$rigWs/.local/.agents" ; chmod 660 "$rigWs/.local/.agents"/*.agent.env

echo "-- control: with no tier setting the team's own spawn settings are read as ever --"
rigAssert "the CLI service is none with no tier: an old line of the scope is not read"  "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; cat "$rigTmp/run.out" )" ""
rigAssert "the credential is the team's"                                           "$( rigRead=1 rigRun --agents-config-option magic-team --select ANTHROPIC_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigOldKey" ] && printf same || printf differs )" same
rigAssert "the harness tier asked is none"                                         "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_HARNESS_TIER ; cat "$rigTmp/run.out" )" ""

echo "-- the tier settings --"
rigAssert "SPAWN_TIER_NORMAL=<preset> is accepted in the team's scope"            "$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-sonnet ; printf '%s' "$?" )" 0
rigAssert "and is stored whole"                                                    "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_TIER_NORMAL ; cat "$rigTmp/run.out" )" rig-sonnet
rigAssert "with an effort, <preset>:<effort>"                                      "$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_HIGH rig-opus:high ; printf '%s' "$?" )" 0
rigAssert "the three tier names are SPAWN_TIER_LOW, _NORMAL and _HIGH"            "$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_LOW rig-haiku ; printf '%s' "$?" )" 0
rigAssert "a member's scope takes them too"                                        "$( rigRun --agents-config-option keeper-rig --upsert SPAWN_TIER_NORMAL rig-scw ; printf '%s' "$?" )" 0
rigAssert "a preset that is not there is refused"                                  "$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-nothing ; printf '%s' "$?" )" 1
rigAssert "an effort that is none of the six is refused"                          "$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-sonnet:max ; printf '%s' "$?" )" 1
rigAssert "an empty effort, two efforts, and no preset are refused"                "$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-sonnet: ; printf '%s' "$?" )$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-sonnet:low:high ; printf '%s' "$?" )$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL :high ; printf '%s' "$?" )" 111
rigAssert "a fourth tier name is refused"                                          "$( rigRun --agents-config-option magic-team --upsert SPAWN_TIER_URGENT rig-sonnet ; printf '%s' "$?" )" 1
rigAssert "a tier setting stands in no preset's block"                             "$( rigRun --agents-config-option preset-rig-haiku --upsert SPAWN_TIER_NORMAL rig-sonnet ; printf '%s' "$?" )" 1
rigAssert "a refusal leaves the stored value: the team's normal tier is still the first"  "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_TIER_NORMAL ; cat "$rigTmp/run.out" )" rig-sonnet
rigRunStdin "rig-haiku:low" --agents-config-option magic-team --upsert-from-stdin SPAWN_TIER_LOW ; rigRc=$?
rigAssert "a good value from stdin is written"                                     "$rigRc $( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_TIER_LOW ; cat "$rigTmp/run.out" )" "0 rig-haiku:low"
rigRunStdin "rig-nothing" --agents-config-option magic-team --upsert-from-stdin SPAWN_TIER_LOW ; rigRc=$?
rigAssert "a bad one is refused and the stored value stands"                       "$rigRc $( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_TIER_LOW ; cat "$rigTmp/run.out" )" "1 rig-haiku:low"
rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL "RIGPASTED-secret-Zq81"
rigAssert "a refusal repeats nothing that was given"                               "$( cat "$rigTmp/run.out" "$rigTmp/run.err" | LC_ALL=C grep -c -F -e 'RIGPASTED-secret-Zq81' )" 0
rigRun --agents-config-option keeper-rig --delete SPAWN_TIER_NORMAL ; rigRc=$?
rigAssert "a tier setting is taken off by a delete"                                "$rigRc $( LC_ALL=C grep -c '^SPAWN_TIER_' "$rigWs/.local/.agents/keeper-rig.agent.env" )" "0 0"
rigRun --agents-config-option keeper-rig --upsert SPAWN_TIER_NORMAL rig-scw
rigRun --agents-config-option magic-team --upsert SPAWN_TIER_LOW rig-haiku

echo "-- the catalogue --"
rigAssert "the three tier settings are in the catalogue, in the scope of the team, plain" "$( for rigKey in SPAWN_TIER_LOW SPAWN_TIER_NORMAL SPAWN_TIER_HIGH ; do ( . "$rigOrigin/myx/myx.distro-agents"/sh-lib/*/AgentsTools.OwnerSetupOptionSpec.include ; AgentsToolsOwnerSetupOptionSpec "$rigKey" ) | LC_ALL=C cut -d'|' -f1,3 ; done | LC_ALL=C sort | LC_ALL=C uniq -c | LC_ALL=C tr -s ' ' )" " 3 magic-team|plain"

echo "-- the preset to a harness tier --"
rigAssert "low and easy are the light tier"                                        "$( rigFn AgentsToolsPresetTier low '' normal )$( rigFn AgentsToolsPresetTier easy '' heavy )" "light rc=0light rc=0"
rigAssert "normal and default are the normal tier"                                 "$( rigFn AgentsToolsPresetTier normal '' light )$( rigFn AgentsToolsPresetTier default '' heavy )" "normal rc=0normal rc=0"
rigAssert "high and hard are the heavy tier"                                       "$( rigFn AgentsToolsPresetTier high '' normal )$( rigFn AgentsToolsPresetTier hard '' light )" "heavy rc=0heavy rc=0"
rigAssert "the effort high or hard lifts a normal macro to heavy, which is the main model with effort high" "$( rigFn AgentsToolsPresetTier normal high normal )$( rigFn AgentsToolsPresetTier default hard normal )" "heavy rc=0heavy rc=0"
rigAssert "the effort low, default or normal changes no tier"                      "$( rigFn AgentsToolsPresetTier normal low normal )$( rigFn AgentsToolsPresetTier normal default normal )$( rigFn AgentsToolsPresetTier low normal normal )" "normal rc=0normal rc=0light rc=0"
rigAssert "effort high leaves a light macro light: the tier light has no effort"    "$( rigFn AgentsToolsPresetTier low high normal )" "light rc=0"
rigAssert "a model name leaves the tier asked, light, normal or heavy"             "$( rigFn AgentsToolsPresetTier claude-sonnet-5-5 '' light )$( rigFn AgentsToolsPresetTier claude-sonnet-5-5 '' normal )$( rigFn AgentsToolsPresetTier claude-sonnet-5-5 '' heavy )" "light rc=0normal rc=0heavy rc=0"
rigAssert "and effort high lifts it from normal to heavy"                          "$( rigFn AgentsToolsPresetTier claude-sonnet-5-5 high normal )" "heavy rc=0"
rigAssert "no macro and no tier asked is the normal tier"                          "$( rigFn AgentsToolsPresetTier '' '' '' )" "normal rc=0"
rigAssert "no macro: the tier asked stands"                                        "$( rigFn AgentsToolsPresetTier '' '' light )$( rigFn AgentsToolsPresetTier '' '' heavy )" "light rc=0heavy rc=0"
rigAssert "the harness gate is not widened: --tier takes light, normal and heavy, and the default is normal" "$( LC_ALL=C grep -c -F -e 'light|normal|heavy) harnessTier="$2" ;;' -e 'harnessTier="normal"' "$rigOrigin/myx/myx.distro-agents"/sh-lib/*/AgentsUniversalHarness.sh )" 2

echo "-- the preset a spawner chooses --"
rigAssert "asked none: the team's normal tier"                                     "$( rigFn AgentsToolsPresetChosen '' )" "rig-sonnet rc=0"
printf 'SPAWN_HARNESS_TIER=light\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "asked light: the team's low tier, with its effort where it has one"     "$( rigFn AgentsToolsPresetChosen '' )" "rig-haiku rc=0"
printf 'SPAWN_HARNESS_TIER=heavy\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "asked heavy: the team's high tier, with its effort"                     "$( rigFn AgentsToolsPresetChosen '' )" "rig-opus:high rc=0"
rigAssert "a member with no setting of its own gets the team's"                    "$( rigFn AgentsToolsPresetChosen keeper-other )" "rig-opus:high rc=0"
rigRun --agents-config-option keeper-rig --upsert SPAWN_TIER_HIGH rig-scw:low
rigAssert "a member's setting of the tier asked stands ahead of the team's"        "$( rigFn AgentsToolsPresetChosen keeper-rig )" "rig-scw:low rc=0"
printf 'SPAWN_HARNESS_TIER=normal\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "asked normal: the member's normal tier, not its high one"               "$( rigFn AgentsToolsPresetChosen keeper-rig )" "rig-scw rc=0"
rigAssert "asked light by the argument itself: the team's low tier, the member's high one not used" "$( rigFn AgentsToolsPresetChosen keeper-rig light )" "rig-haiku rc=0"
rigAssert "asked heavy by the argument itself: the member's high tier, with its effort" "$( rigFn AgentsToolsPresetChosen keeper-rig heavy )" "rig-scw:low rc=0"
printf 'SPAWN_HARNESS_TIER=light\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "asked light, where the member sets none: the team's low tier, not the member's normal" "$( rigFn AgentsToolsPresetChosen keeper-rig )" "rig-haiku rc=0"
rigRun --agents-config-option magic-team --delete SPAWN_TIER_LOW
rigAssert "where the team sets none of the tier asked, the default tier of the member" "$( rigFn AgentsToolsPresetChosen keeper-rig )" "rig-scw rc=0"
rigAssert "and of the team for a member with none"                                 "$( rigFn AgentsToolsPresetChosen keeper-other )" "rig-sonnet rc=0"
rigAssert "the minimum is the team's default tier: with only that set, any tier asked gets it" "$( rigRun --agents-config-option magic-team --delete SPAWN_TIER_HIGH ; rigFn AgentsToolsPresetChosen keeper-other )" "rig-sonnet rc=0"
rigRun --agents-config-option magic-team --upsert SPAWN_TIER_LOW rig-haiku ; rigRun --agents-config-option magic-team --upsert SPAWN_TIER_HIGH rig-opus:high
rigRun --agents-config-option magic-team --delete SPAWN_HARNESS_TIER
rigAssert "a rig with no tier setting chooses none"                                "$( mv "$rigWs/.local/.agents/magic-team.agent.env" "$rigTmp/team.keep" ; printf 'SPAWN_CLI_SERVICE=claude-native\n' > "$rigWs/.local/.agents/magic-team.agent.env" ; mv "$rigWs/.local/.agents/keeper-rig.agent.env" "$rigTmp/member.keep" ; rigFn AgentsToolsPresetChosen keeper-rig ; mv "$rigTmp/team.keep" "$rigWs/.local/.agents/magic-team.agent.env" ; mv "$rigTmp/member.keep" "$rigWs/.local/.agents/keeper-rig.agent.env" )" " rc=0"

echo "-- the spawn settings, answered from the preset --"
rigRun --agents-config-option magic-team --delete SPAWN_HARNESS_TIER
rigAssert "asked none: the CLI service is the preset's, inherited from rig-claude"  "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; cat "$rigTmp/run.out" )" claude
rigAssert "the credentials are the preset's (inherited), not the team's"           "$( rigRead=1 rigRun --agents-config-option magic-team --select ANTHROPIC_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretA" ] && printf same || printf differs )$( rigRead=1 rigRun --agents-config-option magic-team --select CLAUDE_CODE_OAUTH_TOKEN ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretB" ] && printf same || printf differs )" samesame
rigAssert "a credential the preset's CLI service does not read is answered empty, the team's old one not given" "$( rigRead=1 rigRun --agents-config-option magic-team --select DEEPSEEK_API_KEY ; [ -s "$rigTmp/run.out" ] && printf held || printf empty )" empty
rigAssert "the harness tier answered is the resolved one: a model name, tier asked none, is normal" "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_HARNESS_TIER ; cat "$rigTmp/run.out" )" normal
rigAssert "the model of the main tier is the preset's model name, the light one none"  "$( rigRead=1 rigRun --agents-config-option magic-team --select HARNESS_MODEL_MAIN ; cat "$rigTmp/run.out" )|$( rigRead=1 rigRun --agents-config-option magic-team --select HARNESS_MODEL_LIGHT ; cat "$rigTmp/run.out" )" "claude-sonnet-5-5|"
printf 'SPAWN_HARNESS_TIER=light\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "asked light: the haiku preset, macro low: tier light, and no model name to pass" "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_HARNESS_TIER ; cat "$rigTmp/run.out" )|$( rigRead=1 rigRun --agents-config-option magic-team --select HARNESS_MODEL_LIGHT ; cat "$rigTmp/run.out" )|$( rigRead=1 rigRun --agents-config-option magic-team --select HARNESS_MODEL_MAIN ; cat "$rigTmp/run.out" )" "light||"
printf 'SPAWN_HARNESS_TIER=heavy\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "asked heavy: the opus preset, macro high: tier heavy"                   "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_HARNESS_TIER ; cat "$rigTmp/run.out" )" heavy
printf 'SPAWN_HARNESS_TIER=normal\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-sonnet:high
rigAssert "the effort after the preset lifts a normal tier to heavy"                "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_HARNESS_TIER ; cat "$rigTmp/run.out" )|$( rigRead=1 rigRun --agents-config-option magic-team --select HARNESS_MODEL_MAIN ; cat "$rigTmp/run.out" )" "heavy|claude-sonnet-5-5"
rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-sonnet
rigPreset="rig-scw"
rigAssert "a spawn's own preset (MDAT_SPAWN_PRESET) is the one answered: its CLI service" "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; cat "$rigTmp/run.out" )" scaleway
rigAssert "its credential, and none of the team's or of the preset it was not"      "$( rigRead=1 rigRun --agents-config-option magic-team --select SCALEWAY_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretC" ] && printf same || printf differs )|$( rigRead=1 rigRun --agents-config-option magic-team --select DEEPSEEK_API_KEY ; [ -s "$rigTmp/run.out" ] && printf held || printf empty )|$( rigRead=1 rigRun --agents-config-option magic-team --select ANTHROPIC_API_KEY ; [ -s "$rigTmp/run.out" ] && printf held || printf empty )" "same|empty|empty"
rigAssert "its macro normal gives the tier normal, and no model name"               "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_HARNESS_TIER ; cat "$rigTmp/run.out" )|$( rigRead=1 rigRun --agents-config-option magic-team --select HARNESS_MODEL_MAIN ; cat "$rigTmp/run.out" )" "normal|"
rigRun --agents-config-option magic-team --select-default SPAWN_CLI_SERVICE fallback
rigAssert "--select-default is answered the same way"                              "$( cat "$rigTmp/run.out" )" scaleway
rigPreset=""
rigAssert "a key that is no spawn setting is read as ever"                         "$( rigRead=1 rigRun --agents-config-option magic-team --select SLACK_BOT_TOKEN ; [ "$( cat "$rigTmp/run.out" )" = "rig-bot-token-TEAM" ] && printf same || printf differs )$( rigRead=1 rigRun --agents-config-option magic-team --select WAIT_ROUND_SECONDS ; cat "$rigTmp/run.out" )" "same120"
rigAssert "the team's own spawn settings are not erased: they stand in their scope, read by the scope's reader"  "$( LC_ALL=C grep -c -e '^SPAWN_CLI_SERVICE=claude-native$' "$rigWs/.local/.agents/magic-team.agent.env" )" 1
printf 'SPAWN_TIER_NORMAL=rig-gone\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; rigRc=$?
rigAssert "a tier setting that names a preset that is not there is said, and answers nothing" "$rigRc $( LC_ALL=C grep -c -e 'rig-gone' "$rigTmp/run.err" ) $( cat "$rigTmp/run.out" )" "1 1 "
rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-sonnet
printf 'SPAWN_TIER_NORMAL=rig-nocli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; rigRc=$?
rigAssert "a preset with no CLI service is said, and answers nothing"              "$rigRc $( LC_ALL=C grep -c -e 'rig-nocli' "$rigTmp/run.err" ) $( cat "$rigTmp/run.out" )" "1 1 "
rigRun --agents-config-option magic-team --upsert SPAWN_TIER_NORMAL rig-sonnet

echo "-- a CLI service named by the caller --"
rigSecretF="sk-RIGaaaCRED-7Hn2Vb5Qd9Xw3Lm8Pt1Zc4Rk6Jf0"
rigPreset="-claude"
rigAssert "the CLI service is none from the scope here too: the named one is the caller's own"  "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; cat "$rigTmp/run.out" )" ""
rigAssert "a Claude credential is the first claude block's, the team's old one not given"  "$( rigRead=1 rigRun --agents-config-option magic-team --select ANTHROPIC_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretA" ] && printf same || printf differs )$( rigRead=1 rigRun --agents-config-option magic-team --select CLAUDE_CODE_OAUTH_TOKEN ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretB" ] && printf same || printf differs )" samesame
rigPreset="-claude-native"
rigAssert "a native service has the credentials of its leg"                         "$( rigRead=1 rigRun --agents-config-option magic-team --select ANTHROPIC_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretA" ] && printf same || printf differs )" same
rigPreset="-scaleway"
rigAssert "a Scaleway credential is the scaleway block's"                          "$( rigRead=1 rigRun --agents-config-option magic-team --select SCALEWAY_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretC" ] && printf same || printf differs )" same
rigPreset="-deepseek"
rigAssert "one no block holds is the scope's own, as ever"                          "$( rigRead=1 rigRun --agents-config-option magic-team --select DEEPSEEK_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigOldDeep" ] && printf same || printf differs )" same
rigPreset="-claude"
rigAssert "a credential the named service does not read is the scope's: none here"  "$( rigRead=1 rigRun --agents-config-option magic-team --select SCALEWAY_API_KEY ; [ -s "$rigTmp/run.out" ] && printf held || printf empty )" empty
printf '%s\n' "PRESET_CLI_SERVICE=claude" "ANTHROPIC_API_KEY=$rigSecretF" > "$rigWs/.local/.agents/preset-rig-aaa-claude.agent.env"
rigAssert "the first block by name that holds it is the one"                        "$( rigRead=1 rigRun --agents-config-option magic-team --select ANTHROPIC_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretF" ] && printf same || printf differs )" same
rm -f "$rigWs/.local/.agents/preset-rig-aaa-claude.agent.env"
printf '%s\n' "PRESET_EXTEND=rig-claude" "ANTHROPIC_API_KEY=sk-RIGextCRED-3Pq8Wd2Hn6Tb9Vm1Zc5Lk7Jf4Rx0Gs" > "$rigWs/.local/.agents/preset-rig-aaa-ext.agent.env"
rigAssert "a block that extends is not one that has the service of its own"          "$( rigRead=1 rigRun --agents-config-option magic-team --select ANTHROPIC_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretA" ] && printf same || printf differs )" same
rm -f "$rigWs/.local/.agents/preset-rig-aaa-ext.agent.env"
rigPreset=""

echo "-- the workspace that pays --"
mkdir -p "$rigPayer/.local/.agents"
printf 'PRESET_CLI_SERVICE=grok\nXAI_API_KEY=%s\n' "$rigSecretC" > "$rigPayer/.local/.agents/preset-rig-paid.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-paid\nSPAWN_CLI_SERVICE=copilot\n' > "$rigPayer/.local/.agents/magic-team.agent.env"
printf 'SPAWN_SETTINGS_WORKSPACE=payer\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "the team's tier setting and the preset are the paying workspace's: its CLI service"  "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; cat "$rigTmp/run.out" )" grok
rigAssert "its credential"                                                         "$( rigRead=1 rigRun --agents-config-option magic-team --select XAI_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretC" ] && printf same || printf differs )" same
rigPreset="rig-paid"
rigAssert "a spawn's preset is read there too"                                     "$( rigRead=1 rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; cat "$rigTmp/run.out" )" grok
rigPreset="-grok"
rigAssert "a named service finds its credential in the paying workspace's block first"  "$( rigRead=1 rigRun --agents-config-option magic-team --select XAI_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretC" ] && printf same || printf differs )" same
rigPreset="-scaleway"
rigAssert "and, where that has none, in this workspace's own"                       "$( rigRead=1 rigRun --agents-config-option magic-team --select SCALEWAY_API_KEY ; [ "$( cat "$rigTmp/run.out" )" = "$rigSecretC" ] && printf same || printf differs )" same
rigPreset=""

echo "-- guard: no whole secret on any stream; the real workspace untouched --"
rigAssert "no whole credential of the rig appears in any output"                   "$( LC_ALL=C grep -c -F -e "$rigSecretA" -e "$rigSecretB" -e "$rigSecretC" -e "$rigOldKey" -e "$rigOldDeep" "$rigTmp/all.out" )" 0
rigAssert "the real workspace holds no setting made by this check"                 "$( LC_ALL=C grep -l -e 'rig-sonnet' -e 'rig-haiku' "${MMDAPP%/}/.local/.agents"/*.agent.env 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ TIER PRESET CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'TIER_PRESET: OK (%d assertions, offline)\n' "$rigPassCount"
