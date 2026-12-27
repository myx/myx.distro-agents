#!/usr/bin/env bash
## Behavioural check on a routine's `preset:` field at the start of a session (spec 3.5): the spawn proxy settles the session's preset from a
## routine's `preset:` value, a part of one preset's name on the rig. The real proxy runs over a rig of its own: a fake console that runs no model,
## a fake curl that opens no socket, three presets (rig-cli, rig-alpha, rig-beta) and routines that carry the field or none.
## HELD, each beside a control:
##   1. A FIELD THAT MATCHES ONE PRESET starts the session on it: the record of the session names it.
##   2. A PRESET THE START NAMES WINS over the routine's field.
##   3. A FIELD THAT MATCHES NO PRESET, and one that matches several, REFUSE the start with one line naming the routine, the value and the names matched; no session record is made.
##   4. A ROUTINE WITH NO FIELD starts on the tooling's own choice (the tier's preset), as before.
## Red before the change: the field was read by nothing, so rows 1, 3 and 4's refusals found the session on the tier's preset or started.
## Offline: a fake console runs no model, a fake curl opens no socket, and nothing outside this rig's tree is written.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
presetRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || presetRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || presetRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || presetRefuse "the rig's temp fixture is missing from the package"
presetTmp="$( rigTempDir AgentsRoutinePresetCheck )" || exit 1
presetTmp="$( cd "$presetTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$presetTmp" 2> /dev/null ; rigControlThreadsEnd "$presetTmp" ; presetLeftEnd ; rm -rf -- "$presetTmp"' EXIT
presetWs="$presetTmp/ws" presetData="$presetTmp/data" presetSkills="$presetTmp/skills"
[ "$presetWs" != "${MMDAPP%/}" ] || presetRefuse "the rig workspace is the real one"
mkdir -p "$presetWs/.local/.agents" "$presetTmp/bin" "$presetSkills/keeper-rig" "$presetWs/WORK"
cp "$rigTest/check-fixtures/spawn-tracking-place.curl.stub.sh" "$presetTmp/bin/curl" || presetRefuse "the fake curl fixture is missing from the package"
chmod +x "$presetTmp/bin/curl"
PATH="$presetTmp/bin:$PATH"
[ "$( command -v curl )" = "$presetTmp/bin/curl" ] || presetRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIGTEAM1\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK1\nSLACK_CHANNEL_EVENT_ALERT=CRIGALERT\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=rig-cli\n' > "$presetWs/.local/.agents/magic-team.agent.env"
rigRigHostSet "$presetWs" || presetRefuse "the rig host could not be set"
for presetName in rig-cli rig-alpha rig-beta ; do
	printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$presetWs/.local/.agents/preset-$presetName.agent.env"
