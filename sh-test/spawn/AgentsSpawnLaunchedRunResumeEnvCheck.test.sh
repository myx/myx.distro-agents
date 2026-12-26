#!/usr/bin/env bash
## Behavioural check on the environment a spawn's console launch hands its run (AgentsToolsSpawnConsoleLaunch,
## sh-lib/spawn/AgentsTools.SpawnConsoleLaunch.decl.include): a run that a resumed run starts inherits no resume setting.
## Held, against the real launch function and a stand-in console in a rig workspace:
##   1. A LAUNCH FROM AN ENVIRONMENT HOLDING BOTH RESUME NAMES: the console sees neither of them.
##   2. THE CONTROL, ONE LAUNCH: the caller's own words and arguments reach it, and MMDAPP is this workspace's.
##   3. THE RESUME CALLER: with both names passed as NAME=value words, the console sees those values, so the
##      unset names never defeat a resume the proxy starts on purpose.
## A launch that passes the parent's environment through hands the child a resume it cannot load, and it exits 7.
## Offline: the rig's own temp folder and a stand-in console only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigLaunch="$rigPackage/sh-lib/spawn/AgentsTools.SpawnConsoleLaunch.decl.include"
[ -f "$rigLaunch" ] || { echo "⛔ ERROR: no $rigLaunch" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnLaunchedRunResumeEnvCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigNote="$rigTmp/console.note"
rigResumeCtx="$rigTmp/kept.jsonl"
rigResumeMark="$rigTmp/kept.mark"
mkdir -p "$rigWs" || exit 1
## The stand-in console: it writes down what of the environment and the arguments reached it.
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCONSOLE'
#!/usr/bin/env bash
{
	printf 'context=%s\n' "${MDAT_HARNESS_RESUME_CONTEXT-unset}"
	printf 'marker=%s\n' "${MDAT_HARNESS_RESUME_MARKER-unset}"
	printf 'bare=%s\n' "${MDAT_SPAWN_BARE-unset}"
	printf 'mmdapp=%s\n' "${MMDAPP-unset}"
	printf 'args=%s\n' "$*"
} > "$RIG_NOTE"
RIGCONSOLE
chmod +x "$rigWs/DistroAgentsConsole.sh"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n        launch error: %s\n' "$1" "$2" "$3" "$( tr '\n' '|' < "$rigTmp/launch.err" 2> /dev/null | cut -c1-400 )" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
	return 0
}
rigLaunchRun(){ ## env word... -- console argument... -- the real launch from a parent holding both resume names
	rm -f "$rigNote"
	rigRc=0
	( cd "$rigWs" && env -i HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" RIG_NOTE="$rigNote" \
		MDAT_HARNESS_RESUME_CONTEXT="$rigTmp/parent.jsonl" MDAT_HARNESS_RESUME_MARKER="$rigTmp/parent.mark" \
		bash -c '. "$1" || exit 9 ; shift ; AgentsToolsSpawnConsoleLaunch "$@"' rig-launch "$rigLaunch" "$@" ) \
		> /dev/null 2> "$rigTmp/launch.err" < /dev/null || rigRc=$?
}
rigField(){ sed -n "s/^$1=//p" "$rigNote" 2> /dev/null | sed -n 1p ; }

echo "-- 1. a child run launched while the parent holds both resume names sees neither --"
rigLaunchRun -- --cli-configured
rigAssert "the launch ends 0" "$rigRc" 0
rigAssert "the console saw no resume context" "$( rigField context )" "unset"
rigAssert "the console saw no resume marker" "$( rigField marker )" "unset"

echo "-- 2. the control: the same launch carries the caller's own words and arguments --"
rigLaunchRun MDAT_SPAWN_BARE=true -- --cli-configured
rigAssert "the caller's own word reached the console" "$( rigField bare )" "true"
rigAssert "the console got its arguments and --non-interactive" "[$( rigField args )]" "[--cli-configured --non-interactive]"
rigAssert "MMDAPP is the workspace of the launch" "$( rigField mmdapp )" "$rigWs"

echo "-- 3. a resume the caller starts on purpose gets both names as its own words --"
rigLaunchRun MDAT_HARNESS_RESUME_CONTEXT="$rigResumeCtx" MDAT_HARNESS_RESUME_MARKER="$rigResumeMark" -- --cli-configured
rigAssert "the console saw the resume context the caller named" "$( rigField context )" "$rigResumeCtx"
rigAssert "the console saw the resume marker the caller named" "$( rigField marker )" "$rigResumeMark"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN LAUNCHED RUN RESUME ENV CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'SPAWN_LAUNCHED_RUN_RESUME_ENV: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
