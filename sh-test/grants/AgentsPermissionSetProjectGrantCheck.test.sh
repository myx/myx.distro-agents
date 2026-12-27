#!/usr/bin/env bash
## Behavioural check on the registration an approved Permission set makes: each `project: <words>` line of an allowed set is
## registered once in the set's session, and each selected project gets the duty note chapter.
## Held:
##   1. an applied set with one project entry registers its words as one line, and the chapter stands first in both files
##   2. a second apply adds no second line
##   3. two project entries give one line each, in the order of the set
##   4. a set with no project entry registers nothing and says nothing about projects
##   5. a registration that cannot be written is one WARNING line, and the apply still returns 0 with its GRANT line
##   6. a set that is asked and not applied registers nothing
## Offline: a rig workspace and data root, a fake curl and a ps of the rig's own runs first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$MDLT_ORIGIN"
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigFixture="$rigPackage/sh-test/check-fixtures"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigTools" ] || rigRefuse "the tool file is not at the origin this workspace resolves: $rigTools"
rigCommon="$( command -v myx.common 2> /dev/null )" || rigRefuse "no myx.common on PATH, which the project scan calls"
. "$rigFixture/rig-temp.include.sh" || exit 1
. "$rigFixture/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionSetProjectGrantCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home"
cp "$rigFixture/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
cp "$rigFixture/permission-holds.ps.stub.sh" "$rigTmp/bin/ps" || rigRefuse "the ps fixture is missing from the package"
chmod +x "$rigTmp/bin/curl" "$rigTmp/bin/ps"
RIG_PS_REAL="$( command -v ps )" || rigRefuse "no ps on PATH to hand the other calls to"
RIG_PS_LIST="$rigTmp/ps.list"
: > "$RIG_PS_LIST"
export RIG_PS_REAL RIG_PS_LIST
rigPath="$rigTmp/bin:${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin"
PATH="$rigPath"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

rigWs="$rigTmp/ws"
rigData="$rigWs/DATA"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned/rig-set" \
	"$rigWs/source/rig/rig.alpha" "$rigWs/source/rig/rig.beta"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'Name: rig\n' > "$rigWs/source/rig/repository.inf"
printf 'Name: rig.alpha\n' > "$rigWs/source/rig/rig.alpha/project.inf"
printf 'Name: rig.beta\n' > "$rigWs/source/rig/rig.beta/project.inf"
: > "$rigWs/.local/agents/permissions.registry"
printf '%s\t%s\t%s\t%s\t%s\n' rig-ws workspace read-write "$rigWs" workspace > "$rigWs/.local/agents/directories.registry"
printf -- '---\nsession-id: rig-set\nspawn-id: rig-set\nowner: magic-coordinator\nhost: rig-host\nstatus: spawn-started\n---\n\n# Spawn session\n' \
	> "$rigWs/.local/agents/spawned/rig-set/rig-set.spawn.md"
rigOwnerBoardWrite running "task-rig-set.md" -- '---\nstatus: task\nowner: magic-developer\n---\n\n# task-rig-set\n' || rigRefuse "the board item could not be written"
printf -- '---\nstatus: dispatch-started\nowner: magic-developer\nsession-id: rig-set\ntracks: task-rig-set\n---\n\n# dispatch\n' \
	| rigOwnerBoardPut running "dispatch-rig-set.md"
RIG_CURL_LOG="$rigTmp/curl.log"
export RIG_CURL_LOG
: > "$RIG_CURL_LOG"

