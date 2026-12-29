#!/usr/bin/env bash
## Behavioural check on the authority to dismiss a session or one of its runs, through --manager-session-kill (the console) and the served TaskStop and SendMessage of a member's run. The authority is held by the run's reports-to (for a whole session, the founding run's), by the owners role at the top of every chain, and by anyone the owners role grants it to by a recorded permission; a person at a console acts as `user-<account>`, never as the owners role, and an account mapped to an owner only sends a confirmation to that owner's authenticated channel.
## Without the authority an operation fails by default, naming the authority it needs and its two options: `--escalate-wait [--timeout <s>]` (no timeout by default; exit 0 approved and acted, 1 denied, 124 at the timeout) and `--escalate-enqueue` (`PENDING <id>` on its first line, exit 0). A served tool answers with the same first lines as the console. The mapping of a console account to an owner is one rig setting, `rigOwnerKey`.
## Offline: a Slack-shaped fake curl first on PATH; every run is a stand-in process of this rig carrying its own spawn id, which no other process carries; everything runs in a workspace under this check's temp tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTest="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigHarness="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh"
## THE ONE PLACE the setting that maps a console account to an owner is named.
rigOwnerKey="HUMAN_OWNER_CONSOLE_ACCOUNT"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTools" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTools"
[ -f "$rigHarness" ] || rigRefuse "the harness is not at the origin this workspace resolves: $rigHarness"
## The one way a check signals a process it started: sourced before the rig puts anything on PATH.
. "$rigTest/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsAuthorityDismissCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigRunPids="" rigKept=""
trap 'rigProcSignal KILL $rigRunPids ; rigProcGroupSignal KILL $rigKept ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/served" "$rigTmp/skills"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/served/curl" && chmod +x "$rigTmp/served/curl" || rigRefuse "the fake curl fixture is missing from the package"
for rigModel in claude codex ; do
	printf '#!/bin/sh\necho "%s $*" >> "%s/model-calls"\nexit 1\n' "$rigModel" "$rigTmp" > "$rigTmp/served/$rigModel"
done
chmod +x "$rigTmp/served/"*
for rigName in magic-coordinator magic-tester keeper-myx ; do
	mkdir -p "$rigTmp/skills/$rigName"
	printf -- '---\nmaintainers: rig\n---\n%s\n' "$rigName" > "$rigTmp/skills/$rigName/$rigName.basic.md"
