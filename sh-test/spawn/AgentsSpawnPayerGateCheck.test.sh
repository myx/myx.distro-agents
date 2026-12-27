#!/usr/bin/env bash
## Behavioural check on the spawn proxy's payer gate: a start with no usable payer refuses before it makes a dispatch item,
## a session record, a session thread or an input scan, and a start with a valid tier still makes all three.
## Held, against the real proxy with a fake console and a fake curl:
##   1. no SPAWN_TIER_NORMAL: status 5, the console's own no-tier message, and no dispatch item, session record, thread or scan.
##   2. SPAWN_TIER_NORMAL naming no preset: the same refusal and nothing created.
##   3. a valid tier: the same start writes its dispatch item, session record, session thread and input scan.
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
rigTmp="$( rigTempDir AgentsSpawnPayerGateCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigSkills="$rigTmp/skills" ; rigData="$rigTmp/data" ; rigHome="$rigTmp/home"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/keeper-rig" "$rigSkills/magic-coordinator" "$rigSkills/magic-team" "$rigData/board" "$rigHome"
cp "$rigTest/check-fixtures/spawn-tracking-place.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in keeper-rig magic-coordinator ; do
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
	printf '# rig armed\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
done
printf -- '---\ntype: routine\nexecutors: keeper-rig\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\ninput-scan-def: routine-coworking-session\n---\n# magic-team.rigpayer.routine\n\n# Opening steps\n\nNone.\n\n# Steps\n\n1. **work**: work.\n\n# Closure steps\n\nNone.\n\n# Routine'"'"'s local procedures\n\nNone.\n' > "$rigSkills/magic-team/magic-team.rigpayer.routine.md"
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
rigNoTier(){ ## the console template's own no-tier message, with this rig's workspace values
	local rigRaw
	rigRaw="$( LC_ALL=C awk '/no tier is set in this workspace \(SPAWN_TIER_NORMAL\)/ && /^[[:space:]]*echo "/ {
		sub( /^[[:space:]]*echo "/, "" ) ; sub( /" >&2[[:space:]]*$/, "" ) ; print ; exit
	}' "$rigPackage/sh-lib/manager/AgentsConsoleShellScript.template.sh" )"
	rigRaw="${rigRaw//'${MMDAPP}'/$rigWs}"
	rigRaw="${rigRaw//'${MDAT_SPAWN_SETTINGS_WORKSPACE:-this workspace}'/this workspace}"
	printf '%s' "$rigRaw"
}
rigCountFiles(){ find "$1" -type f 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' ; }
rigSpawn(){ ## tier line (may be empty; writes the team's env file with it)
	rm -f "$rigTmp"/brief "$rigTmp/input-scan.seen" "$rigTmp/last-spawn" "$rigTmp/spawn.out"
	chmod -R u+w -- "$rigWs/.local/agents" 2> /dev/null
	rm -rf "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/sandboxes" "$rigData/board"
	mkdir -p "$rigData/board"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n%s' "$1" > "$rigWs/.local/.agents/magic-team.agent.env"
	rigSpawnRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$0" --intern-op-agent-spawn-proxy keeper-rig --routine rigpayer --session-new --dispatch-doc:create --wait --context rig-payer-gate
		' "$rigTool" <<< "RIG-TASK-TEXT" > "$rigTmp/spawn.out" 2>&1 ) || rigSpawnRc=$?
	rigSpawnSaid="$( LC_ALL=C grep -F -m1 '⛔ ERROR:' "$rigTmp/spawn.out" )" || rigSpawnSaid=""
	rigDispatchCount="$( rigCountFiles "$rigData/board" )"
	rigRecordCount="$( find "$rigWs/.local/agents/spawned" -type f -name '*.spawn.md' 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' )"
	rigThreadCount="$( find "$rigWs/.local/agents/sessions" -type f -name session.thread 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' )"
	rigScanCount=0 ; [ ! -f "$rigTmp/input-scan.seen" ] || rigScanCount=1
}

echo "-- 1. no tier: the start is refused before a dispatch item, record, thread or scan --"
rigSpawn ""
rigAssert "the no-tier start exits 5, as the console does" "$rigSpawnRc" "5"
rigAssert "its error is the console's no-tier message, line for line" "$rigSpawnSaid" "$( rigNoTier )"
rigAssert "no dispatch item, session record, thread or scan is made" "$rigDispatchCount:$rigRecordCount:$rigThreadCount:$rigScanCount" "0:0:0:0"

echo "-- 2. a tier naming no preset reports its preset error and creates nothing --"
rigSpawn "SPAWN_TIER_NORMAL=rig-gone"$'\n'
rigAssert "the unusable-tier start exits 5" "$rigSpawnRc" "5"
rigAssert "its title is the general CLI-resolution refusal" "$( grep -c -F -- "the spawn's CLI service could not be resolved from its preset" "$rigTmp/spawn.out" )" 1
rigAssert "its detail names the missing preset" "$( grep -c -F -- 'names preset rig-gone' "$rigTmp/spawn.out" )" 1
rigAssert "it does not report no-tier text" "$( grep -c -F 'no tier is set' "$rigTmp/spawn.out" )" 0
rigAssert "no dispatch item, session record, thread or scan is made" "$rigDispatchCount:$rigRecordCount:$rigThreadCount:$rigScanCount" "0:0:0:0"

echo "-- 3. a valid tier still starts normally --"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
rigSpawn "SPAWN_TIER_NORMAL=rig-cli"$'\n'
rigAssert "the valid-tier start succeeds and its console is launched" "$rigSpawnRc:$( [ -f "$rigTmp/brief" ] && printf launched || printf none )" "0:launched"
rigAssert "it writes its dispatch item, session record, session thread and input scan" "$rigDispatchCount:$rigRecordCount:$rigThreadCount:$rigScanCount" "1:1:1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN PAYER GATE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'SPAWN_PAYER_GATE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
