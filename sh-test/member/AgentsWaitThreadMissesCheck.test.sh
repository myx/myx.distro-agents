#!/usr/bin/env bash
## Behavioural check on what a Wait on an asked question (ask:<pending-id>) and a default Wait must see, run against a scenario workspace with a fake curl first on PATH that answers by token and method, so no request leaves the rig. It holds: replies read under the bot or the member's account as the ask went out, replies after a readback, top-level messages of a direct conversation, stored source sets and floors, refused threads read once and retried after the hour, and the identity a post went out under.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTest="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="magic-tester"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTools" ] || rigRefuse "DistroAgentsTools.fn.sh not found at the origin this workspace resolves: $rigTools"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to act under"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitThreadMissesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigScenario="$rigTmp/scenario"
mkdir -p "$rigTmp/bin" "$rigWs/.local/.agents" "$rigWs/.local/agents/pending" "$rigWs/.local/temp" "$rigScenario"
cat > "$rigTmp/bin/curl" <<- 'EOF'
	#!/usr/bin/env bash
	set -u
	rigAuth="$( cat )"
	rigMethod="" rigChannel=""
	for rigArg in "$@" ; do
		case "$rigArg" in
			https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ;;
			channel@*) rigChannel="$( cat "${rigArg#channel@}" 2> /dev/null )" ;;
		esac
	done
	rigWho=user ; case "$rigAuth" in *rig-bot-*) rigWho=bot ;; esac
	printf '%s %s %s\n' "$rigMethod" "$rigWho" "$rigChannel" >> "$RIG_SCENARIO/calls"
	## A conversation of the bot's own: the user identity does not reach it.
	rigReach=1 ; [ -f "$RIG_SCENARIO/bot-only" ] && [ "$rigWho" = user ] && rigReach=0
	## A conversation neither identity is in: both are refused.
	[ -f "$RIG_SCENARIO/gone" ] && rigReach=0
	## A conversation only the member's own account is in: the bot is refused.
	[ -f "$RIG_SCENARIO/user-only" ] && [ "$rigWho" = bot ] && rigReach=0
	case "$rigMethod" in
		auth.test) printf '{"ok":true,"user_id":"URIGSELF1"}\n' ;;
		conversations.info)
			[ "$rigReach" = 1 ] || { printf '{"ok":false,"error":"channel_not_found"}\n' ; exit 0 ; }
			rigPeer="" ; [ -f "$RIG_SCENARIO/im-peer" ] && rigPeer=',"user":"URIGOWNER"'
			if [ -f "$RIG_SCENARIO/is-im" ] ; then printf '{"ok":true,"channel":{"id":"DRIG00001","is_im":true,"is_mpim":false%s}}\n' "$rigPeer"
			else printf '{"ok":true,"channel":{"id":"DRIG00001","is_im":false,"is_mpim":false}}\n' ; fi
		;;
		conversations.replies)
			[ "$rigReach" = 1 ] || { printf '{"ok":false,"error":"channel_not_found"}\n' ; exit 0 ; }
			cat "$RIG_SCENARIO/replies.json" 2> /dev/null || printf '{"ok":false,"error":"rig_no_replies"}\n'
		;;
		conversations.history)
			[ "$rigReach" = 1 ] || { printf '{"ok":false,"error":"channel_not_found"}\n' ; exit 0 ; }
			cat "$RIG_SCENARIO/history.json" 2> /dev/null || printf '{"ok":true,"messages":[],"has_more":false}\n'
		;;
		chat.postMessage)
			## A post the bot is refused where it is asked to, and the member's own account makes.
			if [ "$rigWho" = bot ] && [ -f "$RIG_SCENARIO/bot-post-refused" ] ; then printf '{"ok":false,"error":"channel_not_found"}\n'
			else printf '{"ok":true,"channel":"DRIG00001","ts":"1700000009.000101","message":{"ts":"1700000009.000101","user":"%s"}}\n' "$( [ "$rigWho" = bot ] && printf URIGBOT01 || printf URIGSELF1 )"
			fi
		;;
		users.info) printf '{"ok":true,"user":{"id":"URIGPEER1","is_bot":false,"deleted":false}}\n' ;;
		conversations.list) printf '{"ok":true,"channels":[],"response_metadata":{"next_cursor":""}}\n' ;;
		reactions.add|reactions.remove) printf '{"ok":true}\n' ;;
		*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
	esac
