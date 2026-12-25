#!/usr/bin/env bash
## Behavioural check on the Deploy Targets root of the deploy console: the screen of the deploy app carries
## the root, reads --manager-deploy-target-list for it, and shows one row a target from what that operation
## printed. The rows here are the stand-in's; the manager operation itself is exercised by its own check.
## Offline: the screen driver and its stand-in dispatcher.
set -u
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
rigDriver="$rigFixtures/manager-screen.driver.py"
rigTools="$rigFixtures/manager-screen.tools.stub.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigDriver" ] || rigRefuse "the driver of the screen tests is missing"
[ -f "$rigTools" ] || rigRefuse "the stand-in for the dispatcher is missing"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenDeployTargetsCheck )" || exit 1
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
rigCase(){ ## name -- a fresh rig, its stand-in rows for the deploy target list
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	: > "$MANAGER_SCREEN_RIG/calls"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
	: > "$MANAGER_SCREEN_RIG/rows"
	printf 'deploy-target\trigrepo/aa-app\trig.example:2222\t--ssh-name rig.example --ssh-host 1.2.3.4 --ssh-port 2222\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
	printf 'deploy-target\trigrepo/bb-app\tother.example:22\t--ssh-name other.example --ssh-host 2.3.4.5 --ssh-port 22\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
}
rigScript(){ ## the app, then the commands of the driver on standard input; rigOut holds what it printed
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize 120 40\n' "$rigTools" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script --app "$1" 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p ; }

echo "-- 1. the deploy app has the Deploy Targets root --"
rigCase root
rigScript deploy <<'RIGSCRIPT'
rowids ids
RIGSCRIPT
rigAssert "the deploy app lists Deploy Targets among its roots" "$( rigVal ids | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x targets )" 1
rigAssert "the deploy app lists Deploy Projects among its roots" "$( rigVal ids | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x projects )" 1
rigAssert "the driver reports no failure" "$( printf '%s\n' "$rigOut" | grep -c 'DRIVER-FAILED\|Traceback\|PluginError' )" 0

echo "-- 2. the root reads --manager-deploy-target-list and shows its targets --"
rigCase shows
rigScript deploy <<'RIGSCRIPT'
at @deploy-targets
wait list 30
rowids ids
show screen
RIGSCRIPT
rigAssert "one row a target the operation printed, the up row first" "$( rigVal ids )" ".. rigrepo/aa-app/rig.example:2222 rigrepo/bb-app/other.example:22"
rigAssert "the left pane names the columns and counts the targets" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'PROJECT' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F '2 targets.' )" "1:1"
rigAssert "the operations called include the deploy target list once" "$( grep -c -x -F -- '--manager-deploy-target-list' "$MANAGER_SCREEN_RIG/calls" )" 1

echo "-- 3. an empty list is said, not left blank --"
rigCase empty
printf '' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
rigScript deploy <<'RIGSCRIPT'
at @deploy-targets
wait list 30
show screen
RIGSCRIPT
rigAssert "the empty answer says that no deploy target is declared" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'No deploy target is declared in this workspace.' )" 1

echo "-- 4. Deploy Projects groups the targets by project --"
rigCase projects
printf 'deploy-target\trigrepo/aa-app\trig.example:2222\t--ssh-name rig.example\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'deploy-target\trigrepo/aa-app\taa2.example:23\t--ssh-name aa2.example\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'deploy-target\trigrepo/bb-app\tother.example:22\t--ssh-name other.example\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
rowids ids
show screen
keys DOWN
wait focus 30
show screen
RIGSCRIPT
rigAssert "one row a project that declares a target, in the operation's order" "$( rigVal ids )" ".. rigrepo/aa-app rigrepo/bb-app"
rigAssert "the table heads the project and its target count, and counts the projects" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'TARGETS' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F '2 deploy projects.' )" "1:1"
rigAssert "the selected project's focus names its target count" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'targets' )" 1

echo "-- 5. a selected target shows its ssh options in the left pane --"
rigCase focus
rigScript deploy <<'RIGSCRIPT'
at @deploy-targets
wait list 30
keys DOWN
wait focus 30
show screen
RIGSCRIPT
rigAssert "the selected target's focus names its project and ssh options" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'ssh options' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F '1.2.3.4' )" "1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN DEPLOY TARGETS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_DEPLOY_TARGETS: OK (%d assertions, offline)\n' "$rigPassCount"