done
printf -- '---\nname: keeper-rig\ndescription: rig member\n---\n' > "$presetSkills/keeper-rig/SKILL.md"
printf '# rig armed\n' > "$presetSkills/keeper-rig/keeper-rig.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$presetSkills/keeper-rig/keeper-rig.basic.md"
## A routine of the rig: one that carries the field with the value given, or none.
presetRoutine(){ ## selector word, the preset line (may be empty)
	printf -- '---\ntype: routine\nexecutors: keeper-rig\nmaintainers: rig\ninvitees: none\nrequires-session-kind: standalone\nruns-at: none\n%s---\n# keeper-rig.%s.routine\n\n# Opening steps\n\nNone.\n\n# Steps\n\n1. **work**: work.\n\n# Closure steps\n\nNone.\n\n# Routine'"'"'s local procedures\n\nNone.\n' "${2:+$2$'\n'}" "$1" > "$presetSkills/keeper-rig/keeper-rig.$1.routine.md"
}
presetRoutine rig-pone "preset: alpha"
presetRoutine rig-pnone "preset: zzz"
presetRoutine rig-pmany "preset: rig"
presetRoutine rig-pplain ""
cat > "$presetWs/DistroAgentsConsole.sh" <<'PRESETCONSOLE'
#!/usr/bin/env bash
## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the brief; it runs no model.
cat > "$RIG_SCENARIO/brief"
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '   📦 PostHandback rig-outcome\n'
PRESETCONSOLE
chmod +x "$presetWs/DistroAgentsConsole.sh"
presetPasses=0 presetFails=0
presetAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; presetPasses=$(( presetPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; presetFails=$(( presetFails + 1 )) ; fi
}
presetRunning(){ ps -A -ww -o pid=,args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && $2 !~ /awk$/ && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ && /--context rig-routine-preset/ { print $1 ; }' ; }
presetSettle(){
	local settleLeft=450
	while [ "$settleLeft" -gt 0 ] && [ -n "$( presetRunning )" ] ; do sleep 0.2 ; settleLeft=$(( settleLeft - 1 )) ; done
}
presetLeftEnd(){
	local leftPids
	leftPids="$( presetRunning )" || leftPids=""
	[ -z "$leftPids" ] || rigProcSignalWithChildren KILL $leftPids
	return 0
}
## One start of the routine through the real proxy; its output, its status, and the preset the newest session record names.
presetStart(){ ## the proxy arguments after the member
	local spawnCount
	rm -f "$presetTmp/brief"
	spawnCount="$( ls "$presetWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | awk 'END { print NR + 0 ; }' )"
	presetRc=0
	( cd "$presetWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$presetTmp" PATH="$PATH" MMDAPP="$presetWs" MDAT_DATA_ROOT="$presetData" \
		MDAT_SKILLSET_ROOT="$presetSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$presetTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$0" --intern-op-agent-spawn-proxy keeper-rig "$@" --dispatch-doc:none --wait --context rig-routine-preset
		' "$rigTool" "$@" <<< "RIG-TASK-TEXT" > "$presetTmp/spawn.out" 2>&1 ) || presetRc=$?
	presetSettle
	presetMade="$(( $( ls "$presetWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | awk 'END { print NR + 0 ; }' ) - spawnCount ))"
	presetSaid="$( LC_ALL=C grep -h -m1 '^preset: ' $( ls -t "$presetWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | sed -n 1p ) 2> /dev/null )" || presetSaid=""
	presetSaid="${presetSaid#preset: }"
}
echo "-- 0. control: a routine with no field starts on the tier's preset, as before --"
presetStart --routine rig-pplain
presetAssert "CONTROL: it started, and the session is on the preset of the tier" "$presetRc:$presetMade:$presetSaid" "0:1:rig-cli"

echo "-- 1. a field that matches one preset starts the session on it --"
presetStart --routine rig-pone
presetAssert "preset: alpha is the one preset rig-alpha" "$presetRc:$presetMade:$presetSaid" "0:1:rig-alpha"

echo "-- 2. a preset the start names wins --"
presetStart --routine rig-pone --spawn-cli-service rig-beta
presetAssert "the start names rig-beta: the session is on it, whatever the routine says" "$presetRc:$presetMade:$presetSaid" "0:1:rig-beta"

echo "-- 3. none or several matches refuse the start --"
presetStart --routine rig-pnone
presetAssert "preset: zzz matches no preset: refused, no session made" "$( [ "$presetRc" != 0 ] && echo refused ):$presetMade" "refused:0"
presetAssert "and one line names the routine, the value and says no preset matched" "$( LC_ALL=C grep -c -F -e 'keeper-rig.rig-pnone.routine.md' -e 'preset: zzz' "$presetTmp/spawn.out" ):$( LC_ALL=C grep -c 'names no preset of this rig' "$presetTmp/spawn.out" )" "1:1"
presetStart --routine rig-pmany
presetAssert "preset: rig matches three presets: refused, no session made" "$( [ "$presetRc" != 0 ] && echo refused ):$presetMade" "refused:0"
presetAssert "and the line names the three names matched" "$( LC_ALL=C grep -c -F 'rig-alpha' "$presetTmp/spawn.out" ):$( LC_ALL=C grep -c -F 'rig-beta' "$presetTmp/spawn.out" ):$( LC_ALL=C grep -c -F 'rig-cli' "$presetTmp/spawn.out" )" "1:1:1"

if [ "$presetFails" -ne 0 ] ; then
	echo "⛔ ROUTINE PRESET CHECK FAILED: $presetFails of $(( presetPasses + presetFails )) assertion(s)" >&2 ; exit 1
fi
printf 'ROUTINE_PRESET: OK (%d assertions, offline, rig tree only)\n' "$presetPasses"
