#!/usr/bin/env bash
## Behavioural check on `DistroAgentsSession.fn.sh --get-session-projects` of ThisSession: the one way a member lists the projects its
## session registered, one project id a line. Held:
##   1. the syntax: in the help, and no word at all after the operation
##   2. a session with no registration prints nothing and returns 0
##   3. a registration of --select-projects rig/rig.alpha, made with the append of AgentsTools.SessionProjects, prints that project id
##   4. a call from no member's session is refused, nothing printed
##   4b. a call from no session is refused, nothing printed
##   5. two lines, a select and a remove, rebuild to the list the remove leaves, and one call carries the three words in the order written
##   6. a registration whose facility fails returns the facility's status, nothing printed
##   7. a run joined to another session reads the joined session's registration, not its own
##   8. a session id that is not one bare name is refused, nothing printed
## Guards: sh-lib/session/AgentsTools.OpGetSessionProjects.exec.include, the arm of DistroAgentsSession.fn.sh that sources it.
## The selector facility is not run for real: AgentsContext, Require and Distro stand as stub functions in a file the call's own bash
## sources before the tool file runs, so its guarded loads find them and load nothing. The real facility's probe is a separate step.
## Offline: every path under one temp tree, and the package is read at the origin this run resolves.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigSession="${rigHere%/sh-lib}/sh-scripts/DistroAgentsSession.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigSession" ] || rigRefuse "ThisSession is not at the origin this workspace resolves: $rigSession"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionProjectsListCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigIn(){ ## text, needle -- yes where the text holds the needle
	case "$1" in
		*"$2"*) printf 'yes' ;;
		*) printf 'no' ;;
	esac
}

rigWs="$rigTmp/ws" ; rigSkills="$rigTmp/skills" ; rigHome="$rigTmp/home" ; rigId="rig-proj-1"
rigPath="/usr/bin:/bin:/usr/sbin:/sbin"
mkdir -p "$rigSkills/magic-team" "$rigSkills/rig-a" "$rigWs/.local/.agents" "$rigHome" || rigRefuse "could not make the rig folders"
printf 'rig\n' > "$rigSkills/rig-a/rig-a.basic.md" ; printf 'rig\n' > "$rigSkills/rig-a/rig-a.armed.md"
printf 'rig\n' > "$rigSkills/magic-team/magic-team.basic.md" ; printf 'rig\n' > "$rigSkills/magic-team/magic-team.armed.md"

## The registrations are built with the appender of AgentsTools.SessionProjects, in this shell, into the rig workspace.
export MMDAPP="$rigWs"
type AgentsToolsSessionProjects > /dev/null 2>&1 || . "$rigHere/session/AgentsTools.SessionProjects.decl.include"

## The stub of the selector facility is a fixture beside this package's other stubs, which the call's own bash sources before the
## tool file runs: env -i strips the shell's functions, and the tool file's guarded loads then find the stubs by name and load
## nothing from disk. The log holds one line per call, its arguments space-joined.
rigStubs="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/session-projects-selector.include.sh"
[ -f "$rigStubs" ] || rigRefuse "the selector stub fixture is missing from the package: $rigStubs"
rigLog="$rigTmp/stub-calls.log" ; : > "$rigLog"
rigIdAlpha="rig/rig.alpha" ; rigIdBeta="rig/rig.beta"

rigOut="" rigErr="" rigRc=""
## One call of the operation, as a member's shell makes it: a clean env, its bash sourcing the stub file and then the tool file in
## the same shell, so the tool file's guarded loads find the stubs by name.
rigOp(){ ## operation word, then its arguments
	( cd "$rigTmp" && env -i HOME="$rigHome" PATH="$rigPath" \
		RIG_STUBS="$rigStubs" RIG_SESSION_FN="$rigSession" \
		RIG_STUB_LOG="$rigLog" RIG_STUB_ALPHA="$rigIdAlpha" RIG_STUB_BETA="$rigIdBeta" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT="${rigMember-rig-a}" MDAT_SPAWN_SESSION_ID="${rigSpawnId-$rigId}" MDAT_SESSION_ID="${rigJoinedId:-}" \
		bash -c '. "$RIG_STUBS" ; . "$RIG_SESSION_FN" "$@"' "$rigSession" "$@" > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null )
	rigRc=$?
	rigOut="$( < "$rigTmp/out" )" ; rigErr="$( < "$rigTmp/err" )"
}

echo "-- 1. the syntax --"
: > "$rigLog"
rigOp --help-syntax --get-session-projects
rigAssert "the syntax line is in the help" "$( rigIn "$rigOut$rigErr" 'DistroAgentsSession.fn.sh --get-session-projects [--team-member <team-member>]' )" yes
rigOp --get-session-projects extra-word
rigAssert "a word after the operation: the syntax error" "$rigRc:$( rigIn "$rigErr" 'syntax is no words' )" "1:yes"

