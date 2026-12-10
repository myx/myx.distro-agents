#!/usr/bin/env bash
## Where a message lands, by the team rules (magic-team.basic.md, Channels and threads): a person outside the team is answered in the thread of their own message and only a known person is written to; a work-duty posts in its own session thread, the day-first greeting excepted; an account id written plain is said as the person the contact store names; a top-level post goes into the newest reply owed in that conversation and not stale, else the thread the run was started for, and neither with --told or --update-ts; a send to the human-owner by name answers in the thread of his open message where it is fresh.
## The rig holds the person as a contact in its own data root, a machine-wide members registry in its own home, and a fake curl answering conversations.info, conversations.replies (from a file the row writes) and chat.postMessage. Nothing leaves the machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"

[ -x "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: dispatcher not found: $MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-contacts.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSlackOutsideReplyFloorCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/schedule/owed" "$rigTmp/bin" "$rigTmp/home" "$rigTmp/skills/magic-team" "$rigTmp/scenario" "$rigTmp/data" "$rigTmp/spawn"
cat > "$rigTmp/bin/curl" <<'STUB'
#!/bin/sh
## The fake curl of this check: logs the method and answers the four the send makes; the thread is whatever the row wrote to replies.json, and the conversation asked about is read from argv, from stdin and from a file named in argv (channel@<file>).
for curlArg in "$@" ; do case "$curlArg" in https://slack.com/api/*) apiMethod="${curlArg#https://slack.com/api/}" ;; esac ; done
inText="" ; [ -t 0 ] || inText="$( cat )"
for curlArg in "$@" ; do case "$curlArg" in channel@*) inText="$inText $( cat "${curlArg#channel@}" 2> /dev/null )" ;; esac ; done
printf '%s\n' "$apiMethod" >> "$RIG_SCENARIO/calls.log"
case "$apiMethod" in
	auth.test) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGBOT01"}\n' ;;
	conversations.info)
		case "$* $inText" in
			*DRIGOWNER1*) printf '{"ok":true,"channel":{"id":"DRIGOWNER1","is_im":true,"is_mpim":false,"user":"URIGOWNER"}}\n' ;;
			*CRIGCHAN01*) printf '{"ok":true,"channel":{"id":"CRIGCHAN01","is_im":false,"is_mpim":false}}\n' ;;
			*) printf '{"ok":true,"channel":{"id":"DRIGJULIA1","is_im":true,"is_mpim":false,"user":"URIGJULIA1"}}\n' ;;
		esac
	;;
	conversations.replies|conversations.history) cat "$RIG_SCENARIO/replies.json" ;;
	conversations.open) printf '{"ok":true,"channel":{"id":"DRIGOWNER1"}}\n' ;;
	chat.postMessage) { for curlArg in "$@" ; do case "$curlArg" in *@/*) cat "${curlArg#*@}" 2> /dev/null ; echo ;; esac ; done ; printf '%s\n' "$inText" ; } >> "$RIG_SCENARIO/posts.log" ; printf '{"ok":true,"channel":"DRIGJULIA1","ts":"1.000001","message":{"ts":"1.000001","user":"URIGBOT01"}}\n' ;;
	*) printf '{"ok":true}\n' ;;
esac
STUB
chmod +x "$rigTmp/bin/curl"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-sentinel-%s-TOKEN\n' "$$" > "$rigWs/.local/.agents/magic-team.agent.env"
rigContactSeed "$rigTmp/data" magic-team julia URIGJULIA1 - || exit 1
printf '{"ok":true,"messages":[{"ts":"1700000000.000001","user":"URIGJULIA1","text":"комментарии в Jira, посмотрите"}],"has_more":false}\n' > "$rigTmp/scenario/replies.json"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigSend(){ ## result file, target, body, [extra options...]
	printf '%s' "$3" | ( cd "$rigWs" && env -i MDAT_SEND_FLOOR="hold" HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigTmp/data" RIG_SCENARIO="$rigTmp/scenario" ${RIG_CONV:+MDAT_CONVERSATION_THREADS="$RIG_CONV" MDAT_SESSION_THREAD="$RIG_CONV"} ${RIG_DUTY:+MDAT_SPAWN_SESSION_ID=rig-duty MDAT_SPAWN_SANDBOX_ROOT="$rigTmp/spawn"} \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --slack-send-message --team-member magic-team "$2" --identity-bot "${@:4}" --from-stdin ) > "$1" 2>&1
	printf '%s' "$?" > "$1.rc"
}
rigPostsSoFar=0

echo "-- a person outside the team --"
rigSend "$rigTmp/a" DRIGJULIA1 "Здравствуйте."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a known person, nothing asked yet: a post at the top of their conversation opens a new subject, as named" \
	"$( < "$rigTmp/a.rc" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 $rigPostsSoFar"
printf '%s\tslack:DRIGJULIA1:1700000000.000001\tURIGJULIA1\tвопрос\n' "$( date +%s )" > "$rigWs/.local/agents/schedule/owed/magic-team"
rigSend "$rigTmp/b" DRIGJULIA1 "Комментарии прочитаны."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "the person asked in a thread: a top-level send goes into that thread, and the send says so" \
	"$( < "$rigTmp/b.rc" ) $( LC_ALL=C grep -c 'asked in the thread slack:DRIGJULIA1:1700000000.000001' "$rigTmp/b" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 $rigPostsSoFar"
rigSend "$rigTmp/c" DRIGJULIA1:1700000000.000001 "Комментарии прочитаны."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "the thread named by the caller: posted there" "$( < "$rigTmp/c.rc" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 $rigPostsSoFar"
rm -f "$rigTmp/data/contacts/persons/julia-magic-team.md"
rigSend "$rigTmp/d" DRIGJULIA1:1700000000.000001 "Здравствуйте."
rigAssert "a person the contact store does not know: refused by the contact gate, nothing posted" \
	"$( < "$rigTmp/d.rc" ) $( LC_ALL=C grep -c 'is not a known contact' "$rigTmp/d" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "1 1 $rigPostsSoFar"
rigContactSeed "$rigTmp/data" magic-team julia URIGJULIA1 - || exit 1

echo "-- @here only where the caller means it --"
## A send naming nobody heads itself to the place in plain text; only --address-to @here pings everyone there.
: > "$rigTmp/scenario/posts.log"
rigSend "$rigTmp/l" CRIGCHAN01:1700000000.000001 "Ответ в ветке."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a channel-thread reply naming nobody: posted, addressed to the author of the message it answers, no @here" \
	"$( < "$rigTmp/l.rc" ) $( LC_ALL=C grep -q 'URIGJULIA1' "$rigTmp/scenario/posts.log" && printf 1 || printf 0 ) $( LC_ALL=C grep -c 'here' "$rigTmp/scenario/posts.log" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 0 $rigPostsSoFar"
: > "$rigTmp/scenario/posts.log"
rigSend "$rigTmp/m" CRIGCHAN01 "A post to the channel."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a top-level post naming nobody: posted, headed to this conversation, no @here" \
	"$( < "$rigTmp/m.rc" ) $( LC_ALL=C grep -q 'this conversation' "$rigTmp/scenario/posts.log" && printf 1 || printf 0 ) $( LC_ALL=C grep -c 'here' "$rigTmp/scenario/posts.log" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 0 $rigPostsSoFar"
: > "$rigTmp/scenario/posts.log"
rigSend "$rigTmp/n" CRIGCHAN01 "Everyone: the release is out." --address-to @here
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "--address-to @here, said by the caller: posted with the broadcast" \
	"$( < "$rigTmp/n.rc" ) $( LC_ALL=C grep -q '"range":"here"' "$rigTmp/scenario/posts.log" && printf 1 || printf 0 ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 $rigPostsSoFar"

echo "-- a contact addressed by its id --"
## A contact's id names that person's Slack account from the record; a record with no Slack id is refused, never guessed.
: > "$rigTmp/scenario/posts.log"
rigSend "$rigTmp/o" CRIGCHAN01:1700000000.000001 "Ответ." --address-to julia-magic-team
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "--address-to <contact id>: posted, addressed to the account its record holds" \
	"$( < "$rigTmp/o.rc" ) $( LC_ALL=C grep -q '"user_id":"URIGJULIA1"' "$rigTmp/scenario/posts.log" && printf 1 || printf 0 ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 $rigPostsSoFar"
rigContactSeed "$rigTmp/data" magic-team ilya - ilya@rig.invalid || exit 1
rigSend "$rigTmp/p" CRIGCHAN01 "Сообщение." --address-to ilya-magic-team
rigAssert "a message, not a reply, --address-to <contact id> whose record holds no Slack id: refused, nothing posted" \
	"$( < "$rigTmp/p.rc" ) $( LC_ALL=C grep -c 'the contact record holds no Slack id' "$rigTmp/p" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "1 1 $rigPostsSoFar"
rigAssert "and the refusal ends with the one call that works, and names no second one" \
	"$( LC_ALL=C grep -c -F 'Nothing was sent. Send it again with --address-to set to their Slack account id, as the user field of their message in --slack-read shows it.' "$rigTmp/p" ) $( LC_ALL=C grep -c -F 'NEXT:' "$rigTmp/p" || : )" "1 0"

echo "-- a reply under a message of another conversation --"
## Slack answers thread_not_found: the ts is no message of this conversation, and a post would land at its top level. Refused, nothing posted.
cp "$rigTmp/scenario/replies.json" "$rigTmp/scenario/replies.kept"
printf '{"ok":false,"error":"thread_not_found"}\n' > "$rigTmp/scenario/replies.json"
rigSend "$rigTmp/q" CRIGCHAN01:1700000000.999999 "Ответ."
rigAssert "a reply whose thread is not in this conversation: refused, nothing posted" \
	"$( < "$rigTmp/q.rc" ) $( LC_ALL=C grep -c 'is no thread of this conversation' "$rigTmp/q" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "1 1 $rigPostsSoFar"
mv -f "$rigTmp/scenario/replies.kept" "$rigTmp/scenario/replies.json"

echo "-- a top-level post goes into the thread where a reply is owed, else the thread the run was started for --"
rigOwedLine(){ ## age in seconds, address, text, account (the person's, URIGJULIA1 where none): one line of the owed store
	printf '%s\t%s\t%s\t%s\n' "$(( $( date +%s ) - $1 ))" "$2" "${4:-URIGJULIA1}" "$3" >> "$rigWs/.local/agents/schedule/owed/magic-team"
}
rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGCHAN01:1700000000.000001 "a question"
rigSend "$rigTmp/r1" CRIGCHAN01 "An answer to the channel."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "control: a reply owed in a channel, fresh: the post goes into that thread, and the send says so" \
	"$( < "$rigTmp/r1.rc" ) $( LC_ALL=C grep -c -F -- 'asked in the thread slack:CRIGCHAN01:1700000000.000001' "$rigTmp/r1" 2> /dev/null || : ) $( LC_ALL=C grep -c "\"thread_ts\":\"1700000000.000001\"" "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 1 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGCHAN01:1700000000.000001 "a question"
rigSend "$rigTmp/r2" CRIGCHAN01 "An announcement for the channel." --told
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "--told posts at the top: the owed thread is not used, and the send says nothing of it" \
	"$( < "$rigTmp/r2.rc" ) $( LC_ALL=C grep -c -F -- 'asked in the thread' "$rigTmp/r2" 2> /dev/null || : ) $( LC_ALL=C grep -c '"thread_ts"' "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 0 0 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGCHAN01:1700000000.000001 "a question"
rigUpdatesSoFar="$( LC_ALL=C grep -c '^chat.update$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )"
rigSend "$rigTmp/r3" CRIGCHAN01 "The edited text." --update-ts 1700000000.000900
rigAssert "--update-ts edits in place: the owed thread is not used, one chat.update is sent, and no post is made" \
	"$( LC_ALL=C grep -c -F -- 'asked in the thread' "$rigTmp/r3" 2> /dev/null || : ) $(( $( LC_ALL=C grep -c '^chat.update$' "$rigTmp/scenario/calls.log" 2> /dev/null || : ) - rigUpdatesSoFar )) $( LC_ALL=C grep -c '"thread_ts"' "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 0 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGOTHER9:1700000000.000001 "a question in another channel"
rigSend "$rigTmp/r4" CRIGCHAN01 "A post to the channel."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "an owed line of another channel is left alone: the post is top-level, and the send says nothing of it" \
	"$( < "$rigTmp/r4.rc" ) $( LC_ALL=C grep -c -F -- 'asked in the thread' "$rigTmp/r4" 2> /dev/null || : ) $( LC_ALL=C grep -c '"thread_ts"' "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 0 0 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 90000 slack:CRIGCHAN01:1700000000.000001 "a question from a day ago"
rigSend "$rigTmp/r5" CRIGCHAN01 "A post to the channel."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a stale owed line (older than three times MDAT_OWED_REPLY_SECONDS) is ignored: the post is top-level" \
	"$( < "$rigTmp/r5.rc" ) $( LC_ALL=C grep -c -F -- 'asked in the thread' "$rigTmp/r5" 2> /dev/null || : ) $( LC_ALL=C grep -c '"thread_ts"' "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 0 0 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
RIG_CONV="CRIGOTHER9:1700000000.000001" rigSend "$rigTmp/r6" CRIGCHAN01 "A post to the channel."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a request thread of another channel is ignored: the post is top-level, and the send says nothing of it" \
	"$( < "$rigTmp/r6.rc" ) $( LC_ALL=C grep -c -F -- 'started for the message' "$rigTmp/r6" 2> /dev/null || : ) $( LC_ALL=C grep -c '"thread_ts"' "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 0 0 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
RIG_CONV="CRIGCHAN01:1700000000.000001" rigSend "$rigTmp/r7" CRIGCHAN01 "An answer, in the thread the run was started for."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "control: nothing owed, and the request thread in this channel: the post goes into it, and the send says so" \
	"$( < "$rigTmp/r7.rc" ) $( LC_ALL=C grep -c -F -- 'started for the message in the thread CRIGCHAN01:1700000000.000001' "$rigTmp/r7" 2> /dev/null || : ) $( LC_ALL=C grep -c "\"thread_ts\":\"1700000000.000001\"" "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 1 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGCHAN01:1700000000.000001 "a question"
RIG_CONV="CRIGCHAN01:1700000000.000300" rigSend "$rigTmp/r8" CRIGCHAN01 "An answer."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "one order: the owed thread beats the request thread of the same channel" \
	"$( < "$rigTmp/r8.rc" ) $( LC_ALL=C grep -c -F -- 'asked in the thread slack:CRIGCHAN01:1700000000.000001' "$rigTmp/r8" 2> /dev/null || : ) $( LC_ALL=C grep -c -F -- 'started for the message' "$rigTmp/r8" 2> /dev/null || : ) $( LC_ALL=C grep -c "\"thread_ts\":\"1700000000.000001\"" "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 0 1 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGCHAN01:1700000000.000001 "a question"
rigOwedLine 30 slack:CRIGCHAN01 "an address with no ts"
rigSend "$rigTmp/r9" CRIGCHAN01 "An answer past a malformed line."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a malformed owed line is said once and skipped: the valid owed thread is used" \
	"$( < "$rigTmp/r9.rc" ) $( LC_ALL=C grep -c -F -- 'which is not slack:<channel>:<ts>' "$rigTmp/r9" 2> /dev/null || : ) $( LC_ALL=C grep -c "\"thread_ts\":\"1700000000.000001\"" "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 1 $rigPostsSoFar"

rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
cp "$rigTmp/scenario/replies.json" "$rigTmp/scenario/replies.kept"
printf '{"ok":false,"error":"thread_not_found"}\n' > "$rigTmp/scenario/replies.json"
RIG_CONV="CRIGCHAN01:1700000000.000001" rigSend "$rigTmp/r10" CRIGCHAN01 "An answer."
mv -f "$rigTmp/scenario/replies.kept" "$rigTmp/scenario/replies.json"
rigAssert "a derived thread Slack refuses: refused, nothing posted, and the send names the rule that chose it and --told" \
	"$( < "$rigTmp/r10.rc" ) $( LC_ALL=C grep -c -F -- 'The thread was taken because this session was started for the message' "$rigTmp/r10" 2> /dev/null || : ) $( LC_ALL=C grep -c -F -- 'Pass --told to post at the top instead' "$rigTmp/r10" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "1 1 1 $rigPostsSoFar"
rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved"

echo "-- a send to the human-owner by name answers in the thread of his open message, if it is fresh --"
mkdir -p "$rigWs/.local/agents/cache"
printf '1\nhuman-owner=URIGOWNER=owner=Rig Owner=Rig Owner=rig\n' > "$rigWs/.local/agents/cache/slack-identities.cache"
rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGCHAN01:1700000000.000001 "a question of his" URIGOWNER
rigSend "$rigTmp/s1" human-owner "An answer to the owner."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "control: a fresh reply owed to him: the post goes into that thread, and the send says so" \
	"$( < "$rigTmp/s1.rc" ) $( LC_ALL=C grep -c -F -- 'the human-owner asked in the thread CRIGCHAN01:1700000000.000001' "$rigTmp/s1" 2> /dev/null || : ) $( LC_ALL=C grep -c "\"thread_ts\":\"1700000000.000001\"" "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 1 $rigPostsSoFar"
rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 90000 slack:CRIGCHAN01:1700000000.000001 "a question of his from a day ago" URIGOWNER
rigSend "$rigTmp/s2" human-owner "A note to the owner."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a reply owed to him for a day is stale: the post stays top-level, and the send says nothing of it" \
	"$( < "$rigTmp/s2.rc" ) $( LC_ALL=C grep -c -F -- 'the human-owner asked in the thread' "$rigTmp/s2" 2> /dev/null || : ) $( LC_ALL=C grep -c '"thread_ts"' "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 0 0 $rigPostsSoFar"
rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGCHAN01:1700000000.000001 "a question of his" URIGOWNER
rigSend "$rigTmp/s3" human-owner "An announcement to the owner." --told
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "--told posts at the top even with a fresh reply owed to him" \
	"$( < "$rigTmp/s3.rc" ) $( LC_ALL=C grep -c -F -- 'the human-owner asked in the thread' "$rigTmp/s3" 2> /dev/null || : ) $( LC_ALL=C grep -c '"thread_ts"' "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 0 0 $rigPostsSoFar"
rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved" ; : > "$rigTmp/scenario/posts.log"
rigOwedLine 60 slack:CRIGCHAN01:1700000000.000001 "a question of his" URIGOWNER
RIG_CONV="CRIGCHAN01:1700000000.000300" rigSend "$rigTmp/s4" human-owner "An answer to the owner."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "one order: a reply owed to him beats the request thread of the same channel" \
	"$( < "$rigTmp/s4.rc" ) $( LC_ALL=C grep -c "\"thread_ts\":\"1700000000.000001\"" "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c "\"thread_ts\":\"1700000000.000300\"" "$rigTmp/scenario/posts.log" 2> /dev/null || : ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 0 $rigPostsSoFar"
rm -f "$rigWs/.local/agents/schedule/owed/magic-team" "$rigWs/.local/agents/schedule/owed/magic-team.dismissed" "$rigWs/.local/agents/schedule/owed/magic-team.proved"

echo "-- the human-owner's conversation --"
rigLong="$( printf 'Measured: %s. ' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 )"
rigSend "$rigTmp/e" DRIGOWNER1 "$rigLong
The measurement stands."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a report to the owner: posted as written" "$( < "$rigTmp/e.rc" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 $rigPostsSoFar"
rigSend "$rigTmp/f" DRIGOWNER1 "The note came from URIGJULIA1 this morning."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a bare account id in the body is said as the person the store names, and the send says so" \
	"$( < "$rigTmp/f.rc" ) $( LC_ALL=C grep -c "is said as 'rig julia'" "$rigTmp/f" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 $rigPostsSoFar"
rigSend "$rigTmp/g" DRIGOWNER1 "The note came from URIGNOBODY9 this morning."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "an account id the store does not know is said as an account with no record" \
	"$( < "$rigTmp/g.rc" ) $( LC_ALL=C grep -c "is said as 'an account with no record'" "$rigTmp/g" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 1 $rigPostsSoFar"

echo "-- a work-duty posts in its session thread --"
## The rig has no session thread, so a redirected send ends short of a post: the line and the unchanged post count are the evidence.
printf -- '---\nspawn-id: rig-duty\nowner: magic-team\nstatus: spawn-started\nroutine: magic-team.work-duty.routine.md\n---\n' > "$rigTmp/spawn/rig-duty.spawn.md"
RIG_DUTY=yes rigSend "$rigTmp/h" magic-team "Day first: on duty.
Three items read, two answered."
rigAssert "a work-duty's post to magic-team, nothing told it: delivered to its session thread instead, the channel untouched" \
	"$( LC_ALL=C grep -c 'never at the root of the team channel' "$rigTmp/h" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "1 $rigPostsSoFar"
RIG_DUTY=yes rigSend "$rigTmp/i" magic-team "Day first: on duty." --told
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "the routine step that names the channel, with --told: posted to magic-team" "$( < "$rigTmp/i.rc" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 $rigPostsSoFar"
printf -- '---\nspawn-id: rig-duty\nowner: magic-team\nstatus: spawn-started\nroutine: magic-team.work-duty.routine.md\nday-first: yes\n---\n' > "$rigTmp/spawn/rig-duty.spawn.md"
rm -f "$rigWs/.local/agents/comms-slack-send."*.log
RIG_DUTY=yes rigSend "$rigTmp/j" magic-team "Day first: on duty."
rigPostsSoFar=$(( rigPostsSoFar + 1 ))
rigAssert "a day-first run's first post to magic-team is the greeting: posted" "$( < "$rigTmp/j.rc" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "0 $rigPostsSoFar"
RIG_DUTY=yes rigSend "$rigTmp/k" magic-team "Second word to the channel."
rigAssert "its second post to magic-team: delivered to the session thread instead" \
	"$( LC_ALL=C grep -c 'never at the root of the team channel' "$rigTmp/k" ) $( LC_ALL=C grep -c '^chat.postMessage$' "$rigTmp/scenario/calls.log" 2> /dev/null || : )" "1 $rigPostsSoFar"

if [ "$rigFailCount" = "0" ] ; then
	printf 'SLACK_OUTSIDE_REPLY_FLOOR: OK (%s assertions, offline, rig tree only)\n' "$rigPassCount"
else
	printf '⛔ SLACK OUTSIDE REPLY FLOOR CHECK FAILED: %s of %s assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))"
	exit 1
fi
