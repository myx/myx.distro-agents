#!/usr/bin/env bash
## Behavioural check: a caller-named CLI service (MDAT_SPAWN_PRESET=-<service>) answers HARNESS_ENDPOINT_URL from
## the first preset whose PRESET_CLI_SERVICE is that service: the paying workspace's first, then this workspace's.
## Held: the matching preset's PRESET_ENDPOINT_URL is answered; a matching preset with no endpoint is skipped;
## the matching preset's credential is still answered; the normal preset endpoint is unchanged; with no matching
## preset the endpoint is empty and the standard-v1 leg still fails for the missing endpoint.
## Red: the overlay answers no endpoint for a caller-named service.
## Guards: sh-lib/settings/AgentsTools.PresetOverlay.decl.include
## Offline: rig workspaces under the workspace's scratch folder; no model is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTools" ] || rigRefuse "the agents tools are not at the origin: $rigTools"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPresetNamedServiceEndpointCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigPayer="$rigTmp/payer" ; rigNoMatch="$rigTmp/nomatch"
mkdir -p "$rigWs/.local/.agents" "$rigPayer/.local/.agents" "$rigNoMatch/.local/.agents" "$rigTmp/home/.agents/magic-team" "$rigTmp/skills"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
printf '%s\n' "$rigPayer" > "$rigTmp/home/.agents/magic-team/known-workspaces.registry"

printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigWs/.local/.agents/preset-rig-a-plain.agent.env"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_ENDPOINT_URL=https://rig-local.invalid/v1\nOPENAI_API_KEY=rig-local-credential\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigWs/.local/.agents/preset-rig-b-qwen.agent.env"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_ENDPOINT_URL=https://rig-late.invalid/v1\n' > "$rigWs/.local/.agents/preset-rig-z-late.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-b-qwen\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigPayer/.local/.agents/preset-rig-paid-empty.agent.env"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_ENDPOINT_URL=https://rig-paid.invalid/v1\nOPENAI_API_KEY=rig-paid-credential\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigPayer/.local/.agents/preset-rig-paid-qwen.agent.env"
printf 'PRESET_CLI_SERVICE=claude\nPRESET_MODEL_OR_MACRO=rig-other\n' > "$rigNoMatch/.local/.agents/preset-rig-only-claude.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-only-claude\n' > "$rigNoMatch/.local/.agents/magic-team.agent.env"
chmod 770 "$rigWs/.local/.agents" "$rigPayer/.local/.agents" "$rigNoMatch/.local/.agents"
chmod 660 "$rigWs/.local/.agents"/*.agent.env "$rigPayer/.local/.agents"/*.agent.env "$rigNoMatch/.local/.agents"/*.agent.env

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigConfig(){ ## workspace, preset, key -- the config option's answer for a spawn on that preset
	local configWs="$1" configPreset="$2" configKey="$3"
	( cd "$configWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$configWs" MDLT_ORIGIN="$rigOrigin" \
		MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_PRESET="$configPreset" \
		"$BASH" "$rigTools" --agents-config-option magic-team --select "$configKey" 2> /dev/null )
}

echo "-- a caller-named service takes the matching preset's endpoint --"
rigAssert "control: the normal preset path answers its endpoint"                  "$( rigConfig "$rigWs" rig-b-qwen HARNESS_ENDPOINT_URL )" "https://rig-local.invalid/v1"
rigAssert "a caller-named service answers the first matching endpoint, skipping an endpointless block" "$( rigConfig "$rigWs" "-standard-v1" HARNESS_ENDPOINT_URL )" "https://rig-local.invalid/v1"
rigAssert "the matching preset's credential is still answered"                     "$( rigConfig "$rigWs" "-standard-v1" OPENAI_API_KEY )" "rig-local-credential"

echo "-- the paying workspace is read before this workspace --"
printf 'SPAWN_SETTINGS_WORKSPACE=payer\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "the paying workspace's matching preset endpoint comes first"           "$( rigConfig "$rigWs" "-standard-v1" HARNESS_ENDPOINT_URL )" "https://rig-paid.invalid/v1"
printf 'PRESET_CLI_SERVICE=standard-v1\nOPENAI_API_KEY=rig-paid-credential\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigPayer/.local/.agents/preset-rig-paid-qwen.agent.env"
rigAssert "with no endpoint there, this workspace's matching preset is next"       "$( rigConfig "$rigWs" "-standard-v1" HARNESS_ENDPOINT_URL )" "https://rig-local.invalid/v1"

echo "-- no matching preset leaves the missing-endpoint error --"
rigNoEndpoint="$( rigConfig "$rigNoMatch" "-standard-v1" HARNESS_ENDPOINT_URL )"
rigAssert "without a matching preset no endpoint is answered"                      "$rigNoEndpoint" ""
( cd "$rigNoMatch" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigNoMatch" MDLT_ORIGIN="$rigOrigin" \
	HARNESS_MODEL_LIGHT=rig-light HARNESS_MODEL_MAIN=rig-main OPENAI_API_KEY=rig-not-a-credential \
	"$BASH" "$rigPackage/sh-lib/harness/AgentsStandardV1Harness.sh" "rig prompt" ) > "$rigTmp/leg.out" 2> "$rigTmp/leg.err"
rigAssert "the standard-v1 leg still refuses the missing endpoint"                 "$?" 1
rigAssert "the refusal still names the missing endpoint setting"                   "$( grep -c 'this service has no endpoint of its own' "$rigTmp/leg.err" )" 1
rigAssert "the refusal still points at PRESET_ENDPOINT_URL"                        "$( grep -c 'PRESET_ENDPOINT_URL' "$rigTmp/leg.err" )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PRESET NAMED SERVICE ENDPOINT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PRESET_NAMED_SERVICE_ENDPOINT: OK (%d assertions, offline)\n' "$rigPassCount"
