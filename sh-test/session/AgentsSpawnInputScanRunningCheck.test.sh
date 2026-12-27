#!/usr/bin/env bash
## Behavioural check on the running-step marker of a start, through the real spawn proxy: a routine that carries an
## input scan shows `launch.running` beside its `launch.steps` while the scan is blocked, and removes it after the step.
## Held:
##   1. WHILE THE SCAN BLOCKS, the marker sits beside launch.steps and names the step `input-scan` and its start epoch.
##   2. THE LAUNCH RECORD IS UNCHANGED. While the marker exists, launch.steps still ends at `sandbox` and has no scan line;
##      after the step it has the same ordered `<step>=<n>s` lines and the start milestone has the same shape.
##   3. THE MARKER IS GONE AFTER THE STEP.
## Red recipe: without a running-step marker, the blocked scan has none to read.
## Guards: sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxyRun.exec.include sh-lib/spawn/AgentsTools.SpawnStartSteps.decl.include
## Offline: the same rig as AgentsSpawnStartStepsCheck; a date stand-in blocks the scan until this check releases it.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
## A spawn of this rig that is not waited for starts the control thread of its session, a detached process that
## outlives this check: the rig ends it, before its tree is removed.
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnInputScanRunningCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigSpawnPid=""
rigCleanup(){
	: > "$rigTmp/scan.release" 2> /dev/null || :
	[ -z "$rigSpawnPid" ] || rigProcSignalWithChildren TERM "$rigSpawnPid" || :
	[ -z "$rigSpawnPid" ] || wait "$rigSpawnPid" 2> /dev/null || :
	rigControlThreadsEnd "$rigTmp" 2> /dev/null || :
	chmod -R u+rwX -- "$rigTmp" 2> /dev/null || :
	rm -rf -- "$rigTmp"
}
trap rigCleanup EXIT
trap 'exit 1' INT TERM

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigSkills="$rigTmp/skills" ; rigData="$rigTmp/data"
rigAgents="$rigWs/.local/agents" ; rigFn="$rigTool"
mkdir -p "$rigTmp/bin" "$rigWs/.local/.agents" "$rigWs/source/rigrepo/rigpkg" "$rigHome" "$rigSkills/rig-member"
rigBoardStates "$rigData" running
printf 'SLACK_BOT_TOKEN=rig-not-a-token\nSPAWN_TIER_NORMAL=rig-cli\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
printf '# rigpkg\n' > "$rigWs/source/rigrepo/rigpkg/MAGIC.md"
printf '# workspace\n' > "$rigWs/MAGIC.md"
printf '# rig armed\n' > "$rigSkills/rig-member/rig-member.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member/rig-member.basic.md"
## THE RIG'S OWN PROCESS LIST: the ps first on PATH answers the whole-host listing from the rig's file, which holds
## no line at all, so no run of this rig is ever "running", and hands every other call to the real ps.
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
cat > "$rigTmp/bin/ps" <<'RIGPS'
#!/bin/sh
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "${0%/*}/../ps.list" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "${0%/*}/../ps.list" 2> /dev/null ;;
		esac
		exit 0
	;;
