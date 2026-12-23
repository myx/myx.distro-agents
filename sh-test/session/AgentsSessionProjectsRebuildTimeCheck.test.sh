#!/usr/bin/env bash
## Behavioural check on the time `AgentsToolsSessionProjectsRebuilt` takes against the size of the registration it reads.
## The rebuild reads the registration line by line: a bash 3.2 pattern substitution over the joined text is quadratic, many
## seconds on a 1600-line registration where a line-by-line read takes a fraction of a second. Held:
##   1. a registration of 1600 append lines, each one selector word, rebuilds, returns 0, and prints the selector's id once
##   2. it finishes inside the bound the check sets
## The registration is built through `AgentsToolsSessionProjectsAppend`, the store owner's own writer.
## Red before the fix: the rebuild overruns the bound on that registration. Offline: it writes only its own rig.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigProjects="$rigPackage/sh-lib/session/AgentsTools.SessionProjects.decl.include"
rigBound=5
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigProjects" ] || rigRefuse "the session projects include is not at the origin this run resolves: $rigProjects"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionProjectsRebuildTimeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSessions="$rigWs/.local/agents/sessions"
mkdir -p "$rigSessions/rig-many" || rigRefuse "cannot make the rig workspace"
export MMDAPP="$rigWs"
rigIdAlpha="rig/rig.alpha"

rigPass=0 ; rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
. "$rigProjects" || rigRefuse "the session projects include could not be sourced: $rigProjects"
AgentsContext(){ return 0 ; }
Require(){ return 0 ; }
Distro(){ [ "${1:-}" = ListDistroProjects ] || return 0 ; shift ; printf '%s\n' "$rigIdAlpha" ; }
rigWord="--select-projects absent1"
rigLine=1
while [ "$rigLine" -le 1600 ] ; do
	AgentsToolsSessionProjectsAppend rig-many $rigWord || rigRefuse "the fixture append of line $rigLine was refused"
	rigLine=$(( rigLine + 1 ))
done
rigSize="$( wc -c < "$rigSessions/rig-many/projects.selector" | tr -d ' ' )"

echo "-- 1. a registration of $( wc -l < "$rigSessions/rig-many/projects.selector" | tr -d ' ' ) lines rebuilds to the id the selector prints --"
rigStart="$( date +%s )"
rigOut="$( AgentsToolsSessionProjectsRebuilt rig-many )" ; rigRc=$?
rigElapsed=$(( $( date +%s ) - rigStart ))
rigAssert "the rebuild returns 0 and prints the id once" "$rigRc:$rigOut" "0:$rigIdAlpha"

echo "-- 2. the rebuild finishes inside the ${rigBound} s bound --"
rigAssert "it finished inside ${rigBound} s on a ${rigSize}-byte registration" "$( [ "$rigElapsed" -le "$rigBound" ] && printf yes || printf no )" yes

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION PROJECTS REBUILD TIME CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the rebuild's own function in sh-lib/session/ -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_PROJECTS_REBUILD_TIME: OK (%d assertions, offline)\n' "$rigPass"
