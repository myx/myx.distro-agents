#!/usr/bin/env bash
## Behavioural check on the --add-session-projects operation of DistroAgentsSession.fn.sh: a project it selects is registered
## only where the calling member's session holds Read on the project folder. The call whose project it does not hold records one
## refusal for the first unheld project and hands back a ready request, and registers nothing. Where every project is held, the
## chapter of the duty note stands first in each project's CLAUDE.md and AGENTS.md, and once in the folder
## source/<namespace>/util.repository-<namespace> where that folder exists.
## Held:
##   1. a project the session holds: rc 0, the words stand as one line of the registration, the record gains
##      mdsc-project-selector, the chapter stands in both files, and a second call prints UNCHANGED for both
##   2. a project the session does not hold: rc 1, the registration is unchanged, no new key, no chapter, one
##      refusal on record for Read and the project folder, and the error line holds REFUSAL-ID, RequestPermission
##      and the entry words to ask with
##   3. a call with one held and one unheld project: nothing is registered, one refusal only, for the unheld project
##   4. words that select no project: rc 1, nothing is done and no refusal is recorded
##   5. the old refusals still hold: no words, a word that is no selector, and a call from no member's session
##   6. AgentsToolsSessionProjectsChapter called alone: both files of a project, once in the namespace folder,
##      a namespace with no such folder is no error, a failing gate gives one WARNING, and the function prints
##      nothing on standard output and returns 0
##   7. the real HOME and the live tree are untouched: the check names the rig in every call
## Red recipe: on the base the operation registers whatever the words select, so cases 1 (no chapter), 2, 3, 4 and 6 fail.
## Offline: a rig workspace and a fake curl first on PATH, which logs each Slack call and opens no socket.
set -u
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$MDLT_ORIGIN"
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigSessionFn="$rigPackage/sh-scripts/DistroAgentsSession.fn.sh"
rigFixture="$rigPackage/sh-test/check-fixtures"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTools" ] || rigRefuse "the tool file is not at the origin this run resolves: $rigTools"
[ -f "$rigSessionFn" ] || rigRefuse "the session tool is not at the origin this run resolves: $rigSessionFn"
rigCommon="$( command -v myx.common 2> /dev/null )" || rigRefuse "no myx.common on PATH, which the project scan calls"
. "$rigFixture/rig-temp.include.sh" || exit 1
. "$rigFixture/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionProjectsRequestCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigTmp/skills"
cp "$rigFixture/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
for rigName in magic-developer ; do
	mkdir -p "$rigTmp/skills/$rigName"
	printf 'rig\n' > "$rigTmp/skills/$rigName/$rigName.basic.md"
	printf 'rig\n' > "$rigTmp/skills/$rigName/$rigName.armed.md"
done
## The rig workspace: two projects, rig/rig.alpha and rig/rig.beta; rig has a util.repository-rig folder and rigx has none.
rigWs="$rigTmp/ws"
rigData="$rigWs/DATA"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions/rig-asp" "$rigWs/.local/agents/spawned/rig-asp" \
	"$rigWs/.local/agents/pending" "$rigWs/source/rig/rig.alpha" "$rigWs/source/rig/rig.beta" \
	"$rigWs/source/rig/util.repository-rig" "$rigWs/source/rigx/rigx.alpha"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-ASP\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNERASP\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'Name: rig\n' > "$rigWs/source/rig/repository.inf"
printf 'Name: rigx\n' > "$rigWs/source/rigx/repository.inf"
printf 'Name: rig.alpha\n' > "$rigWs/source/rig/rig.alpha/project.inf"
printf 'Name: rig.beta\n' > "$rigWs/source/rig/rig.beta/project.inf"
printf 'Name: rigx.alpha\n' > "$rigWs/source/rigx/rigx.alpha/project.inf"
: > "$rigWs/.local/agents/permissions.registry"
printf '%s\t%s\t%s\t%s\t%s\n' rig-asp workspace read-write "$rigWs" workspace > "$rigWs/.local/agents/directories.registry"
printf -- '---\nsession-id: rig-asp\nspawn-id: rig-run-1\nowner: magic-developer\nhost: rig-host\nstatus: spawn-started\n---\n\n# Spawn session: rig-asp\n' \
	> "$rigWs/.local/agents/spawned/rig-asp/rig-run-1.spawn.md"
