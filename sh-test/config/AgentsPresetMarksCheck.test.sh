#!/usr/bin/env bash
## Behavioural check on the marks a preset carries and the choice made by them (team-design item 16, AgentsTools.Preset.include):
## where a plain agent names no preset, the presets whose PRESET_ROUTES holds plain-agent, whose PRESET_MODEL_TIER is the task's
## tier or higher and whose context holds the dispatch are taken, the lowest tier first, then the lowest PRESET_ORDER. Held:
##   1. two plain-agent presets, tiers low and high: a low task takes the low one, a high task the high one
##   2. two presets of the same marks: the lower PRESET_ORDER is taken
##   3. no preset that fits: refused, rc 1, the tier and the size named
##   4. a preset not marked plain-agent is never taken, and a context too small for the dispatch is passed over
##   5. the listing prints each preset with its marks and its context size, and no credential
## Offline: a rig workspace built here, its settings written by the one writer, --agents-config-option.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigDispatcher="$rigPackage/sh-scripts/AgentDispatcherTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] && [ -f "$rigDispatcher" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPresetMarksCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigTmp/home" "$rigTmp/skills" "$rigTmp/bin"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" ; chmod +x "$rigTmp/bin/curl"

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
rigSet(){ ## preset, key, value
	rigEnv bash "$rigTool" --agents-config-option "preset-$1" --upsert "$2" "$3" > /dev/null 2>&1 || rigRefuse "the preset $1 did not take $2=$3"
}
rigPreset(){ ## name, tier, routes, order (- for none), context
	rigSet "$1" PRESET_CLI_SERVICE claude
	rigSet "$1" PRESET_MODEL_TIER "$2"
	rigSet "$1" PRESET_ROUTES "$3"
	[ "$4" = - ] || rigSet "$1" PRESET_ORDER "$4"
	rigSet "$1" PRESET_CONTEXT_MAX_SIZE "$5"
}
rigChosen(){ ## tier, size -- the preset chosen and its rc, as `<name>:<rc>`
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.Preset.include" || exit 9 ; choice="$( AgentsToolsPresetPlainAgentChosen "$1" "$2" 2> "$3" )" ; rc=$? ; printf "%s:%s" "$choice" "$rc"' rig "$1" "$2" "$rigTmp/chosen.err"
}

echo "-- 1. a plain agent of a tier takes the preset of that tier --"
rigPreset plain-low low plain-agent - 100000
rigPreset plain-high high plain-agent - 100000
rigAssert "control: the two presets stand in the rig's settings" "$( rigEnv bash "$rigDispatcher" --list-presets 2> /dev/null | LC_ALL=C awk -F '\t' '$1 == "plain-low" || $1 == "plain-high" { n++ } END { print n + 0 }' )" "2"
rigAssert "a low task takes the low preset" "$( rigChosen low 1000 )" "plain-low:0"
rigAssert "a high task takes the high preset" "$( rigChosen high 1000 )" "plain-high:0"
rigAssert "a normal task takes the lowest tier above it" "$( rigChosen normal 1000 )" "plain-high:0"

echo "-- 2. of two presets with the same marks, the lower PRESET_ORDER is taken --"
rigPreset plain-low-b low plain-agent 1 100000
rigSet plain-low PRESET_ORDER 2
rigAssert "the order 1 preset is taken over the order 2 one" "$( rigChosen low 1000 )" "plain-low-b:0"

echo "-- 3. no preset that fits is refused, with the tier and the size named --"
rigAssert "a task larger than every context is refused" "$( rigChosen low 5000000 )" ":1"
rigAssert "the refusal names the tier and the size" "$( LC_ALL=C grep -c -F -e 'tier low' "$rigTmp/chosen.err" ):$( LC_ALL=C grep -c -F -e '5000000 tokens' "$rigTmp/chosen.err" )" "1:1"

echo "-- 4. only presets marked plain-agent are taken, and only where the dispatch fits --"
rigPreset session-only low session 0 100000
rigAssert "a preset that serves sessions alone is never taken, even at order 0" "$( rigChosen low 1000 )" "plain-low-b:0"
rigPreset plain-small low plain-agent 0 500
rigAssert "a preset whose context cannot hold the dispatch is passed over" "$( rigChosen low 1000 )" "plain-low-b:0"
rigAssert "control: the same preset is taken when the dispatch fits it" "$( rigChosen low 100 )" "plain-small:0"

echo "-- 5. the listing shows the marks and no credential --"
rigSet plain-low ANTHROPIC_API_KEY rig-secret-value-123456
rigEnv bash "$rigDispatcher" --list-presets > "$rigTmp/list.out" 2> /dev/null
rigAssert "the header names the columns" "$( LC_ALL=C sed -n 1p "$rigTmp/list.out" )" "$( printf 'name\tcli-service\tmodel\tmodel-tier\troutes\torder\tcontext' )"
rigAssert "a preset's row carries its tier, its routes, its order and its context" "$( LC_ALL=C awk -F '\t' '$1 == "plain-low-b" { print $4 "|" $5 "|" $6 "|" $7 }' "$rigTmp/list.out" )" "low|plain-agent|1|100000"
rigAssert "no credential is printed" "$( LC_ALL=C grep -c -F -e 'rig-secret-value' "$rigTmp/list.out" || : )" "0"
rigAssert "control: the credential was written, so its absence is the listing's" "$( rigEnv bash "$rigTool" --agents-config-option preset-plain-low --select ANTHROPIC_API_KEY 2> /dev/null | LC_ALL=C grep -c -F -e 'rig-secret-value' || : )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PRESET MARKS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PRESET_MARKS: OK (%d assertions, offline, rig workspace only)\n' "$rigPassCount"