## One set asked through the real request operation: the pending id as rigSetId.
rigSetId=""
rigAsk(){ ## entry words...
	local askEntry askArgs=()
	for askEntry in "$@" ; do askArgs+=( --entry "$askEntry" ) ; done
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SESSION_ID \
		MDAT_SPAWN_SESSION_ID=rig-set MDAT_SPAWN_AGENT=magic-coordinator \
		HOME="$rigTmp/home" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" RIG_SCENARIO="$rigTmp" \
		bash "$rigTools" --request-permission-set --team-member magic-coordinator dispatch-rig-set "${askArgs[@]}" \
		--scope task --session-id rig-set --participant magic-coordinator ) > "$rigTmp/ask.out" 2> "$rigTmp/ask.err"
	rigSetId="$( sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/ask.out" )"
	[ -n "$rigSetId" ] || rigRefuse "the set could not be asked: $( head -c 400 "$rigTmp/ask.err" )"
}
## The apply, as the allow path calls it: its rc as rigRc.
rigRc=0
rigApply(){
	rigRc=0
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SESSION_ID MDAT_SPAWN_SESSION_ID=rig-set MDAT_SPAWN_AGENT=magic-coordinator \
		HOME="$rigTmp/home" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" RIG_SCENARIO="$rigTmp" \
		bash -c 'MDSC_CMD=rig ; . "$1" || exit 9 ; AgentsToolsPermissionSetApply "$2" human-owner' rig \
		"$rigPackage/sh-lib/grants/AgentsTools.PermissionSetApply.decl.include" "$rigSetId" ) > "$rigTmp/apply.out" 2> "$rigTmp/apply.err" || rigRc=$?
}
rigFolder="" rigReg=""
rigFindReg(){
	rigReg="$( find "$rigWs/.local/agents/sessions" -name projects.selector 2> /dev/null | head -1 )"
}
rigRegText(){ rigFindReg ; [ -n "$rigReg" ] && cat "$rigReg" || printf none ; }
rigChapterFirst(){ ## file -> the first duty note heading's line, or `-`
	[ -f "$1" ] || { printf '-' ; return 0 ; }
	LC_ALL=C awk '/^# Magic-Team duty note/ { print NR ; exit }' "$1"
}

echo "-- 6. a set asked and not applied registers nothing --"
rigAsk 'Read:project:--select-projects rig/rig.alpha'
rigAssert "nothing is registered before the answer" "$( rigRegText ):$( rigChapterFirst "$rigWs/source/rig/rig.alpha/CLAUDE.md" )" "none:-"

echo "-- 1. an applied set registers its project words --"
rigApply
rigAssert "rc 0 with the GRANT line" "$rigRc:$( grep -c '^GRANT: set ' "$rigTmp/apply.out" )" "0:1"
rigAssert "the registration holds the words as one line" "$( rigRegText )" "--select-projects rig/rig.alpha"
rigAssert "the chapter stands first in both files" "$( rigChapterFirst "$rigWs/source/rig/rig.alpha/CLAUDE.md" ):$( rigChapterFirst "$rigWs/source/rig/rig.alpha/AGENTS.md" )" "1:1"

echo "-- 2. a second apply adds no second line --"
rigApply
rigAssert "rc 0, and the line stands once" "$rigRc:$( rigRegText )" "0:--select-projects rig/rig.alpha"

echo "-- 4. a set with no project entry says nothing about projects --"
rigAsk "Read:$rigWs/source/rig/rig.beta/project.inf"
rigApply
rigAssert "rc 0, the registration as it was" "$rigRc:$( rigRegText )" "0:--select-projects rig/rig.alpha"
rigAssert "no chapter and no word about projects" "$( rigChapterFirst "$rigWs/source/rig/rig.beta/CLAUDE.md" ):$( grep -c 'not registered' "$rigTmp/apply.err" )" "-:0"

echo "-- 3. two project entries give one line each, in order --"
rigAsk 'Grep:project:--select-projects rig/rig.beta' 'Glob:project:--select-projects rig/rig.alpha --select-projects rig/rig.beta'
rigApply
rigAssert "three lines, the new ones in the set's order" "$rigRc:$( rigRegText | tr '\n' '|' )" \
	"0:--select-projects rig/rig.alpha|--select-projects rig/rig.beta|--select-projects rig/rig.alpha --select-projects rig/rig.beta|"

echo "-- 5. a registration that cannot be written warns, and the grants stand --"
rigFindReg
[ -n "$rigReg" ] || rigReg="$rigWs/.local/agents/sessions/rig-set/projects.selector"
rigFolder="${rigReg%/*}"
rm -f -- "$rigReg"
chmod a-w "$rigFolder"
rigSetId="$( sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/ask.out" )"
rigApply
chmod u+w "$rigFolder"
rigAssert "rc 0 with the GRANT line" "$rigRc:$( grep -c '^GRANT: set ' "$rigTmp/apply.out" )" "0:1"
rigAssert "one WARNING line for each unregistered entry" "$( grep -c 'WARNING.*not registered' "$rigTmp/apply.err" )" 2

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ PERMISSION SET PROJECT GRANT CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the registration step of sh-lib/grants/AgentsTools.PermissionSetApply.decl.include -- never the assertion" >&2
	exit 1
fi
printf 'PERMISSION_SET_PROJECT_GRANT: OK (%d assertions, offline)\n' "$rigPass"