EOF
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH" ; export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWait(){ ## pending id -- one Wait on the question, in a session of its own; the result in out
	: > "$rigScenario/calls"
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
		RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 MMDAPP="$rigWs" \
		bash "$rigTools" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "rig-miss-$1" --wait-source "ask:$1" --wait-timeout 12 --wait-poll-interval 1 ) > "$rigTmp/out" 2> "$rigTmp/err"
}
rigHas(){ ## text -- how many lines of the last result hold it
	grep -c -F -- "$1" "$rigTmp/out" || :
}
rigFirst(){ LC_ALL=C sed -n 1p "$rigTmp/out" ; }
rigRecord(){ ## id, status, thread-ts, follow-floor (may be empty), identity (user|bot)
	{
		printf 'status: %s\nsession-id: rig-miss-%s\nowner: %s\nchannel: DRIG00001\nquestion-ts: 1700000001.000101\nthread-ts: %s\naddressees: URIGOWNER\nasking-accounts: URIGSELF1\nkind: question\nask-identity: %s\n' "$2" "$1" "$rigMember" "$3" "$5"
		[ -z "$4" ] || printf 'follow-floor: %s\n' "$4"
		printf '# Thread\n'
	} > "$rigWs/.local/agents/pending/$1.md"
}
rigQuestion='{"ts":"1700000001.000101","user":"URIGSELF1","text":"the question"}'

echo "-- 1. a question the bot posted, in a conversation the user cannot reach --"
: > "$rigScenario/bot-only"
printf '{"ok":true,"messages":[%s,{"ts":"1700000003.000101","thread_ts":"1700000001.000101","user":"URIGOWNER","text":"RIG-REPLY-ONE"}],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
rigRecord rig-ask-one reply-pending 1700000001.000101 "" user
rigWait rig-ask-one
rigAssert "a record that says the user identity asked, the conversation the bot's own: the owner's reply arrives" "$( rigFirst ) $( rigHas RIG-REPLY-ONE )" "WAIT-RESULT: RECEIVED 1"
rigAssert "and the question is not left unread (the owner DM of the rig cannot be opened, which the defaults may say)" "$( LC_ALL=C grep '^WAIT-NEVER-READ' "$rigTmp/out" | grep -c 'ask:rig-ask-one' || : )" "0"
rm -f "$rigScenario/bot-only"

echo "-- 2. a reply after a readback --"
printf '{"ok":true,"messages":[%s,{"ts":"1700000002.000101","thread_ts":"1700000001.000101","user":"URIGSELF1","text":"I take it you mean option A"},{"ts":"1700000003.000101","thread_ts":"1700000001.000101","user":"URIGOWNER","text":"RIG-REPLY-AFTER-READBACK"}],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
rigRecord rig-ask-two reply-received 1700000001.000101 1700000002.000101 bot
rigWait rig-ask-two
rigAssert "the person writes after the readback: that reply is delivered" "$( rigFirst ) $( rigHas RIG-REPLY-AFTER-READBACK )" "WAIT-RESULT: RECEIVED 1"
rigAssert "a readable thread says nothing of visibility" "$( rigHas '# not visible' )" "0"
printf '{"ok":true,"messages":[%s,{"ts":"1700000002.000101","thread_ts":"1700000001.000101","user":"URIGSELF1","text":"I take it you mean option A"},{"ts":"1700000001.500000","thread_ts":"1700000001.000101","user":"URIGOWNER","text":"RIG-REPLY-BEFORE-READBACK"}],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
rigRecord rig-ask-two-b reply-received 1700000001.000101 1700000002.000101 bot
rigWait rig-ask-two-b
rigAssert "control: what stands before the readback is not delivered again" "$( rigHas RIG-REPLY-BEFORE-READBACK )" "0"

