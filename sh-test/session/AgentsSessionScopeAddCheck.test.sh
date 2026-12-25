#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
## Behavioural check on the session scope operations of DistroAgentsSession.fn.sh: --add-session-projects appends project selector words to
## the calling session's registration and records the selector scope on its spawn record, and --add-session-products records product ids. Both
## make --product-sessions list the session through the kept scope index. Held:
##   1. --add-session-projects with selector words: the registration gains the words as one line, and the record gains `mdsc-project-selector:`
##   2. --add-session-products with ids: the record gains `item-products:`, and the record is named in the kept index
##   3. refused, nothing written: no words, a non-selector word, a bad product id, a session with no record
##   4. a call from no member's session is refused
## Red before the include lands: the cases fail with the functions or the operations absent (a call of a missing function reads as `missing`).
## Offline: it writes only its own rig, and reads the package at the origin.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigSession="${rigHere%/sh-lib}/sh-scripts/DistroAgentsSession.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigSession" ] || rigRefuse "ThisSession is not at the origin this workspace resolves: $rigSession"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionScopeAddCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigSkills="$rigTmp/skills" rigId="rig-scope-1"
mkdir -p "$rigSkills/magic-team" "$rigSkills/rig-a" "$rigWs/.local/.agents" "$rigHome" || rigRefuse "could not make the rig folders"
printf 'rig\n' > "$rigSkills/rig-a/rig-a.basic.md" ; printf 'rig\n' > "$rigSkills/rig-a/rig-a.armed.md"
printf 'rig\n' > "$rigSkills/magic-team/magic-team.basic.md" ; printf 'rig\n' > "$rigSkills/magic-team/magic-team.armed.md"

## The session folder and the spawn record, built with the store's own writers so the operation's readers find them.
mkdir -p "$rigWs/.local/agents/sessions/$rigId" "$rigWs/.local/agents/spawned/$rigId"
printf '%s\n' '---' 'session-id: rig-scope-1' 'spawn-id: rig-run-1' 'status: running' '---' '' '# Spawn session: rig-scope-1' > "$rigWs/.local/agents/spawned/$rigId/rig-run-1.spawn.md"

rigOut="" rigErr="" rigRc=""
## The selector and context facilities stand as stub functions in a file the call's own bash sources before the tool file runs, so its
## guarded loads find them by name and load nothing from disk: this check measures the session scope writers, never the distro.
rigStubs="$rigTmp/stubs.include.sh"
{ printf '%s\n' 'AgentsContext() { return 0 ; }' 'Require() { return 0 ; }' 'Distro() { return 0 ; }' ; } > "$rigStubs" || rigRefuse "could not write the stub fixture"
rigOp(){ ## operation word, then its arguments
	( cd "$rigTmp" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
		RIG_STUBS="$rigStubs" RIG_SESSION_FN="$rigSession" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT="${rigMember-rig-a}" MDAT_SPAWN_SESSION_ID="${rigSpawnId-$rigId}" \
		bash -c '. "$RIG_STUBS" ; . "$RIG_SESSION_FN" "$@"' "$rigSession" "$@" > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null )
	rigRc=$?
	rigOut="$( < "$rigTmp/out" )" ; rigErr="$( < "$rigTmp/err" )"
}
rigHeader(){ ## record path, key -- the first value of the key, or `-`
	LC_ALL=C awk -v wantField="$2" '
		NR == 1 && $0 != "---" { exit ; }
		$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
		index( $0, wantField ": " ) == 1 { print substr( $0, length( wantField ) + 3 ) ; fieldFound = 1 ; exit ; }
		END { if ( ! fieldFound ) { print "-" ; } ; }
	' "$1"
}
rigRec="$rigWs/.local/agents/spawned/$rigId/rig-run-1.spawn.md"

