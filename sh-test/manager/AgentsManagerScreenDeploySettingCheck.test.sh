#!/usr/bin/env bash
## Behavioural check on the act Change a setting of the deploy console: the box of one deploy project, the call with the value on its standard input, and what is refused before a call.
## The rows are the stand-in’s; the operation has a check of its own (AgentsManagerDeploySettingSetCheck). Offline.
set -u
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigFixtures/manager-screen.driver.py" ] || rigRefuse "the driver of the screen tests is missing"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenDeploySettingCheck )" || exit 1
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
rigCase(){ ## name -- a fresh rig with one project whose two settings take a value and a third does not, and one project with none
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	: > "$MANAGER_SCREEN_RIG/calls"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
	: > "$MANAGER_SCREEN_RIG/rows"
	printf 'deploy-target\t%s\trig.example:2222\t\n' lamp-hall lamp-yard > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
	printf '%s\n' 'deploy-project	lamp-hall' 'deploy-host	rig.example:2222' 'deploy-setting	LAMP_PORT	define	lamp-base' 'deploy-setting	LAMP_WORDS	insert	lamp-base' 'deploy-setting	LAMP_NAME	create	lamp-hall' \
		'deploy-setting-free	LAMP_PORT' 'deploy-setting-free	LAMP_NAME' 'deploy-setting-file	11-22' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read lamp-hall"
	printf '%s\n' 'deploy-project	lamp-yard' 'deploy-host	rig.example:2222' 'deploy-setting-file	33-44' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read lamp-yard"
	printf 'deploy-setting-set\tLAMP_NAME\t55-66\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-setting-set"
}
rigScript(){ ## the commands of the driver on standard input; rigOut holds what it printed
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize 140 50\n' "$rigFixtures/manager-screen.tools.stub.sh" ; cat ; } | "$rigPython" -I -B "$rigFixtures/manager-screen.driver.py" "$rigScreen" script --app deploy 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p ; }
rigHolds(){ ## words -- whether the screen shows them
	printf '%s\n' "$rigOut" | grep -q -F -- "$1" && echo shown || echo absent
}

echo "-- 1. a value --"
rigCase set
rigScript <<'RIGSCRIPT'
at @deploy-projects
wait list 30
select lamp-hall
wait view 30
turn
keys v
turn
get ASKED
box ASKED
keys DOWN TAB 9 0 9 0 ENTER
turn
wait action 30
turn
get SAID
wait view 30
show AFTER
RIGSCRIPT
rigAssert "the box lists the settings that take a value, and no other" "$( rigVal ASKED.dialogTitle ):$( printf '%s\n' "$rigOut" | grep '^ASKED|' | grep -c 'LAMP_PORT' ):$( printf '%s\n' "$rigOut" | grep '^ASKED|' | grep -c 'LAMP_NAME' ):$( printf '%s\n' "$rigOut" | grep '^ASKED|' | grep -c 'LAMP_WORDS' )" "Change a setting of lamp-hall:1:1:0"
rigAssert "the picked setting is asked once, for the file that was shown" "$( grep -- '--manager-deploy-setting-set' "$MANAGER_SCREEN_RIG/calls" )" "--manager-deploy-setting-set lamp-hall LAMP_NAME 11-22"
rigAssert "its value goes on the standard input, and stands in no argument" "$( cat "$MANAGER_SCREEN_RIG/stdin.--manager-deploy-setting-set" ):$( grep -c 9090 "$MANAGER_SCREEN_RIG/calls" )" "9090:0"
rigAssert "the answer names the setting and what comes next, and no value" "$( rigVal SAID.notice )" "LAMP_NAME is changed in the source of lamp-hall: ingest it, then deploy"
rigAssert "the project is read again" "$( grep -c -x -F -- '--manager-deploy-project-read lamp-hall' "$MANAGER_SCREEN_RIG/calls" )" 2
rigAssert "the driver reports no failure" "$( printf '%s\n' "$rigOut" | grep -c 'DRIVER-FAILED\|Traceback\|PluginError' )" 0

echo "-- 2. no value typed --"
rigCase empty
rigScript <<'RIGSCRIPT'
at @deploy-projects
wait list 30
select lamp-hall
wait view 30
turn
keys v
turn
keys DOWN TAB ENTER
turn
get LEFT
RIGSCRIPT
rigAssert "Enter closes the box, and nothing is asked" "$( rigVal LEFT.dialog ):$( grep -c -- '--manager-deploy-setting-set' "$MANAGER_SCREEN_RIG/calls" )" ":0"

echo "-- 3. a project with no such setting --"
rigCase none
rigScript <<'RIGSCRIPT'
at @deploy-projects
wait list 30
select lamp-yard
wait view 30
turn
keys v
turn
get ASKED
RIGSCRIPT
rigAssert "it says so, and opens no box" "$( rigVal ASKED.dialog ):$( rigVal ASKED.notice )" ":Change the value of a setting...: it has no setting that takes a value here"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN DEPLOY SETTING CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_DEPLOY_SETTING: OK (%d assertions, offline)\n' "$rigPassCount"
