#!/usr/bin/env bash
## Behavioural check that the console template exports a preset's PRESET_ENDPOINT_URL as HARNESS_ENDPOINT_URL for a
## harness leg, drops a parent's value, and calls the export once for a leg.
## Population: the myx.distro-agents package the origin names. Commit 2140bfd7 fails this check, and HEAD passes it.
## Offline: one rig workspace under the runner's scratch folder; no model is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTemplate="$rigPackage/sh-lib/manager/AgentsConsoleShellScript.template.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTemplate" ] || rigRefuse "the console template is not at the origin: $rigTemplate"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPresetEndpointExportCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigAgents="$rigWs/.local/.agents"
mkdir -p "$rigAgents" "$rigTmp/home" "$rigTmp/skills"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_ENDPOINT_URL=https://rig-endpoint.invalid/v1\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigAgents/preset-rig-endpoint.agent.env"
printf 'PRESET_EXTEND=rig-endpoint\n' > "$rigAgents/preset-rig-endpoint-ext.agent.env"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigAgents/preset-rig-noendpoint.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-endpoint\n' > "$rigAgents/magic-team.agent.env"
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
rigFunction="$( awk -v fnName=DagcHarnessEndpointExport -f "$rigPackage/sh-test/check-fixtures/AgentsFunctionLift.awk" "$rigTemplate" )"
rigExport(){ ## env assignments for the call -- `endpoint=<value|unset>` after the function ran
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigTmp/skills" "$@" \
		"$BASH" -c "$rigFunction
DagcHarnessEndpointExport
printf 'endpoint=%s' \"\${HARNESS_ENDPOINT_URL-unset}\"" 2> /dev/null )
}

echo "-- the console defines and calls the export --"
rigAssert "the console defines the endpoint export" "$( printf '%s' "$rigFunction" | grep -c -e '^DagcHarnessEndpointExport(){' )" 1
rigAssert "the console calls the export for a harness leg" "$( grep -c -e '^	DagcHarnessEndpointExport$' "$rigTemplate" )" 1
echo "-- the export's answers --"
rigAssert "the spawn's own preset: its endpoint is exported" "$( rigExport MDAT_SPAWN_PRESET=rig-endpoint )" "endpoint=https://rig-endpoint.invalid/v1"
rigAssert "one that extends it inherits the endpoint" "$( rigExport MDAT_SPAWN_PRESET=rig-endpoint-ext )" "endpoint=https://rig-endpoint.invalid/v1"
rigAssert "a preset that names none: none, and a parent's dropped" "$( rigExport MDAT_SPAWN_PRESET=rig-noendpoint HARNESS_ENDPOINT_URL=https://leak.invalid/v1 )" "endpoint=unset"
rigAssert "the team's tier setting is the preset where the spawn names none" "$( rigExport )" "endpoint=https://rig-endpoint.invalid/v1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PRESET ENDPOINT EXPORT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PRESET_ENDPOINT_EXPORT: OK (%d assertions, offline)\n' "$rigPassCount"
