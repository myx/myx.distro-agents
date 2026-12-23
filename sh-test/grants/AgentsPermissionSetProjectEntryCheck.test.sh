#!/usr/bin/env bash
## Behavioural check on the project entry of a Permission set: `<Tool>[,<Tool>...]:project:<selector words>`,
## and `project:<selector words>` with no tool named, makes one entry `<Tool>:$MMDAPP/source/<project id>/**`
## for each project the selector words select.
## Held:
##   1. a project entry gives the same project ids and paths as a direct ListDistroProjects run of the same words
##   2. words that select no project are a CORRECTION (rc 6) that names the words, and nothing is asked; a selection that
##      fails is rc 1 with the facility's own error, and nothing is asked
##   3. a set with a path entry and a project entry asks once, and keeps the words in a `project: <words>` line
##   4. an entry with no tool named asks the floor read tools Read, Grep and Glob
##   5. the entry is in `--help-syntax --request-permission-set` and in the RequestPermission declaration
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
for rigNeed in magic-tester magic-developer magic-coordinator ; do
	[ -r "${MDAT_SKILLSET_ROOT:-}/$rigNeed/$rigNeed.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigNeed"
done
rigCommon="$( command -v myx.common 2> /dev/null )" || rigRefuse "no myx.common on PATH, which the project scan calls"
. "$rigFixture/rig-temp.include.sh" || exit 1
. "$rigFixture/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionSetProjectEntryCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home"
cp "$rigFixture/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
cp "$rigFixture/permission-holds.ps.stub.sh" "$rigTmp/bin/ps" || rigRefuse "the ps fixture is missing from the package"
chmod +x "$rigTmp/bin/ps"
RIG_PS_REAL="$( command -v ps )" || rigRefuse "no ps on PATH to hand the other calls to"
RIG_PS_LIST="$rigTmp/ps.list"
: > "$RIG_PS_LIST"
export RIG_PS_REAL RIG_PS_LIST
rigPath="$rigTmp/bin:${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin"
PATH="$rigPath"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH, so this check would read the host's process list"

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
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	case "$( cat "$1" )" in *"$2"*) printf yes ;; *) printf no ;; esac
}
rigLine(){ ## file, line -> how many lines of the file are that text
	awk -v wantLine="$2" '$0 == wantLine { hitCount++ ; } END { print hitCount + 0 ; }' "$1" 2> /dev/null
}
rigCalls(){ ## method
	awk -v wantMethod="$1" '$0 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG"
}

## The rig workspace: two source projects for the selector, the session rig-set with its spawns, a task item.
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
rigSetRecord(){ ## spawn id, owner, host
	printf -- '---\nsession-id: rig-set\nspawn-id: %s\nowner: %s\nhost: %s\nstatus: spawn-started\n---\n\n# Spawn session\n' \
		"$1" "$2" "$3" > "$rigWs/.local/agents/spawned/rig-set/$1.spawn.md"
}
rigSetRecord rig-set magic-coordinator rig-host-a
rigSetRecord rig-set-dev magic-developer rig-host-b
rigSetRecord rig-set-tester magic-tester rig-host-c
rigOwnerBoardWrite running "task-rig-set.md" -- '---\nstatus: task\nowner: magic-developer\n---\n\n# Fix the vars loader\n\nThe loader drops a variable whose value holds an equals sign.\n'
printf -- '---\nstatus: dispatch-started\nowner: magic-developer\nsession-id: rig-set\ntracks: task-rig-set\n---\n\n# Spawn-proxy dispatch: magic-developer\n\n## Brief\n\nthe brief of the dispatch.\n' \
	| rigOwnerBoardPut running "dispatch-rig-set.md"
RIG_CURL_LOG="$rigTmp/curl.log"
export RIG_CURL_LOG
: > "$RIG_CURL_LOG"

