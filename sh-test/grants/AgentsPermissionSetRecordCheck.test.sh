#!/usr/bin/env bash
## Behavioural check on S21.20: a permission-set ask that POSTS always leaves its pending record,
## so an answer has somewhere to arrive. Run through --intern-tool, the path the myx.distro MCP
## uses, against a Slack-shaped fake curl that opens no socket.
##   1. the owner's conversation is known only by its channel id, and his account cannot be named:
##      the post lands and the record is created, asked of human-owner by its member name.
##   2. control: with his account resolvable, the same instrument sees the same record, so the
##      five words "record was created" are not printed by a rig that never writes one.
##   3. control: a rig whose conversation is unknown posts nothing, and says so -- never a record
##      without a post.
##   4. a set with project entries shows, in its post, one line of the selector words per project
##      entry, before the paths of the selected projects, and the post filled again from the record
##      holds the same lines; a set with no project entry shows no such line.
## Offline: HOME, the workspace, the board and the skillset are fixtures; a fake curl and a fake
## ps are first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents"
rigHarness="$rigHere/sh-lib/harness/AgentsUniversalHarness.sh"
rigFixture="$rigHere/sh-test/check-fixtures/harness-ask-forms.curl.stub.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -f "$rigFixture" ] || rigRefuse "the fake curl fixture is missing from the package"
[ -r "${MDAT_SKILLSET_ROOT:-}/magic-tester/magic-tester.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold magic-tester, so the tool would have no identity to send under"

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionSetRecordCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap '[ "${KEEP:-}" = 1 ] || { chmod -R u+w "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp" ; }' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigFixture" "$rigTmp/bin/curl" || rigRefuse "the fake curl could not be copied"
chmod +x "$rigTmp/bin/curl"
printf '#!/bin/sh\nexit 0\n' > "$rigTmp/bin/ps"
chmod +x "$rigTmp/bin/ps"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"

rigMember="magic-tester"
rigItem="dispatch-20261102T0700Z-rig-set-record"
rigRefusal="refusal-00000000-0000-4000-8000-000000000105"
rigCase="" rigWs="" rigPost=0 rigRecord=0 rigOut=""

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## One rig of its own: a workspace, a board item, a refusal record, and the team channels as the
## case says. `owner` is what SLACK_CHANNEL_HUMAN_OWNER holds, empty for the third case.
rigStart(){ ## case name, the owner setting
	rigCase="$rigTmp/$1"
	rigWs="$rigCase/ws"
	rigOut="$rigCase/out"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions/rig-set-record"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=%s\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' "$2" \
		> "$rigWs/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
	printf '%s\t%s\t%s\t%s\t%s\n' rig-ws workspace read-write "$rigWs" \
		> "$rigWs/.local/agents/directories.registry"
	printf -- '---\nstatus: dispatch-started\nowner: %s\nsession-id: rig-set-record\n---\n\n# The rig needs its report folder\n' "$rigMember" \
		| rigOwnerData="$rigCase/data" rigOwnerBoardPut running "$rigItem.md"
	printf -- '---\nstatus: refused\nowner: %s\nsession-id: rig-set-record\ntool: Write\ntarget: /dev/null/rig-set-record/out/one.txt\nrefused-at: 2026-11-02 09:00 +0200\n---\n\n# Refused\n\nERROR: path not in the allowed write-root set: /dev/null/rig-set-record/out/one.txt\n' "$rigMember" \
		> "$rigWs/.local/agents/sessions/rig-set-record/$rigRefusal.md"
	RIG_CURL_LOG="$rigCase/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
}

## The ask, through the harness: a set of one entry, for the task. An ask nobody answers waits by
## design, so the call is read by what it left on disk -- its record and its post -- and never by
## its exit. The post, the record and its `.set` sidecar are made before the wait, so the loop
## waits for the sidecar, the last of them, then ends the call.
rigAsk(){ ## further entries, as a JSON list fragment starting with a comma, or nothing
	local askPid askLeft=90 settleLeft=10
	(
		cd "$rigWs" && printf '%s' '{"refusal_id":"'"$rigRefusal"'","reason":"the rig writes its report there","task_ref":"the report rework, '"$rigItem"'","entries":["Write,Read:/dev/null/rig-set-record/out/**"'"${1:-}"']}' \
			| env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_THREAD \
				MDAT_DATA_ROOT="$rigCase/data" MDAT_SPAWN_SESSION_ID="rig-set-record" RIG_SCENARIO="$rigCase" MMDAPP="$rigWs" \
				MDAT_SPAWN_AGENT="$rigMember" MDAT_SKILLSET_ROOT="$MDAT_SKILLSET_ROOT" MDAT_WORKSPACE_MODE=team-rig \
				MDAT_WAIT_REMIND=off MDAT_HARNESS_WAIT_TIMEOUT=1 MDLT_ORIGIN="${MDLT_ORIGIN:?}" \
				bash "$rigHarness" --intern-tool RequestPermission --access-read-root "$rigWs" --access-write-root "$rigWs"
	) > "$rigOut" 2> "$rigCase/err" &
	askPid=$!
	rigProcNote "$askPid"
	while [ "$askLeft" -gt 0 ] ; do
		kill -0 "$askPid" 2>/dev/null || break
		[ -z "$( find "$rigWs/.local/agents/pending" -maxdepth 1 -name '*.set' 2>/dev/null )" ] || break
		[ ! -s "$rigOut" ] || break
		sleep 1 ; askLeft=$(( askLeft - 1 ))
	done
	if kill -0 "$askPid" 2>/dev/null ; then
		## The sidecar is seen as it opens: its lines are given time to land.
		sleep 1
		rigProcSignalWithChildren TERM "$askPid" 2> /dev/null ; sleep 1 ; rigProcSignalWithChildren KILL "$askPid" 2> /dev/null
	fi
	wait "$askPid" 2>/dev/null || :
	## A record written as the call was ended is still this call's: the settle waits for the file.
	while [ "$settleLeft" -gt 0 ] ; do
		[ -z "$( rigRecordFiles )" ] || break
		[ -n "$( LC_ALL=C grep -c . "$rigOut" 2>/dev/null | awk '{ print ( $1 > 0 ? "said" : "" ) ; }' )" ] || { sleep 1 ; settleLeft=$(( settleLeft - 1 )) ; continue ; }
		break
	done
	rigPost="$( grep -c '^chat.postMessage$' "$RIG_CURL_LOG" 2>/dev/null )"
	rigRecord="$( rigRecordFiles | grep -c . )"
}
## The pending records of the case's workspace, one path a line.
rigRecordFiles(){
	find "$rigWs/.local/agents/pending" -maxdepth 1 -name '*.md' 2>/dev/null
}
## The rig gains two source projects for the selector words, made as the project entry check makes them.
rigAddProjects(){
	mkdir -p "$rigWs/source/rig/rig.alpha" "$rigWs/source/rig/rig.beta"
	printf 'Name: rig\n' > "$rigWs/source/rig/repository.inf"
	printf 'Name: rig.alpha\n' > "$rigWs/source/rig/rig.alpha/project.inf"
	printf 'Name: rig.beta\n' > "$rigWs/source/rig/rig.beta/project.inf"
}
## The text a post carries: the JSON string of its body, as sent, one line a line.
rigPostLines(){ ## post body file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk -f "$rigHere/sh-test/check-fixtures/AgentsPostBodyText.awk" "$1" | sed 's/\\n/\n/g'
}
## The line numbers of the lines of a post that hold one text, in the order they stand.
rigLineNos(){ ## post body file, text
	rigPostLines "$1" | grep -n -F -- "$2" | cut -d: -f1 | tr '\n' ' '
}
## yes when every line of a post holding the one text stands before every line holding the other.
rigBefore(){ ## post body file, text, text
	local lastNo firstNo
	lastNo="$( rigLineNos "$1" "$2" | awk 'NF { endNo = $NF } END { print endNo + 0 }' )"
	firstNo="$( rigLineNos "$1" "$3" | awk '{ print $1 ; exit }' )"
	[ -n "$firstNo" ] && [ "$lastNo" -gt 0 ] && [ "$firstNo" -gt 0 ] && [ "$lastNo" -lt "$firstNo" ] && printf yes || printf no
}
## The post of a pending record filled again from its own record: the fill the withdraw edits to.
rigRefill(){ ## pending record file, want (post|closed)
	local refillWant="$2"
	( cd "$rigWs" && MDLT_ORIGIN="${MDLT_ORIGIN:-$MMDAPP/.local}" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigCase/data" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.AskPost.decl.include" || exit 3
AgentsToolsAskPostRecordFill "$1" "$2"' refill "$refillWant" "$1" )
}
## Waits for the `<record>.set` sidecar the ask writes beside its record, so a read of the
## kept words reads the file the ask wrote, never one not written yet. rc 0 once it stands.
rigSetWait(){ ## pending record file
	local setLeft=20
	while [ "$setLeft" -gt 0 ] ; do
		[ -f "${1%.md}.set" ] && return 0
		sleep 1 ; setLeft=$(( setLeft - 1 ))
	done
	return 1
}

echo "-- 1. the owner's account cannot be named: the post lands, and the record is asked under his member name --"
rigStart unnameable CRIGDM001
rigAsk
rigAssert "the ask was posted" "$rigPost" "1"
rigAssert "and its pending record was created, as a permission set of the asking member" "$rigRecord:$( sed -n 's/^kind: //p' "$rigWs/.local/agents/pending"/*.md 2>/dev/null | head -1 )" "1:permission-set"
rigAssert "its addressees are the party it is for, by its member name, so an answer is recognised" "$( sed -n 's/^addressees: //p' "$rigWs/.local/agents/pending"/*.md 2>/dev/null | head -1 )" "human-owner"
rigAssert "and the failure this check was written for is gone" "$( grep -c 'could not be named' "$rigOut" 2>/dev/null )" "0"

echo "-- 2. control: his account resolvable, the same instrument sees the same record --"
rigStart resolvable URIGOWNER
rigAsk
rigAssert "a post, and a record, when his account is known too" "$rigPost:$rigRecord" "1:1"

echo "-- 3. control: a conversation nobody named posts nothing, and no record stands alone --"
rigStart unpublished ""
rigAsk
rigAssert "nothing is posted, and nothing is recorded for it" "$rigPost:$rigRecord" "0:0"
rigAssert "and it says so, as an error rather than a result" "$( grep -c '^ERROR: ' "$rigOut" 2>/dev/null | awk '{ print ( $1 > 0 ? "said" : "silent" ) ; }' )" "said"

echo "-- 4. a set with one project entry: its post shows the selector words, beside the paths as before --"
rigStart words-one URIGOWNER
rigAddProjects
rigAsk ',"Read:project:--select-projects rig/rig.alpha"'
rigAssert "the ask was posted" "$rigPost" "1"
rigAssert "its post holds one line of the selector words" \
	"$( rigPostLines "$rigCase/post.1" | grep -c -F -- '- the projects selected by `--select-projects rig/rig.alpha`' )" "1"
rigAssert "and the project by its full name with its tools" \
	"$( rigPostLines "$rigCase/post.1" | grep -c -F -- '- `rig-ws:source/rig/rig.alpha/**` — Read' )" "1"
rigAssert "the words line stands before the path line" "$( rigBefore "$rigCase/post.1" 'the projects selected by' 'rig-ws:source/rig/rig.alpha' )" "yes"

echo "-- 5. a set with two project entries: one line of words for each, in the order of the set, before the paths --"
rigStart words-two URIGOWNER
rigAddProjects
rigAsk ',"Read:project:--select-projects rig/rig.alpha","Edit:project:--select-projects rig/rig.beta"'
rigAssert "the ask was posted" "$rigPost" "1"
rigAssert "its post holds the two lines of words, in the order of the set" \
	"$( rigPostLines "$rigCase/post.1" | grep -F 'the projects selected by' )" \
	$'- the projects selected by `--select-projects rig/rig.alpha`\n- the projects selected by `--select-projects rig/rig.beta`'
rigAssert "the words lines stand before the path lines" "$( rigBefore "$rigCase/post.1" 'the projects selected by' 'rig-ws:source/rig/rig.' )" "yes"
rigAssert "and both projects are shown by their full name with their tools" \
	"$( rigPostLines "$rigCase/post.1" | grep -c -F -e '- `rig-ws:source/rig/rig.alpha/**` — Read' -e '- `rig-ws:source/rig/rig.beta/**` — Edit' )" "2"

echo "-- 6. a set with a path entry and a project entry: both shown, the words line first --"
rigStart words-and-path URIGOWNER
rigAddProjects
rigAsk ',"Read:'"$rigWs"'/source/rig/rig.beta/NOTES.md","Edit:project:--select-projects rig/rig.beta"'
rigAssert "the ask was posted" "$rigPost" "1"
rigAssert "its post holds the line of words" \
	"$( rigPostLines "$rigCase/post.1" | grep -c -F -- '- the projects selected by `--select-projects rig/rig.beta`' )" "1"
rigAssert "and both entries, the path shown by its full name" \
	"$( rigPostLines "$rigCase/post.1" | grep -c -F -e '- `rig-ws:source/rig/rig.beta/NOTES.md` — Read' -e '- `rig-ws:source/rig/rig.beta/**` — Edit' )" "2"
rigAssert "the words line stands before both path lines" "$( rigBefore "$rigCase/post.1" 'the projects selected by' 'rig-ws:source/rig/rig.beta' )" "yes"

echo "-- 7. a set with no project entry: no words line, and the asked lines as they were --"
rigStart words-none URIGOWNER
rigAddProjects
rigAsk
rigAssert "the ask was posted" "$rigPost" "1"
rigAssert "no line of words stands in its post" "$( rigPostLines "$rigCase/post.1" | grep -c -F 'the projects selected by' )" "0"
rigAssert "and the one asked line is the one entry, as it was" \
	"$( rigPostLines "$rigCase/post.1" | grep -c -F -- '- `/dev/null/rig-set-record/out/**` — Read, Write' )" "1"
rigRecFile="$( rigRecordFiles | head -1 )"
rigSetWait "$rigRecFile"
rigRefillFile="$( rigRefill "$rigRecFile" post )"
rigAssert "and its refill from the record holds the same asked line" \
	"$( printf '%s' "$rigRefillFile" | grep -c -F -- '- `/dev/null/rig-set-record/out/**` — Read, Write' )" "1"

echo "-- 8. the post filled again from the record of the set holds the same words and paths --"
rigStart words-record URIGOWNER
rigAddProjects
rigAsk ',"Read:project:--select-projects rig/rig.alpha"'
rigRecFile="$( rigRecordFiles | head -1 )"
rigSetWait "$rigRecFile"
rigAssert "the ask was posted, and its record keeps the words" \
	"$rigPost:$( grep -c '^project: --select-projects rig/rig.alpha$' "${rigRecFile%.md}.set" )" "1:1"
rigRefillFile="$( rigRefill "$rigRecFile" post )"
rigAssert "and it holds the line of words" \
	"$( printf '%s' "$rigRefillFile" | grep -c -F -- '- the projects selected by `--select-projects rig/rig.alpha`' )" "1"
rigAssert "and the line of the project by its full name with its tools" \
	"$( printf '%s' "$rigRefillFile" | grep -c -F -- '- `rig-ws:source/rig/rig.alpha/**` — Read' )" "1"

echo "-- 9. no absolute path is shown beside a target --"
rigAssert "the post of the set with the project entry holds no absolute path" \
	"$( LC_ALL=C grep -c -F -- "$rigWs" "$rigCase/post.1" )" "0"
rigAssert "its refill from the record holds no absolute path either" \
	"$( printf '%s' "$rigRefillFile" | grep -c -F -- "$rigWs" )" "0"

echo "-- 10. a project entry whose paths the asker holds already shows no words line, and its held paths stand nowhere --"
rigStart words-held URIGOWNER
rigAddProjects
printf '%s:rig-ws:workspace:Edit(%s/source/rig/rig.alpha/**)\n' "$rigMember" "$rigWs" > "$rigWs/.local/agents/permissions.registry"
rigAsk ',"Edit:project:--select-projects rig/rig.alpha"'
rigAssert "the ask was posted" "$rigPost" "1"
rigAssert "no line of words stands in its post" "$( rigPostLines "$rigCase/post.1" | grep -c -F 'the projects selected by' )" "0"
rigAssert "and the held project path stands nowhere in its post" "$( rigPostLines "$rigCase/post.1" | grep -c -F 'rig-ws:source/rig/rig.alpha' )" "0"
rigAssert "and the base entry still stands asked" "$( rigPostLines "$rigCase/post.1" | grep -c -F -- '- `/dev/null/rig-set-record/out/**` — Read, Write' )" "1"

echo "-- 11. a project entry that stays asked keeps its words line and its paths --"
rigStart words-kept URIGOWNER
rigAddProjects
rigAsk ',"Edit:project:--select-projects rig/rig.alpha"'
rigAssert "the ask was posted" "$rigPost" "1"
rigAssert "its post holds one line of the selector words" \
	"$( rigPostLines "$rigCase/post.1" | grep -c -F -- '- the projects selected by `--select-projects rig/rig.alpha`' )" "1"
rigAssert "and the project by its full name with its tools" \
	"$( rigPostLines "$rigCase/post.1" | grep -c -F -- '- `rig-ws:source/rig/rig.alpha/**` — Edit' )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION SET RECORD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a permission-set ask that posted left no record where the owner's account could not be named" >&2
	echo "  fix:  sh-lib/grants/AgentsTools.InternOpPermission.exec.include, its set's addressees -- never the assertion" >&2
	exit 1
fi
printf 'PERMISSION_SET_RECORD: OK (%d assertions, served, offline)\n' "$rigPassCount"