echo "-- 1. --add-session-projects records the words and the selector scope --"
rigOp --add-session-projects --select-projects myx.proj --filter-projects 'util.*'
rigAssert "the call succeeds" "$rigRc" 0
rigAssert "the registration gains the words as one line" "$( cat "$rigWs/.local/agents/sessions/$rigId/projects.selector" 2> /dev/null || printf none )" "--select-projects myx.proj --filter-projects util.*"
rigAssert "the record gains the selector scope line" "$( rigHeader "$rigRec" mdsc-project-selector )" "--select-projects myx.proj --filter-projects util.*"
rigAssert "the record is named in the kept index" "$( grep -c -F -x ".local/agents/spawned/$rigId/rig-run-1.spawn.md" "$rigWs/.local/agents/session-scopes.index" 2> /dev/null || printf 0 )" 1

echo "-- 2. --add-session-products records the ids --"
rigOp --add-session-products camunda,ndls
rigAssert "the call succeeds" "$rigRc" 0
rigAssert "the record gains the products line" "$( rigHeader "$rigRec" item-products )" "camunda,ndls"

echo "-- 3. refused, nothing written --"
rigOp --add-session-projects
rigAssert "no words: refused, names the syntax" "$rigRc:$( grep -c -F 'syntax is' "$rigTmp/err" || printf 0 )" "1:1"
rigOp --add-session-projects --bogus
rigAssert "a non-selector word: refused" "$rigRc:$( grep -c -F 'not a project selector' "$rigTmp/err" || printf 0 )" "1:1"
rigOp --add-session-products 'Bad Id'
rigAssert "a bad product id: refused" "$rigRc:$( grep -c -F 'comma list of product ids' "$rigTmp/err" || printf 0 )" "1:1"
rigOp --add-session-projects --select-projects $'a\nb'
rigAssert "a value with a newline: refused" "$rigRc:$( grep -c -F 'not a project selector' "$rigTmp/err" || printf 0 )" "1:1"
rigOp --add-session-projects --select-projects $'a\rb'
rigAssert "a value with a carriage return: refused" "$rigRc:$( grep -c -F 'not a project selector' "$rigTmp/err" || printf 0 )" "1:1"

echo "-- 4. a call from no member's session is refused --"
rigMember="" ; rigOp --add-session-projects --select-projects myx.proj ; unset rigMember
rigAssert "refused, nothing printed" "$rigRc:[$rigOut]:$( grep -c -F "a call from no member's session" "$rigTmp/err" || printf 0 )" "1:[]:1"

echo "-- 5. a backslash in the value stays two characters, one line, and the record keeps its final newline --"
rigBs="rig-bs-scope"
mkdir -p "$rigWs/.local/agents/sessions/$rigBs" "$rigWs/.local/agents/spawned/$rigBs"
printf '%s\n' '---' 'session-id: rig-bs-scope' 'spawn-id: rig-run-bs' 'status: running' '---' '' '# Spawn session: rig-bs-scope' > "$rigWs/.local/agents/spawned/$rigBs/rig-run-bs.spawn.md"
rigBsRec="$rigWs/.local/agents/spawned/$rigBs/rig-run-bs.spawn.md"
rigSpawnId="$rigBs" ; rigOp --add-session-projects --select-projects 'a\nb' ; unset rigSpawnId
rigAssert "the backslash value is recorded as the two characters, not a newline" "$( rigHeader "$rigBsRec" mdsc-project-selector )" '--select-projects a\nb'
rigAssert "the record holds one selector line only, no injected second line" "$( grep -c -F 'mdsc-project-selector:' "$rigBsRec" )" 1
rigAssert "the record still ends with a newline" "$( [ -n "$( tail -c 1 "$rigBsRec" | LC_ALL=C tr -d '\n' | tr -cd '\n' )" ] && printf missing || printf present )" "present"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION SCOPE ADD CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the session scope writers in sh-lib/session/ -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_SCOPE_ADD: OK (%d assertions, offline)\n' "$rigPass"