done

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## ---------------------------------------------------------------- the workspace, its sessions and runs
rigAcct="$( id -un 2>/dev/null )" || :
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
[ -n "$rigAcct" ] || rigAcct="unknown"
rigWs="$rigTmp/ws"
rigData="$rigWs/DATA"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions"
rigBoardStates "$rigData" running
rigHost="$( hostname -s 2>/dev/null || echo unknown )"
rigTag="${rigTmp##*.}"
rigMapOwnerTo(){ ## account -- the console account an owner is mapped to
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n%s=%s\n' "$rigOwnerKey" "$1" > "$rigWs/.local/.agents/magic-team.agent.env"
}
rigMapOwnerTo rig-owner-account
rigThreadOf(){ ## session
	printf 'CAUTH0001:1700000002.0002%02d' "$( printf '%s' "$1" | cksum | awk '{ print $1 % 100 ; }' )"
}
rigRunNo=0
rigRun(){ ## variable to set, session, member, start-context, reports-to (empty: none) -- a run: its record and its live process
	local runId
	rigRunNo=$(( rigRunNo + 1 ))
	runId="rig-auth-run-$rigTag-$rigRunNo-$RANDOM"
	mkdir -p "$rigWs/.local/agents/spawned/$2" "$rigWs/.local/agents/sessions/$2"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\nstart-context: %s\n%shost: %s\nowner: %s\nstatus: spawn-started\nsession-thread: %s\n---\n' \
		"$2" "$runId" "$4" "${5:+reports-to: $5$'\n'}" "$rigHost" "$3" "$( rigThreadOf "$2" )" > "$rigWs/.local/agents/spawned/$2/$runId.spawn.md"
	## a whole line, as the store writes and reads it
	{ rigThreadOf "$2" ; echo ; } > "$rigWs/.local/agents/sessions/$2/session.thread"
	python3 -I -B -c 'import time; time.sleep(600)' -- --session-id "$runId" > /dev/null 2>&1 &
	eval "${1}Pid=\$!"
	rigRunPids="$rigRunPids $!" ; rigProcNote "$!" ; disown "$!" 2> /dev/null || :
	eval "$1=\$runId"
}
rigRunSilent(){ ## variable to set, session, member, start-context, reports-to (empty: none) -- a run of a session that never had a Slack thread of its own
	local runId
	rigRunNo=$(( rigRunNo + 1 ))
	runId="rig-auth-run-$rigTag-$rigRunNo-$RANDOM"
	mkdir -p "$rigWs/.local/agents/spawned/$2" "$rigWs/.local/agents/sessions/$2"
	## No `session-thread` header and no sessions/<id>/session.thread: the session was never posted about, so it has nowhere of its own to be asked in.
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\nstart-context: %s\n%shost: %s\nowner: %s\nstatus: spawn-started\n---\n' \
		"$2" "$runId" "$4" "${5:+reports-to: $5$'\n'}" "$rigHost" "$3" > "$rigWs/.local/agents/spawned/$2/$runId.spawn.md"
	python3 -I -B -c 'import time; time.sleep(600)' -- --session-id "$runId" > /dev/null 2>&1 &
	eval "${1}Pid=\$!"
	rigRunPids="$rigRunPids $!" ; rigProcNote "$!" ; disown "$!" 2> /dev/null || :
	eval "$1=\$runId"
}
rigAlive(){ ## pid
	kill -0 "$1" 2> /dev/null && printf alive || printf gone
}
rigMarked(){ ## session, run id -- whether its record says it was killed
	grep -q '^killed-by: ' "$rigWs/.local/agents/spawned/$1/$2.spawn.md" 2> /dev/null && printf marked || printf unmarked
}
rigEnv=( MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigTmp" RIG_CURL_LOG="$rigTmp/curl.log" )
rigOpRc=0
rigOp(){ ## operation and its arguments, as the console calls them -- out in $rigTmp/op.out, rc in rigOpRc
	rigOpRc=0
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u harnessAgent -u harnessSessionId \
		PATH="$rigTmp/served:$PATH" "${rigEnv[@]}" bash "$rigTools" "$@" ) > "$rigTmp/op.out" 2> "$rigTmp/op.err" < /dev/null || rigOpRc=$?
}
rigMemberOp(){ ## run id, member, operation and its arguments -- the same, as a member's run calls it
	rigOpRc=0
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID PATH="$rigTmp/served:$PATH" "${rigEnv[@]}" MDAT_SPAWN_SESSION_ID="$1" MDAT_SPAWN_AGENT="$2" \
		bash "$rigTools" "${@:3}" ) > "$rigTmp/op.out" 2> "$rigTmp/op.err" < /dev/null || rigOpRc=$?
}
rigCall(){ ## caller run id, its member, its session, tool, arguments JSON -- one served call of a member's run, out in $rigTmp/op.out
	rigOpRc=0
	( cd "$rigWs" && printf '%s' "$5" | env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u ANTHROPIC_API_KEY -u OPENAI_API_KEY -u MDAT_SPAWN_CALLER_WAITS \
		PATH="$rigTmp/served:/usr/bin:/bin" MDLT_ORIGIN="$MDLT_ORIGIN" "${rigEnv[@]}" MDAT_SESSION_ID="$3" MDAT_SESSION_THREAD="$( rigThreadOf "$3" )" MDAT_SPAWN_SESSION_ID="$1" MDAT_SPAWN_AGENT="$2" \
		bash "$rigHarness" --intern-tool "$4" ) > "$rigTmp/op.out" 2> "$rigTmp/op.err"
}
rigField(){ ## file, field
	LC_ALL=C awk -F': ' -v wantField="$2" '$1 == wantField { print substr( $0, length( wantField ) + 3 ) ; exit ; }' "$1" 2>/dev/null
}
rigRecordOf(){ ## pending id -- its record, wherever its subsystem keeps it under .local
	[ -n "$1" ] || return 0
	find "$rigWs/.local" -type f -name "$1.md" 2> /dev/null | sed -n 1p
}
rigPendingId(){ sed -n '1s/^PENDING \([^ ]*\).*/\1/p' "$rigTmp/op.out" ; }
rigAddressed(){ ## pending id -- who that request is addressed to, or none
	local addressedFile="$( rigRecordOf "$1" )"
	[ -n "$addressedFile" ] && rigField "$addressedFile" address-to || printf none
}
## The refusal of a bare call: `refused:names-it:wait:enqueue` where it failed naming the authority and both options.
rigRefusal(){ ## authority it must name, exit status to read (default: rigOpRc)
	local refusalRc="${2:-$rigOpRc}" refusalText="$( cat "$rigTmp/op.out" "$rigTmp/op.err" 2> /dev/null )" refusalNames=names-not refusalWait=no-wait refusalEnqueue=no-enqueue
	case "$refusalText" in *'--escalate-enqueue'*) refusalEnqueue=enqueue ;; esac
	[ "$refusalEnqueue" = enqueue ] || [ "$refusalRc" -ne 0 ] || { printf 'acted' ; return 0 ; }
	case "$refusalText" in *"$1"*) refusalNames=names-it ;; esac
	case "$refusalText" in *'--escalate-wait'*) refusalWait=wait ;; esac
	printf 'refused:%s:%s:%s' "$refusalNames" "$refusalWait" "$refusalEnqueue"
}
rigSeen=""
## By the record's id, its file name: a record the tooling moves (a closed one into pending/closed/) is no new one.
rigSeenMark(){ rigSeen=" $( find "$rigWs/.local" -type f -name '*.md' 2> /dev/null | sed 's|.*/||' | LC_ALL=C tr '\n' ' ' )" ; }
rigNewRequest(){ ## -- the id of a request record made since rigSeenMark, whose address-to is set
	local newFile newName
	for newFile in $( find "$rigWs/.local" -type f -name '*.md' 2> /dev/null ) ; do
		case "$rigSeen" in *" ${newFile##*/} "*) continue ;; esac
		[ -n "$( rigField "$newFile" address-to )" ] || continue
		newName="${newFile##*/}" ; printf '%s\n' "${newName%.md}" ; return 0
	done
}
rigHasNew(){ [ -n "$( rigNewRequest )" ] ; }
rigBg(){ ## operation and its arguments -- the console's call in the background, as a group of its own: its pid in rigBgPid
	set -m
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u harnessAgent -u harnessSessionId \
		PATH="$rigTmp/served:$PATH" "${rigEnv[@]}" bash "$rigTools" "$@" ; printf '%s' "$?" > "$rigTmp/bg.rc" ) > "$rigTmp/bg.out" 2> "$rigTmp/bg.err" < /dev/null &
	rigBgPid=$! ; rm -f "$rigTmp/bg.rc" ; rigBgRc="$rigTmp/bg.rc"
	set +m
	rigProcNote "$rigBgPid" ; rigKept="$rigKept $rigBgPid"
}
rigBgEnd(){ ## pid, guard seconds -- its exit status once it ends, `still-running` where the guard ran out first
	local endLeft="$2" endRc=0
	while [ -n "$( rigProcStill "$1" )" ] && [ "$endLeft" -gt 0 ] ; do sleep 1 ; endLeft=$(( endLeft - 1 )) ; done
	if [ -n "$( rigProcStill "$1" )" ] ; then
		rigProcGroupSignal TERM "$1" ; sleep 1 ; rigProcGroupSignal KILL "$1"
		wait "$1" 2> /dev/null || :
		printf still-running ; return 0
	fi
	wait "$1" 2> /dev/null || endRc=$?
	## Called in a $( ) subshell, whose wait cannot read the status of its parent's job: the call kept its own.
	[ ! -s "${rigBgRc:-/nonexistent}" ] || IFS= read -r endRc < "$rigBgRc" || :
	printf '%s' "$endRc"
}
rigWaitFor(){ ## seconds, test command...
	local waitLeft="$1" ; shift
	while ! "$@" && [ "$waitLeft" -gt 0 ] ; do sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
}
rigSettle(){ sleep 2 ; }
## The magic-coordinator's own run, the holder of the requests below: it answers one.
rigRun rigHolder "rig-auth-holder-$rigTag" magic-coordinator spawned human-owner
rigHolderAnswers(){ ## request id, verdict
	rigMemberOp "$rigHolder" magic-coordinator --answer-escalation --team-member magic-coordinator "${1:-none}" "$2"
}

