#!/usr/bin/env bash
## Behavioural check on the project ids a session's registered selector words rebuild to, run rather than read,
## against a rig workspace built here: one session folder per case, and the function the design gives the
## store -- `AgentsToolsSessionProjectsRebuilt`, beside the reader and appender of step 2A1, which build the
## registration.
## The real selector facility is not run: the check defines `AgentsContext`, `Require` and `Distro` as
## functions in its own shell, and the real facility's probe against them is a separate step.
## Held, one case per statement:
##   1. control: a registration of one line `--select-projects rig/rig.alpha` rebuilds to the id
##      `rig/rig.alpha` with rc 0, and the stub's log holds one call with those words
##   2. two lines, a select and a remove, rebuild to the list the stub's words leave, and the log holds
##      one call with the three selections and the remove, in the order written
##   3. a registration that selects the same project twice prints its id once: the stub prints it twice,
##      the function prints it once
##   4. a line `--select-required` adds the required project, and without that line it is not added and
##      the log holds no `--select-required`
##   5. a session with no registration prints nothing, returns 0, and the stub's log stays empty
##   6. a registration of `--fail` returns 7, the status of the stub
##   7. a session name that is empty, holds a slash or holds a space returns 1 and prints nothing
##   8. the registration file is the same before and after the rebuild, and holds the words as given
##      with no project id resolved into them
## Red before the function lands: every case fails, because `AgentsToolsSessionProjectsRebuilt` is absent.
## Offline: it writes only its own rig, and reads the package at the origin.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigPackage" ] || rigRefuse "the package is not at the origin this run resolves: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionProjectsRebuildCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

## The rig workspace: the session folders and their registrations stand inside it, and the stub's log is
## written into it, so nothing is written to the real HOME or to the live tree.
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents/sessions" || rigRefuse "cannot make the rig workspace"
export MMDAPP="$rigWs"
rigProjectsName="projects.selector"
rigLog="$rigTmp/stub-calls.log"
: > "$rigLog"

## The stub of the selector facility, defined as functions in this shell, so the function under check finds
## them defined and loads nothing from disk. The log holds one line per call, its arguments space-joined.
## The stub then reads the words after `ListDistroProjects` over the two fixed ids, and prints the list
## one id a line, repeats included: a select appends each fixed id holding the word and keeps a repeat,
## a remove drops every entry holding the word, and a select-required appends the required id for every
## alpha in the list. `--fail` prints nothing and returns 7.
rigIdAlpha="rig/rig.alpha"
rigIdBeta="rig/rig.beta"
AgentsContext(){ return 0 ; }
Require(){ return 0 ; }
Distro(){
	printf '%s\n' "$*" >> "$rigLog"
	[ "${1:-}" = ListDistroProjects ] || return 0
	shift
	local rigStubList="" rigStubWord="" rigStubId=""
	while [ "$#" -gt 0 ] ; do
		rigStubWord="$1" ; shift
		case "$rigStubWord" in
			--select-projects)
				[ "$#" -gt 0 ] || return 7
				for rigStubId in "$rigIdAlpha" "$rigIdBeta" ; do
					case "$rigStubId" in *"$1"*) rigStubList="${rigStubList}${rigStubList:+$'\n'}$rigStubId" ;; esac
				done
				shift ;;
			--remove-projects)
				[ "$#" -gt 0 ] || return 7
				rigStubList="$( printf '%s\n' "$rigStubList" | grep -vxF -- "$1" || : )"
				shift ;;
			--select-required)
				case "$rigStubList" in *"$rigIdAlpha"*) rigStubList="${rigStubList}${rigStubList:+$'\n'}$rigIdBeta" ;; esac ;;
			--fail) return 7 ;;
		esac
	done
	printf '%s\n' "$rigStubList"
}

## The package under check, sourced from the origin this run resolves, so the check tests the copies and
## never the live tree.
. "$rigPackage/sh-lib/session/AgentsTools.SessionProjects.decl.include"

## One call of the function, its standard output and its status kept apart: `rigOut` and `rigRc`.
## A function the package defines nowhere reads as `missing`, which no case accepts as a value.
rigOut="" ; rigRc=0
rigRebuild(){ ## session -- the rebuild of one session's registration
	rigOut="$( AgentsToolsSessionProjectsRebuilt "$1" )" ; rigRc=$?
	case "$rigRc" in 127) rigOut="missing" ;; esac
}
rigRegister(){ ## session, words... -- the registration built through the appender of step 2A1
	mkdir -p "$rigWs/.local/agents/sessions/$1" || rigRefuse "cannot make the rig session folder $1"
	AgentsToolsSessionProjectsAppend "$@"
}

