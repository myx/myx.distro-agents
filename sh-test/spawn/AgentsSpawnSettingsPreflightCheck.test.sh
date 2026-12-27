#!/usr/bin/env bash
## Behavioural check on the spawn proxy's derived-settings preflight: a chosen harness service whose derived endpoint or
## credential is missing refuses before it makes a dispatch item, a session record, a session thread or an input scan.
## Held, against the real proxy with a fake console, a fake curl and a paying workspace of its own:
##   1. a standard-v1 preset with a credential and no endpoint: nonzero, HARNESS_ENDPOINT_URL and PRESET_ENDPOINT_URL named,
##      the executing and paying workspace named, and no dispatch item, session record, thread or scan.
##   2. a standard-v1 preset with an endpoint and no credential: nonzero, both declared credential keys named, the two
##      workspaces named, and no dispatch item, session record, thread or scan.
##   3. a complete standard-v1 preset: the start succeeds and writes its dispatch item, session record, session thread and scan.
##   4. a service whose leg supplies its own endpoint and whose credential is present: the start still succeeds.
## Red before the change: rows 1 and 2 start, create the records and return 0.
## Offline: a fake console runs no model, a fake curl opens no socket, and every run is an env -i child of this rig's tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTest="$rigPackage/sh-test"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnSettingsPreflightCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigPayer="$rigTmp/payer" ; rigSkills="$rigTmp/skills" ; rigData="$rigTmp/data" ; rigHome="$rigTmp/home"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigPayer/.local/.agents" "$rigTmp/bin" "$rigSkills/keeper-rig" "$rigSkills/magic-coordinator" \
	"$rigSkills/magic-team" "$rigData/board" "$rigHome/.agents/magic-team"
cp "$rigTest/check-fixtures/spawn-tracking-place.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf '%s\n' "$rigPayer" > "$rigHome/.agents/magic-team/known-workspaces.registry"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in keeper-rig magic-coordinator ; do
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
	printf '# rig armed\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
