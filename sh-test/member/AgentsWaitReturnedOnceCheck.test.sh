#!/usr/bin/env bash
## Behavioural check that a Wait returns a message to a session once. A session whose floor is lost or older than a message it was
## already handed (a rewound run, a closed wait, a second own post in a thread another post of the run watches) is not handed that message again.
##   1. A thread source returns a message once: a second Wait of the session, the message unchanged, returns nothing for it and is no arrival.
##   2. A new message in that thread, after it, returns only the new one, with its own WAIT-LAST-TS.
##   3. A reply returned under one own post is not returned again under a newer own post of the same thread.
##   4. What a Wait handed over is the member's own claim, kept outside every process: each Wait is a new call, and a Wait after a close still returns nothing old.
## A quiet Wait counts only where its source was read: a probe detached at the bound, or a source never read, is no quiet result.
## Offline: a Slack-shaped fake curl first on PATH, every tree the rig's own, no request leaves the machine.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="rig-member"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitReturnedOnceCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigScenario="$rigTmp/scenario" rigData="$rigTmp/data"
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigScenario" "$rigData/board" \
	"$rigWs/.local/agents/sessions" "$rigWs/.local/agents/spawned/rig" "$rigWs/.local/agents/members" "$rigTmp/skills/$rigMember"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.armed.md"
cat > "$rigTmp/bin/curl" <<'EOF'
#!/usr/bin/env bash
## One fake Slack: a channel's messages from history.<channel>.json, a thread's from replies.<channel>.<ts>.json.
set -u
rigStdin="$( cat )"
rigMethod="no-method" rigChannel="" rigTs=""
for rigArg in "$@" ; do
	case "$rigArg" in
		channel@*) rigChannel="$( cat "${rigArg#channel@}" 2> /dev/null )" ;;
		channel=*) rigChannel="${rigArg#channel=}" ;;
		ts@*) rigTs="$( cat "${rigArg#ts@}" 2> /dev/null )" ;;
		ts=*) rigTs="${rigArg#ts=}" ;;
		https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ; rigMethod="${rigMethod%%\?*}" ;;
	esac
done
printf '%s %s %s\n' "$rigMethod" "$rigChannel" "$rigTs" >> "$RIG_SCENARIO/calls"
case "$rigMethod" in
	auth.test) printf '{"ok":true,"user_id":"URIGSELF1","user":"rig-self"}\n' ;;
	conversations.open) printf '{"ok":true,"channel":{"id":"D0RIGOWNER1"}}\n' ;;
	conversations.info) printf '{"ok":true,"channel":{"id":"%s","is_im":false,"is_mpim":false}}\n' "$rigChannel" ;;
	conversations.list) printf '{"ok":true,"channels":[],"response_metadata":{"next_cursor":""}}\n' ;;
	conversations.history) cat "$RIG_SCENARIO/history.$rigChannel.json" 2> /dev/null || printf '{"ok":true,"messages":[],"has_more":false}\n' ;;
	conversations.replies) cat "$RIG_SCENARIO/replies.$rigChannel.$rigTs.json" 2> /dev/null || printf '{"ok":true,"messages":[],"has_more":false}\n' ;;
	search.messages) printf '{"ok":true,"messages":{"total":0,"paging":{"count":100,"total":0,"page":1,"pages":1},"matches":[]}}\n' ;;
	reactions.add|reactions.remove) printf '{"ok":true}\n' ;;
	users.info) printf '{"ok":true,"user":{"id":"URIGOWNER","name":"rig-owner","real_name":"Rig Owner"}}\n' ;;
	*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
