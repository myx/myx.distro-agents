#!/usr/bin/env bash
## Behavioural check on the plain agent's preset choice (AgentsTools.PresetPlainAgentChosen.decl.include): a plain agent with no preset named
## takes the tier route a member spawn takes, SPAWN_TIER_*, never the PRESET_ROUTES/PRESET_MODEL_TIER marks. Held:
##   1. a tier setting routes the choice: the preset SPAWN_TIER_NORMAL names is taken, marks or none
##   2. each tier word maps to its own tier key: low, normal, high
##   3. a tier with no setting falls back to normal
##   4. no setting at all: refused, rc 1, the key to set and the scope named
##   5. a dispatch larger than the chosen preset's context is refused, naming the preset and its limit
##   6. control both ways: a preset marked plain-agent alone is never taken, and a no-tier rig fails where the tier rig passed
## Offline: a rig workspace built here, its settings written by the one writer, --agents-config-option.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPlainAgentTierFallbackCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/home" "$rigTmp/skills" "$rigTmp/bin"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigEnv(){ ## command... -- run in the rig workspace, with nothing of the real one
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" "$@" ) < /dev/null
}
rigSet(){ ## scope, key, value
	rigEnv bash "$rigTool" --agents-config-option "$1" --upsert "$2" "$3" > /dev/null 2>&1 || rigRefuse "the setting $1 $2=$3 did not take"
}
rigPreset(){ ## name, cli-service, model-or-macro
	printf 'PRESET_CLI_SERVICE=%s\nPRESET_MODEL_OR_MACRO=%s\n' "$2" "$3" > "$rigWs/.local/.agents/preset-$1.agent.env"
}
rigChosen(){ ## tier, size -- the preset chosen and its rc, as `<name>:<rc>`
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.PresetPlainAgentChosen.decl.include" || exit 9 ; choice="$( AgentsToolsPresetPlainAgentChosen "$1" "$2" 2> "$3" )" ; rc=$? ; printf "%s:%s" "$choice" "$rc"' rig "$1" "$2" "$rigTmp/chosen.err"
}
rigErrHolds(){ ## a line count in the refusal
	LC_ALL=C grep -c -F -e "$1" "$rigTmp/chosen.err" || true
}

rigPreset tier-normal claude claude-sonnet-5-5
rigPreset tier-low claude claude-haiku-5-5
rigPreset tier-high claude claude-opus-5-5
rigPreset marked-only claude claude-sonnet-5-5
printf 'PRESET_ROUTES=plain-agent\nPRESET_MODEL_TIER=normal\n' > "$rigWs/.local/.agents/preset-marked-only.agent.env"

echo "-- 1. the tier setting routes the choice, marks or none --"
rigSet magic-team SPAWN_TIER_NORMAL tier-normal
rigAssert "the normal tier preset is taken with nothing named" "$( rigChosen "" "" )" "tier-normal:0"
rigAssert "a preset marked plain-agent is never taken over the tier route" "$( rigChosen normal "" )" "tier-normal:0"

echo "-- 2. each tier word maps to its own tier key --"
rigSet magic-team SPAWN_TIER_LOW tier-low
rigSet magic-team SPAWN_TIER_HIGH tier-high
rigAssert "a low task takes the low tier preset" "$( rigChosen low "" )" "tier-low:0"
rigAssert "a light task takes the low tier preset" "$( rigChosen light "" )" "tier-low:0"
rigAssert "a high task takes the high tier preset" "$( rigChosen high "" )" "tier-high:0"
rigAssert "a heavy task takes the high tier preset" "$( rigChosen heavy "" )" "tier-high:0"
rigAssert "a normal task takes the normal tier preset" "$( rigChosen normal "" )" "tier-normal:0"

echo "-- 3. a tier with no setting falls back to normal --"
rm -f "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=tier-normal\nSPAWN_TIER_HIGH=tier-high\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "a low task with no low setting runs on normal" "$( rigChosen low "" )" "tier-normal:0"
rigAssert "a high task with a high setting runs on high" "$( rigChosen high "" )" "tier-high:0"

echo "-- 4. no setting at all: refused, the key and the scope named --"
rm -f "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "no tier setting refuses, rc 1" "$( rigChosen "" "" )" ":1"
rigAssert "the refusal names the key to set" "$( rigErrHolds 'SPAWN_TIER_NORMAL' )" "1"
rigAssert "the refusal names the magic-team scope" "$( rigErrHolds 'magic-team scope' )" "1"

echo "-- 5. a dispatch larger than the chosen preset's context is refused --"
printf 'SPAWN_TIER_NORMAL=tier-normal\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CONTEXT_MAX_SIZE=1000\n' > "$rigWs/.local/.agents/preset-tier-normal.agent.env"
rigAssert "a dispatch larger than the tier preset is refused, rc 1" "$( rigChosen normal 5000 )" ":1"
rigAssert "the refusal names the preset and its limit" "$( rigErrHolds 'tier-normal' )$( rigErrHolds '1000' )" "11"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PLAIN AGENT TIER FALLBACK CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PLAIN_AGENT_TIER_FALLBACK: OK (%d assertions, offline)\n' "$rigPassCount"