echo "-- 3. a message typed at the top of a direct conversation --"
: > "$rigScenario/is-im"
printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
printf '{"ok":true,"messages":[{"ts":"1700000004.000101","user":"URIGOWNER","text":"RIG-TOP-LEVEL-ANSWER"},%s],"has_more":false}\n' "$rigQuestion" > "$rigScenario/history.json"
rigRecord rig-ask-three reply-pending 1700000001.000101 "" bot
rigWait rig-ask-three
rigAssert "the owner types in the conversation, not in the thread: the question's Wait delivers it" "$( rigFirst ) $( rigHas RIG-TOP-LEVEL-ANSWER )" "WAIT-RESULT: RECEIVED 1"
printf '{"ok":true,"messages":[%s,{"ts":"1700000002.000101","thread_ts":"1700000001.000101","user":"URIGSELF1","text":"I take it you mean option A"}],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
rigRecord rig-ask-three-b reply-received 1700000001.000101 1700000002.000101 bot
rigWait rig-ask-three-b
rigAssert "and after a readback too: what the owner types at the top of the conversation after it" "$( rigFirst ) $( rigHas RIG-TOP-LEVEL-ANSWER )" "WAIT-RESULT: RECEIVED 1"
rm -f "$rigScenario/is-im"
printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
rigRecord rig-ask-three-c reply-pending 1700000001.000101 "" bot
rigWait rig-ask-three-c
rigAssert "control: in a conversation that is no direct one a top-level message is no answer to the question" "$( rigHas RIG-TOP-LEVEL-ANSWER )" "0"

echo "-- 4. a top-level message of the owner is the reply of the latest post above it, and is returned once --"
## Three top-level posts of the run in the conversation, M1 typed between the first and the second, M2 between the second and the third.
: > "$rigScenario/is-im"
rigSessionDir="$rigWs/.local/agents/sessions/rig-miss-posts"
mkdir -p "$rigSessionDir"
## THE POSTS ARE RECENT ON PURPOSE: a post quiet for long enough is looked at only every 100 seconds (AgentsToolsMemberWaitRepliesLook), so a fixed ts from years back is never looked at in time and the case would prove nothing.
rigPostNow="$( date +%s )"
rigPostOne="$(( rigPostNow - 60 )).000101" rigPostTwo="$(( rigPostNow - 40 )).000101" rigPostThree="$(( rigPostNow - 20 )).000101"
rigMsgOne="$(( rigPostNow - 55 )).000101" rigMsgTwo="$(( rigPostNow - 35 )).000101" rigMsgThree="$(( rigPostNow - 15 )).000101"
printf '%s\n' \
	"DRIG00001:$rigPostThree $rigPostThree URIGOWNER - - 0 - 0" \
	"DRIG00001:$rigPostTwo $rigPostTwo URIGOWNER - - 0 - 0" \
	"DRIG00001:$rigPostOne $rigPostOne URIGOWNER - - 0 - 0" > "$rigSessionDir/last-own-post"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"post one"}],"has_more":false}\n' "$rigPostOne" > "$rigScenario/replies.json"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGOWNER","text":"RIG-M3"},{"ts":"%s","user":"URIGOWNER","text":"RIG-M2"},{"ts":"%s","user":"URIGOWNER","text":"RIG-M1"},{"ts":"%s","user":"URIGSELF1","text":"post three"},{"ts":"%s","user":"URIGSELF1","text":"post two"},{"ts":"%s","user":"URIGSELF1","text":"post one"}],"has_more":false}\n' "$rigMsgThree" "$rigMsgTwo" "$rigMsgOne" "$rigPostThree" "$rigPostTwo" "$rigPostOne" > "$rigScenario/history.json"
( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
	RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 MMDAPP="$rigWs" \
	bash "$rigTools" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "rig-miss-posts" --wait-timeout 12 --wait-poll-interval 1 ) > "$rigTmp/out" 2> "$rigTmp/err"
rigUnder(){ ## message marker -- the posts whose heading the marker stands under, comma-separated
	awk -v markText="$1" '/^# replies to your post / { postId = $NF ; sub(/^.*:/, "", postId) ; } index( $0, markText ) { printf "%s%s", sepText, postId ; sepText = "," ; }' "$rigTmp/out"
}
rigAssert "M1 stands once, under the first post, the latest one above it" "$( rigUnder RIG-M1 )" "$rigPostOne"
rigAssert "M2 stands once, under the second post" "$( rigUnder RIG-M2 )" "$rigPostTwo"
rigAssert "M3 stands once, under the third post" "$( rigUnder RIG-M3 )" "$rigPostThree"
rm -f "$rigScenario/is-im"

