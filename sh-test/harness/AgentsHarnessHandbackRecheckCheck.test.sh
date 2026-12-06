#!/usr/bin/env bash
## Behavioural check on the handback's recheck: a run whose routine says `handback-recheck: yes` has its handback turned
## back with its task, the references its routine names, the maker's and the reviewer's question, and the value recheck_confirmed must
## carry. Only that value lets the handback through, so the value can be known only from the refusal. Through the real
## SubagentHandback tool and a Slack-shaped fake curl that opens no socket. Held:
##   1. a first handback is turned back: RECHECK, the routine's references, both questions, a value, and nothing posted
##   2. a value the refusal did not give is turned back again, naming the same value, and nothing is posted
##   3. the value the refusal gave lets the same handback through, and it is posted
##   4. control: a routine with no `handback-recheck: yes` is not turned back
## Offline: a rig workspace, a fake curl, and a skillset of this rig's own; no network is reached.
## MDAT_SPAWN_CALLER_WAITS=true is in the rig call on purpose. A delivered handback otherwise
## parks the run with a sleeper behind it, and the slot keeper fails the whole check for leaked
## processes although every assertion passed. MDAT_DISMISSED_END_GRACE=0 sits beside it because
## this rig's run reports to nobody, so it ends on its report: the grace a dismissal waits for has
## no one to wait for here, and its sleeper is the second thing the slot keeper catches.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigPkg="${rigHere%/sh-lib}"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigTest="$rigPkg/sh-test"
rigMember="rig-helper"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigHarness" "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTest/check-fixtures/rig-temp.include.sh" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessHandbackRecheckCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigSkills="$rigTmp/skills"
rigScen="$rigTmp/scenario"
rigWs="$rigScen/ws"
rigThread="CSESS001:1700000002.000202"
mkdir -p "$rigSkills/$rigMember" "$rigSkills/magic-coordinator" "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned/child-folder" "$rigTmp/bin" "$rigTmp/home/.agents/magic-team" || exit 1
printf '%s\n' "$rigMember" > "$rigSkills/$rigMember/$rigMember.basic.md"
printf 'magic-coordinator\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
## Two routines of the rig member: one asks for the recheck, one does not.
printf -- '---\ntype: routine\nhandback-recheck: yes\nreferences: %s/reference/rig-rules.md\n---\n# rig recheck routine\n' "$rigMember" > "$rigSkills/$rigMember/$rigMember.recheck.routine.md"
mkdir -p "$rigSkills/$rigMember/reference" && printf '# rig rules\n' > "$rigSkills/$rigMember/reference/rig-rules.md" || exit 1
printf -- '---\ntype: routine\n---\n# rig plain routine\n' > "$rigSkills/$rigMember/$rigMember.plain.routine.md"
## The members registry the routine lookup reads (AgentsToolsTeamMemberDirectoryText): the rig member's folder.
printf '%s\t%s\n' "$rigMember" "$rigSkills/$rigMember" "magic-coordinator" "$rigSkills/magic-coordinator" > "$rigTmp/home/.agents/magic-team/members.registry"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' \
	> "$rigWs/.local/.agents/magic-team.agent.env"
printf '%s\n' 'magic-coordinator 🐭 Magic Vane dispatchr' "$rigMember 🔬 Vera Sharpe bugsniff" > "$rigWs/.local/agents/team-members-names.registry"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
printf '#!/bin/sh\nshift\nexec "$@"\n' > "$rigTmp/bin/timeout"
chmod +x "$rigTmp/bin/timeout"
PATH="$rigTmp/bin:/usr/bin:/bin"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
RIG_CURL_LOG="$rigScen/curl.log"
export RIG_CURL_LOG
: > "$RIG_CURL_LOG"
rigRecord="$rigWs/.local/agents/spawned/child-folder/rig-child-id.spawn.md"
rigRoutine(){ ## the routine file name the run's record names
	printf -- '---\nspawn-id: rig-child-id\nparent-spawn-id: none\nsession-thread: %s\nowner: %s\nroutine: %s\nreports-to: none\n---\n' "$rigThread" "$rigMember" "$1" > "$rigRecord"
}

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCall(){ ## the extra JSON fields, the outcome (default: the work is done) -- the send refuses one text twice to one thread, so each section says its own
	rm -f "$rigScen"/post.* 2>/dev/null || :
	( cd "$rigWs" && printf '{"outcome":"%s"%s}' "${2:-the work is done}" "${1:-}" | \
		env -u MDAT_DATA_ROOT -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
		RIG_SCENARIO="$rigScen" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SESSION_THREAD="$rigThread" \
		MDAT_SPAWN_SESSION_ID=rig-child-id MDAT_SPAWN_AGENT="$rigMember" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_CALLER_WAITS=true MDAT_DISMISSED_END_GRACE=0 HOME="$rigTmp/home" \
		bash "$rigHarness" --intern-tool SubagentHandback > "$rigScen/tool.out" 2> "$rigScen/tool.err" )
}
rigTurnedBack(){ LC_ALL=C grep -c '^RECHECK: ' "$rigScen/tool.out" 2>/dev/null ; }
rigValue(){ LC_ALL=C sed -n 's/.*recheck_confirmed set to \([A-Za-z0-9-]*\).*/\1/p' "$rigScen/tool.out" 2>/dev/null | sed -n 1p ; }
rigPosts(){ LC_ALL=C ls "$rigScen"/post.* 2>/dev/null | LC_ALL=C awk 'END { print NR + 0 ; }' ; }

echo "-- 1. a first handback of a routine that asks for the recheck is turned back --"
rigRoutine "$rigMember.recheck.routine.md"
rigCall ''
rigAssert "the handback is turned back"                    "$( rigTurnedBack )" "1"
rigAssert "it names the references its routine declares" "$( LC_ALL=C grep -c -F "$rigMember/reference/rig-rules.md" "$rigScen/tool.out" )" "1"
rigAssert "it asks the maker's question and the reviewer's question" \
	"$( LC_ALL=C grep -c -F 'honestly use and obey the task, the rules and these references' "$rigScen/tool.out" ):$( LC_ALL=C grep -c -F 'honestly a high-quality implementation of the task and its goal' "$rigScen/tool.out" )" "1:1"
rigFirst="$( rigValue )"
rigAssert "it names the value recheck_confirmed must carry" "$( [ -n "$rigFirst" ] && printf yes || printf no )" "yes"
rigAssert "and nothing was posted"                         "$( rigPosts )" "0"

echo "-- 2. a value the refusal did not give is turned back again --"
rigCall ',"recheck_confirmed":"yes, I checked"'
rigAssert "the handback is turned back again"              "$( rigTurnedBack )" "1"
rigAssert "naming the same value"                          "$( rigValue )" "$rigFirst"
rigAssert "and nothing was posted"                         "$( rigPosts )" "0"

echo "-- 3. the value the refusal gave lets the handback through --"
rigCall ",\"recheck_confirmed\":\"$rigFirst\""
rigAssert "the handback is not turned back"                "$( rigTurnedBack )" "0"
rigAssert "and it is posted"                               "$( rigPosts )" "1"

echo "-- 4. control: a routine that does not ask for the recheck --"
rigRoutine "$rigMember.plain.routine.md"
rigCall '' "the plain routine's work is done"
rigAssert "a plain routine's handback is not turned back"  "$( rigTurnedBack )" "0"
rigAssert "and it is posted"                               "$( rigPosts )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS HANDBACK RECHECK CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_HANDBACK_RECHECK: OK (%d assertions, offline)\n' "$rigPassCount"
