#!/usr/bin/env bash
## Behavioural check on the identity a post into a direct conversation goes under: the one that is a party there, known before any
## call, never found by a post that fails. The human-owner's conversation with the team bot is the case: the member's own account is
## no party to it, so a post under that account is channel_not_found. Through the real --slack-send-message, in a rig workspace. Held:
##   1. a reply there, with the session's kept roster naming the bot as its party, makes no call at all under the member's own token,
##      and is posted once, under the bot
##   2. with no session and so no roster, the read of the conversation finds the party, and the post goes under it at once: one post
##   3. a read of that thread, and 4. a reaction there, with the same roster: no call under the member's own token either
## Red before the change: the send posts under the member's own token first, takes channel_not_found, and posts again as the bot,
## and the read and the reaction try that token first the same way.
## A fake curl first on PATH answers by token and method; no request leaves the rig.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSlackSendKnownIdentityCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/bin" "$rigWs/.local/agents/sessions/rig-session"
cat > "$rigTmp/bin/curl" <<- 'CURL'
	#!/usr/bin/env bash
	set -u
	rigHeader="$( cat )"
	rigMethod="" rigChannel="" rigPrev=""
	for rigArg in "$@" ; do
		case "$rigArg" in
			https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ;;
			channel@*) rigChannel="$( cat "${rigArg#channel@}" )" ;;
			channel=*) rigChannel="${rigArg#channel=}" ;;
		esac
		if [ "$rigPrev" = "--data-binary" ] ; then rigChannel="$( sed -n 's/^.*"channel":"\([^"]*\)".*$/\1/p' "${rigArg#@}" | head -1 )" ; fi
		rigPrev="$rigArg"
	done
	rigToken="${rigHeader#Authorization: Bearer }"
	rigWho=user ; case "$rigToken" in rig-bot-*) rigWho=bot ;; esac
	printf '%s %s %s\n' "$rigMethod" "$rigWho" "$rigChannel" >> "$RIG_SCENARIO/calls"
	case "$rigMethod:$rigWho" in
		auth.test:*) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGUSER1"}\n' ;;
		conversations.info:bot) printf '{"ok":true,"channel":{"id":"DRIG00001","is_im":true,"is_mpim":false,"user":"URIGOWNER"}}\n' ;;
		conversations.replies:bot) printf '{"ok":true,"has_more":false,"messages":[{"type":"message","user":"URIGOWNER","text":"the question","ts":"1700000000.000100","thread_ts":"1700000000.000100"}]}\n' ;;
		chat.postMessage:bot) printf '{"ok":true,"channel":"%s","ts":"1700000000.000200","message":{"ts":"1700000000.000200","user":"URIGBOT1"}}\n' "$rigChannel" ;;
		reactions.add:bot) printf '{"ok":true}\n' ;;
		*) printf '{"ok":false,"error":"channel_not_found"}\n' ;;
	esac
CURL
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf 'SLACK_USER_TOKEN=rig-user-token-COORD\n' > "$rigWs/.local/.agents/magic-coordinator.agent.env"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
mkdir -p "$rigWs/.local/cache/comms/slack"
printf '%s %s\n' "$( date +%s )" 'URIGUSER1' > "$rigWs/.local/cache/comms/slack/.user-id-magic-coordinator.txt"
## The DM probe's kept roster, as its writer writes it: the owner's conversation with the bot, the bot its party.
printf '## op=slack-conversations-roster member=magic-coordinator types=im,mpim\nIDENTITY|identity=bot|auth=URIGBOT1|handle=rigbot|status=ok|conversations=1\nCONV|identity=bot|auth=URIGBOT1|id=DRIG00001|kind=im|counterparty=URIGOWNER|handle=owner|counterparty-deleted=false|latest=-\n' \
	> "$rigWs/.local/agents/sessions/rig-session/dms-roster.magic-coordinator"
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigRc=0
rigRun(){ ## session id or empty, then the tool arguments -- one dispatcher call from the rig workspace; rc in rigRc, calls in calls
	local runSession="$1" ; shift
	: > "$rigTmp/calls" ; rigRc=0
	( cd "$rigWs" && env -u MDAT_DATA_ROOT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u CLAUDE_CODE_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_SESSION_ID \
		${runSession:+MDAT_SESSION_ID="$runSession"} RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash "$rigTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
}
rigCalls(){ ## method or *, identity or * -- the matching calls, as method:identity, comma-separated, in order
	awk -v wantText="$1" -v identityName="$2" '( wantText == "*" || $1 == wantText ) && ( identityName == "*" || $2 == identityName ) { printf "%s%s:%s", sepText, $1, $2 ; sepText = "," ; }' "$rigTmp/calls"
}
## The calls on the conversation itself, under the identity given. The member's own account lookups (auth.test, users.info) touch no
## conversation, so they are no attempt on it.
rigOnConversation(){ ## identity
	awk -v identityName="$1" '$2 == identityName && ( $1 == "chat.postMessage" || $1 == "conversations.info" || $1 == "conversations.replies" || $1 == "conversations.history" || $1 == "reactions.add" ) { printf "%s%s:%s", sepText, $1, $2 ; sepText = "," ; }' "$rigTmp/calls"
}

echo "-- 1. a reply in the owner's conversation with the bot, the session's roster naming the bot --"
rigRun rig-session --slack-send-message --team-member magic-coordinator DRIG00001:1700000000.000100 "RIG-KNOWN-REPLY"
rigAssert "the reply is posted" "$rigRc" 0
rigAssert "NO CALL ON THE CONVERSATION GOES UNDER THE MEMBER'S OWN TOKEN" "$( rigOnConversation user )" ""
rigAssert "it is posted once, under the bot" "$( rigCalls chat.postMessage '*' )" "chat.postMessage:bot"

echo "-- 2. the same reply with no session, so no roster: the read finds the party --"
rigRun "" --slack-send-message --team-member magic-coordinator DRIG00001:1700000000.000100 "RIG-READ-REPLY"
rigAssert "the reply is posted" "$rigRc" 0
rigAssert "it is posted once, under the party the read found" "$( rigCalls chat.postMessage '*' )" "chat.postMessage:bot"

echo "-- 3. a read of that thread, with the same roster --"
rigRun rig-session --slack-read --team-member magic-coordinator DRIG00001:1700000000.000100 --thread
rigAssert "the read ends normally" "$rigRc" 0
rigAssert "no read goes under the member's own token" "$( rigOnConversation user )" ""

echo "-- 4. a reaction there, with the same roster --"
rigRun rig-session --slack-react --team-member magic-coordinator DRIG00001:1700000000.000100 eyes
rigAssert "the reaction is made" "$rigRc $( rigCalls reactions.add '*' )" "0 reactions.add:bot"
rigAssert "and no call goes under the member's own token" "$( rigOnConversation user )" ""

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ SLACK SEND KNOWN IDENTITY CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; sed 's/^/    err: /' "$rigTmp/err" | tail -n 8 >&2 ; exit 1
fi
printf 'SLACK_SEND_KNOWN_IDENTITY: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