echo "-- 1. control: one selector word rebuilds to its project id --"
rigRegister rig-one --select-projects "$rigIdAlpha"
rigRebuild rig-one
rigAssert "the rebuild prints the id the stub's words select" "$rigOut" "$rigIdAlpha"
rigAssert "and the call carries rc 0" "$rigRc" 0
rigAssert "the stub holds one call, with those words" "$( cat "$rigLog" )" "ListDistroProjects --select-projects $rigIdAlpha"

echo "-- 2. two lines, a select and a remove, rebuild to the list the remove leaves --"
rigRegister rig-two --select-projects "$rigIdAlpha" --select-projects "$rigIdBeta"
rigRegister rig-two --remove-projects "$rigIdAlpha"
: > "$rigLog"
rigRebuild rig-two
rigAssert "the project the remove leaves is what the rebuild prints" "$rigOut" "$rigIdBeta"
rigAssert "the stub holds one call, with the three selections and the remove, in the order written" "$( cat "$rigLog" )" "ListDistroProjects --select-projects $rigIdAlpha --select-projects $rigIdBeta --remove-projects $rigIdAlpha"

echo "-- 3. a registration that selects the same project twice prints its id once --"
rigRegister rig-three --select-projects "$rigIdAlpha"
rigRegister rig-three --select-projects "$rigIdAlpha"
rigRebuild rig-three
rigAssert "the stub prints the id twice for the two lines" "$( printf '%s\n' "$( Distro ListDistroProjects --select-projects "$rigIdAlpha" --select-projects "$rigIdAlpha" )" | grep -cxF "$rigIdAlpha" )" 2
rigAssert "the rebuild prints the id once" "$rigOut" "$rigIdAlpha"
rigAssert "and the call carries rc 0" "$rigRc" 0

echo "-- 4. --select-required adds the required project only when a line holds that word --"
rigRegister rig-four --select-projects "$rigIdAlpha"
rigRegister rig-four --select-required
rigRebuild rig-four
rigAssert "with the word, the required project joins the selection" "$( printf '%s\n' "$rigOut" | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "$rigIdAlpha $rigIdBeta "
: > "$rigLog"
rigRegister rig-four-bare --select-projects "$rigIdAlpha"
rigRebuild rig-four-bare
rigAssert "and without the word, the required project is not added" "$( printf '%s\n' "$rigOut" | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "$rigIdAlpha "
rigAssert "and the stub's log holds no --select-required" "$( grep -c -- --select-required "$rigLog" || : )" 0

echo "-- 5. a session with no registration prints nothing, returns 0, and no call is made --"
: > "$rigLog"
rigRebuild rig-five-empty
rigAssert "a session with no registration prints nothing" "$rigOut" ""
rigAssert "and returns 0, since no words were ever registered" "$rigRc" 0
rigAssert "the stub is never called, since there are no words to select with" "$( cat "$rigLog" )" ""

echo "-- 6. a registration of --fail returns the stub's own status --"
rigRegister rig-six --fail
rigRebuild rig-six
rigAssert "the stub's status 7 reaches the caller" "$rigRc" 7
rigAssert "and nothing is printed" "$rigOut" ""

echo "-- 7. a session name that is none returns 1 and prints nothing --"
rigRegister rig-seven --select-projects "$rigIdAlpha"
: > "$rigLog"
rigOut="" ; rigRc=0 ; rigRebuild ''
rigAssert "an empty name returns 1 and prints nothing" "$rigRc:[$rigOut]" "1:[]"
rigRebuild 'a/b'
rigAssert "a name holding a slash returns 1 and prints nothing" "$rigRc:[$rigOut]" "1:[]"
rigRebuild 'a b'
rigAssert "a name holding a space returns 1 and prints nothing" "$rigRc:[$rigOut]" "1:[]"
rigAssert "no stub call is made for a name that is none" "$( cat "$rigLog" )" ""

echo "-- 8. the registration is unchanged after the rebuild, and holds no project id --"
rigRegister rig-eight --select-projects "$rigIdAlpha" --select-projects "$rigIdBeta"
rigEightBefore="$( cat "$rigWs/.local/agents/sessions/rig-eight/$rigProjectsName" )"
rigRebuild rig-eight
rigAssert "the registration file stands as it was before the rebuild" "$( cat "$rigWs/.local/agents/sessions/rig-eight/$rigProjectsName" )" "$rigEightBefore"
rigAssert "and it holds the words as given, one line per append, no id resolved into them" "$rigEightBefore" "--select-projects $rigIdAlpha --select-projects $rigIdBeta"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION PROJECTS REBUILD CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the rebuild's own function in sh-lib/session/ -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_PROJECTS_REBUILD: OK (%d assertions, offline)\n' "$rigPass"

