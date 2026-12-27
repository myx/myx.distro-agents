#!/usr/bin/env bash
## Behavioural check: --manager-scope-unset removes a member's tier in the paying workspace named by SPAWN_SETTINGS_WORKSPACE.
## Held: with the payer holding the member's SPAWN_TIER_NORMAL and the executing workspace holding none, --manager-scope-set
## writes the tier in the paying workspace; --manager-scope-unset removes it from the paying workspace and the payer's team
## tier is then chosen; the executing workspace's member file stays unchanged. A tier the payer does not hold is refused
## with the scope-has-no-key refusal, and a key that is no tier still comes out of the executing workspace's member file.
## Held also: the team's SPAWN_TIER_HIGH is set and unset in the paying workspace, and the executing team file stays unchanged.
## Held also: D17 already routes the agents:magic-team scope file to the payer, so the team witness held before the change.
## Red before the change (member tier): the unset pre-check read the executing workspace's scope file, which held no such key.
## Guards: myx/myx.distro-.local/sh-lib/manager/LocalTools.ManagerScope.include
## Offline: rig workspaces under the workspace's scratch folder; no model is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the agents tools are not at the origin: $rigTool"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScopePayerTierUnsetCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigPayer="$rigTmp/payer"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigPayer/.local/.agents" "$rigTmp/home/.agents/magic-team" "$rigTmp/skills/magic-coordinator"
printf '# rig armed\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"
printf '# rig armed\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.armed.md"
printf '%s\n' "$rigPayer" > "$rigTmp/home/.agents/magic-team/known-workspaces.registry"
printf 'PRESET_CLI_SERVICE=rig-paid-cli\n' > "$rigPayer/.local/.agents/preset-rig-paid-member-normal.agent.env"
printf 'PRESET_CLI_SERVICE=rig-paid-cli\n' > "$rigPayer/.local/.agents/preset-rig-paid-team-normal.agent.env"
printf 'PRESET_CLI_SERVICE=rig-paid-cli\n' > "$rigPayer/.local/.agents/preset-rig-paid-team-high.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-paid-team-normal\n' > "$rigPayer/.local/.agents/magic-team.agent.env"
printf 'SPAWN_SETTINGS_WORKSPACE=payer\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'HARNESS_STREAM_ATTEMPTS=3\n' > "$rigWs/.local/.agents/magic-coordinator.agent.env"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigInput=""
rigRun(){ ## the console's arguments -- one call from the rig workspace, its value on the standard input; rc in rigRc
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
		MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_WORKSPACE_MODE=team-rig \
		bash "$rigTool" "$@" ) > "$rigTmp/run.out" 2> "$rigTmp/run.err" <<< "$rigInput"
	rigRc=$?
}
rigChosen(){ ## member, tier asked -- the preset the spawner chooses, as the spawn proxy takes it
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDSC_CMD=rig-check \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.Preset.decl.include" ; AgentsToolsPresetChosen "$@"' rig "$@" 2> /dev/null )
}

rigWsBefore="$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )"

echo "-- a member tier is written, then removed, in the paying workspace --"
rigInput="rig-paid-member-normal" ; rigRun --manager-scope-set agents:magic-coordinator SPAWN_TIER_NORMAL
rigAssert "the console saves the member tier in the paying workspace" "$rigRc $( grep -c '^SPAWN_TIER_NORMAL=rig-paid-member-normal$' "$rigPayer/.local/.agents/magic-coordinator.agent.env" || : )" "0 1"
rigAssert "the executing workspace's member file is unchanged by the save" "$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )" "$rigWsBefore"
rigAssert "the payer's member tier answers the tier asked" "$( rigChosen magic-coordinator normal )" "rig-paid-member-normal"

