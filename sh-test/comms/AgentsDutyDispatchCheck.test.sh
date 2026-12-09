#!/usr/bin/env bash
## Behavioural check on the duty dispatch:
## DistroAgentsDispatcher.fn.sh --send-duty-dispatch and --duty-dispatch-count, and the Wait result's two steps that read the store,
## sh-lib/wait/AgentsWaitDutyDispatchAnswered.include and sh-lib/wait/AgentsWaitDutyDispatchPrint.include.
## Holds:
##   1. a dispatch with a part missing is refused, the part named, with nothing written and nothing posted.
##   2. a whole dispatch writes one inbox inquiry of the member, posts one message tagging the member in the
##      thread named, and prints the Wait source of that thread, so the dispatcher's wait is woken by the reply.
##   3. a reply of the member in that thread, as a Wait hands it over, marks the dispatch answered. A post of
##      another member in the same thread does not.
##   4. an unanswered dispatch past MDAT_DUTY_DISPATCH_STALE_SECONDS is shown to its dispatcher once, and never
##      again. An answered one is never shown.
##   5. the count gives, per day and member, the dispatches sent and how many were answered.
##   6. the cap: a dispatch over MDAT_DUTY_DISPATCH_HOURLY_CAP in one hour is refused, with nothing posted.
##   7. a Wait whose arrivals answer nothing leaves the store as it was: the same inode, the same time.
##   8. a dispatch recorded while the answered step rewrites the store waits for that rewrite, and is kept.
##   9. a stale bound outside 0-9 is refused in a UTF-8 locale too, where a range would admit U+2185 and no dispatch is ever shown.
## Offline: a Slack-shaped fake curl first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFront="$rigPackage/sh-scripts/DistroAgentsDispatcher.fn.sh"
rigTest="$rigPackage/sh-test"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigFront" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigFront"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyDispatchCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigScenario="$rigTmp/scenario"
mkdir -p "$rigTmp/bin" "$rigWs/.local/.agents" "$rigWs/.local/agents/members/magic-coordinator" "$rigWs/.local/agents/members/magic-developer" \
	"$rigHome/.agents/magic-team" "$rigScenario"
cp "$rigTest/check-fixtures/owed-reply-thread.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/owed-reply-thread.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf '%s\n' 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001' 'SLACK_BOT_TOKEN=rig-bot-token-TEAM' > "$rigWs/.local/.agents/magic-team.agent.env"
printf '%s\n' 'magic-coordinator 🐭 Magic Vane dispatchr' 'magic-developer 🧬 Lex Rig lexr' > "$rigWs/.local/agents/team-members-names.registry"
printf '%s\t%s\n' magic-coordinator "$rigWs/.local/agents/members/magic-coordinator" magic-developer "$rigWs/.local/agents/members/magic-developer" > "$rigHome/.agents/magic-team/members.registry"