rigRec="$rigWs/.local/agents/spawned/rig-asp/rig-run-1.spawn.md"
rigOwnerBoardReady || rigRefuse "the board could not be made ready"
rigOwnerBoardWrite pending task-rig-asp.md '---\nowner: magic-developer\nparticipants: magic-developer\n---\n\n# task-rig-asp\n' || rigRefuse "the board item could not be written"
RIG_CURL_LOG="$rigTmp/curl.log"
export RIG_CURL_LOG
: > "$RIG_CURL_LOG"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHas(){ ## file, text
	[ -f "$1" ] || { printf no ; return 0 ; }
	case "$( cat "$1" )" in *"$2"*) printf yes ;; *) printf no ;; esac
}
rigCalls(){ ## method
	awk -v wantMethod="$1" '$0 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG"
}
rigRefusalCount(){ grep -l '^status: refused' "$rigWs/.local/agents/sessions/rig-asp/"refusal-*.md 2> /dev/null | grep -c . ; }
rigRefusalTargets(){ grep -h '^target: ' "$rigWs/.local/agents/sessions/rig-asp/"refusal-*.md 2> /dev/null | LC_ALL=C sort -u | tr '\n' ' ' ; }
rigChapterFirst(){ ## file -> the first `# Magic-Team duty note` line's position, or `-`
	[ -f "$1" ] || { printf '-' ; return 0 ; }
	LC_ALL=C awk '/^# Magic-Team duty note/ { print NR ; exit }' "$1"
}
rigChapterCount(){ ## file -> how many duty note headings it holds
	[ -f "$1" ] || { printf 0 ; return 0 ; }
	grep -c '^# Magic-Team duty note' "$1" 2> /dev/null || :
}
rigReg(){ cat "$rigWs/.local/agents/sessions/rig-asp/projects.selector" 2> /dev/null || printf none ; }

rigRc=0
rigOut=""
rigErr=""
rigOp(){ ## selector words...
	rigRc=0
	rigOut="$( ( cd "$rigTmp" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u harnessSessionId -u harnessAgent \
		HOME="$rigTmp/home" PATH="$rigTmp/bin:${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		MDAT_SPAWN_AGENT=magic-developer MDAT_SPAWN_SESSION_ID=rig-asp \
		bash "$rigSessionFn" --add-session-projects "$@" ) 2> "$rigTmp/err" )" || rigRc=$?
	rigErr="$( < "$rigTmp/err" )"
}
rigHold(){ ## member, target -> HOLDS <layer> or NOT-HOLDS, as the model's own function answers; rc 2 where the call itself fails
	rigHoldRc=0
	rigHoldOut="$( ( export MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDAT_DATA_ROOT="$rigData" ; . "$rigPackage/sh-lib/grants/AgentsTools.PermissionHolds.decl.include" ; AgentsToolsPermissionHolds "$1" Read "$2" rig-asp ) )" || rigHoldRc=$?
	if [ "$rigHoldRc" -ne 0 ] && [ "$rigHoldRc" -ne 1 ] ; then printf 'HOLDS <call-failed-rc-%s>' "$rigHoldRc" ; return 2 ; fi
	if [ "$rigHoldRc" -eq 0 ] ; then printf 'HOLDS %s' "${rigHoldOut%% *}" ; else printf 'NOT-HOLDS' ; fi
	return 0
}
rigGrantHeld(){ ## folder -> HOLDS <layer>: the project entry of an applied Permission set reads as held
	. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig owner writes were not loaded"
	printf 'scope: task\nitem: task-rig-asp\nsession-id: rig-asp\nparticipants: magic-developer\nentry: Read:%s/**\n' "$1" \
		> "$rigWs/.local/agents/pending/set-ask-rig-asp.set"
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u harnessSessionId -u harnessAgent \
		MDAT_SPAWN_SESSION_ID=rig-asp MDAT_SPAWN_AGENT=magic-developer MDAT_SESSION_ID=rig-asp \
		HOME="$rigTmp/home" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		bash -c 'MDSC_CMD=rig ; . "$1" ; AgentsToolsPermissionSetApply set-ask-rig-asp human-owner' rig \
			"$rigPackage/sh-lib/grants/AgentsTools.PermissionSetApply.decl.include" ) > "$rigTmp/set.out" 2>&1
	rigHold magic-developer "$1/**"
}
rigFunc(){ ## function, arguments... -- one call of a session include's function, its rc, stdout and stderr kept apart
	( export MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDAT_DATA_ROOT="$rigData" ; . "$rigPackage/sh-lib/session/AgentsTools.SessionProjects.decl.include" ; "$@" ) > "$rigTmp/func.out" 2> "$rigTmp/func.err"
	rigRc=$?
}