rigInput="" ; rigRun --manager-scope-unset agents:magic-coordinator SPAWN_TIER_NORMAL
rigAssert "the console removes the member tier from the paying workspace" "$rigRc $( grep -c '^SPAWN_TIER_NORMAL=' "$rigPayer/.local/.agents/magic-coordinator.agent.env" || : )" "0 0"
rigAssert "the console reports the removal of the tier from its scope" "$( LC_ALL=C tr '\t' ' ' < "$rigTmp/run.out" )" "removed agents:magic-coordinator SPAWN_TIER_NORMAL"
rigAssert "the executing workspace's member file is unchanged by the removal" "$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )" "$rigWsBefore"
rigAssert "with the member tier gone, the payer's team tier answers the tier asked" "$( rigChosen magic-coordinator normal )" "rig-paid-team-normal"

echo "-- the team's tier is written, then removed, in the paying workspace --"
rigWsTeamBefore="$( cksum < "$rigWs/.local/.agents/magic-team.agent.env" )"
rigInput="rig-paid-team-high" ; rigRun --manager-scope-set agents:magic-team SPAWN_TIER_HIGH
rigAssert "the console saves the team tier in the paying workspace" "$rigRc $( grep -c '^SPAWN_TIER_HIGH=rig-paid-team-high$' "$rigPayer/.local/.agents/magic-team.agent.env" || : )" "0 1"
rigAssert "the executing workspace's team file is unchanged by the save" "$( cksum < "$rigWs/.local/.agents/magic-team.agent.env" )" "$rigWsTeamBefore"
rigAssert "the payer's team high tier answers the tier asked" "$( rigChosen magic-coordinator high )" "rig-paid-team-high"

rigInput="" ; rigRun --manager-scope-unset agents:magic-team SPAWN_TIER_HIGH
rigAssert "the console removes the team tier from the paying workspace" "$rigRc $( grep -c '^SPAWN_TIER_HIGH=' "$rigPayer/.local/.agents/magic-team.agent.env" || : )" "0 0"
rigAssert "the console reports the removal of the team tier from its scope" "$( LC_ALL=C tr '\t' ' ' < "$rigTmp/run.out" )" "removed agents:magic-team SPAWN_TIER_HIGH"
rigAssert "the executing workspace's team file is unchanged by the removal" "$( cksum < "$rigWs/.local/.agents/magic-team.agent.env" )" "$rigWsTeamBefore"
rigAssert "with the team high tier gone, the payer's team normal tier answers the tier asked" "$( rigChosen magic-coordinator high )" "rig-paid-team-normal"

echo "-- a tier the payer does not hold is refused --"
rigPayerAfterUnset="$( cksum < "$rigPayer/.local/.agents/magic-coordinator.agent.env" 2> /dev/null || : )"
rigWsAfterUnset="$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )"
rigInput="" ; rigRun --manager-scope-unset agents:magic-coordinator SPAWN_TIER_NORMAL
rigAssert "the unset is refused with the scope-has-no-key refusal, and nothing is printed" "$rigRc $( grep -c -F -- 'the scope holds no such key -- nothing was removed' "$rigTmp/run.err" ) $( wc -c < "$rigTmp/run.out" | LC_ALL=C tr -d ' ' )" "1 1 0"
rigAssert "the refusal changes neither member file" "$( cksum < "$rigPayer/.local/.agents/magic-coordinator.agent.env" 2> /dev/null || : )/$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )" "$rigPayerAfterUnset/$rigWsAfterUnset"

echo "-- a key that is no tier is still taken out of the executing workspace's member file --"
rigInput="" ; rigRun --manager-scope-unset agents:magic-coordinator HARNESS_STREAM_ATTEMPTS
rigAssert "the non-tier key leaves the executing workspace's member file" "$rigRc $( grep -c '^HARNESS_STREAM_ATTEMPTS=' "$rigWs/.local/.agents/magic-coordinator.agent.env" || : )" "0 0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCOPE PAYER TIER UNSET CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCOPE_PAYER_TIER_UNSET: OK (%d assertions, offline)\n' "$rigPassCount"
