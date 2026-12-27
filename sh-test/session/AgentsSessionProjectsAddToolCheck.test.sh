#!/usr/bin/env bash
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigSession="${rigHere%/sh-lib}/sh-scripts/DistroAgentsSession.fn.sh"
rigWire="$rigHere/harness/AgentsHarnessTools.json"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigSession" ] || rigRefuse "ThisSession is not at the origin this workspace resolves: $rigSession"
[ -f "$rigWire" ] || rigRefuse "the tool declarations are not at the origin: $rigWire"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionProjectsAddToolCheck )" || exit 1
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

rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigSkills="$rigTmp/skills" rigId="rig-projadd-1"
mkdir -p "$rigSkills/magic-team" "$rigSkills/rig-a" "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions/$rigId" "$rigWs/.local/agents/spawned/$rigId" "$rigHome" || rigRefuse "could not make the rig folders"
printf 'rig\n' > "$rigSkills/rig-a/rig-a.basic.md" ; printf 'rig\n' > "$rigSkills/rig-a/rig-a.armed.md"
printf 'rig\n' > "$rigSkills/magic-team/magic-team.basic.md" ; printf 'rig\n' > "$rigSkills/magic-team/magic-team.armed.md"

printf '%s\n' '---' 'session-id: rig-projadd-1' 'spawn-id: rig-run-1' 'status: running' '---' '' '# Spawn session: rig-projadd-1' > "$rigWs/.local/agents/spawned/$rigId/rig-run-1.spawn.md"
rigRec="$rigWs/.local/agents/spawned/$rigId/rig-run-1.spawn.md"
rigReg="$rigWs/.local/agents/sessions/$rigId/projects.selector"

rigStubs="$rigTmp/stubs.include.sh"
{ printf '%s\n' 'AgentsContext() { return 0 ; }' 'Require() { return 0 ; }' 'Distro() { return 0 ; }' ; } > "$rigStubs" || rigRefuse "could not write the stub fixture"

rigOut="" rigErr="" rigRc=""
rigOp(){ ## the words to hand the command; the message the tool call carries is their space-joined text
	( cd "$rigTmp" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
		RIG_STUBS="$rigStubs" RIG_SESSION_FN="$rigSession" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-a MDAT_SPAWN_SESSION_ID="$rigId" \
		bash -c '. "$RIG_STUBS" ; . "$RIG_SESSION_FN" "$@"' "$rigSession" --add-session-projects $* > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null )
	rigRc=$?
	rigOut="$( < "$rigTmp/out" )" ; rigErr="$( < "$rigTmp/err" )"
}
rigRecField(){ ## record path, key -- the first value of the key, or `-`
	LC_ALL=C awk -v wantField="$2" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/AgentsFrontmatterValue.awk" "$1"
}

echo "-- 1. the declaration names the operation, once in the enum and in the description --"
rigAssert "the enum ends in the new name, after get-session-projects" "$( grep -c -F -- '"state-line","get-session-projects","add-session-projects"]' "$rigWire" )" 1
rigAssert "the description carries its sentence, once" "$( grep -c -F -- 'operation add-session-projects appends' "$rigWire" )" 1
rigAssert "the enum holds the name exactly once" "$( awk 'match($0, /"add-session-projects"/) { print $0 }' "$rigWire" | { n=0 ; while IFS= read -r _ ; do n=$(( n + 1 )) ; done ; printf '%s' "$n" ; } )" "1"

echo "-- 2. a call with selector words registers them --"
rigOp '--select-projects myx.proj'
rigAssert "the call succeeds" "$rigRc" 0
rigAssert "the registration holds the words as one line" "$( cat "$rigReg" 2> /dev/null || printf none )" "--select-projects myx.proj"
rigAssert "the record gains the selector scope line" "$( rigRecField "$rigRec" mdsc-project-selector )" "--select-projects myx.proj"

echo "-- 3. a second call adds a line, and the glob reaches the command unexpanded --"
rigOp '--filter-projects util.*'
rigAssert "the call succeeds" "$rigRc" 0
rigAssert "the registration holds two lines, one per call" "$( awk 'END { print NR ; }' "$rigReg" 2> /dev/null || printf 0 )" 2
rigAssert "the glob stays as written, not expanded" "$( grep -c -F -x -- '--filter-projects util.*' "$rigReg" )" 1
rigAssert "the record gains the second scope line" "$( grep -c -F -x -- 'mdsc-project-selector: --filter-projects util.*' "$rigRec" )" 1

echo "-- 4. a call with --select-none is registered as the command registers it --"
rigOp '--select-none'
rigAssert "the call succeeds" "$rigRc" 0
rigAssert "the word stands as the registration's last line" "$( awk 'END { print ; }' "$rigReg" )" "--select-none"

echo "-- 5. an empty message is refused with one ERROR line, and nothing is written --"
rigAssert "the dispatch arm refuses a message it is given none of, with one ERROR line" "$( grep -c -F "add-session-projects: message is required, and this call named none. Nothing was written." "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.decl.include" )" 1
rigAssert "and no line was written to the registration by the three calls before" "$( awk 'END { print NR ; }' "$rigReg" )" 3

echo "-- 6. a word that is no selector word is refused with the command's own message --"
rigOp '--bogus-word'
rigAssert "the command refuses it" "$rigRc:$( grep -c -F 'not a project selector' "$rigTmp/err" || printf 0 )" "1:1"
rigAssert "the registration stays as it was, three lines" "$( awk 'END { print NR ; }' "$rigReg" )" 3

echo "-- 7. a call from no member's session is refused as the command refuses it --"
( cd "$rigTmp" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
	RIG_STUBS="$rigStubs" RIG_SESSION_FN="$rigSession" \
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_SESSION_ID="$rigId" \
	bash -c '. "$RIG_STUBS" ; . "$RIG_SESSION_FN" "$@"' "$rigSession" --add-session-projects --select-projects myx.proj > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null )
rigRc=$?
rigAssert "refused, and nothing printed" "$rigRc:[$rigOut]:$( grep -c -F "a call from no member's session" "$rigTmp/err" || printf 0 )" "1:[]:1"
rigAssert "the registration is unchanged by the refusal" "$( awk 'END { print NR ; }' "$rigReg" )" 3

echo "-- 8. the tool check's enum assertion holds with the name wherever the enum ends --"
rigAssert "the enum holds both names, so it names get-session-projects wherever it ends" "$( awk '{ if ( match($0, /"enum":\[[^]]*\]/) ) { print substr($0, RSTART, RLENGTH) ; } }' "$rigWire" | grep -o -F -e '"get-session-projects"' -e '"add-session-projects"' | awk 'END { print NR ; }' )" 2

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION PROJECTS ADD TOOL CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the tool declaration and the harness dispatch of ThisSession -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_PROJECTS_ADD_TOOL: OK (%d assertions, offline)\n' "$rigPass"
