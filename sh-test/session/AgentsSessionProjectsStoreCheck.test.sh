#!/usr/bin/env bash
## Behavioural check on the project selector words a session records in its own folder, run rather than read,
## against a rig workspace built here: one session folder per case, and the two functions the design gives the
## store -- `AgentsToolsSessionProjects` and `AgentsToolsSessionProjectsAppend`.
## Held, one case per statement:
##   1. control: words appended to two sessions read back as given, each in its own session, so an empty
##      answer is not an empty run
##   2. two appends to one session keep both lines, in the order written
##   3. an append with no words is refused, and nothing is recorded by the refusal
##   4. a session with no folder is refused, and no folder is made for it
##   5. the write is whole or not at all: one file, and no temporary left beside it
##   6. a session with no registration reads as nothing, rc 1 -- absence is an answer, never a list of words
##   7. the file holds the words as given, and no project id
## Red before the include lands: the cases fail with the functions absent or wrong.
## Offline: it writes only its own rig, and reads the package at the origin.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
## The design puts the words in a new include of the session store, and their name in the store's own paths file.
## Both are sourced, so a case holds whichever file the builder lands a function in.
rigStores="$rigPackage/sh-lib/session/AgentsTools.SessionStore.decl.include $rigPackage/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include $rigPackage/sh-lib/session/AgentsTools.SessionProjects.decl.include"
rigProjectName="projects.selector"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigPackage" ] || rigRefuse "the package is not at the origin this run resolves: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionProjectsStoreCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSessions="$rigWs/.local/agents/sessions"
mkdir -p "$rigSessions" || rigRefuse "cannot make the rig workspace"
export MMDAPP="$rigWs"

rigPass=0 ; rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

## One call of a store function, its standard output and its status kept apart: `rigOut` and `rigRc`.
## A function the package defines nowhere reads as `missing`, which no case accepts as a value.
rigOut="" ; rigRc=0
rigCall(){ ## function, arguments...
	rigOut="$( ( for rigSource in $rigStores ; do [ -f "$rigSource" ] || continue ; . "$rigSource" ; done ; "$@" ) 2> /dev/null )" ; rigRc=$?
	case "$rigRc" in 127) rigOut="missing" ;; esac
}
rigSession(){ ## name -- a session folder of its own
	mkdir -p "$rigSessions/$1"
}

echo "-- 1. control: words appended to two sessions read back as given --"
rigSession rig-two-one
rigCall AgentsToolsSessionProjectsAppend rig-two-one --select-projects one
rigCall AgentsToolsSessionProjects rig-two-one
rigOneWords="$rigOut" ; rigOneRc="$rigRc"
rigSession rig-two-two
rigCall AgentsToolsSessionProjectsAppend rig-two-two --select-projects two
rigCall AgentsToolsSessionProjects rig-two-two
rigAssert "the words of each session read back as it was given them" "$rigOut" "--select-projects two"
rigAssert "and the other session keeps its own words" "$rigOneWords" "--select-projects one"
rigAssert "both reads carry rc 0" "$rigOneRc:$rigRc" "0:0"

echo "-- 2. two appends to one session keep both lines, in the order written --"
rigSession rig-kept-order
rigCall AgentsToolsSessionProjectsAppend rig-kept-order --select-projects first --select-project first
rigCall AgentsToolsSessionProjectsAppend rig-kept-order --filter-select-project second
rigCall AgentsToolsSessionProjects rig-kept-order
rigAssert "the two appends stand as two lines, newest last" "$rigOut" "--select-projects first --select-project first
--filter-select-project second"

echo "-- 3. an append with no words is refused, and records nothing --"
rigSession rig-no-words
rigCall AgentsToolsSessionProjectsAppend rig-no-words
rigAssert "an append with no words is refused, rc 1" "$rigRc" 1
rigCall AgentsToolsSessionProjects rig-no-words
rigAssert "and nothing was recorded by the refusal" "$rigOut" ""

echo "-- 4. a session with no folder is refused, and no folder is made for it --"
rigCall AgentsToolsSessionProjects rig-no-such-session
rigAssert "a session the store holds no folder for reads as nothing, rc 1" "$rigRc" 1
rigCall AgentsToolsSessionProjectsAppend rig-no-such-session --select-projects one
rigAssert "an append to it is refused too, rc 1" "$rigRc" 1
rigAssert "and no folder was made for it" "[$( [ -d "$rigSessions/rig-no-such-session" ] && printf made || printf none )]" "[none]"

echo "-- 5. one record, whole or not at all, and no temporary beside it --"
rigSession rig-whole
rigCall AgentsToolsSessionProjectsAppend rig-whole --select-projects one
rigAssert "the session folder holds one record" "$( find "$rigSessions/rig-whole" -type f 2> /dev/null | grep -c . )" 1
rigAssert "it is one line" "$( [ -f "$rigSessions/rig-whole/$rigProjectName" ] && wc -l < "$rigSessions/rig-whole/$rigProjectName" | LC_ALL=C tr -d ' ' || printf none )" 1
rigAssert "and no temporary file stands beside it" "$( find "$rigSessions/rig-whole" -name "$rigProjectName.??????" 2> /dev/null | grep -c . )" 0

echo "-- 6. nothing registered reads as nothing, rc 1 --"
rigSession rig-no-registration
rigCall AgentsToolsSessionProjects rig-no-registration
rigAssert "a session with no registration prints nothing" "$rigOut" ""
rigAssert "and says so with rc 1, so no caller takes a silence for a list of words" "$rigRc" 1
rigSession rig-empty-record
## The owner's appender always writes one line, so the empty record file is cut here by hand.
: > "$rigSessions/rig-empty-record/$rigProjectName"
rigCall AgentsToolsSessionProjects rig-empty-record
rigAssert "an empty record file prints nothing rather than a list of words" "$rigOut" ""
rigAssert "and reads as rc 1, as the header states for no registration" "$rigRc" 1

echo "-- 6b. a last line with no newline is still read, and an append keeps it on its own line --"
rigSession rig-unterminated
## The owner's appender ends every line with a newline, so the last line without one is cut here by hand.
printf '%s' '--select-projects alpha' > "$rigSessions/rig-unterminated/$rigProjectName"
rigCall AgentsToolsSessionProjects rig-unterminated
rigAssert "a last line with no newline is read back" "$rigOut" "--select-projects alpha"
rigCall AgentsToolsSessionProjectsAppend rig-unterminated --select-projects beta
rigAssert "an append onto it puts the new words on a line of their own" "$( cat "$rigSessions/rig-unterminated/$rigProjectName" )" "--select-projects alpha
--select-projects beta"

echo "-- 7. the file holds the words as given, and no project id --"
rigSession rig-as-given
rigCall AgentsToolsSessionProjectsAppend rig-as-given --select-projects myx.distro-agents --filter-select-project 'util.*'
rigCall AgentsToolsSessionProjects rig-as-given
rigAssert "the words stand as they were given, with no id resolved into them" "$rigOut" "--select-projects myx.distro-agents --filter-select-project util.*"
rigAssert "and the record holds the same words as the one line of that one append" "$( [ -f "$rigSessions/rig-as-given/$rigProjectName" ] && cat "$rigSessions/rig-as-given/$rigProjectName" || printf none )" "--select-projects myx.distro-agents --filter-select-project util.*"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION PROJECTS STORE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the selector words' own functions in sh-lib/session/ -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_PROJECTS_STORE: OK (%d assertions, offline)\n' "$rigPass"