echo "-- 2. a session with no registration --"
rigOp --get-session-projects
rigAssert "it prints nothing and returns 0" "$rigRc:[$rigOut]" "0:[]"
rigAssert "the facility is never called, since no words were registered" "$( cat "$rigLog" )" ""

echo "-- 3. a registration rebuilds to its project id --"
mkdir -p "$rigWs/.local/agents/sessions/$rigId" || rigRefuse "could not make the rig session folder"
AgentsToolsSessionProjectsAppend "$rigId" --select-projects "$rigIdAlpha"
rigOp --get-session-projects
rigAssert "the project id the words select is the one line printed" "$rigRc:$rigOut" "0:$rigIdAlpha"
rigAssert "and the call carried those words to the facility" "$( cat "$rigLog" )" "ListDistroProjects --select-projects $rigIdAlpha"

echo "-- 4. from no member's session --"
rigMember="" ; rigOp --get-session-projects ; unset rigMember
rigAssert "refused, and nothing printed" "$rigRc:[$rigOut]:$( rigIn "$rigErr" "a call from no member's session" )" "1:[]:yes"

echo "-- 4b. from no session --"
rigSpawnId="" ; rigOp --get-session-projects ; unset rigSpawnId
rigAssert "refused, and nothing printed" "$rigRc:[$rigOut]:$( rigIn "$rigErr" "the call belongs to no session" )" "1:[]:yes"

echo "-- 5. two lines, a select and a remove, rebuild to the list the remove leaves --"
rigIdRemove="rig-proj-5"
mkdir -p "$rigWs/.local/agents/sessions/$rigIdRemove" || rigRefuse "could not make the fifth rig session folder"
AgentsToolsSessionProjectsAppend "$rigIdRemove" --select-projects "$rigIdAlpha" --select-projects "$rigIdBeta"
AgentsToolsSessionProjectsAppend "$rigIdRemove" --remove-projects "$rigIdAlpha"
: > "$rigLog"
rigSpawnId="$rigIdRemove" ; rigOp --get-session-projects ; unset rigSpawnId
rigAssert "the project the remove leaves is the one line printed" "$rigRc:$rigOut" "0:$rigIdBeta"
rigAssert "and one call carries the three words, in the order written" "$( cat "$rigLog" )" "ListDistroProjects --select-projects $rigIdAlpha --select-projects $rigIdBeta --remove-projects $rigIdAlpha"

echo "-- 6. a registration whose facility fails --"
rigIdFail="rig-proj-6"
mkdir -p "$rigWs/.local/agents/sessions/$rigIdFail" || rigRefuse "could not make the sixth rig session folder"
AgentsToolsSessionProjectsAppend "$rigIdFail" --fail
rigSpawnId="$rigIdFail" ; rigOp --get-session-projects ; unset rigSpawnId
rigAssert "the facility's status 7 reaches the caller, and nothing is printed" "$rigRc:[$rigOut]" "7:[]"

echo "-- 7. a run joined to another session --"
rigIdJoined="rig-proj-7" ; rigIdOwn="rig-proj-8"
mkdir -p "$rigWs/.local/agents/sessions/$rigIdJoined" "$rigWs/.local/agents/sessions/$rigIdOwn" || rigRefuse "could not make the seventh and eighth rig session folders"
AgentsToolsSessionProjectsAppend "$rigIdJoined" --select-projects "$rigIdAlpha"
AgentsToolsSessionProjectsAppend "$rigIdOwn" --select-projects "$rigIdBeta"
rigJoinedId="$rigIdJoined" ; rigSpawnId="$rigIdOwn" ; rigOp --get-session-projects ; unset rigSpawnId rigJoinedId
rigAssert "the joined session's registration is the one printed, not the run's own" "$rigRc:$rigOut" "0:$rigIdAlpha"
rigSpawnId="$rigIdJoined" ; rigOp --get-session-projects ; unset rigSpawnId
rigAssert "control: a run with no joined session reads its own registration" "$rigRc:$rigOut" "0:$rigIdAlpha"

echo "-- 8. a session id that is not one bare name --"
rigJoinedId="a/b" ; rigOp --get-session-projects ; unset rigJoinedId
rigAssert "refused, and nothing printed" "$rigRc:[$rigOut]:$( rigIn "$rigErr" "the call belongs to no session" )" "1:[]:yes"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION PROJECTS LIST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_PROJECTS_LIST: OK (%d assertions, offline)\n' "$rigPassCount"
