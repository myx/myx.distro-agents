#!/usr/bin/env bash
## Behavioural check: the member tier a spawn chooses is read in the paying workspace named by MDAT_SPAWN_SETTINGS_WORKSPACE,
## never in the executing workspace. Held: the paying workspace's member tier for the tier asked; with no member tier there,
## its team tier for the tier asked; then its member normal tier; and finally its team normal tier. The executing
## workspace's member tier names a preset that only it holds and is never the answer.
## Red before the change: the non-magic-team member branch read SPAWN_TIER_<suffix> from MMDAPP.
## Held also: a member's SPAWN_TIER_* saved by --manager-scope-set, or by --agents-config-option --upsert, is written in
## the paying workspace's member scope and read back from there; --delete removes it there. The executing workspace's
## own member tier is never written to and never chosen.
## Guards: sh-lib/settings/AgentsTools.PresetOverlay.decl.include sh-lib/member/AgentsTools.MemberWorkspace.Settings.decl.include sh-lib/settings/AgentsTools.ConfigOption.decl.include sh-lib/manager/AgentsTools.ManagerScopeAgents.decl.include
## Offline: rig workspaces under the workspace's scratch folder; no model is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the agents tools are not at the origin: $rigTool"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPresetPayerMemberTierCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigPayer="$rigTmp/payer"
mkdir -p "$rigWs/.local/.agents" "$rigPayer/.local/.agents" "$rigTmp/home/.agents/magic-team" "$rigTmp/skills/magic-coordinator"
printf '# rig armed\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"
printf '# rig armed\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.armed.md"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"

