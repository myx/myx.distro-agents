#!/usr/bin/env bash
## Behavioural check that the spawn-setting gate accepts HARNESS_ENDPOINT_URL and the preset overlay answers the
## endpoint of the preset a spawn runs on. It holds the gate arm and the overlay's endpoint answer together.
## Population: the myx.distro-agents package the origin names. Commit 2140bfd7 fails this check, and HEAD passes it.
## Offline: one rig workspace under the runner's scratch folder; no model is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTools" ] || rigRefuse "the agents tools are not at the origin: $rigTools"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPresetEndpointGateCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigAgents="$rigWs/.local/.agents"
mkdir -p "$rigAgents" "$rigTmp/home" "$rigTmp/skills"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_ENDPOINT_URL=https://rig-endpoint.invalid/v1\nPRESET_MODEL_OR_MACRO=rig-model\nOPENAI_API_KEY=rig-not-a-credential\n' > "$rigAgents/preset-rig-gpu.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-gpu\n' > "$rigAgents/magic-team.agent.env"
chmod 770 "$rigAgents" ; chmod 660 "$rigAgents"/*.agent.env

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigConfig(){ ## key -- the config option's answer for a spawn on the preset
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_PRESET=rig-gpu \
		"$BASH" "$rigTools" --agents-config-option magic-team --select "$1" 2> /dev/null )
}

echo "-- the gate answers the preset's endpoint --"
rigAssert "HARNESS_ENDPOINT_URL is answered from the preset" "$( rigConfig HARNESS_ENDPOINT_URL )" "https://rig-endpoint.invalid/v1"
rigAssert "control: the preset's model is answered too" "$( rigConfig HARNESS_MODEL_MAIN )" "rig-model"
rigAssert "control: an unknown key is not answered" "$( rigConfig HARNESS_NO_SUCH_KEY )" ""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PRESET ENDPOINT GATE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PRESET_ENDPOINT_GATE: OK (%d assertions, offline)\n' "$rigPassCount"