echo "-- 5. two default Waits in one session: the second resumes after what the first returned --"
rigNow="$( date +%s )"
printf '{"ok":true,"messages":[{"ts":"%s.000101","user":"URIGOWNER","text":"RIG-FIRST-ARRIVAL"}],"has_more":false}\n' "$(( rigNow + 2 ))" > "$rigScenario/history.json"
rigDefault(){ ## session -- one Wait with no sources and a short bound
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
		RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 MMDAPP="$rigWs" \
		bash "$rigTools" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "$1" --wait-timeout 14 --wait-poll-interval 1 "${@:2}" ) > "$rigTmp/out" 2> "$rigTmp/err"
}
## The default is the session's own replies, so the conversation the arrival is typed in is named.
rigDefault rig-miss-resume --wait-source slack:DRIG00001
rigAssert "the first Wait delivers the arrival" "$( rigHas RIG-FIRST-ARRIVAL )" "1"
rigDefault rig-miss-resume --wait-source slack:DRIG00001
rigAssert "the second Wait, in the same session, does not deliver it again: it resumes after the newest message the first returned" "$( rigHas RIG-FIRST-ARRIVAL )" "0"

echo "-- 6. a named set replaces the stored one, the floor stands beside it, and --unwait is how one goes on demand --"

printf '{"ok":true,"messages":[],"has_more":false}\n' > "$rigScenario/history.json"
: > "$rigWs/named-a.txt" ; : > "$rigWs/named-b.txt"
rigSourcesOf(){ sed -n 's/^# sources: //p' "$rigTmp/out" | sed -n 1p ; }
rigDefault rig-miss-named --wait-source "file:$rigWs/named-a.txt"
rigAssert "a default call naming a source watches it beside the session's own replies: the file, and no team channel or owner DM" "$( rigSourcesOf | LC_ALL=C tr ' ' '\n' | grep -c -x -e slack:magic-team -e slack:human-owner ):$( rigSourcesOf | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e "file:$rigWs/named-a.txt" )" "0:1"
rigDefault rig-miss-named --wait-source "file:$rigWs/named-b.txt"
rigAssert "and the next call, naming another, replaces the first in the stored set: only the second file" "$( rigSourcesOf | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e "file:$rigWs/named-a.txt" -e "file:$rigWs/named-b.txt" )" "1"
rigDefault rig-miss-named
rigAssert "a call naming nothing watches the defaults, the session's own replies, and the stored set beside them: the second file, never the first" "$( rigSourcesOf | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e replies:rig-miss-named ):$( rigSourcesOf | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e "file:$rigWs/named-b.txt" ):$( rigSourcesOf | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e "file:$rigWs/named-a.txt" )" "1:1:0"
( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 MMDAPP="$rigWs" bash "$rigTools" --wait-for-input --team-member "$rigMember" --unwait "file:$rigWs/named-a.txt" --wait-session-id rig-miss-named ) > "$rigTmp/out" 2> "$rigTmp/err"
rigDefault rig-miss-named
rigAssert "a file that left the stored set stays out, the one still stored stays, and --unwait of the first changes nothing" "$( rigSourcesOf | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e "file:$rigWs/named-a.txt" ) $( rigSourcesOf | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e "file:$rigWs/named-b.txt" )" "0 1"
rigAssert "the header says which session thread is on record for the session, or that none is" "$( grep -c '^# session thread: ' "$rigTmp/out" )" "1"
rigStateDir="$rigWs/.local/agents/sessions/rig-miss-floors/wait"
mkdir -p "$rigStateDir"
printf 'sources: replies:rig-miss-floors slack:magic-team\naddressee: \ninclude-own: false\nfloor slack:magic-team 1700000100.000001\nfloor slack:CGONE0001 1700000200.000001\nfloor slack:human-owner 1700000300.000001\n' > "$rigStateDir/state"
rigStart="$( date +%s )"
rigDefault rig-miss-floors --wait-source slack:magic-team --wait-source slack:human-owner
rigAssert "the floor of a source of the stored set is used; a source that comes back after a gap starts at the wait's start, not at a stale floor stored for it" "$( sed -n 's/^# filters: .*floors=\(.*\) addressee=.*$/\1/p' "$rigTmp/out" | LC_ALL=C tr ' ' '\n' | awk -F= -v startStamp="$rigStart" '$1 == "slack:magic-team" { printf "kept=%s ", $2 ; } $1 == "slack:human-owner" { printf "back=%s ", ( $2 + 0 >= startStamp - 2 ) ? "start" : "stale" ; }' | LC_ALL=C tr ' ' '\n' | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "back=start kept=1700000100.000001 "
rigAssert "a floor stored for a source that is not in the set is dropped when the state is written" "$( grep -c 'slack:CGONE0001' "$rigStateDir/state" || : )" "0"