esac
EOF
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH" ; export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-MEMBER\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember"
printf '%s=URIGSELF1=rig-self=Rig Self=rig-self\n' "$rigMember" > "$rigWs/.local/.agents/slack-mention-ids.cache"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-lib/session/AgentsTools.OwnPosts.include" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills" rigOwnerOrigin="$rigOrigin"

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
rigOwnMeta='"metadata":{"event_type":"rig","event_payload":{"sender":"rig-member"}}'
rigMsg(){ ## ts user text [thread ts] [more JSON fields]
	printf '{"ts":"%s","user":"%s","text":"%s"%s%s}' "$1" "$2" "$3" "${4:+,\"thread_ts\":\"$4\"}" "${5:+,$5}"
}
rigSet(){ ## file, messages... (each from rigMsg) -- what a fake Slack read serves
	local setFile="$1" setOut="" setOne
	shift
	for setOne in "$@" ; do setOut="$setOut${setOut:+,}$setOne" ; done
	printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$setOut" > "$rigScenario/$setFile"
}
rigStamp(){ date -r "$1" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$1" +%Y%m%d%H%M.%S ; }
rigCall(){ ## name, session, mode, bound -- one Wait of the session, a new process
	local callRc=0
	: > "$rigScenario/calls"
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID \
		MDAT_SESSION_THREAD="$rigThreadRef" MDAT_SPAWN_LAUNCH_MARKER="$rigTmp/launch.marker" \
		RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 MDAT_WAIT_SETTLE_SECONDS=1 MDAT_SPAWN_SANDBOX_ROOT="$rigWs/.local/agents/spawned/rig" \
		HOME="$rigTmp/home" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		bash "$rigTool" --wait-for-input --team-member "$rigMember" "--wait-$3" --wait-session-id "$2" --wait-timeout "$4" --wait-poll-interval 1 ) \
		> "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null || callRc=$?
	printf '%s' "$callRc" > "$rigTmp/$1.rc"
}
rigFirst(){ LC_ALL=C head -1 "$rigTmp/$1.out" | LC_ALL=C sed 's/ (.*//' ; }
rigHas(){ ## call, text -- shown or absent
	if LC_ALL=C grep -q -F -- "$2" "$rigTmp/$1.out" ; then printf shown ; else printf absent ; fi
}
rigRead(){ ## call -- read where its sources were read to the end, else unread
	if LC_ALL=C grep -q -E '^(# detached at the bound|WAIT-NEVER-READ)' "$rigTmp/$1.out" ; then printf unread ; else printf read ; fi
}
rigLastTs(){ LC_ALL=C sed -n 's/^WAIT-LAST-TS: //p' "$rigTmp/$1.out" | LC_ALL=C head -1 ; }
rigClaim(){ ## ts -- whether the member's seen claim of that message stands
	if [ -e "$rigWs/.local/agents/schedule/seen/$rigMember/$1" ] ; then printf claimed ; else printf none ; fi
}

rigNow="$( date +%s )"
: > "$rigTmp/launch.marker"
touch -t "$( rigStamp $(( rigNow - 7200 )) )" "$rigTmp/launch.marker"

echo "-- 1. a thread source returns a message once --"
rigSession="rig-returned-once"
rigThreadTs="$(( rigNow - 7300 )).000001"
rigThreadRef="CRIGTHRD01:$rigThreadTs"
rigOwnerSessionThreadSet "$rigSession" "$rigThreadRef" || rigRefuse "the session thread could not be written"
rigPostTs="$(( rigNow - 1800 )).000101"
rigOwnerStore AgentsOwnPostsAdd "$rigSession" "$rigThreadRef $rigPostTs URIGOWNER - - 0 - 0" || rigRefuse "the own post could not be written"
rigM1="$(( rigNow - 900 )).000201"
rigRoot="$( rigMsg "$rigThreadTs" URIGOWNER RIG-THREAD-ROOT )"
rigSet "replies.CRIGTHRD01.$rigThreadTs.json" "$rigRoot" "$( rigMsg "$rigM1" URIGOWNER RIG-FIRST-MESSAGE )"
rigCall c1 "$rigSession" default 90
rigAssert "the first Wait returns the message that stands after the run's own post" "$( rigFirst c1 ):$( rigHas c1 RIG-FIRST-MESSAGE )" "WAIT-RESULT: RECEIVED:shown"
rigAssert "and names it as its last ts" "$( rigLastTs c1 )" "$rigM1"
rigAssert "and the member holds its seen claim, which is what a later Wait reads" "$( rigClaim "$rigM1" )" "claimed"
## The floor is lost, as a rewound run's was: the close takes the stored wait, and the floor of the thread is the run's own post again.
rigCall close1 "$rigSession" close 5
rigCall c2 "$rigSession" default 240
rigAssert "a second Wait of the session, the message unchanged, returns nothing for it and is no arrival" "$( rigFirst c2 ):$( rigHas c2 RIG-FIRST-MESSAGE ):$( rigRead c2 )" "WAIT-RESULT: TIMEOUT:absent:read"