echo "-- 1. the console caller who is the founding run's reports-to ends the session at once --"
rigS1="rig-auth-own-$rigTag"
rigRun rigOwnFounder "$rigS1" magic-coordinator spawned "user-$rigAcct"
rigRun rigOwnMember "$rigS1" keeper-myx joined magic-coordinator
rigOp --manager-session-kill --session-id "$rigS1"
rigSettle
rigAssert "exit 0, no PENDING, both runs gone"                "$rigOpRc:$( rigPendingId ):$( rigAlive "$rigOwnFounderPid" ):$( rigAlive "$rigOwnMemberPid" )" "0::gone:gone"
[ "$( rigAlive "$rigOwnFounderPid" )" = gone ] || rigRefuse "the console's kill ended no run, so nothing below would be measured: $( head -3 "$rigTmp/op.err" | LC_ALL=C tr '\n' ' ' )"

echo "-- 2. a console caller who is not: the bare call fails, every run lives --"
rigS2="rig-auth-coord-$rigTag"
rigRun rigFounder "$rigS2" keeper-myx spawned magic-coordinator
rigRun rigMember "$rigS2" magic-tester joined "user-$rigAcct"
rigOp --manager-session-kill --session-id "$rigS2"
rigSettle
rigAssert "refused, naming the founding run's reports-to and both options" "$( rigRefusal magic-coordinator )" "refused:names-it:wait:enqueue"
rigAssert "both runs live, and neither record is marked"      "$( rigAlive "$rigFounderPid" ):$( rigAlive "$rigMemberPid" ):$( rigMarked "$rigS2" "$rigFounder" ):$( rigMarked "$rigS2" "$rigMember" )" "alive:alive:unmarked:unmarked"

