#!/usr/bin/env bash
## Regression check: an ask that joined the stored wait of a session while a Wait round was running is still in the stored wait after that round
## ends, and the answers of both asks arrive, in the default and in the continue mode. A round writes the stored wait back at its end, and it must not
## take out what --wait-add put there since the round began.
## Offline: the records carry no thread, so no Slack source is read; the curl fixture is a safety net against an unintended call.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="magic-tester"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTools" ] || rigRefuse "DistroAgentsTools.fn.sh not found at the origin this workspace resolves: $rigTools"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to act under"

mkdir -p "$MMDAPP/.local/temp" || exit 1
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/AgentsWaitAskClickArrivesCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}

rigScenarioDir="$rigTmp/scenario"
rigPendingDir="$rigScenarioDir/ws/.local/agents/pending"
mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigPendingDir"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigScenarioDir/ws/.local/.agents/$rigMember.agent.env"
RIG_CURL_LOG="$rigScenarioDir/curl.log"
export RIG_CURL_LOG
: > "$RIG_CURL_LOG"

rigRun(){ ## output file, operation arguments
	( cd "$rigScenarioDir/ws" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
		MDAT_WAIT_REMIND=off MMDAPP="$rigScenarioDir/ws" bash "$rigTools" "${@:2}" ) > "$1" 2> "$1.err"
}
rigArrivals(){ ## output file -- the ask items the result says arrived, one line
	LC_ALL=C awk '/^# arrived on: ask:/ { arrivedList = arrivedList ( arrivedList == "" ? "" : " " ) substr( $0, 15 ) ; } END { print arrivedList ; }' "$1"
}

for rigMode in default continue ; do
	rigSession="rig-click-$rigMode"
	rigAsk[1]="rig-ask-$rigMode-one"
	rigAsk[2]="rig-ask-$rigMode-two"
	for rigIndex in 1 2 ; do
		printf '%s\n' "status: reply-pending" "owner: $rigMember" "session-id: $rigSession" "kind: question" "# Thread" > "$rigPendingDir/${rigAsk[$rigIndex]}.md"
	done
	echo "-- $rigMode: an ask added while a round runs stays in the stored wait --"
	rigRun "$rigScenarioDir/first.out" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "$rigSession" --wait-source "ask:${rigAsk[1]}" --wait-timeout 3 --wait-poll-interval 1
	rigRun "$rigScenarioDir/round.out" --wait-for-input --team-member "$rigMember" "--wait-$rigMode" --wait-session-id "$rigSession" --wait-timeout 6 --wait-poll-interval 1 &
	rigRoundPid=$!
	sleep 2
	rigRun "$rigScenarioDir/add.out" --wait-for-input --team-member "$rigMember" --wait-add --wait-session-id "$rigSession" --wait-source "ask:${rigAsk[2]}"
	wait "$rigRoundPid" || :
	rigAssert "$rigMode: the add itself is said" "$( sed -n 1p "$rigScenarioDir/add.out" )" "WAIT-RESULT: ADDED"
	rigAssert "$rigMode: the round that ran during the add timed out" "$( sed -n 1p "$rigScenarioDir/round.out" | sed 's/ (.*//' )" "WAIT-RESULT: TIMEOUT"
	rigStoredLine="$( sed -n 's/^sources: //p' "$rigScenarioDir/ws/.local/agents/sessions/$rigSession/wait/state" )"
	case " $rigStoredLine " in *" ask:${rigAsk[1]} "*) rigHasFirst=yes ;; *) rigHasFirst=no ;; esac
	case " $rigStoredLine " in *" ask:${rigAsk[2]} "*) rigHasSecond=yes ;; *) rigHasSecond=no ;; esac
	rigAssert "$rigMode: the first ask is stored after the round" "$rigHasFirst" "yes"
	rigAssert "$rigMode: the ask added during the round is stored after the round" "$rigHasSecond" "yes"
	echo "-- $rigMode: both answers arrive --"
	for rigIndex in 1 2 ; do
		printf '%s\n' "status: reply-received" "owner: $rigMember" "session-id: $rigSession" "kind: question" "answered-session: rig-click" "answered-by: U0RIGOWNER" "verdict: yes" "# Thread" > "$rigPendingDir/${rigAsk[$rigIndex]}.md"
	done
	rigRun "$rigScenarioDir/arrive.out" --wait-for-input --team-member "$rigMember" "--wait-$rigMode" --wait-session-id "$rigSession" --wait-timeout 4 --wait-poll-interval 1
	rigAssert "$rigMode: both answers arrive in the next Wait" "$( rigArrivals "$rigScenarioDir/arrive.out" )" "ask:${rigAsk[1]} ask:${rigAsk[2]}"
done

