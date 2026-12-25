#!/usr/bin/env bash
## Behavioural check on the Source Projects root of the source console (S7, the human-owner's
## "Source Projects in the Source block"): the screen of the source app carries the root, reads
## --manager-project-list for it, and shows one row a project from what that operation printed.
## The rows here are the stand-in's; the manager operation itself is exercised by the operator's
## own console. Offline: the screen driver and its stand-in dispatcher.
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
rigTmp="$( rigTempDir AgentsManagerScreenSourceProjectsCheck )" || exit 1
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
rigCase(){ ## name -- a fresh rig, its stand-in rows for the project list
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	: > "$MANAGER_SCREEN_RIG/calls"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
	: > "$MANAGER_SCREEN_RIG/rows"
	printf 'project\tmyx.distro-source\tsource/myx.distro-source\nproject\tmyx.distro-agents\tsource/myx.distro-agents\n' > "$MANAGER_SCREEN_RIG/rows.--manager-project-list"
}
rigScript(){ ## the app, then the commands of the driver on standard input; rigOut holds what it printed
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize 120 40\n' "$rigTools" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script --app "$1" 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p ; }

echo "-- 1. the source app has the Source Projects root --"
rigCase root
rigScript source <<'RIGSCRIPT'
rowids ids
RIGSCRIPT
rigAssert "the source app lists Source Projects among its roots" "$( rigVal ids | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x projects )" 1
rigAssert "the driver reports no failure" "$( printf '%s\n' "$rigOut" | grep -c 'DRIVER-FAILED\|Traceback\|PluginError' )" 0

echo "-- 2. the root reads --manager-project-list and shows its projects --"
rigCase shows
rigScript source <<'RIGSCRIPT'
at @source-projects
wait list 30
rowids ids
show screen
keys a
turn
rowids alpha
keys a
turn
rowids back
RIGSCRIPT
rigAssert "one row a project the operation printed, the up row first" "$( rigVal ids )" ".. myx.distro-source myx.distro-agents"
rigAssert "the left pane names the columns and counts the projects" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'PROJECT' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F '2 projects.' )" "1:1"
rigAssert "the operations called include the project list once" "$( grep -c -x -F -- '--manager-project-list' "$MANAGER_SCREEN_RIG/calls" )" 1
rigAssert "the a key gives the alphabetical order, and again the operation's order" "$( rigVal alpha ) / $( rigVal back )" ".. myx.distro-agents myx.distro-source / .. myx.distro-source myx.distro-agents"

echo "-- 3. a selected project asks for its project.inf and shows it --"
rigCase view
printf 'Name: myx.distro-source\n\nRIG-PROJECT-INF\n' > "$MANAGER_SCREEN_RIG/rows.--manager-project-read myx.distro-source"
rigScript source <<'RIGSCRIPT'
at @source-projects
wait list 30
keys DOWN
wait view 30
show screen
RIGSCRIPT
rigAssert "the view read was called for the selected project once" "$( grep -c -x -F -- '--manager-project-read myx.distro-source' "$MANAGER_SCREEN_RIG/calls" )" 1
rigAssert "its project.inf is shown in the pane" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'RIG-PROJECT-INF' )" 1

echo "-- 4. an empty list is said, not left blank --"
rigCase empty
printf '' > "$MANAGER_SCREEN_RIG/rows.--manager-project-list"
rigScript source <<'RIGSCRIPT'
at @source-projects
wait list 30
show screen
RIGSCRIPT
rigAssert "the empty answer says that the source index names no project" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'The source index names no project.' )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN SOURCE PROJECTS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_SOURCE_PROJECTS: OK (%d assertions, offline)\n' "$rigPassCount"