echo "-- 7. a thread Slack refuses as not visible is read once, said once, and not read again --"
rigReads(){ ## how many reads of a thread the last Wait made
	grep -c '^conversations.replies ' "$rigScenario/calls" || :
}
: > "$rigScenario/gone"
rigRecord rig-ask-gone reply-pending 1700000001.000101 "" bot
rigWait rig-ask-gone
rigAssert "an ask of the bot, its thread in a conversation no identity is in: the first Wait reads it once, though it ran many rounds" "$( rigReads )" "1"
rigAssert "the result says it once, naming the thread" "$( LC_ALL=C grep '^# not visible: ' "$rigTmp/out" | grep -c -F 'thread DRIG00001:1700000001.000101 could not be read as the team bot' || : ) $( rigHas '# not visible' )" "1 1"
rigAssert "and the open ask is the one named as having made the Wait read it" "$( rigHas 'it was read for the open ask rig-ask-gone' )" "1"
rigAssert "the refusal is kept beside the ask's record" "$( [ -f "$rigWs/.local/agents/pending/rig-ask-gone.unseen" ] && echo kept || echo none )" "kept"
rigWait rig-ask-gone
rigAssert "the next Wait on it reads nothing of that thread" "$( rigReads )" "0"
rigAssert "and does not say it again" "$( rigHas '# not visible' )" "0"
rigAssert "the source is still named as one that could not run, as before" "$( rigHas 'probes that could not run this wait' )" "1"
rigRecord rig-ask-gone-user reply-pending 1700000001.000101 "" user
rigWait rig-ask-gone-user
rigAssert "an ask of the member's own account: its one read is the account and then the bot, and no round makes another" "$( rigReads )" "2"
rigAssert "it is said once as well" "$( rigHas 'could not be read as magic-tester' )" "1"
rigSessionDir="$rigWs/.local/agents/sessions/rig-miss-gone-post"
mkdir -p "$rigSessionDir"
rigGoneNow="$( date +%s )"
rigGonePost="$(( rigGoneNow - 60 )).000101"
printf 'DRIG00001:%s %s URIGOWNER - - 0 - 0\n' "$rigGonePost" "$rigGonePost" > "$rigSessionDir/last-own-post"
rigGonePosts(){ ## one Wait over the run's own posts
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
		RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 MMDAPP="$rigWs" \
		bash "$rigTools" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "rig-miss-gone-post" --wait-timeout 12 --wait-poll-interval 1 ) > "$rigTmp/out" 2> "$rigTmp/err"
}
: > "$rigScenario/calls"
rigGonePosts
rigAssert "a post of the run, its thread in such a conversation: the first Wait makes the one read of it (the account, the bot, the bot again), not one a look" "$( [ "$( rigReads )" -le 3 ] && echo once || echo repeated )" "once"
rigAssert "the result says it once, naming the thread and the post" "$( LC_ALL=C grep '^# not visible: ' "$rigTmp/out" | grep -c -F "thread DRIG00001:$rigGonePost could not be read as magic-tester's own account and the team bot" || : ) $( rigHas 'it was read for your post' )" "1 1"
rigAssert "the post's line in the record carries the refusal" "$( grep -c ' unseen$' "$rigSessionDir/last-own-post" || : )" "1"
: > "$rigScenario/calls"
rigGonePosts
rigAssert "the next Wait reads no thread of it and does not say it again" "$( rigReads ) $( rigHas '# not visible' )" "0 0"
rm -f "$rigScenario/gone"

echo "-- 8. an ask of the bot is read as the bot, in a conversation only the bot is in --"
: > "$rigScenario/bot-only"
printf '{"ok":true,"messages":[%s,{"ts":"1700000003.000101","thread_ts":"1700000001.000101","user":"URIGOWNER","text":"RIG-BOT-ASK-REPLY"}],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
rigRecord rig-ask-asbot reply-pending 1700000001.000101 "" bot
rigWait rig-ask-asbot
rigAssert "the owner's reply typed under the bot's thread arrives" "$( rigFirst ) $( rigHas RIG-BOT-ASK-REPLY )" "WAIT-RESULT: RECEIVED 1"
rigAssert "and no read of it was made as the user identity" "$( grep -c '^conversations.replies user ' "$rigScenario/calls" || : )" "0"
rm -f "$rigScenario/bot-only"