rigRoot="1794216200.000001"
rigStore="$rigWs/.local/agents/schedule/duty-dispatch/magic-coordinator"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigEnv(){ ## command... -- runs it in the rig workspace, offline, as a run of magic-coordinator
	( cd "$rigWs" && env -i MDAT_SPAWN_AGENT=magic-coordinator MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigScenario" \
		RIG_THREAD_ROOT="$rigRoot" MDAT_DUTY_DISPATCH_STALE_SECONDS="${rigStale:-3600}" MDAT_DUTY_DISPATCH_HOURLY_CAP="${rigCap:-30}" \
		"$@" ) < /dev/null
}
rigSend(){ ## arguments of the operation after the member
	: > "$rigScenario/calls"
	rigEnv bash "$rigFront" --send-duty-dispatch --team-member magic-coordinator "$@" > "$rigTmp/out" 2> "$rigTmp/err"
}
rigPosts(){ LC_ALL=C grep -c '^chat.postMessage ' "$rigScenario/calls" 2> /dev/null || : ; }
rigInbox(){ find "$rigWs/.local/agents" -path '*inbox*' -name 'inquiry-*duty-dispatch*' -type f 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' ; }
## One of the Wait result's two steps, run as the Wait runs it: sourced inside a function, with memberName, waitEnd and, for the
## answered step, the arrivals in owedFiles. stdin holds the arrivals for that step.
rigStoreCall(){ ## step (Answered or Print), member, now
	cat > "$rigTmp/arrivals"
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$PATH" LC_ALL="${rigLocale:-C}" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_ARRIVALS="$rigTmp/arrivals" \
		MDAT_DUTY_DISPATCH_STALE_SECONDS="${rigStale:-3600}" bash -c 'rigStep(){ local memberName="$2" waitEnd="$3" owedFiles=( "$RIG_ARRIVALS" ) ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsWaitDutyDispatch$1.include" ; } ; rigStep "$@"' _ "$@" ) < /dev/null
}

echo "-- 1. a dispatch with a part missing is refused, the part named --"
rigSend magic-developer "magic-team:$rigRoot" --goal "G1" --act-on "A1" ; rigRc=$?
rigAssert "a dispatch without --reply fails" "$rigRc" "1"
rigAssert "the refusal names the part" "$( LC_ALL=C grep -c -e 'missing: reply' "$rigTmp/err" )" "1"
rigAssert "nothing was posted" "$( rigPosts )" "0"
rigAssert "no inquiry was written" "$( rigInbox )" "0"
rigSend magic-developer "magic-team:$rigRoot" --reply "R1" ; rigRc=$?
rigAssert "a dispatch without --goal and --act-on names both" "$rigRc:$( LC_ALL=C grep -c -e 'missing: goal, act-on' "$rigTmp/err" )" "1:1"

echo "-- 2. a whole dispatch: one inquiry, one tagged post, the thread to wait on --"
rigSend magic-developer "magic-team:$rigRoot" --goal "build the count" --act-on "sh-lib/member" --reply "the diff, in this thread" ; rigRc=$?
rigAssert "the call succeeds" "$rigRc" "0"
rigAssert "one inquiry of the member is written" "$( rigInbox )" "1"
rigAssert "one message is posted, in the thread named" "$( rigPosts ):$( LC_ALL=C awk '$1 == "chat.postMessage" { print $2 ":" $3 }' "$rigScenario/calls" )" "1:CRIG00001:$rigRoot"
rigAssert "the post carries the three parts" \
	"$( for p in 'Goal: build the count' 'Act on: sh-lib/member' 'Reply: the diff, in this thread' ; do LC_ALL=C grep -c -F -e "$p" "$rigScenario/post.1" ; done | LC_ALL=C tr '\n' ' ' )" "1 1 1 "
rigAssert "the call prints the Wait source of the thread" \
	"$( LC_ALL=C grep -c -x -e "DUTY-DISPATCH-WAIT: slack:CRIG00001:$rigRoot:conversation" "$rigTmp/out" )" "1"
rigAssert "the store holds one open dispatch to the member in that thread" \
	"$( LC_ALL=C awk -F'\t' '{ print $2 "|" $3 "|" $5 }' "$rigStore" )" "slack:CRIG00001:$rigRoot|magic-developer|open"

echo "-- 3. the member's reply in the thread marks it answered; another member's post does not --"
rigNow="$( date +%s )"
printf '%s\n' "1794216300.000100 | URIGBOT01 | done, see the diff [sender: magic-tester] [reply-to: slack:CRIG00001:$rigRoot]" \
	| rigStoreCall Answered magic-coordinator "$rigNow"
rigAssert "another member's post leaves it open" "$( LC_ALL=C awk -F'\t' '{ print $5 }' "$rigStore" )" "open"
printf '%s\n' "1794216400.000100 | URIGBOT01 | done, see the diff [sender: magic-developer] [reply-to: slack:CRIG00001:$rigRoot]" \
	| rigStoreCall Answered magic-coordinator "$rigNow"
rigAssert "the member's reply marks it answered" "$( LC_ALL=C awk -F'\t' '{ print $5 }' "$rigStore" )" "answered $rigNow"

echo "-- 4. an unanswered dispatch past the stale bound is shown once --"
rigSend magic-developer "magic-team:$rigRoot" --goal "G2" --act-on "A2" --reply "R2" > /dev/null
rigLater=$(( rigNow + 7200 ))
rigShown="$( rigStoreCall Print magic-coordinator < /dev/null "$rigLater" )"
rigAssert "the first print shows the one unanswered dispatch" \
	"$( printf '%s\n' "$rigShown" | LC_ALL=C grep -c -e '^UNANSWERED DUTY DISPATCHES: 1,' ):$( printf '%s\n' "$rigShown" | LC_ALL=C grep -c -e '^- [0-9]*m magic-developer slack:CRIG00001:' )" "1:1"
rigAssert "the next print shows nothing" "$( rigStoreCall Print magic-coordinator < /dev/null "$rigLater" )" ""
rigAssert "the store keeps it as shown" "$( LC_ALL=C awk -F'\t' '$5 ~ /^shown / { shownCount++ } END { print shownCount + 0 }' "$rigStore" )" "1"
rigSend magic-developer "magic-team:$rigRoot" --goal "G3" --act-on "A3" --reply "R3" > /dev/null
rigAssert "a dispatch inside the bound is not shown" "$( rigStoreCall Print magic-coordinator < /dev/null "$( date +%s )" )" ""

echo "-- 5. the count: sent and answered, per day and member --"
rigEnv bash "$rigFront" --duty-dispatch-count > "$rigTmp/count" 2> "$rigTmp/err"
rigAssert "one row for the member today: 3 sent, 1 answered" \
	"$( LC_ALL=C awk -F'\t' -v day="$( date +%Y-%m-%d )" '$1 == day && $2 == "magic-coordinator" && $3 == "magic-developer" { print $4 ":" $5 }' "$rigTmp/count" )" "3:1"

echo "-- 6. the cap per dispatcher and hour --"
rigCap=3 rigSend magic-developer "magic-team:$rigRoot" --goal "G4" --act-on "A4" --reply "R4" ; rigRc=$?
rigAssert "a fourth dispatch in the hour over a cap of 3 is refused, with nothing posted" \
	"$rigRc:$( LC_ALL=C grep -c -e 'MDAT_DUTY_DISPATCH_HOURLY_CAP' "$rigTmp/err" ):$( rigPosts )" "1:1:0"

echo "-- 7. a Wait whose arrivals answer nothing leaves the store as it was --"
touch -t 202001010000 "$rigTmp/old" "$rigStore"
rigInode="$( ls -i "$rigStore" )"
printf '%s\n' "1794216500.000100 | URIGBOT01 | noted [sender: magic-tester] [reply-to: slack:CRIG00001:$rigRoot]" \
	| rigStoreCall Answered magic-coordinator "$( date +%s )"
rigAssert "the store keeps its inode and its time" "$( ls -i "$rigStore" ):$( find "$rigStore" -newer "$rigTmp/old" )" "$rigInode:"

echo "-- 8. a dispatch recorded while the answered step rewrites the store waits for it, and is kept --"
## The answered step's mv stops at a gate the rig opens once the dispatch's own post is made.
mkdir "$rigTmp/slow-mv" && mkfifo "$rigTmp/mv-gate" || rigRefuse "the gated mv could not be made"
printf '#!/bin/sh\n: > '\''%s'\''\nread rigGate < '\''%s'\''\nexec '\''%s'\'' "$@"\n' "$rigTmp/mv-reached" "$rigTmp/mv-gate" "$( command -v mv )" > "$rigTmp/slow-mv/mv"
chmod +x "$rigTmp/slow-mv/mv"
printf '%s\n' "1794216600.000100 | URIGBOT01 | done [sender: magic-developer] [reply-to: slack:CRIG00001:$rigRoot]" \
	| PATH="$rigTmp/slow-mv:$PATH" rigStoreCall Answered magic-coordinator "$( date +%s )" &
rigAnswerJob=$!
rigWait=0 ; while [ ! -e "$rigTmp/mv-reached" ] && [ "$rigWait" -lt 100 ] ; do sleep 0.1 ; rigWait=$(( rigWait + 1 )) ; done
rigAssert "the answered step reached its rename" "$( [ -e "$rigTmp/mv-reached" ] && echo reached )" "reached"
[ -e "$rigTmp/mv-reached" ] || { kill "$rigAnswerJob" 2> /dev/null || : ; rigRefuse "the answered step never reached its rename, so the gate cannot be opened" ; }
rigSend magic-developer "magic-team:$rigRoot" --goal "G6" --act-on "A6" --reply "R6" &
rigSendJob=$!
rigWait=0 ; while [ "$( rigPosts )" = 0 ] && [ "$rigWait" -lt 200 ] ; do sleep 0.1 ; rigWait=$(( rigWait + 1 )) ; done
sleep 2
rigHeldRows="$( LC_ALL=C awk 'END { print NR ; }' "$rigStore" )"
: > "$rigTmp/mv-gate"
wait "$rigAnswerJob" || :
wait "$rigSendJob" || :
rigAssert "the dispatch waits while the rewrite holds the store" "$rigHeldRows" "3"
rigAssert "the store keeps the dispatch and the answer: 4 rows, 2 answered" \
	"$( LC_ALL=C awk -F'\t' '$5 ~ /^answered / { answeredCount++ ; } END { print NR ":" answeredCount + 0 ; }' "$rigStore" )" "4:2"

echo "-- 9. a stale bound outside 0-9 is refused in a UTF-8 locale, so a dispatch past the default bound is shown --"
rigAssert "under a bound of U+2185 the default bound holds" \
	"$( rigLocale=en_US.UTF-8 rigStale="$( printf '\342\206\205' )" rigStoreCall Print magic-coordinator < /dev/null "$(( $( date +%s ) + 7200 ))" | LC_ALL=C awk '/^UNANSWERED DUTY DISPATCHES: / { headingCount++ ; } END { print headingCount + 0 ; }' )" "1"

printf '\n%d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
