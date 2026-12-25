#!/usr/bin/env bash
## Behavioural check on --manager-project-list, the source console's list of the source projects of this
## workspace: one line a project, `project <id> <folder below the workspace's source tree>`, in the order
## `ListDistroProjects --select-all` gives them. Run against a distro workspace built here, read offline.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigSourceTool="$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts/DistroSourceTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigSourceTool" ] || rigRefuse "the source tool is not at the origin this workspace resolves: $rigSourceTool"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsManagerProjectListCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home"
mkdir -p "$rigHome"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigDistroProject "$rigWs" rigrepo zz-base ""
rigDistroProject "$rigWs" rigrepo aa-app ""
rigDistroProject "$rigWs" rigrepo mm-none ""

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigRun(){ ## words... -- the source console's call from the rig workspace; rc in rigRc, stdout in out, stderr in err
	local runPath
	runPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$runPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigSourceTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigTab="$( printf '\t' )"

echo "-- the list, one row a project, in the listing's order --"
rigRun --manager-project-list
rigAssert "the three projects, the project id and its folder below the workspace" "$rigRc $( cat "$rigTmp/out" )" "0 project${rigTab}rigrepo/aa-app${rigTab}source/rigrepo/aa-app
project${rigTab}rigrepo/mm-none${rigTab}source/rigrepo/mm-none
project${rigTab}rigrepo/zz-base${rigTab}source/rigrepo/zz-base"

echo "-- what it refuses --"
rigRun --manager-project-list --bad
rigAssert "an argument is refused, rc 1, nothing on stdout, in one line" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F -- '--manager-project-list: syntax is --manager-project-list, got 1 argument(s) -- nothing is shown' "$rigTmp/err" )" "1 0 1"

echo "-- one project's project.inf is read as it stands --"
rigRun --manager-project-read rigrepo/aa-app
rigAssert "the project's own project.inf, rc 0" "$rigRc $( cat "$rigTmp/out" )" "0 Name: aa-app"
rigRun --manager-project-read rigrepo/none
rigAssert "a name the list does not hold is refused, rc 1, nothing on stdout" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F -- '--manager-project-read: no source project of that name: rigrepo/none -- nothing is read' "$rigTmp/err" )" "1 0 1"

echo "-- the help pair names it --"
rigHelpExec="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.exec.include"
rigHelpDoc="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.help.md"
rigAssert "the syntax is echoed and documented once each" "$( grep -c -x -F -e 'echo "📘 syntax: DistroAgentsTools.fn.sh --manager-project-list" >&2' "$rigHelpExec" ) $( grep -c -x -F -e '📘 syntax: DistroAgentsTools.fn.sh --manager-project-list' "$rigHelpDoc" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER PROJECT LIST CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'MANAGER_PROJECT_LIST: OK (%d assertions, offline)\n' "$rigPasses"