echo "-- 9. an open ask's refused thread is tried again after the hour, a closed ask's never --"
: > "$rigScenario/gone"
rigMark="$rigWs/.local/agents/pending/rig-ask-hour.unseen"
rigRecord rig-ask-hour reply-pending 1700000001.000101 "" bot
rigWait rig-ask-hour
rigAssert "the first refusal is told, and its mark holds the moment of it" "$( rigHas '# not visible' ) $( awk '{ print ( $4 + 0 > 1700000000 ? "stamped" : "bare" ) ; }' "$rigMark" )" "1 stamped"
rigAssert "it says the conversation is of another Slack than the one read, as the call's own diagnostic does, and names the ask" "$( LC_ALL=C grep '^# not visible: ' "$rigTmp/out" | grep -c -F -e 'channel_not_found: that conversation is of another Slack than the one read (the Slack ' -e 'it was read for the open ask rig-ask-hour, and it is looked at again once an hour' || : )" "1"
printf 'bot magic-tester DRIG00001:1700000001.000101 %s\n' "$(( $( date +%s ) - 3700 ))" > "$rigMark"
rigWait rig-ask-hour
rigAssert "an open ask whose refusal is an hour old is tried again: one read, and nothing said again" "$( rigReads ) $( rigHas '# not visible' )" "1 0"
rigAssert "its mark moves to the new moment, so the next try is an hour on" "$( awk -v nowStamp="$( date +%s )" '{ print ( nowStamp - $4 < 900 ? "moved" : "old" ) ; }' "$rigMark" )" "moved"
rigWait rig-ask-hour
rigAssert "and a Wait before that hour is out reads nothing of it" "$( rigReads )" "0"
printf 'bot magic-tester DRIG00001:1700000001.000101 %s\n' "$(( $( date +%s ) - 3700 ))" > "$rigMark"
rm -f "$rigScenario/gone"
printf '{"ok":true,"messages":[%s,{"ts":"1700000003.000101","thread_ts":"1700000001.000101","user":"URIGOWNER","text":"RIG-LATE-ANSWER"}],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
rigWait rig-ask-hour
rigAssert "a person who answered in the meantime is heard after the hour, and the mark is gone" "$( rigFirst ) $( rigHas RIG-LATE-ANSWER ) $( [ -f "$rigMark" ] && echo kept || echo none )" "WAIT-RESULT: RECEIVED 1 none"
: > "$rigScenario/gone"
rigRecord rig-ask-shut reply-received 1700000001.000101 "" bot
printf 'bot magic-tester DRIG00001:1700000001.000101 %s\n' "$(( $( date +%s ) - 7200 ))" > "$rigWs/.local/agents/pending/rig-ask-shut.unseen"
rigWait rig-ask-shut
rigAssert "a closed ask keeps the final mark: no read, however old it is" "$( rigReads )" "0"
rm -f "$rigScenario/gone"