echo "-- 3. --escalate-enqueue: PENDING, a request to the founding run's reports-to, every run lives --"
rigOp --manager-session-kill --session-id "$rigS2" --escalate-enqueue
rigSettle
rigAssert "PENDING, exit 0, a request to magic-coordinator"   "$rigOpRc:$( rigAddressed "$( rigPendingId )" )" "0:magic-coordinator"
rigAssert "both runs live"                                    "$( rigAlive "$rigFounderPid" ):$( rigAlive "$rigMemberPid" )" "alive:alive"

echo "-- 3b. a session with no thread of its own: the request is still made, to the owners role --"
## A session that never had a Slack thread: the kill of it is not lost to that, its request is recorded in the questions store and asked of the owners role, which is reached without one.
rigS3b="rig-auth-silent-$rigTag"
rigRunSilent rigSilent "$rigS3b" keeper-myx spawned magic-coordinator
rigAssert "control: the session has no thread of its own to be asked in" "$( [ -e "$rigWs/.local/agents/sessions/$rigS3b/session.thread" ] && echo thread || echo no-thread ) $( [ -n "$( rigField "$rigWs/.local/agents/spawned/$rigS3b/$rigSilent.spawn.md" session-thread )" ] && echo names-a-thread || echo names-none )" "no-thread names-none"
rigSeenMark
rigOp --manager-session-kill --session-id "$rigS3b" --escalate-enqueue
rigSettle
rigSilentAsk="$( rigNewRequest )"
rigAssert "enqueued: PENDING to the owners role, one warning that says which session had no thread and the request it was recorded as, and the run lives" \
	"$rigOpRc:$( rigPendingId ):$( rigAddressed "$rigSilentAsk" ):$( grep -c -F -- "no thread of its session is known (session $rigS3b)" "$rigTmp/op.err" ):$( grep -c -F -- "it is recorded as $rigSilentAsk" "$rigTmp/op.err" ):$( rigAlive "$rigSilentPid" )" \
	"0:$rigSilentAsk:human-owner:1:1:alive"