## One team operation as RIG_OP_AGENT in session RIG_OP_SESSION; out and err kept.
RIG_OP_AGENT=""
RIG_OP_SESSION=""
rigOp(){
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID \
		${RIG_OP_SESSION:+MDAT_SPAWN_SESSION_ID="$RIG_OP_SESSION"} ${RIG_OP_AGENT:+MDAT_SPAWN_AGENT="$RIG_OP_AGENT"} \
		HOME="$rigTmp/home" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" RIG_SCENARIO="$rigTmp" \
		bash "$rigTools" "$@" ) > "$rigTmp/op.out" 2> "$rigTmp/op.err"
}
## One set request as the coordinator, whatever comes of it: its rc as rigRc, the asked set as rigSetFile.
rigRc=0
rigSetFile=""
rigSetTry(){ ## item, request options...
	RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-set
	rigRc=0
	rigOp --request-permission-set --team-member magic-coordinator "$@" || rigRc=$?
	RIG_OP_AGENT="" RIG_OP_SESSION=""
	rigSetFile="$rigWs/.local/agents/pending/$( sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out" ).set"
}
rigPendingCount(){ ls "$rigWs/.local/agents/pending" 2> /dev/null | grep -c . ; }
rigSetThree=( --participant magic-coordinator --participant magic-tester )
## A direct ListDistroProjects run of the selector words, as the tooling runs it: the project ids, one a line.
rigSelectIds(){ ## selector words...
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include" || exit 1
AgentsContext --distro-from-source || exit 1
Require ListDistroProjects || :
Distro ListDistroProjects "$@" < /dev/null' rig "$@" ) 2> /dev/null | awk 'NF && !seen[$0]++'
}
rigWantedEntries(){ ## tool, ids on stdin -> the entries those ids give, sorted
	local wantedTool="$1" wantedId
	while IFS= read -r wantedId ; do
		[ -n "$wantedId" ] || continue
		printf '%s:%s/source/%s/**\n' "$wantedTool" "$rigWs" "$wantedId"
	done | LC_ALL=C sort
}
rigRecordEntries(){ ## set file -> its non-empty entry lines, sorted
	LC_ALL=C sed -n 's/^entry: //p' "$1" | LC_ALL=C sort
}

echo "-- 1. a project entry resolves to the same project ids and paths as the direct selector run --"
rigAlphaIds="$( rigSelectIds --select-projects rig/rig.alpha )"
rigAssert "control: the direct selector run names one project" "$rigAlphaIds" "rig/rig.alpha"
rigSetTry dispatch-rig-set --entry 'Read:project:--select-projects rig/rig.alpha' --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "asked: rc 0 and one post" "$rigRc:$( rigCalls chat.postMessage ):$( grep -c '^PERMISSION-SET: asked ' "$rigTmp/op.out" )" "0:1:1"
rigAssert "one entry, for the project the direct run names" "$( rigRecordEntries "$rigSetFile" )" "$( printf '%s\n' "$rigAlphaIds" | rigWantedEntries Read )"
rigAssert "the words are kept in the record as project: <words>" "$( rigLine "$rigSetFile" 'project: --select-projects rig/rig.alpha' )" "1"
rigPairIds="$( rigSelectIds --select-projects rig/rig.alpha --select-projects rig/rig.beta )"
rigAssert "control: the direct run with both ids names both projects" "$( printf '%s\n' "$rigPairIds" | LC_ALL=C sort | tr '\n' ' ' )" "rig/rig.alpha rig/rig.beta "
rigSetTry dispatch-rig-set --entry 'Grep:project:--select-projects rig/rig.alpha --select-projects rig/rig.beta' --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "two projects selected: an entry for each, at the paths the direct run gives" "$( rigRecordEntries "$rigSetFile" )" "$( printf '%s\n' "$rigPairIds" | rigWantedEntries Grep )"

echo "-- 2. words that select no project are refused, naming the words --"
rigPostsBefore="$( rigCalls chat.postMessage )"
rigPendingBefore="$( rigPendingCount )"
rigSetTry dispatch-rig-set --entry 'Read:project:--select-projects rig/nope' --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "rc 6, nothing posted or recorded, and the first word on stderr is CORRECTION" \
	"$rigRc:$( rigCalls chat.postMessage ):$(( $( rigPendingCount ) - rigPendingBefore )):$( grep -c '^CORRECTION: ' "$rigTmp/op.err" )" "6:$rigPostsBefore:0:1"