echo "-- 10. the identity a post really went out under is recorded with it, and read by --"
rigSendAs(){ ## flags -- one send to the owner's conversation, its report in err
	: > "$rigScenario/calls"
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
		RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MMDAPP="$rigWs" \
		bash "$rigTools" --intern-op-comms-slack-send-message "$rigMember" DRIG00001:1700000001.000101 "$@" --from-stdin <<< "RIG-SEND-TEXT" ) > "$rigTmp/out" 2> "$rigTmp/err"
}
## A reply in a thread of the owner's direct conversation, whose parent both identities see, and whose party the send reads from Slack.
printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
: > "$rigScenario/is-im" ; : > "$rigScenario/im-peer"
rigSendAs --identity-bot
rigAssert "a post under the bot says so" "$( sed -n 's/^SENT_MESSAGE_IDENTITY=//p' "$rigTmp/err" ) $( LC_ALL=C grep -m 1 -e ERROR "$rigTmp/err" | LC_ALL=C cut -c1-250 )" "bot "
: > "$rigScenario/bot-post-refused"
rigSendAs --identity-bot
rigAssert "a post the bot was refused, which went out under the member's own account, says that" "$( sed -n 's/^SENT_MESSAGE_IDENTITY=//p' "$rigTmp/err" )" "user"
rm -f "$rigScenario/bot-post-refused" "$rigScenario/is-im" "$rigScenario/im-peer"
rigOwnId="rig-own-id"
mkdir -p "$rigWs/.local/agents/sessions/$rigOwnId"
rigOwnLine(){ ## the send's report file -- the line the run's own post record gets from it
	rm -f "$rigWs/.local/agents/sessions/$rigOwnId/last-own-post"
	( cd "$rigWs" && env MMDAPP="$rigWs" harnessSessionId="$rigOwnId" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAccess.decl.include" && AgentsHarnessOwnPostRecord "$1"' _ "$1" ) > /dev/null 2>&1
	LC_ALL=C sed -n 1p "$rigWs/.local/agents/sessions/$rigOwnId/last-own-post" 2> /dev/null
}
printf 'SENT_MESSAGE_CHANNEL=DRIG00001\nSENT_MESSAGE_TS=1700000009.000101\nSENT_MESSAGE_THREAD_TS=1700000009.000101\nSENT_MESSAGE_ADDRESSEES=URIGOWNER\nSENT_MESSAGE_IDENTITY=user\n' > "$rigScenario/send.out"
rigAssert "the run's own record of the post carries the identity it went out under" "$( rigOwnLine "$rigScenario/send.out" )" "DRIG00001:1700000009.000101 1700000009.000101 URIGOWNER - - 0 - 0 user"
printf 'SENT_MESSAGE_CHANNEL=DRIG00001\nSENT_MESSAGE_TS=1700000009.000101\nSENT_MESSAGE_THREAD_TS=1700000009.000101\nSENT_MESSAGE_ADDRESSEES=URIGOWNER\n' > "$rigScenario/send.out"
rigAssert "a send that reports none leaves the record as it was" "$( rigOwnLine "$rigScenario/send.out" )" "DRIG00001:1700000009.000101 1700000009.000101 URIGOWNER - - 0 - 0"
: > "$rigScenario/bot-only"
rigBotNow="$( date +%s )"
rigBotPost="$(( rigBotNow - 60 )).000101"
rigSessionDir="$rigWs/.local/agents/sessions/rig-miss-bot-post"
mkdir -p "$rigSessionDir"
printf 'DRIG00001:%s %s URIGOWNER - - 0 - 0 bot\n' "$rigBotPost" "$rigBotPost" > "$rigSessionDir/last-own-post"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"post by the bot"},{"ts":"%s.000102","thread_ts":"%s","user":"URIGOWNER","text":"RIG-BOT-POST-REPLY"}],"has_more":false}\n' "$rigBotPost" "$(( rigBotNow - 30 ))" "$rigBotPost" > "$rigScenario/replies.json"
: > "$rigScenario/calls"
( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD \
	RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 MMDAPP="$rigWs" \
	bash "$rigTools" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "rig-miss-bot-post" --wait-timeout 12 --wait-poll-interval 1 ) > "$rigTmp/out" 2> "$rigTmp/err"
rigAssert "a post made under the bot, in a conversation only the bot is in: its reply arrives" "$( rigHas RIG-BOT-POST-REPLY )" "1"
rigAssert "and the thread was read as the bot, never as the member's account" "$( grep -c '^conversations.replies user ' "$rigScenario/calls" || : )" "0"
rm -f "$rigScenario/bot-only"
: > "$rigScenario/user-only"
printf '{"ok":true,"messages":[%s,{"ts":"1700000003.000101","thread_ts":"1700000001.000101","user":"URIGOWNER","text":"RIG-USER-ASK-REPLY"}],"has_more":false}\n' "$rigQuestion" > "$rigScenario/replies.json"
rigRecord rig-ask-asuser reply-pending 1700000001.000101 "" user
rigWait rig-ask-asuser
rigAssert "an ask that went out under the member's own account, in a conversation the bot is not in: its reply arrives, read as that account" "$( rigFirst ) $( rigHas RIG-USER-ASK-REPLY ) $( grep -c '^conversations.replies bot ' "$rigScenario/calls" || : )" "WAIT-RESULT: RECEIVED 1 0"
rm -f "$rigScenario/user-only"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ WAIT THREAD MISSES CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_THREAD_MISSES: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