done
printf -- '---\ntype: routine\nexecutors: keeper-rig\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\ninput-scan-def: routine-coworking-session\n---\n# magic-team.rigpreflight.routine\n\n# Opening steps\n\nNone.\n\n# Steps\n\n1. **work**: work.\n\n# Closure steps\n\nNone.\n\n# Routine'"'"'s local procedures\n\nNone.\n' > "$rigSkills/magic-team/magic-team.rigpreflight.routine.md"
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCONSOLE'
#!/usr/bin/env bash
## --cli-configured stand-in: records the brief and the scan, writes the launch marker and hands back; it runs no model.
cat > "$RIG_SCENARIO/brief"
cp "$MDAT_SPAWN_SANDBOX_ROOT/input/$MDAT_SPAWN_SESSION_ID/input-scan.md" "$RIG_SCENARIO/input-scan.seen" 2> /dev/null || :
printf '%s\n' "$MDAT_SPAWN_SESSION_ID" > "$RIG_SCENARIO/last-spawn"
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '   📦 PostHandback rig-outcome\n'
RIGCONSOLE
chmod +x "$rigWs/DistroAgentsConsole.sh"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCountFiles(){ find "$1" -type f 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' ; }
rigSpawn(){ ## the preset the paying workspace's tier names
	rm -f "$rigTmp"/brief "$rigTmp/input-scan.seen" "$rigTmp/last-spawn" "$rigTmp/spawn.out"
	chmod -R u+w -- "$rigWs/.local/agents" 2> /dev/null
	rm -rf "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/sandboxes" "$rigData/board"
	mkdir -p "$rigData/board"
	printf 'SPAWN_TIER_NORMAL=%s\n' "$1" > "$rigPayer/.local/.agents/magic-team.agent.env"
	rigSpawnRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$0" --intern-op-agent-spawn-proxy keeper-rig --routine rigpreflight --session-new --dispatch-doc:create --wait --context rig-settings-preflight --spawn-settings-workspace payer
		' "$rigTool" <<< "RIG-TASK-TEXT" > "$rigTmp/spawn.out" 2>&1 ) || rigSpawnRc=$?
	rigDispatchCount="$( rigCountFiles "$rigData/board" )"
	rigRecordCount="$( find "$rigWs/.local/agents/spawned" -type f -name '*.spawn.md' 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' )"
	rigThreadCount="$( find "$rigWs/.local/agents/sessions" -type f -name session.thread 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' )"
	rigScanCount=0 ; [ ! -f "$rigTmp/input-scan.seen" ] || rigScanCount=1
}
rigSaid(){ LC_ALL=C grep -c -F -- "$1" "$rigTmp/spawn.out" || : ; }

printf 'PRESET_CLI_SERVICE=standard-v1\nOPENAI_API_KEY=rig-credential-endpoint\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigPayer/.local/.agents/preset-rig-noendpoint.agent.env"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_ENDPOINT_URL=https://rig-preflight.invalid/v1\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigPayer/.local/.agents/preset-rig-nocred.agent.env"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_ENDPOINT_URL=https://rig-preflight.invalid/v1\nOPENAI_API_KEY=rig-credential-complete\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigPayer/.local/.agents/preset-rig-complete.agent.env"
printf 'PRESET_CLI_SERVICE=deepseek\nDEEPSEEK_API_KEY=rig-credential-deepseek\nPRESET_MODEL_OR_MACRO=rig-model\n' > "$rigPayer/.local/.agents/preset-rig-deepseek.agent.env"

echo "-- 1. standard-v1 without an endpoint: refused before anything is created --"
rigSpawn rig-noendpoint
rigAssert "the missing-endpoint start exits nonzero" "$rigSpawnRc" "1"
rigAssert "it names HARNESS_ENDPOINT_URL" "$( rigSaid HARNESS_ENDPOINT_URL )" 1
rigAssert "it names PRESET_ENDPOINT_URL, the setting to set" "$( rigSaid PRESET_ENDPOINT_URL )" 1
rigAssert "it names the executing workspace" "$( rigSaid "executing=$rigWs" )" 1
rigAssert "it names the paying workspace" "$( rigSaid "paying=$rigPayer" )" 1
rigAssert "no dispatch item, session record, thread or scan is made" "$rigDispatchCount:$rigRecordCount:$rigThreadCount:$rigScanCount" "0:0:0:0"

echo "-- 2. standard-v1 without a credential: refused before anything is created --"
rigSpawn rig-nocred
rigAssert "the missing-credential start exits nonzero" "$rigSpawnRc" "1"
rigAssert "it names ANTHROPIC_API_KEY" "$( rigSaid ANTHROPIC_API_KEY )" 1
rigAssert "it names OPENAI_API_KEY" "$( rigSaid OPENAI_API_KEY )" 1
rigAssert "it names the executing workspace" "$( rigSaid "executing=$rigWs" )" 1
rigAssert "it names the paying workspace" "$( rigSaid "paying=$rigPayer" )" 1
rigAssert "no dispatch item, session record, thread or scan is made" "$rigDispatchCount:$rigRecordCount:$rigThreadCount:$rigScanCount" "0:0:0:0"

echo "-- 3. a complete standard-v1 preset still starts normally --"
rigSpawn rig-complete
rigAssert "the complete start succeeds and its console is launched" "$rigSpawnRc:$( [ -f "$rigTmp/brief" ] && printf launched || printf none )" "0:launched"
rigAssert "it writes its dispatch item, session record, session thread and input scan" "$rigDispatchCount:$rigRecordCount:$rigThreadCount:$rigScanCount" "1:1:1:1"

echo "-- 4. a service whose leg names its own endpoint still starts without PRESET_ENDPOINT_URL --"
rigSpawn rig-deepseek
rigAssert "the deepseek preset starts with its credential and no preset endpoint" "$rigSpawnRc:$( [ -f "$rigTmp/brief" ] && printf launched || printf none )" "0:launched"
rigAssert "it writes its dispatch item, session record, session thread and input scan" "$rigDispatchCount:$rigRecordCount:$rigThreadCount:$rigScanCount" "1:1:1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN SETTINGS PREFLIGHT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'SPAWN_SETTINGS_PREFLIGHT: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