rigAssert "the CORRECTION names the words" "$( rigHas "$rigTmp/op.err" '--select-projects rig/nope' )" "yes"
rigSetTry dispatch-rig-set --entry 'Read:project:--no-such-selector-word' --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "a selection that fails is no answer of 'selects no project': rc 1, nothing posted, no CORRECTION, the facility's own error is on stderr" \
	"$rigRc:$( rigCalls chat.postMessage ):$( grep -c '^CORRECTION: ' "$rigTmp/op.err" ):$( rigHas "$rigTmp/op.err" 'invalid option (--no-such-selector-word)' )" "1:$rigPostsBefore:0:yes"
rigSetTry dispatch-rig-set --entry 'project:' --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "an entry with no selector words is refused too" "$rigRc:$( rigCalls chat.postMessage ):$( grep -c '^CORRECTION: ' "$rigTmp/op.err" )" "6:$rigPostsBefore:1"
rigSetTry dispatch-rig-set --entry 'Raed:project:--select-projects rig/rig.alpha' --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "a tool the permission model does not know is refused, as any entry is" \
	"$rigRc:$( rigCalls chat.postMessage ):$( rigHas "$rigTmp/op.err" "names a tool the permission model does not know: 'Raed'" )" "6:$rigPostsBefore:yes"

echo "-- 3. a set with a path entry and a project entry asks once --"
rigPostsBefore="$( rigCalls chat.postMessage )"
rigSetTry dispatch-rig-set --entry "Read:$rigWs/source/rig/rig.beta/MAGIC.md" --entry 'Edit:project:--select-projects rig/rig.beta' --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "rc 0 and one post for both entries" "$rigRc:$( rigCalls chat.postMessage )" "0:$(( rigPostsBefore + 1 ))"
rigAssert "the record holds both entries and the project words line" \
	"$( rigLine "$rigSetFile" "entry: Read:$rigWs/source/rig/rig.beta/MAGIC.md" ):$( rigLine "$rigSetFile" "entry: Edit:$rigWs/source/rig/rig.beta/**" ):$( rigLine "$rigSetFile" 'project: --select-projects rig/rig.beta' ):$( rigRecordEntries "$rigSetFile" | grep -c . )" "1:1:1:2"

echo "-- 4. an entry with no tool named asks the floor read tools --"
rigSetTry dispatch-rig-set --entry 'project:--select-projects rig/rig.alpha' --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "rc 0 and one post" "$rigRc:$( grep -c '^PERMISSION-SET: asked ' "$rigTmp/op.out" )" "0:1"
rigAssert "Read, Grep and Glob on the project folder, and no other tool" \
	"$( rigLine "$rigSetFile" "entry: Read:$rigWs/source/rig/rig.alpha/**" ):$( rigLine "$rigSetFile" "entry: Grep:$rigWs/source/rig/rig.alpha/**" ):$( rigLine "$rigSetFile" "entry: Glob:$rigWs/source/rig/rig.alpha/**" ):$( rigRecordEntries "$rigSetFile" | grep -c . )" "1:1:1:3"

echo "-- 5. the help syntax and the tool declaration carry the entry --"
( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID \
	HOME="$rigTmp/home" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
	bash "$rigTools" --help-syntax --request-permission-set ) > "$rigTmp/help.out" 2> "$rigTmp/help.err"
rigAssert "--help-syntax --request-permission-set names the project entry" \
	"$( rigHas "$rigTmp/help.err" 'project:<selector words>' ):$( rigHas "$rigTmp/help.out" '--request-permission-set' )" "yes:no"
rigAssert "the RequestPermission declaration names it too" \
	"$( grep -c -F 'project:<selector words>' "$rigPackage/sh-lib/harness/AgentsHarnessTools.json" )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION SET PROJECT ENTRY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PERMISSION_SET_PROJECT_ENTRY: OK (%d assertions, offline)\n' "$rigPassCount"