echo "-- 1. a project the session holds: registered, and the chapter stands in both files --"
rigAssert "control: the model answers about the ungranted read" "$( rigHold magic-developer "$rigWs/source/rig/rig.alpha" )" "NOT-HOLDS"
rigAssert "the project entry of an applied Permission set reads as held" "$( rigGrantHeld "$rigWs/source/rig/rig.alpha" )" "HOLDS set"
rigHold magic-developer "$rigWs/source/rig/rig.alpha" > /dev/null 2>&1 || rigRefuse "the Holds call itself failed -- the check's own rig is wrong, never the gate"
rigOp --select-projects rig/rig.alpha
rigAssert "rc 0" "$rigRc" 0
rigAssert "the registration holds the words as one line" "$( rigReg )" "--select-projects rig/rig.alpha"
rigAssert "the record gains the selector scope line" "$( LC_ALL=C awk -v wantField="mdsc-project-selector" -f "$rigFixture/AgentsFrontmatterValue.awk" "$rigRec" )" "--select-projects rig/rig.alpha"
rigAssert "the chapter stands first in CLAUDE.md and in AGENTS.md" "$( rigChapterFirst "$rigWs/source/rig/rig.alpha/CLAUDE.md" ):$( rigChapterFirst "$rigWs/source/rig/rig.alpha/AGENTS.md" )" "1:1"
rigFunc AgentsToolsSessionProjectsChapter rig/rig.alpha
rigOut="$( < "$rigTmp/func.out" )"
rigAssert "a second call prints nothing on standard output" "$rigOut" ""
rigAssert "and the chapter stands still in both files" "$( rigChapterFirst "$rigWs/source/rig/rig.alpha/CLAUDE.md" ):$( rigChapterFirst "$rigWs/source/rig/rig.alpha/AGENTS.md" )" "1:1"

echo "-- 2. a project the session does not hold: refused with one REFUSAL-ID, nothing registered --"
rigRegBefore="$( rigReg )"
rigOp --select-projects rig/rig.beta
rigAssert "rc 1" "$rigRc" 1
rigAssert "the registration is unchanged" "$( rigReg )" "$rigRegBefore"
rigAssert "the record gains no new key" "$( grep -c '^mdsc-project-selector: ' "$rigRec" )" 1
rigAssert "no chapter is made" "$( rigHas "$rigWs/source/rig/rig.beta/CLAUDE.md" 'Magic-Team duty note' ):$( rigHas "$rigWs/source/rig/rig.beta/AGENTS.md" 'Magic-Team duty note' )" "no:no"
rigAssert "one refusal is on record, for Read and the project folder" \
	"$( rigRefusalCount ):$( rigRefusalTargets )" "1:target: $rigWs/source/rig/rig.beta/ "
rigAssert "the error line holds REFUSAL-ID, the ask tool and the entry words to ask with" \
	"$( grep -c 'REFUSAL-ID: refusal-' "$rigTmp/err" ):$( grep -c 'RequestPermission' "$rigTmp/err" ):$( grep -c -- '--add-session-projects: REFUSED' "$rigTmp/err" ):$( grep -c -F 'Read,Grep,Glob:project:--select-projects rig/rig.beta' "$rigTmp/err" )" "1:1:1:1"

echo "-- 3. one held and one unheld project: one call, nothing registered, one refusal for the unheld only --"
rigRegBefore="$( rigReg )"
rigRefusalBefore="$( rigRefusalCount )"
rigOp --select-projects rig/rig.alpha --select-projects rig/rig.beta
rigAssert "rc 1" "$rigRc" 1
rigAssert "the registration is unchanged" "$( rigReg )" "$rigRegBefore"
rigAssert "no new key" "$( grep -c '^mdsc-project-selector: ' "$rigRec" )" 1
rigAssert "one new refusal, for the unheld project only" \
	"$(( $( rigRefusalCount ) - rigRefusalBefore )):$( rigRefusalTargets )" "1:target: $rigWs/source/rig/rig.beta/ "