esac
exec "${0%/*}/ps.real" "$@"
RIGPS
printf '#!/bin/sh\ncat "${0%%/*}/../uptime.line" 2> /dev/null\n' > "$rigTmp/bin/uptime"
printf ' 2:54  up 4 days,  6:19, 12 users, load averages: 1.25 1.00 1.00\n' > "$rigTmp/uptime.line"
## THE BLOCKING SCAN: its own first `date` call waits for scan.release, so the check reads the marker while the step runs.
rigRealTool date "$rigTmp/bin/date.real" || rigRefuse "no date on PATH to hand the other calls to"
cat > "$rigTmp/bin/date" <<'RIGDATE'
#!/bin/sh
if [ "${1:-}" = '+%Y-%m-%d %H:%M %z' ] && [ -n "${RIG_TMP:-}" ] \
	&& LC_ALL=C grep -q -E '^sandbox=[0-9]+s$' "$RIG_TMP"/ws/.local/agents/sessions/*/launch.steps 2> /dev/null ; then
	: > "$RIG_TMP/scan.blocked"
	while [ ! -e "$RIG_TMP/scan.release" ] ; do sleep 0.1 ; done
fi
exec "${0%/*}/date.real" "$@"
RIGDATE
chmod +x "$rigTmp/bin/ps" "$rigTmp/bin/uptime" "$rigTmp/bin/date"

## The routine of this rig carries an input scan, the work-duty one, as the real work-duty routine does.
mkdir -p "$rigSkills/magic-team"
printf -- '---\ntype: routine\nexecutors: rig-member\nmaintainers: rig\nrequires-session-kind: standalone\ninput-scan-def: work-duty --session-id {{session-id}}\n---\n# rig routine with a scan\n' > "$rigSkills/magic-team/magic-team.rig.routine.md"
printf 'SLACK_BOT_TOKEN=rig-not-a-token\nSPAWN_TIER_NORMAL=rig-cli\nWAIT_COLLECT_SECONDS=3\n' > "$rigWs/.local/.agents/magic-team.agent.env"
mkdir -p "$rigWs/.local/agents/members/rig-member"
rigInboxReady "$rigData" rig-member

## THE STAND-IN CONSOLE: it marks the launch and ends.
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCLI'
#!/bin/sh
## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)
cat > /dev/null
[ -z "$MDAT_SPAWN_LAUNCH_MARKER" ] || printf '%s\n' "rig-cli" > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '%s\n' "$MDAT_SPAWN_SESSION_ID" > "$RIG_TMP/run-id"
mkdir -p "$MDAT_SPAWN_SANDBOX_ROOT/output" && echo deliverable > "$MDAT_SPAWN_SANDBOX_ROOT/output/result.txt"
RIGCLI
chmod +x "$rigWs/DistroAgentsConsole.sh"

echo "-- 1. while the scan blocks, the running-step marker names input-scan and its start epoch --"
rigBeforeSpawn="$( date +%s )"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
	bash -c '
		case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
		cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy rig-member --routine magic-team.rig.routine.md --dispatch-doc:create --wait
	' > "$rigTmp/spawn.out" 2> "$rigTmp/spawn.err" &
rigSpawnPid=$!
rigProcNote "$rigSpawnPid"
rigTurns=0
while [ ! -e "$rigTmp/scan.blocked" ] && [ "$rigTurns" -lt 300 ] && kill -0 "$rigSpawnPid" 2> /dev/null ; do
	sleep 0.2 ; rigTurns=$(( rigTurns + 1 ))
done
rigBlockedAt="$( date +%s )"
rigAssert "the scan reached its blocking point" "$( [ -e "$rigTmp/scan.blocked" ] && echo blocked || echo not-blocked )" "blocked"
rigLaunchFile="$( find "$rigWs/.local/agents/sessions" -mindepth 2 -maxdepth 2 -name launch.steps -type f -print 2> /dev/null | sed -n 1p )"
rigSessionDir="${rigLaunchFile%/launch.steps}"
rigMarkerFile="$rigSessionDir/launch.running"
rigMarkerText="$( cat "$rigMarkerFile" 2> /dev/null )"
rigAssert "the marker is beside launch.steps and names input-scan" "$( printf '%s\n' "$rigMarkerText" | LC_ALL=C grep -c -E '^input-scan [0-9]+$' || : )" "1"
rigMarkerEpoch="${rigMarkerText#input-scan }"
case "$rigMarkerEpoch" in ''|*[!0-9]*) rigMarkerEpoch=0 ;; esac
rigAssert "its epoch is the epoch this step began, between this check's launch and its block" "$( [ "$rigMarkerEpoch" -ge "$rigBeforeSpawn" ] && [ "$rigMarkerEpoch" -le "$rigBlockedAt" ] && echo within || echo outside )" "within"
rigAssert "the blocking scan is still alive with its marker present" "$( [ -n "$( rigProcStill "$rigSpawnPid" )" ] && echo alive || echo gone ):$( [ -f "$rigMarkerFile" ] && echo present || echo absent )" "alive:present"

echo "-- 2. the normal launch record pauses at sandbox while the marker stands --"
rigBlockedSteps="$( LC_ALL=C sed -E 's/=[0-9]+s$//' "$rigSessionDir/launch.steps" 2> /dev/null | LC_ALL=C tr '\n' ' ' )"
rigAssert "launch.steps still ends at sandbox, before its input-scan line" "$rigBlockedSteps" "prepare scan-wait routine-lock incoming-sync records session-thread start-post sandbox "

echo "-- 3. after the step the marker is gone and the start record is the same --"
: > "$rigTmp/scan.release"
rigSpawnRc=0
wait "$rigSpawnPid" || rigSpawnRc=$?
rigSpawnPid=""
rigAssert "the start completes after the scan is released" "$rigSpawnRc" "0"
rigRunId="$( cat "$rigTmp/run-id" 2> /dev/null )"
rigAssert "the stand-in console ran" "$( [ -n "$rigRunId" ] && [ "$rigRunId" = "${rigSessionDir##*/}" ] && echo yes || echo no )" "yes"
rigAssert "the running-step marker is gone after the step" "$( [ -e "$rigMarkerFile" ] && echo present || echo absent )" "absent"
rigFinalSteps="$( LC_ALL=C sed -E 's/=[0-9]+s$//' "$rigSessionDir/launch.steps" 2> /dev/null | LC_ALL=C tr '\n' ' ' )"
rigAssert "launch.steps keeps one line a step, in the order the start ran them" "$rigFinalSteps" "prepare scan-wait routine-lock incoming-sync records session-thread start-post sandbox input-scan brief-launch "
rigStepsRe='^start steps: prepare=[0-9]+s scan-wait=[0-9]+s routine-lock=[0-9]+s incoming-sync=[0-9]+s records=[0-9]+s session-thread=[0-9]+s start-post=[0-9]+s sandbox=[0-9]+s input-scan\[[^]]*\]=[0-9]+s brief-launch=[0-9]+s total=[0-9]+s$'
rigLine="$( LC_ALL=C sed -n 1p "$rigSessionDir/milestones" 2> /dev/null )"
rigAssert "the start milestone has the same steps, scan sections and total" "$( printf '%s' "$rigLine" | LC_ALL=C sed 's/^[0-9T:Z-]* //' | LC_ALL=C grep -c -E "$rigStepsRe" || : )" "1"
rigAssert "launch.steps carries no running-step line" "$( LC_ALL=C grep -c -E '^(input-scan [0-9]+|launch\.running)$' "$rigSessionDir/launch.steps" 2> /dev/null || : )" "0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ AGENT SPAWN INPUT SCAN RUNNING CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
echo "AGENT SPAWN INPUT SCAN RUNNING: OK ($rigPasses assertions, offline)"
