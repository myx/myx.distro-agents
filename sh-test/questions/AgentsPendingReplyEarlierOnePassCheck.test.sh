#!/usr/bin/env bash
## Behavioural check of --intern-op-pending-reply-earlier: among the closed asks that answer the same key, the newest answer is the
## one returned, and one matcher reads every candidate, so the matcher starts as often for nine candidates as for three. Another
## session's closed ask answers only by the same asker and the same key. The asks are opened and closed by their own operations, each
## close stamping its second. Offline: a temp workspace, a fake curl first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTool="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsPendingReplyEarlierOnePassCheck.XXXXXX" )" || exit 1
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
rigStore="$rigTmp/ws/.local/agents/pending"
mkdir -p "$rigStore" "$rigTmp/home" "$rigTmp/skills" "$rigTmp/data" "$rigTmp/bin" "$rigTmp/scenario" "$rigTmp/shim" "$rigTmp/ws/.local/.agents" || rigRefuse "the rig folders could not be made"
## Nothing here should reach Slack; the Slack-shaped fake curl is first on PATH in case anything tries.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
rigOp(){ ## output name, op, arguments... (stdin passes through)
	local opName="$1" ; shift
	( cd "$rigTmp/ws" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_WORKSPACE_MODE=team-rig PATH="${rigShim:+$rigTmp/shim:}$rigTmp/bin:$PATH" \
		RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/scenario/curl.log" HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigTmp/data" bash "$rigTool" "$@" ) > "$rigTmp/$opName.out" 2> "$rigTmp/$opName.err"
}
rigAnswered(){ ## name, asking member, session, question key (`-` for none): an ask opened and answered by its own operations; prints its id
	local answeredKey="${4:-rig-key}"
	answeredKey="${answeredKey#-}"
	printf 'Should the rig keep the vendor contract clause?\n' | rigOp "open-$1" --intern-op-pending-reply-open "${2:-magic-tester}" --to human-owner --session-id "${3:-rig-session}" ${answeredKey:+--question-key "$answeredKey"} \
		|| rigRefuse "the open of $1 failed: $( cat "$rigTmp/open-$1.err" )"
	rigId="$( head -1 "$rigTmp/open-$1.out" )"
	rigOp "close-$1" --intern-op-pending-reply-close "$rigId" --if-open --status reply-received --verdict "verdict-$1" --answered-by URIGOWNER \
		|| rigRefuse "the close of $1 failed: $( cat "$rigTmp/close-$1.err" )"
	printf '%s\n' "$rigId"
}
rigSecond(){ ## waits for the next second, so the next close stamps a later epoch than the ones before
	local secondNow
	secondNow="$( date +%s )"
	while [ "$( date +%s )" = "$secondNow" ] ; do sleep 0.2 ; done
}
## A shim before awk on PATH notes the words of each start, so the starts that read a record of the store are counted.
rigReal="$( command -v awk )" || rigRefuse "no awk on PATH"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s"\nexec "%s" "$@"\n' "$rigTmp/awk.log" "$rigReal" > "$rigTmp/shim/awk" && chmod +x "$rigTmp/shim/awk" || rigRefuse "the awk shim could not be written"
rigEarlier(){ ## the operation through the shim; prints its answer, and leaves its awk starts in awk.log
	: > "$rigTmp/awk.log"
	rigShim=yes
	printf 'Should the rig keep the vendor contract clause?\n' | rigOp earlier --intern-op-pending-reply-earlier magic-tester --session-id rig-session --question-key rig-key --kind question
	rigShim=""
	cat "$rigTmp/earlier.out"
}
rigRecordReads(){ ## the awk starts that named a record of the store
	LC_ALL=C awk -v storePath="$rigStore/" 'index( $0, storePath ) { readCount++ ; } END { print readCount + 0 ; }' "$rigTmp/awk.log"
}

echo "-- three candidates, the newest closed last --"
rigAnswered ask-01 > /dev/null
rigAnswered ask-03 > /dev/null
rigSecond
rigNewest="$( rigAnswered ask-02 )"
rigAssert "the newest of three answers is returned" "$( rigEarlier | cut -d'|' -f1-2 )" "EARLIER-RECORD $rigNewest | verdict-ask-02 "
rigThree="$( rigRecordReads )"
rigAssert "control: the shim sees the matcher read the records" "$( [ "$rigThree" -gt 0 ] && printf 'seen' )" "seen"

echo "-- nine candidates --"
for rigName in ask-04 ask-06 ask-07 ask-08 ask-09 ; do rigAnswered "$rigName" > /dev/null ; done
rigSecond
rigNewest="$( rigAnswered ask-05 )"
rigAssert "the newest of nine answers is returned" "$( rigEarlier | cut -d'|' -f1-2 )" "EARLIER-RECORD $rigNewest | verdict-ask-05 "
rigAssert "the matcher starts as often for nine candidates as for three" "$( rigRecordReads )" "$rigThree"

echo "-- another session's closed ask: the same asker and the same key alone --"
rigSecond
rigAnswered other-asker magic-developer rig-other-session > /dev/null
rigAssert "another session's ask with the same key from another asker is not taken" "$( rigEarlier | cut -d'|' -f1-2 )" "EARLIER-RECORD $rigNewest | verdict-ask-05 "
rigSecond
rigAnswered other-words magic-tester rig-other-session - > /dev/null
rigAssert "another session's ask in the same words with no key is not taken" "$( rigEarlier | cut -d'|' -f1-2 )" "EARLIER-RECORD $rigNewest | verdict-ask-05 "
rigSecond
rigNewest="$( rigAnswered other-same magic-tester rig-other-session )"
rigAssert "control: another session's ask from the same asker with the same key is taken" "$( rigEarlier | cut -d'|' -f1-2 )" "EARLIER-RECORD $rigNewest | verdict-other-same "

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PENDING REPLY EARLIER ONE PASS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PENDING_REPLY_EARLIER_ONE_PASS: OK (%d assertions, offline, temp workspace only)\n' "$rigPassCount"