## A click-only answer taken by collect before the Wait ran: the record is closed with a verdict and a follow floor, and names no answering session.
RIG_SCENARIO="$rigScenarioDir/slack"
export RIG_SCENARIO
mkdir -p "$RIG_SCENARIO"
printf '{"ok":true,"messages":[{"ts":"1700000000.000100","user":"URIGSELF1","text":"the question"}],"has_more":false}\n' > "$RIG_SCENARIO/replies.json"
rigRecordWrite(){ ## record file, status, session, extra header line
	printf '%s\n' "---" "status: $2" "owner: $rigMember" "session-id: $3" "kind: question" "channel: CRIG00001" "question-ts: 1700000000.000100" "thread-ts: 1700000000.000100" \
		"addressees: URIGOWNER" "asking-accounts: URIGSELF1" "select: yes-no" "ask-identity: bot" "$4" "---" "# Question asked" > "$1"
}
for rigMode in default continue ; do
	rigSession="rig-collect-$rigMode"
	rigAskId="rig-ask-collect-$rigMode"
	echo "-- $rigMode: an answer collect closed before the Wait ran is announced once --"
	rigRecordWrite "$rigPendingDir/$rigAskId.md" reply-pending "$rigSession" "asked-at: 2026-12-25 10:00 +0200"
	rigRun "$rigScenarioDir/open.out" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "$rigSession" --wait-source "ask:$rigAskId" --wait-timeout 3 --wait-poll-interval 1
	rigAssert "$rigMode: the open ask in the stored wait times out" "$( sed -n 1p "$rigScenarioDir/open.out" | sed 's/ (.*//' )" "WAIT-RESULT: TIMEOUT"
	rigRecordWrite "$rigPendingDir/$rigAskId.md" reply-received "$rigSession" "$( printf '%s\n' "verdict: yes" "answered-by: URIGOWNER" "follow-floor: 1700000000.000100" )"
	rigRun "$rigScenarioDir/told.out" --wait-for-input --team-member "$rigMember" "--wait-$rigMode" --wait-session-id "$rigSession" --wait-timeout 4 --wait-poll-interval 1
	rigAssert "$rigMode: the closed answer is announced" "$( rigArrivals "$rigScenarioDir/told.out" )" "ask:$rigAskId"
	rigAssert "$rigMode: the announcement says it is closed, once" "$( grep -c "^# pending reply $rigAskId is closed: reply-received" "$rigScenarioDir/told.out" )" "1"
	rigRun "$rigScenarioDir/again.out" --wait-for-input --team-member "$rigMember" "--wait-$rigMode" --wait-session-id "$rigSession" --wait-timeout 3 --wait-poll-interval 1
	rigAssert "$rigMode: the next Wait does not announce it again" "$( rigArrivals "$rigScenarioDir/again.out" )" ""
done

## The stored wait is written under a lock: a live holder is waited for and then written over with a note, a dead holder's lock is broken, and the lock is given back.
rigSession="rig-lock"
rigLockFile="$rigScenarioDir/ws/.local/agents/locks/wait-state-$rigSession"
mkdir -p "${rigLockFile%/*}"
rigRecordWrite "$rigPendingDir/rig-ask-lock-one.md" reply-pending "$rigSession" "asked-at: 2026-12-25 10:00 +0200"
rigRecordWrite "$rigPendingDir/rig-ask-lock-two.md" reply-pending "$rigSession" "asked-at: 2026-12-25 10:00 +0200"
echo "-- the lock of the stored wait --"
printf '%s' "$$" > "$rigLockFile"
rigRun "$rigScenarioDir/lock-live.out" --wait-for-input --team-member "$rigMember" --wait-add --wait-session-id "$rigSession" --wait-source "ask:rig-ask-lock-one"
rigAssert "a lock held by a live process is waited for, and said not had" "$( grep -c 'was not had in ten seconds' "$rigScenarioDir/lock-live.out.err" )" "1"
rigAssert "a lock held by a live process stays with its holder" "$( cat "$rigLockFile" )" "$$"
rm -f "$rigLockFile"
( : ) &
rigDeadPid=$!
wait "$rigDeadPid"
printf '%s' "$rigDeadPid" > "$rigLockFile"
rigRun "$rigScenarioDir/lock-dead.out" --wait-for-input --team-member "$rigMember" --wait-add --wait-session-id "$rigSession" --wait-source "ask:rig-ask-lock-two"
rigAssert "a lock of a process that is gone is broken" "$( grep -c 'broke a stale lock' "$rigScenarioDir/lock-dead.out.err" )" "1"
rigAssert "the lock is given back after the write" "$( [ -e "$rigLockFile" ] && echo held || echo free )" "free"

rigAssert "no request went anywhere but a Slack method" \
	"$( cat "$rigTmp"/*/curl.log 2> /dev/null | awk '$0 ~ /^url:/ || $0 == "no-method" { hitCount++ ; } END { print hitCount + 0 ; }' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT ASK CLICK ARRIVES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_ASK_CLICK_ARRIVES: OK (%d assertions, offline)\n' "$rigPassCount"