echo "-- 2. a new message in that thread returns only the new one --"
rigM2="$(( rigNow - 600 )).000301"
rigSet "replies.CRIGTHRD01.$rigThreadTs.json" "$rigRoot" "$( rigMsg "$rigM1" URIGOWNER RIG-FIRST-MESSAGE )" "$( rigMsg "$rigM2" URIGOWNER RIG-SECOND-MESSAGE )"
rigCall close2 "$rigSession" close 5
rigCall c3 "$rigSession" default 90
rigAssert "the next Wait returns the new message" "$( rigFirst c3 ):$( rigHas c3 RIG-SECOND-MESSAGE )" "WAIT-RESULT: RECEIVED:shown"
rigAssert "and not the one returned before it" "$( rigHas c3 RIG-FIRST-MESSAGE )" "absent"
rigAssert "and its last ts is the new message's" "$( rigLastTs c3 )" "$rigM2"

echo "-- 4. the claim is the member's own, and every Wait is a new process --"
rigCall close3 "$rigSession" close 5
rigCall c4 "$rigSession" default 240
rigAssert "a Wait of a new process after a close returns neither message again" "$( rigFirst c4 ):$( rigHas c4 RIG-FIRST-MESSAGE ):$( rigHas c4 RIG-SECOND-MESSAGE ):$( rigRead c4 )" "WAIT-RESULT: TIMEOUT:absent:absent:read"

echo "-- 3. a reply returned under one own post is not returned under a newer own post of its thread --"
## Two own posts in one thread: the older opens it, the newer replies in it. While the older has never been looked at it covers the
## newer; once its floor has moved past the newer post's start the newer is looked at from its own start, and the reply stands after it.
rigSession="rig-returned-replies"
rigThreadRef=""
rigPostOne="$(( rigNow - 3000 )).000401"
rigPostTwo="$(( rigNow - 2500 )).000501"
rigReply="$(( rigNow - 2000 )).000601"
rigOwnerStore AgentsOwnPostsAdd "$rigSession" "CRIGPOST01:$rigPostOne $rigPostOne URIGOWNER - - 0 - 0" || rigRefuse "the own post could not be written"
rigOwnerStore AgentsOwnPostsAdd "$rigSession" "CRIGPOST01:$rigPostOne $rigPostTwo URIGOWNER - - 0 - 0" || rigRefuse "the own post could not be written"
rigSet "replies.CRIGPOST01.$rigPostOne.json" "$( rigMsg "$rigPostOne" URIGSELF1 RIG-OWN-POST-ONE "" "$rigOwnMeta" )" \
	"$( rigMsg "$rigPostTwo" URIGSELF1 RIG-OWN-POST-TWO "$rigPostOne" "$rigOwnMeta" )" "$( rigMsg "$rigReply" URIGOWNER RIG-OWNER-REPLY "$rigPostOne" )"
rigCall r1 "$rigSession" default 90
rigAssert "the reply is returned under the older own post" "$( rigFirst r1 ):$( rigHas r1 RIG-OWNER-REPLY )" "WAIT-RESULT: RECEIVED:shown"
rigCall r2 "$rigSession" default 240
rigAssert "the newer own post of the same thread does not return that reply again" "$( rigFirst r2 ):$( rigHas r2 RIG-OWNER-REPLY ):$( rigRead r2 )" "WAIT-RESULT: TIMEOUT:absent:read"

if [ "$rigFailCount" -ne 0 ] ; then
	printf '  --- the calls, for the reader:\n'
	LC_ALL=C head -c 1200 "$rigTmp/c1.out" "$rigTmp/c2.out" "$rigTmp/c3.out" "$rigTmp/c4.out" "$rigTmp/r1.out" "$rigTmp/r2.out" 2> /dev/null
	LC_ALL=C head -c 600 "$rigTmp/c2.err" "$rigTmp/r2.err" 2> /dev/null
	echo "⛔ WAIT RETURNED ONCE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_RETURNED_ONCE: OK (%d assertions, offline)\n' "$rigPassCount"