rigSilentTs="$( rigField "$( rigRecordOf "$rigSilentAsk" )" question-ts 2> /dev/null )"
[ -n "$rigSilentTs" ] || rigRefuse "the request of the silent session was recorded with no post to read, so its answer could not be measured"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"Allow?"},{"ts":"1700000600.000003","user":"URIGOWNER","text":"allow-once","thread_ts":"%s"}],"has_more":false}\n' "$rigSilentTs" "$rigSilentTs" > "$rigTmp/replies.$rigSilentTs.json"
rigOp --intern-op-pending-reply-collect --ended --context rig-authority
rigSettle
rigAssert "the owners role answers it: the request was no dead end, and the kill lands -- the run is gone" "$( rigAlive "$rigSilentPid" )" gone
## A holder named as a member in a session of its own, `<session>:magic-coordinator`, whose session has no thread: that branch reads the thread of the session it names and must fall back the same way.
rigS3c="rig-auth-silent2-$rigTag"
## the holder's session is one no kill has read: a record written by hand after that is not on its kept list
rigS3h="rig-auth-silent3-$rigTag"
## The holder runs there: a reports-to `<session>:<member>` is taken only while that member runs in that session (AgentsToolsRunRoute), else the route falls back to the owners role before any thread is looked for.
rigRunSilent rigSilentHolder "$rigS3h" magic-coordinator joined
rigRunSilent rigSilent2 "$rigS3c" keeper-myx spawned "$rigS3h:magic-coordinator"
rigSeenMark
rigOp --manager-session-kill --session-id "$rigS3c" --escalate-enqueue
rigSettle
rigSilentAsk2="$( rigNewRequest )"
rigAssert "a holder named <session>:magic-coordinator whose session has no thread either: the request is made to the owners role all the same, said of the session it could not be asked in, and the run lives" \
	"$rigOpRc:$( rigAddressed "$rigSilentAsk2" ):$( grep -c -F -- "no thread of its session is known (session $rigS3h)" "$rigTmp/op.err" ):$( rigAlive "$rigSilent2Pid" )" \
	"0:human-owner:1:alive"

echo "-- 4. --run of a run that reports to the owners role: the request goes to human-owner --"
rigS4="rig-auth-owner-$rigTag"
rigRun rigOwned "$rigS4" keeper-myx spawned human-owner
rigOp --manager-session-kill --session-id "$rigOwned" --run --escalate-enqueue
rigSettle
rigAssert "PENDING, a request to human-owner"                 "$rigOpRc:$( rigAddressed "$( rigPendingId )" )" "0:human-owner"
rigAssert "the run lives"                                     "$( rigAlive "$rigOwnedPid" )" alive

echo "-- 5. a console account mapped to the owner: the kill ends the run at the first try, with no confirmation --"
## The control of a console not mapped to the owner, whose bare kill is refused, is section 2 above.
rigMapOwnerTo "$rigAcct"
rigRun rigOwned5 "$rigS4" keeper-myx spawned human-owner
rm -f "$rigTmp"/post.* "$rigTmp/posts"
rigSeenMark
rigOp --manager-session-kill --session-id "$rigOwned5" --run
rigSettle
rigAssert "at once: exit 0, no PENDING, and the run is gone"   "$rigOpRc:$( rigPendingId ):$( rigAlive "$rigOwned5Pid" )" "0::gone"
rigAssert "no confirmation is asked, and nothing is posted to the owner" "$( [ -n "$( rigNewRequest )" ] && printf asked || printf none ):$( cat "$rigTmp"/post.* 2> /dev/null | grep -c -F 'URIGOWNER' | awk '{ print ( $1 >= 1 ) ? "posted" : "not-posted" ; }' )" "none:not-posted"
rigMapOwnerTo rig-owner-account

