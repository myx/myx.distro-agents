#!/usr/bin/env bash
## Behavioural check on `Build...` of the source and the deploy console: it stands where the projects are listed, says what each of its
## three ways does, starts the one that was picked, and starts nothing without a yes.
## The answers are the stand-in's; --manager-build-start itself is exercised by its own check. Offline: the screen driver and its stand-in dispatcher.
set -u
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigFixtures/manager-screen.driver.py" ] || rigRefuse "the driver of the screen tests is missing"
[ -f "$rigFixtures/manager-screen.tools.stub.sh" ] || rigRefuse "the stand-in for the dispatcher is missing"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenBuildStartCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigScript(){ ## the name of a fresh rig, the app, then the commands of the driver on standard input; rigOut holds what it printed
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	: > "$MANAGER_SCREEN_RIG/calls" ; : > "$MANAGER_SCREEN_RIG/rows"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
	printf 'project\trigrepo/aa-app\trigrepo/aa-app\n' > "$MANAGER_SCREEN_RIG/rows.--manager-project-list"
	printf 'deploy-target\trigrepo/aa-app\trig.example:22\t--ssh-host 1.2.3.4\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
	printf 'build-task\taction-7\n' > "$MANAGER_SCREEN_RIG/rows.--manager-build-start"
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize 120 40\n' "$rigFixtures/manager-screen.tools.stub.sh" ; cat ; } | "$rigPython" -I -B "$rigFixtures/manager-screen.driver.py" "$rigScreen" script --app "$2" 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ printf '%s\n' "$rigOut" | sed -n "s/^$1=//p" | sed -n 1p ; }
rigShown(){ printf '%s\n' "$rigOut" | grep "^$1[|]" ; } ## the tag of a frame
rigStarts(){ grep -e '--manager-build-start' "$MANAGER_SCREEN_RIG/calls" ; }

echo "-- 1. the source console, with no project selected --"
rigScript source-list source <<'RIGSCRIPT'
at @source-projects
wait list 30
keys b
turn
get ASKED
box ASKED
keys ENTER
turn
wait action 30
turn
get SAID
RIGSCRIPT
rigAssert "it asks what to do" "$( rigVal ASKED.dialogTitle )" "Build"
rigAssert "it says what each way does, and that a deploy sends what was built" "$( rigShown ASKED | grep -c 'Take in what changed' ):$( rigShown ASKED | grep -c 'Make the index of the source anew' ):$( rigShown ASKED | grep -c 'Build everything' ):$( rigShown ASKED | grep -c 'A deploy sends the source as it was last taken in' )" "1:1:1:1"
rigAssert "the first way is the narrow one, and it is started once" "$( rigStarts )" "--manager-build-start ingest"
rigAssert "the answer names the task and where it stands" "$( rigVal SAID.notice )" "it is asked: Tasks and Lines, line build, task action-7"

echo "-- 2. another way, on a project of the deploy console --"
rigScript deploy-row deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN b
turn
get ASKED
keys DOWN DOWN SPACE ENTER
turn
wait action 30
turn
RIGSCRIPT
rigAssert "the way that was picked is started" "$( rigVal ASKED.dialogTitle ):$( rigStarts )" "Build:--manager-build-start distro"

echo "-- 3. without a yes, and where the tooling refuses --"
rigScript leaves source <<'RIGSCRIPT'
at @source-projects
wait list 30
keys b
turn
keys ESC
turn
get LEFT
RIGSCRIPT
rigAssert "nothing is started" "$( rigVal LEFT.dialog ):$( rigStarts )" ":"
mkdir -p "$rigTmp/refused" && echo fail > "$rigTmp/refused/mode.--manager-build-start"
rigScript refused source <<'RIGSCRIPT'
at @source-projects
wait list 30
keys b
turn
keys ENTER
turn
wait action 30
turn
get SAID
RIGSCRIPT
rigAssert "a refusal is said, and not that it is asked" "$( rigStarts ):$( printf '%s\n' "$rigOut" | grep -c '^SAID.*it is asked' ):$( printf '%s\n' "$rigOut" | grep -c -E '^SAID\.(notice|dialogSays|dialogTitle)=.+' )" "--manager-build-start ingest:0:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN BUILD START CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_BUILD_START: OK (%d assertions, offline)\n' "$rigPassCount"