echo "-- 4. words that select no project: registered as given, no refusal is recorded --"
rigPostsBefore="$( rigCalls chat.postMessage )"
rigRefusalBefore="$( rigRefusalCount )"
rigOp --select-projects rig/nope
rigAssert "rc 0" "$rigRc" 0
rigAssert "the registration gains the words as its last line" "$( rigReg | awk 'END { print ; }' )" "--select-projects rig/nope"
rigAssert "the record gains the second scope line" "$( grep -c '^mdsc-project-selector: ' "$rigRec" )" 2
rigAssert "no refusal is recorded, and nothing posted" "$(( $( rigRefusalCount ) - rigRefusalBefore )):$(( $( rigCalls chat.postMessage ) - rigPostsBefore ))" "0:0"

echo "-- 5. the old refusals still hold --"
rigOp
rigAssert "no words: refused, names the syntax" "$rigRc:$( grep -c -F 'syntax is' "$rigTmp/err" )" "1:1"
rigOp --bogus
rigAssert "a word that is no selector: refused" "$rigRc:$( grep -c -F 'not a project selector' "$rigTmp/err" )" "1:1"
rigOut="$( ( cd "$rigTmp" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u harnessSessionId -u harnessAgent \
	HOME="$rigTmp/home" PATH="$rigTmp/bin:${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
	bash "$rigSessionFn" --add-session-projects --select-projects rig/rig.alpha ) 2> "$rigTmp/err" )" || rigRc=$?
rigErr="$( < "$rigTmp/err" )"
rigAssert "a call from no member's session is refused, nothing printed" \
	"$rigRc:[$rigOut]:$( grep -c -F "a call from no member's session" "$rigTmp/err" )" "1:[]:1"

echo "-- 6. the chapter function called alone --"
rigOut="$( rigFunc AgentsToolsSessionProjectsChapter rig/rig.beta rigx/rigx.alpha )"
rigAssert "the chapter stands in both files of each project, once each" \
	"$( rigChapterFirst "$rigWs/source/rig/rig.beta/CLAUDE.md" ):$( rigChapterFirst "$rigWs/source/rig/rig.beta/AGENTS.md" ):$( rigChapterFirst "$rigWs/source/rigx/rigx.alpha/CLAUDE.md" ):$( rigChapterFirst "$rigWs/source/rigx/rigx.alpha/AGENTS.md" )" "1:1:1:1"
rigAssert "it stands once in the namespace folder that exists, and not in the one that does not" \
	"$( rigChapterFirst "$rigWs/source/rig/util.repository-rig/CLAUDE.md" ):$( rigChapterCount "$rigWs/source/rig/util.repository-rig/CLAUDE.md" ):$( rigHas "$rigWs/source/rigx/util.repository-rigx/CLAUDE.md" 'Magic-Team duty note' )" "1:1:no"
rigAssert "it prints nothing on standard output" "[$rigOut]" "[]"
rigAssert "a namespace with no such folder is no error: rc 0" "$( rigFunc AgentsToolsSessionProjectsChapter rig/rig.alpha ; printf '%s' "$rigRc" )" "0"
rigOut="$( rigFunc AgentsToolsSessionProjectsChapter rig/rig.alpha )"
rigAssert "called twice on one project it stays silent and stands in both files" "[$rigOut]:$( rigChapterFirst "$rigWs/source/rig/rig.alpha/CLAUDE.md" ):$( rigChapterFirst "$rigWs/source/rig/rig.alpha/AGENTS.md" )" "[]:1:1"
rigFunc bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionProjects.decl.include" ; AgentsToolsDutyNote() { echo "⛔ ERROR: rig: the gate cannot write" >&2 ; return 1 ; } ; AgentsToolsSessionProjectsChapter rig/rig.alpha'
rigAssert "a failing gate gives one WARNING line per file, and the function returns 0 printing nothing" \
	"$rigRc:$( grep -c '🙋 WARNING' "$rigTmp/func.err" ):[$rigOut]" "0:4:[]"

echo "-- 7. the real HOME and the live tree are untouched --"
rigAssert "every write of the run stayed in the rig: the source folders hold no link out of them" "$( find "$rigWs/source" -type l 2> /dev/null | grep -c . )" "0"
rigPackageFromOrigin="live"
case "$rigPackage" in "$rigOrigin"/myx/myx.distro-agents) rigPackageFromOrigin="rig" ;; esac
rigAssert "the check reads its package from the rig origin it named" "$rigPackageFromOrigin" "rig"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION PROJECTS REQUEST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  fix:  the --add-session-projects gate and the chapter function in sh-lib/session/ -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_PROJECTS_REQUEST: OK (%d assertions, offline)\n' "$rigPassCount"
