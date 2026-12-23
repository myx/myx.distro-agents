#!/usr/bin/env bash
## Behavioural check on the project selector words of a session store under a caller's IFS: `--select-projects` words must
## join with one space and split as separate arguments whatever IFS the caller set. Held, one case per statement:
##   1. control: under the default IFS, an append writes its line and the rebuild passes the words as separate arguments
##   2. the append under a caller IFS of ':' writes its line with spaces
##   3. the rebuild under a caller IFS of ':' passes the words as separate arguments
## Red before the fix: cases 2 and 3 fail under a caller IFS of ':'. Offline: it writes only its own rig, and reads the package at the origin.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigProjects="$rigPackage/sh-lib/session/AgentsTools.SessionProjects.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigProjects" ] || rigRefuse "the session projects include is not at the origin this run resolves: $rigProjects"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionProjectsCallerIfsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSessions="$rigWs/.local/agents/sessions"
mkdir -p "$rigSessions" || rigRefuse "cannot make the rig workspace"
export MMDAPP="$rigWs"
rigLog="$rigTmp/stub-calls.log" ; : > "$rigLog"
rigWantCall="5
ListDistroProjects
--select-projects
rig.alpha
--remove-projects
rig.beta"

rigPass=0 ; rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigSession(){ ## name -- a session folder of its own
	mkdir -p "$rigSessions/$1"
}
. "$rigProjects" || rigRefuse "the session projects include could not be sourced: $rigProjects"
AgentsContext(){ return 0 ; }
Require(){ return 0 ; }
Distro(){ printf '%s\n' "$#" "$@" >> "$rigLog" ; }

echo "-- 1. control: default IFS appends and rebuilds as given --"
rigSession rig-default
AgentsToolsSessionProjectsAppend rig-default --select-projects rig.alpha --remove-projects rig.beta
rigAssert "an append under the default IFS writes one space-joined line" "$( cat "$rigSessions/rig-default/projects.selector" )" "--select-projects rig.alpha --remove-projects rig.beta"
: > "$rigLog"
AgentsToolsSessionProjectsRebuilt rig-default > /dev/null
rigAssert "the rebuild under the default IFS passes the words as separate arguments, one a line" "$( cat "$rigLog" )" "$rigWantCall"

echo "-- 2. the append under a caller IFS of ':' writes its line with spaces --"
rigSession rig-append-colon
( IFS=: ; AgentsToolsSessionProjectsAppend rig-append-colon --select-projects rig.alpha --remove-projects rig.beta )
rigAssert "the line holds spaces, not colons" "$( cat "$rigSessions/rig-append-colon/projects.selector" )" "--select-projects rig.alpha --remove-projects rig.beta"

echo "-- 3. the rebuild under a caller IFS of ':' passes the words as separate arguments --"
: > "$rigLog"
( IFS=: ; AgentsToolsSessionProjectsRebuilt rig-default > /dev/null )
rigAssert "the rebuild carries the same arguments under a caller IFS of ':'" "$( cat "$rigLog" )" "$rigWantCall"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION PROJECTS CALLER IFS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the selector words' own functions in sh-lib/session/ -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_PROJECTS_CALLER_IFS: OK (%d assertions, offline)\n' "$rigPass"