## The executing workspace's member tier names a preset only it holds; the paying workspace has its own presets and tiers.
printf 'PRESET_CLI_SERVICE=rig-exec-cli\n' > "$rigWs/.local/.agents/preset-rig-exec-high.agent.env"
printf 'PRESET_CLI_SERVICE=rig-exec-cli\n' > "$rigWs/.local/.agents/preset-rig-exec-normal.agent.env"
printf 'SPAWN_TIER_HIGH=rig-exec-high\nSPAWN_TIER_NORMAL=rig-exec-normal\n' > "$rigWs/.local/.agents/magic-coordinator.agent.env"
printf 'PRESET_CLI_SERVICE=rig-paid-cli\n' > "$rigPayer/.local/.agents/preset-rig-paid-member-high.agent.env"
printf 'PRESET_CLI_SERVICE=rig-paid-cli\n' > "$rigPayer/.local/.agents/preset-rig-paid-member-normal.agent.env"
printf 'PRESET_CLI_SERVICE=rig-paid-cli\n' > "$rigPayer/.local/.agents/preset-rig-paid-team-high.agent.env"
printf 'PRESET_CLI_SERVICE=rig-paid-cli\n' > "$rigPayer/.local/.agents/preset-rig-paid-team-normal.agent.env"
printf 'SPAWN_TIER_HIGH=rig-paid-team-high\nSPAWN_TIER_NORMAL=rig-paid-team-normal\n' > "$rigPayer/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_HIGH=rig-paid-member-high\n' > "$rigPayer/.local/.agents/magic-coordinator.agent.env"
chmod 770 "$rigWs/.local/.agents" "$rigPayer/.local/.agents"
chmod 660 "$rigWs/.local/.agents"/*.agent.env "$rigPayer/.local/.agents"/*.agent.env

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigChosen(){ ## member, tier asked -- the chosen preset and status, from the executing workspace with the paying workspace named
	local rigChosenOut rigChosenRc
	rigChosenOut="$( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
		MDSC_CMD=rig-check MDAT_SPAWN_SETTINGS_WORKSPACE="$rigPayer" "$BASH" -c '
			. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.Preset.decl.include && "$@"
		' rig AgentsToolsPresetChosen "$@" 2>&1 )"
	rigChosenRc=$?
	printf '%s rc=%s' "$rigChosenOut" "$rigChosenRc"
}
rigInput=""
rigRun(){ ## the console's arguments -- one call from the rig workspace, its value on the standard input; rc in rigRc
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
		MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_WORKSPACE_MODE=team-rig \
		bash "$rigTool" "$@" ) > "$rigTmp/run.out" 2> "$rigTmp/run.err" <<< "$rigInput"
	rigRc=$?
}

echo "-- the paying workspace's member tier is the one chosen --"
rigAssert "fixture control: the executing member tier's preset exists only in the executing workspace" "$( ls "$rigPayer/.local/.agents" | grep -c 'rig-exec' )" "0"
rigAssert "the payer's member high tier answers the tier asked high" "$( rigChosen magic-coordinator high )" "rig-paid-member-high rc=0"

echo "-- with no member tier in the payer, its team tier applies --"
rm -f "$rigPayer/.local/.agents/magic-coordinator.agent.env"
rigAssert "the payer's team high tier answers high" "$( rigChosen magic-coordinator high )" "rig-paid-team-high rc=0"

echo "-- the payer's team normal tier is the last fallback --"
grep -v '^SPAWN_TIER_HIGH=' "$rigPayer/.local/.agents/magic-team.agent.env" > "$rigTmp/team.keep" && mv "$rigTmp/team.keep" "$rigPayer/.local/.agents/magic-team.agent.env"
rigAssert "the payer's team normal tier answers high" "$( rigChosen magic-coordinator high )" "rig-paid-team-normal rc=0"

echo "-- the payer's member normal tier comes ahead of its team normal tier --"
printf 'SPAWN_TIER_NORMAL=rig-paid-member-normal\n' > "$rigPayer/.local/.agents/magic-coordinator.agent.env"
rigAssert "the payer's member normal tier answers high" "$( rigChosen magic-coordinator high )" "rig-paid-member-normal rc=0"

echo "-- a member tier written from the console goes to the paying workspace --"
printf '%s\n' "$rigPayer" > "$rigTmp/home/.agents/magic-team/known-workspaces.registry"
printf 'SPAWN_SETTINGS_WORKSPACE=payer\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigInput="rig-paid-member-high" ; rigRun --manager-scope-set agents:magic-coordinator SPAWN_TIER_HIGH
rigAssert "the console saves the member tier" "$rigRc" 0
rigAssert "the paying workspace's member scope holds the tier" "$( grep -c '^SPAWN_TIER_HIGH=rig-paid-member-high$' "$rigPayer/.local/.agents/magic-coordinator.agent.env" )" 1
rigAssert "the executing workspace's member tier is not changed" "$( grep -c '^SPAWN_TIER_HIGH=rig-exec-high$' "$rigWs/.local/.agents/magic-coordinator.agent.env" )" 1
rigAssert "the tier written in the payer answers the preset chosen high" "$( rigChosen magic-coordinator high )" "rig-paid-member-high rc=0"

echo "-- a member tier upserted or deleted directly is written and removed in the paying workspace --"
rigInput="" ; rigRun --agents-config-option magic-coordinator --upsert SPAWN_TIER_NORMAL rig-paid-team-normal
rigAssert "the upserted tier is in the paying workspace, the executing workspace's own kept" "$rigRc $( grep -c '^SPAWN_TIER_NORMAL=rig-paid-team-normal$' "$rigPayer/.local/.agents/magic-coordinator.agent.env" ) $( grep -c '^SPAWN_TIER_NORMAL=rig-exec-normal$' "$rigWs/.local/.agents/magic-coordinator.agent.env" )" "0 1 1"
rigAssert "the upserted tier answers the preset chosen normal" "$( rigChosen magic-coordinator normal )" "rig-paid-team-normal rc=0"
rigInput="" ; rigRun --agents-config-option magic-coordinator --delete SPAWN_TIER_HIGH
rigAssert "the deleted tier is gone from the paying workspace, the executing workspace's own kept" "$rigRc $( grep -c '^SPAWN_TIER_HIGH=' "$rigPayer/.local/.agents/magic-coordinator.agent.env" ) $( grep -c '^SPAWN_TIER_HIGH=rig-exec-high$' "$rigWs/.local/.agents/magic-coordinator.agent.env" )" "0 0 1"
rigAssert "the deleted member high tier falls to the payer's member normal tier" "$( rigChosen magic-coordinator high )" "rig-paid-team-normal rc=0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PRESET PAYER MEMBER TIER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PRESET_PAYER_MEMBER_TIER: OK (%d assertions, offline)\n' "$rigPassCount"