echo "-- 6. --escalate-wait: approved by the holder, or the timeout --"
rigS6="rig-auth-wait-$rigTag"
rigRun rigWaited "$rigS6" keeper-myx spawned magic-coordinator
rigSeenMark
rigBg --manager-session-kill --session-id "$rigWaited" --run --escalate-wait
rigWaitFor 20 rigHasNew
rigW1="$( rigNewRequest )"
rigAssert "it waits, its request made, the run alive"         "$( [ -n "$rigW1" ] && [ -n "$( rigProcStill "$rigBgPid" )" ] && printf waiting || printf not-waiting ):$( rigAlive "$rigWaitedPid" )" "waiting:alive"
rigHolderAnswers "$rigW1" allow-once
rigAssert "approved by the holder: exit 0"                    "$( rigBgEnd "$rigBgPid" 30 )" 0
rigSettle
rigAssert "and acted: the run is gone"                        "$( rigAlive "$rigWaitedPid" )" gone
rigRun rigWaited2 "$rigS6" keeper-myx spawned magic-coordinator
rigSeenMark
rigBg --manager-session-kill --session-id "$rigWaited2" --run --escalate-wait --timeout 20
rigWaitFor 15 rigHasNew
rigAssert "it waits, its request made"                        "$( [ -n "$( rigNewRequest )" ] && [ -n "$( rigProcStill "$rigBgPid" )" ] && printf waiting || printf not-waiting )" waiting
rigAssert "no answer: exit 124 at the timeout"                "$( rigBgEnd "$rigBgPid" 30 )" 124
rigAssert "and the run lives"                                 "$( rigAlive "$rigWaited2Pid" )" alive

echo "-- 7. TaskStop from a member's run: refused with the same lines unless it is the target's reports-to --"
rigS7="rig-auth-stop-$rigTag"
rigRun rigLead "$rigS7" magic-coordinator spawned human-owner
rigRun rigTarget "$rigS7" magic-tester joined magic-coordinator
rigRun rigBystander "$rigS7" keeper-myx joined magic-coordinator
rigCall "$rigBystander" keeper-myx "$rigS7" TaskStop "{\"task_id\":\"$rigTarget\"}"
rigSettle
rigAssert "from a member that is not its reports-to: refused, as the console is" "$( rigRefusal magic-coordinator 1 )" "refused:names-it:wait:enqueue"
rigAssert "and the target lives"                              "$( rigAlive "$rigTargetPid" )" alive
rigCall "$rigBystander" keeper-myx "$rigS7" TaskStop "{\"task_id\":\"$rigTarget\",\"escalate\":\"enqueue\"}"
rigSettle
rigAssert "with escalate: "enqueue", as the console's --escalate-enqueue: PENDING, a request to the reports-to" "$( rigAddressed "$( rigPendingId )" )" magic-coordinator
rigAssert "and the target still lives"                        "$( rigAlive "$rigTargetPid" )" alive
rigRun rigTarget7 "$rigS7" magic-tester joined magic-coordinator
rigCall "$rigLead" magic-coordinator "$rigS7" TaskStop "{\"task_id\":\"$rigTarget7\"}"
rigSettle
rigAssert "from its reports-to: stopped, no PENDING"          "$( rigPendingId ):$( rigAlive "$rigTarget7Pid" )" ":gone"

echo "-- 8. a DISMISSED from a member's run: refused and not posted unless from the target's reports-to --"
rm -f "$rigTmp"/post.* "$rigTmp/posts"
rigCall "$rigBystander" keeper-myx "$rigS7" SendMessage "{\"to\":\"session-current\",\"address_to\":\"magic-tester\",\"message\":\"DISMISSED\"}"
rigAssert "from a member that is not its reports-to: not posted, refused as the console is" \
	"$( cat "$rigTmp"/post.* 2> /dev/null | grep -c 'DISMISSED' ):$( rigRefusal magic-coordinator 1 )" "0:refused:names-it:wait:enqueue"
rm -f "$rigTmp"/post.* "$rigTmp/posts"
rigCall "$rigLead" magic-coordinator "$rigS7" SendMessage "{\"to\":\"session-current\",\"address_to\":\"magic-tester\",\"message\":\"DISMISSED\"}"
rigAssert "from its reports-to: posted"                       "$( cat "$rigTmp"/post.* 2> /dev/null | grep -c 'DISMISSED' )" 1

