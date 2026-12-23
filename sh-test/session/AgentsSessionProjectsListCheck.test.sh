#!/usr/bin/env bash
## Behavioural check on `DistroAgentsSession.fn.sh --get-session-projects` of ThisSession: the one way a member lists the projects its
## session registered, one project id a line. Held:
##   1. the syntax: in the help, and no word at all after the operation
##   2. a session with no registration prints nothing and returns 0
##   3. a registration of --select-projects rig/rig.alpha, made with the append of AgentsTools.SessionProjects, prints that project id
##   4. a call from no member's session is refused, nothing printed
##   5. two lines, a select and a remove, rebuild to the list the remove leaves, and one call carries the three words in the order written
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
type AgentsToolsSessionProjectsAppend > /dev/null 2>&1 || . "$rigHere/session/AgentsTools.SessionProjects.decl.include"

## The stub of the selector facility, as a file the call's own bash sources before the tool file runs: env -i strips the shell's
## functions, and the tool file's guarded loads then find the stubs by name and load nothing from disk. The log holds one line per
## call, its arguments space-joined. The stub reads the words after ListDistroProjects over two fixed ids: a select appends each id
## holding the word and keeps a repeat, a remove drops every entry holding the word, and --fail prints nothing and returns 7.
rigLog="$rigTmp/stub-calls.log" ; : > "$rigLog"
rigIdAlpha="rig/rig.alpha" ; rigIdBeta="rig/rig.beta"
cat > "$rigTmp/facility-stubs.sh" <<'RIGSTUBS' || rigRefuse "could not write the stub file"
AgentsContext() { return 0 ; }
Require() { return 0 ; }
Distro() {
	printf '%s\n' "$*" >> "$RIG_STUB_LOG"
	[ "${1:-}" = ListDistroProjects ] || return 0
	shift
	local rigStubList="" rigStubWord="" rigStubId=""
	while [ "$#" -gt 0 ] ; do
		rigStubWord="$1" ; shift
		case "$rigStubWord" in
			--select-projects)
				[ "$#" -gt 0 ] || return 7
				for rigStubId in "$RIG_STUB_ALPHA" "$RIG_STUB_BETA" ; do
					case "$rigStubId" in *"$1"*) rigStubList="${rigStubList}${rigStubList:+$'\n'}$rigStubId" ;; esac
				done
				shift ;;
			--remove-projects)
				[ "$#" -gt 0 ] || return 7
				rigStubList="$( printf '%s\n' "$rigStubList" | LC_ALL=C grep -vxF -- "$1" || : )"
				shift ;;
			--fail) return 7 ;;
		esac
	done
	printf '%s\n' "$rigStubList"
}
RIGSTUBS

rigOut="" rigErr="" rigRc=""
## One call of the operation, as a member's shell makes it: a clean env, its bash sourcing the stub file and then the tool file in
## the same shell, so the tool file's guarded loads find the stubs by name.
rigOp(){ ## operation word, then its arguments
	( cd "$rigTmp" && env -i HOME="$rigHome" PATH="$rigPath" \
		RIG_STUBS="$rigTmp/facility-stubs.sh" RIG_SESSION_FN="$rigSession" \
		RIG_STUB_LOG="$rigLog" RIG_STUB_ALPHA="$rigIdAlpha" RIG_STUB_BETA="$rigIdBeta" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT="${rigMember-rig-a}" MDAT_SPAWN_SESSION_ID="${rigSpawnId-$rigId}" \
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

echo "-- 5. two lines, a select and a remove, rebuild to the list the remove leaves --"
rigId5="rig-proj-5"
mkdir -p "$rigWs/.local/agents/sessions/$rigId5" || rigRefuse "could not make the fifth rig session folder"
AgentsToolsSessionProjectsAppend "$rigId5" --select-projects "$rigIdAlpha" --select-projects "$rigIdBeta"
AgentsToolsSessionProjectsAppend "$rigId5" --remove-projects "$rigIdAlpha"
: > "$rigLog"
rigSpawnId="$rigId5" ; rigOp --get-session-projects ; unset rigSpawnId
rigAssert "the project the remove leaves is the one line printed" "$rigRc:$rigOut" "0:$rigIdBeta"
rigAssert "and one call carries the three words, in the order written" "$( cat "$rigLog" )" "ListDistroProjects --select-projects $rigIdAlpha --select-projects $rigIdBeta --remove-projects $rigIdAlpha"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION PROJECTS LIST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_PROJECTS_LIST: OK (%d assertions, offline)\n' "$rigPassCount"