echo "-- 9. a deploy-like script waits for the approval, and goes on only once approved --"
## The stand-in deploy: one step needing the authority, waited for, then its next step.
printf '#!/usr/bin/env bash\nbash "$RIG_TOOLS" --manager-session-kill --session-id "$1" --run --escalate-wait --timeout 60 || exit $?\necho DEPLOY-NEXT-STEP\n' > "$rigTmp/deploy.rig.sh"
rigDeploy(){ ## run id -- the stand-in deploy in the background, as a group of its own: its pid in rigBgPid
	set -m
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u harnessAgent -u harnessSessionId \
		PATH="$rigTmp/served:$PATH" "${rigEnv[@]}" RIG_TOOLS="$rigTools" bash "$rigTmp/deploy.rig.sh" "$1" ; printf '%s' "$?" > "$rigTmp/deploy.rc" ) > "$rigTmp/deploy.out" 2> "$rigTmp/deploy.err" < /dev/null &
	rigBgPid=$! ; rm -f "$rigTmp/deploy.rc" ; rigBgRc="$rigTmp/deploy.rc"
	set +m
	rigProcNote "$rigBgPid" ; rigKept="$rigKept $rigBgPid"
}
rigS9="rig-auth-deploy-$rigTag"
rigRun rigDeployed "$rigS9" keeper-myx spawned magic-coordinator
rigSeenMark
rigDeploy "$rigDeployed"
rigWaitFor 20 rigHasNew
rigAssert "it waits at that step, its request made"           "$( [ -n "$( rigNewRequest )" ] && [ -n "$( rigProcStill "$rigBgPid" )" ] && printf waiting || printf not-waiting ):$( LC_ALL=C grep -c DEPLOY-NEXT-STEP "$rigTmp/deploy.out" )" "waiting:0"
rigHolderAnswers "$( rigNewRequest )" allow-once
rigAssert "approved: it goes on to its next step, exit 0"     "$( rigBgEnd "$rigBgPid" 30 ):$( LC_ALL=C grep -c DEPLOY-NEXT-STEP "$rigTmp/deploy.out" )" "0:1"
rigRun rigDeployed2 "$rigS9" keeper-myx spawned magic-coordinator
rigSeenMark
rigDeploy "$rigDeployed2"
rigWaitFor 20 rigHasNew
rigHolderAnswers "$( rigNewRequest )" deny
rigAssert "denied: it stops with exit 1, its next step never run" "$( rigBgEnd "$rigBgPid" 30 ):$( LC_ALL=C grep -c DEPLOY-NEXT-STEP "$rigTmp/deploy.out" )" "1:0"
rigAssert "and the run lives"                                 "$( rigAlive "$rigDeployed2Pid" )" alive

echo "-- 10. TaskStop from a client session, served with no spawned member: it stops the runs it started, and no others --"
rigClientCall(){ ## the client's session id, tool, arguments JSON -- one served call as the server makes it for a native client
	rigOpRc=0
	( cd "$rigWs" && printf '%s' "$3" | env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u ANTHROPIC_API_KEY -u OPENAI_API_KEY -u MDAT_SPAWN_CALLER_WAITS \
		-u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u MDAT_TEAM_MEMBER -u harnessAgent -u harnessSessionId \
		PATH="$rigTmp/served:/usr/bin:/bin" MDLT_ORIGIN="$MDLT_ORIGIN" "${rigEnv[@]}" MDAT_SPAWN_SESSION_ID="$1" \
		bash "$rigHarness" --intern-tool "$2" ) > "$rigTmp/op.out" 2> "$rigTmp/op.err"
}
rigChild(){ ## variable to set, the run's own session, the session that started it -- a run as that session's spawn records it
	rigRun "$1" "$2" magic-tester spawned "$3:magic-coordinator"
	local childFile="$rigWs/.local/agents/spawned/$2/${!1}.spawn.md"
	LC_ALL=C awk -v parentId="$3" '$0 == "---" && ++fenceSeen == 2 { print "parent-session-id: " parentId ; print "parent-member: magic-coordinator" ; } { print ; }' "$childFile" > "$childFile.new" && mv -f "$childFile.new" "$childFile"
}
rigClient="rig-auth-client-$rigTag"
rigS10="rig-auth-child-$rigTag"
rigChild rigOwnChild "$rigS10" "$rigClient"
rigSeenMark
rigClientCall "$rigClient" TaskStop "{\"task_id\":\"$rigOwnChild\"}"
rigSettle
rigAssert "the session that started the run stops it: no refusal, nothing asked, the run gone" \
	"$( grep -c -F -- 'needs the authority' "$rigTmp/op.out" ):$( [ -n "$( rigNewRequest )" ] && printf asked || printf none ):$( rigAlive "$rigOwnChildPid" )" "0:none:gone"
rigAssert "control: the record carries the kill mark" "$( rigMarked "$rigS10" "$rigOwnChild" )" marked
rigChild rigOtherChild "$rigS10" "$rigClient"
echo "DEBUG before: $( rigAlive "$rigOtherChildPid" ) $rigOtherChild $rigOtherChildPid" ; cat "$rigTmp/op.out"
rigClientCall "rig-auth-stranger-$rigTag" TaskStop "{\"task_id\":\"$rigOtherChild\"}"
echo "DEBUG stranger:" ; cat "$rigTmp/op.out" "$rigTmp/op.err"
rigSettle
rigAssert "a client session that did not start it: refused, the run alive" \
	"$( rigRefusal "$rigClient:magic-coordinator" 1 ):$( rigAlive "$rigOtherChildPid" )" "refused:names-it:wait:enqueue:alive"
rigClientCall "" TaskStop "{\"task_id\":\"$rigOtherChild\"}"
rigSettle
rigAssert "a caller with no session at all: refused, the run alive" \
	"$( rigRefusal "$rigClient:magic-coordinator" 1 ):$( rigAlive "$rigOtherChildPid" )" "refused:names-it:wait:enqueue:alive"
## A member's run whose own id is the parent session's, as a restart of a session's member has: it is a member, not the session that asked.
rigCall "$rigClient" keeper-myx "$rigClient" TaskStop "{\"task_id\":\"$rigOtherChild\"}"
rigSettle
rigAssert "a member's run under that id, not the named holder: refused, the run alive" \
	"$( rigRefusal magic-coordinator 1 ):$( rigAlive "$rigOtherChildPid" )" "refused:names-it:wait:enqueue:alive"

echo "-- 11. an allow-session answered to a client session holds for its next stop there --"
rigS11="rig-auth-reuse-$rigTag"
rigRun rigReuseOne "$rigS11" magic-tester spawned magic-coordinator
rigRun rigReuseTwo "$rigS11" keeper-myx joined magic-coordinator
rigStranger="rig-auth-stranger-$rigTag"
rigClientCall "$rigStranger" TaskStop "{\"task_id\":\"$rigReuseOne\",\"escalate\":\"enqueue\"}"
rigSettle
rigReuseAsk="$( rigPendingId )"
rigAssert "control: the first stop is asked, the run alive"   "$( rigAddressed "$rigReuseAsk" ):$( rigAlive "$rigReuseOnePid" )" "magic-coordinator:alive"
rigHolderAnswers "$rigReuseAsk" allow-session
rigWaitFor 20 eval '[ "$( rigAlive "$rigReuseOnePid" )" = gone ]'
rigAssert "answered allow-session: the first run is stopped"  "$( rigAlive "$rigReuseOnePid" )" gone
rigSeenMark
rigClientCall "$rigStranger" TaskStop "{\"task_id\":\"$rigReuseTwo\"}"
rigSettle
rigAssert "the next stop in that session acts at once: nothing asked, the run gone" \
	"$( grep -c -F -- 'needs the authority' "$rigTmp/op.out" ):$( [ -n "$( rigNewRequest )" ] && printf asked || printf none ):$( rigAlive "$rigReuseTwoPid" )" "0:none:gone"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ AUTHORITY DISMISS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'AUTHORITY_DISMISS: OK (%d assertions, offline)\n' "$rigPassCount"
