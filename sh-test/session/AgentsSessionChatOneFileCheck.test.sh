#!/usr/bin/env bash
## Behavioural check: every session keeps one chat file, and the external side of its channel never adds a second record. A session created by `RootSession` has its chat file from its first message (a real `--intern-mcp-server --run` process mints it, and a served `DistroAgentsSlack --slack-send-message` call is the first message);
## a console message with no external channel (recorded `local`) and the member's own Slack send (recorded `own`) are two blocks of the same `session.chat`, one index line each, each body in no other file; the no-channel message makes no Slack call and no inbox file, and the session's own Wait reads it from `chat:<session>` once.
## The server and the direct calls run the package copy in this rig, with the real `myx.distro-system` and `myx.distro-.local` copied beside it. Offline: a Slack-shaped fake curl is first on PATH, an `id` stub names the person at the console, every workspace is a folder of the rig's own, and no model CLI is started.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"

: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigField in "$MDLT_ORIGIN/myx/myx.distro-agents"/sh-lib/*/AgentsHarnessJsonField.awk ; do break ; done
for rigChatInclude in "$MDLT_ORIGIN/myx/myx.distro-agents"/sh-lib/*/AgentsTools.SessionChat.include ; do break ; done

## Refusing to report is this block's whole job: a run that exercised nothing must never print a pass.
for rigFile in "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$rigField" "$rigChatInclude" ; do
	[ -f "$rigFile" ] || { echo "⛔ ERROR: not found at the origin this workspace resolves: $rigFile -- refusing to report a result" >&2 ; exit 1 ; }
done

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionChatOneFileCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1

## The rig origin: a copy of the tree under test, and copies of the real siblings.
rigBin="$rigTmp/bin"
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
mkdir -p "$rigTmp/origin/myx" "$rigBin" "$rigHome" "$rigSkills/magic-coordinator" \
	|| { echo "⛔ ERROR: cannot make the rig's own tree -- refusing to report a result" >&2 ; exit 1 ; }
rigCopyTree "$MDLT_ORIGIN/myx/myx.distro-agents" "$rigTmp/origin/myx/myx.distro-agents" || { echo "⛔ ERROR: cannot copy the tree under test into the rig origin -- refusing to report a result" >&2 ; exit 1 ; }
for rigSibling in myx.distro-system myx.distro-.local ; do
	[ -d "$MDLT_ORIGIN/myx/$rigSibling" ] || { echo "⛔ ERROR: this check runs the real $rigSibling read-only beside the package, and none is at $MDLT_ORIGIN/myx/$rigSibling -- refusing to report a result" >&2 ; exit 1 ; }
	rigCopyTree "$MDLT_ORIGIN/myx/$rigSibling" "$rigTmp/origin/myx/$rigSibling" || { echo "⛔ ERROR: cannot copy the real $rigSibling beside the rig's package -- refusing to report a result" >&2 ; exit 1 ; }
done
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/session-chat.curl.stub.sh" "$rigBin/curl" || { echo "⛔ ERROR: the fake curl fixture is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
chmod +x "$rigBin/curl"
## The person at the console, fixed, so the message's `from` is asserted whole.
rigConsoleAccount="Rig.Acct_7"
rigConsole="user-rig-acct-7"
rigIdReal="$( command -v id 2> /dev/null )" || :
case "$rigIdReal" in
	/*) rigRealTool id "$rigBin/id.real" || { echo "⛔ ERROR: cannot place the real id beside the rig's own -- refusing to report a result" >&2 ; exit 1 ; } ;;
	*)  { echo "⛔ ERROR: no id on PATH to stand behind the rig's console account -- refusing to report a result" >&2 ; exit 1 ; } ;;
esac
printf '#!/bin/sh\ncase "$*" in\n\t-un) echo %s ;;\n\t*) exec "%s" "$@" ;;\nesac\n' "$rigConsoleAccount" "$rigBin/id.real" > "$rigBin/id" \
	|| { echo "⛔ ERROR: cannot write the rig's own id -- refusing to report a result" >&2 ; exit 1 ; }
chmod +x "$rigBin/id"
[ "$( PATH="$rigBin:$PATH" command -v curl )" = "$rigBin/curl" ] || { echo "⛔ ERROR: the fake curl is not first on its PATH -- refusing to report a result" >&2 ; exit 1 ; }
[ "$( PATH="$rigBin:$PATH" id -un )" = "$rigConsoleAccount" ] || { echo "⛔ ERROR: the rig's id stub is not first on its PATH -- refusing to report a result" >&2 ; exit 1 ; }
printf -- '---\nname: magic-coordinator\n---\nrig root member\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
		printf '  PASS  %s\n' "$1"
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}

## ---- wire readers, as the root-session checks read their servers ----
rigIsError(){ ## answer line file -- yes when the call was refused
	case "$( LC_ALL=C awk -v path=result.isError -v optional=1 -f "$rigField" < "$1" 2> /dev/null || : )" in
		true) printf yes ;;
		*)    [ -n "$( LC_ALL=C awk -v path=error.message -v optional=1 -f "$rigField" < "$1" 2> /dev/null || : )" ] && printf yes || printf no ;;
	esac
}
rigReply(){ ## wire file, request id -- path of the line carrying that answer, empty when none
	local rigReplyFile="$1.id$2"
	: > "$rigReplyFile"
	LC_ALL=C grep "\"id\":$2," "$1" > "$rigReplyFile" 2> /dev/null || :
	printf '%s' "$rigReplyFile"
}
rigServer(){ ## wire file, workspace, scenario -- one real server run, its stdin read to the end
	mkdir -p "$2/.local/temp" "$2/.local/.agents" || { echo "⛔ ERROR: cannot make the workspace $2 -- refusing to report a result" >&2 ; exit 1 ; }
	env -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_AGENT \
		-u MDAT_DATA_ROOT -u MDAT_MCP_SERVED_MARKER -u SUDO_USER -u SLACK_USER_TOKEN \
		MMDAPP="$2" MDLT_ORIGIN="$rigTmp/origin" HOME="$rigHome" \
		MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$3" RIG_CHAT="$3/chat" PATH="$rigBin:$PATH" \
		bash "$rigTmp/origin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-mcp-server --run > "$1" 2> "$1.err" || :
}
rigSend(){ ## json line, id -- write it to the server, wait until that request is answered
	local rigSendWaitAt=0
	printf '%s\n' "$1"
	while ! LC_ALL=C grep -q "\"id\":$2," "$rigServerWire" 2> /dev/null && [ "$rigSendWaitAt" -lt 2000 ] ; do
		sleep 0.1
		rigSendWaitAt=$(( rigSendWaitAt + 1 ))
	done
}
rigStarted(){ ## wire file, label -- refuse when the server never answered initialize
	local rigStartedAnswer="$( rigReply "$1" 1 )"
	[ -s "$rigStartedAnswer" ] || {
		echo "-- $2: the server answered no initialize, so its stderr follows --" >&2
		LC_ALL=C sed 's/^/    /' "$1.err" >&2
		{ echo "⛔ ERROR: $2: the server never started -- refusing to report a result" >&2 ; exit 1 ; }
	}
}

## ---- the chat file as the check reads it ----
rigHeaders(){ ## chat file -- how many header lines it holds, `no-file` when there is none
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { headerCount++ ; } END { print headerCount + 0 ; }' "$1"
}
rigHeader(){ ## chat file, N -- the Nth header line without its time
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk -v wantNo="$2" '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { headerCount++ ; if ( headerCount == wantNo ) { sub(/^[^ ]* /, "") ; print ; exit ; } ; }' "$1"
}
rigBody(){ ## chat file, N -- the body of the Nth block, blank lines trimmed at its end
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk -v wantNo="$2" '
		/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { headerCount++ ; inBlock = ( headerCount == wantNo ) ; if ( inBlock ) { next ; } ; }
		inBlock { blockLines[++lineCount] = $0 ; }
		END { while ( lineCount > 0 && blockLines[lineCount] == "" ) { lineCount-- ; } for ( lineNo = 1 ; lineNo <= lineCount ; lineNo++ ) { print blockLines[lineNo] ; } ; }' "$1"
}
rigIndex(){ ## chat file, N -- its index line, fields 1..6 tab-separated, space-joined
	[ -f "$1.index" ] || { printf 'no-index' ; return 0 ; }
	LC_ALL=C awk -F'\t' -v wantNo="$2" '$1 == wantNo { print $1, $2, $3, $4, $5, $6 ; foundRow = 1 ; exit ; } END { if ( ! foundRow ) { print "no-such-block" ; } ; }' "$1.index"
}
rigCount(){ ## file, pattern -- matching lines, 0 when the file is absent
	local rigCountText="$( LC_ALL=C grep -c "$2" "$1" 2> /dev/null )"
	printf '%s' "${rigCountText:-0}"
}

## ---- a RootSession session has its chat file from its first message ----
echo "-- a session minted through RootSession records its first message in its own chat file --"
rigS1="$rigTmp/s1"
rigS1Ws="$rigS1/ws"
rigS1Sc="$rigS1/slack"
rigS1Wire="$rigS1/wire"
rigS1Body="RIG-FIRST-MESSAGE"
mkdir -p "$rigS1Ws/.local/.agents" "$rigS1Sc" || { echo "⛔ ERROR: cannot make the S1 workspace -- refusing to report a result" >&2 ; exit 1 ; }
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigS1Ws/.local/.agents/magic-team.agent.env"

: > "$rigS1Wire"
rigServerWire="$rigS1Wire"
{
	rigSend '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' 1
	rigSend '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"RootSession","arguments":{"operation":"mint"}}}' 2
	rigSend "{\"jsonrpc\":\"2.0\",\"id\":3,\"method\":\"tools/call\",\"params\":{\"name\":\"DistroAgentsSlack\",\"arguments\":{\"operation\":\"--slack-send-message\",\"args\":[\"magic-coordinator\",\"magic-team\",\"$rigS1Body\"]}}}" 3
} | rigServer "$rigS1Wire" "$rigS1Ws" "$rigS1Sc"
rigStarted "$rigS1Wire" "S1 server"

rigMintAnswer="$( rigReply "$rigS1Wire" 2 )"
rigMintText="$( LC_ALL=C awk -v path=result.content.0.text -v optional=1 -f "$rigField" < "$rigMintAnswer" 2> /dev/null || : )"
rigS1Id="$( printf '%s\n' "$rigMintText" | LC_ALL=C sed -n 's/^SESSION: //p' | LC_ALL=C sed -n 1p )"
rigS1Token="$( printf '%s\n' "$rigMintText" | LC_ALL=C sed -n 's/^TOKEN: //p' | LC_ALL=C sed -n 1p )"
rigSendAnswer="$( rigReply "$rigS1Wire" 3 )"
rigS1Chat="$rigS1Ws/.local/agents/sessions/$rigS1Id/session.chat"
rigAssert "the RootSession mint is not an error" "$( rigIsError "$rigMintAnswer" )" no
rigAssert "the mint returned the session's id and token" "$( [ -n "$rigS1Id" ] && [ -n "$rigS1Token" ] && printf yes || printf no )" yes
rigAssert "the session's folder is the one the mint registered" "$( [ -d "$rigS1Ws/.local/agents/sessions/$rigS1Id" ] && printf yes || printf no )" yes
rigAssert "the token mint printed stays in that folder, beside the chat file" \
	"$( [ ! -s "$rigS1Ws/.local/agents/sessions/$rigS1Id/root-session.token" ] || IFS= read -r rigS1Kept < "$rigS1Ws/.local/agents/sessions/$rigS1Id/root-session.token" ; printf '%s' "${rigS1Kept:-}" )" "$rigS1Token"
rigAssert "the served first message is not an error" "$( rigIsError "$rigSendAnswer" )" no
rigAssert "the chat file is in the session's own folder" "$( [ -f "$rigS1Chat" ] && printf yes || printf no )" yes
rigAssert "it holds exactly one block from its first message" "$( rigHeaders "$rigS1Chat" )" 1
rigAssert "the header is <time> <from> -> <to>:, from the member the served call runs as" "$( rigHeader "$rigS1Chat" 1 )" "magic-coordinator -> all:"
rigAssert "the body is the first message, whole" "$( rigBody "$rigS1Chat" 1 )" "$rigS1Body"
rigAssert "the index line carries the ts and conversation Slack gave the copy" "$( rigIndex "$rigS1Chat" 1 )" "1 1760000000.000101 CRIG00001:1760000000.000101 own 1 -"
rigAssert "the external copy was made: Slack was called once" "$( rigCount "$rigS1Sc/calls" 'chat.postMessage' )" 1
rigAssert "the payload holds the message" "$( rigCount "$rigS1Sc/post.1" "$rigS1Body" )" 1
rigAssert "and the author line it always had" "$( rigCount "$rigS1Sc/post.1" '→' )" 1
rigAssert "the payload never carries the chat file's own header" "$( rigCount "$rigS1Sc/post.1" ' -> all:' )" 0
rigAssert "the workspace holds exactly one session chat file" "$( find "$rigS1Ws/.local/agents/sessions" -name 'session.chat' -type f 2> /dev/null | LC_ALL=C sort | LC_ALL=C grep -c . )" 1
rigAssert "and it is this session's" "$( find "$rigS1Ws/.local/agents/sessions" -name 'session.chat' -type f 2> /dev/null | LC_ALL=C sort )" "$rigS1Chat"
rigAssert "its body is recorded in that file and nowhere else in the workspace" "$( LC_ALL=C grep -rl -F -- "$rigS1Body" "$rigS1Ws" 2> /dev/null | LC_ALL=C sort )" "$rigS1Chat"
rigAssert "the send log is not a second record: it carries no body" "$( LC_ALL=C grep -rl -F -- "$rigS1Body" "$rigS1Ws" 2> /dev/null | LC_ALL=C sort | LC_ALL=C grep -c 'comms-slack-send' )" 0
rigAssert "the root session got no spawn record" "$( find "$rigS1Ws/.local/agents/spawned" -name '*.spawn.md' -type f 2> /dev/null | LC_ALL=C grep -c . || : )" 0
rigAssert "and opened no session thread" "$( [ -f "$rigS1Ws/.local/agents/sessions/$rigS1Id/session.thread" ] && printf thread || printf none )" none

## ---- one file, two kinds; the no-external-channel message alone in it ----
echo "-- one chat file holds a console message with no channel and the member's own Slack copy --"
rigS2="$rigTmp/s2"
rigS2Ws="$rigS2/ws"
rigS2Sc="$rigS2/slack"
rigS2Session="rig-chat-s2"
rigS2Local="RIG-CONSOLE-MESSAGE"
rigS2Slack="RIG-SLACK-MESSAGE"
rigS2Chat="$rigS2Ws/.local/agents/sessions/$rigS2Session/session.chat"
mkdir -p "$rigS2Ws/.local/.agents" "$rigS2Ws/.local/temp" "$rigS2Ws/.local/agents/sessions/$rigS2Session" \
	"$rigS2Ws/.local/agents/spawned/$rigS2Session" "$rigS2Ws/.local/agents/pending" "$rigS2Sc" \
	|| { echo "⛔ ERROR: cannot make the S2 workspace -- refusing to report a result" >&2 ; exit 1 ; }
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigS2Ws/.local/.agents/magic-team.agent.env"
## A session the console may leave a message for: a recorded run of it, and its own folder with no thread.
printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: rig\nworkspace: rigws\nowner: magic-coordinator\nstatus: spawn-succeeded\nstarted-at: 2026-10-13 10:00 +0300\nresolved-at: 2026-10-13 10:30 +0300\n---\n\n# Spawn session: %s\n' \
	"$rigS2Session" "$rigS2Session" "$rigS2Session" > "$rigS2Ws/.local/agents/spawned/$rigS2Session/$rigS2Session.spawn.md"
printf '%s\n' "$rigS2Local" > "$rigS2/message"

rigPre=()
rigDirect(){ ## scenario, then the tool's arguments -- one call from the rig workspace, no console and no host env
	( cd "$rigS2Ws" && env -i HOME="$rigHome" PATH="$rigBin:$PATH" MMDAPP="$rigS2Ws" MDLT_ORIGIN="$rigTmp/origin" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_COMMS_READER=off RIG_SCENARIO="$1" ${rigPre[@]+"${rigPre[@]}"} \
		bash "$rigTmp/origin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "${@:2}" )
}
rigWaitOut(){ ## output basename -- one chat:-only Wait, in the session, at its own bound of zero
	rigPre=( "MDAT_SESSION_ID=$rigS2Session" )
	rigDirect "$rigS2Sc" --wait-for-input magic-coordinator --wait-source "chat:$rigS2Session" --wait-timeout 0 \
		> "$rigS2/$1.out" 2> "$rigS2/$1.err"
	printf '%s' "$?" > "$rigS2/$1.rc"
	rigPre=()
}

## The reader's pointer starts before the message: first contact with an empty file is block 0, so its own Wait must return the message that follows.
rigWaitOut before
rigAssert "the session's Wait reads its empty chat file and returns TIMEOUT" "$( LC_ALL=C head -n 1 "$rigS2/before.out" ):$( < "$rigS2/before.rc" )" "WAIT-RESULT: TIMEOUT:0"

## The console's message, with no external channel.
rigDirect "$rigS2Sc" --manager-session-message --session-id "$rigS2Session" < "$rigS2/message" > "$rigS2/local.out" 2> "$rigS2/local.err"
rigS2LocalRc=$?
rigAssert "the console's message succeeds" "$rigS2LocalRc" 0
rigAssert "its row says it was recorded in the chat file, as a block" "$( LC_ALL=C awk -F'\t' '{ print $1, $2, $3, $4, $5, $6 ; }' "$rigS2/local.out" )" "message $rigS2Session $rigConsole all chat-file 1"
rigAssert "a note says nothing is posted and the members read it there" "$( LC_ALL=C grep -c "session $rigS2Session has no Slack thread, so the message is recorded in its chat file only (block 1) and nothing is posted; its members read it there" "$rigS2/local.err" )" 1
rigAssert "no Slack call is made for a message with no external channel" "$( rigCount "$rigS2Sc/calls" 'chat.postMessage' )" 0
rigAssert "no inbox file is left for a writer" "$( find "$rigS2Ws/.local/agents/sessions/$rigS2Session/chat.inbox" -name '*.msg' -type f 2> /dev/null | LC_ALL=C grep -c . || : )" 0
rigAssert "the message is recorded in the session's chat file" "$( [ -f "$rigS2Chat" ] && printf yes || printf no )" yes
rigAssert "one block, from the person at the console, to all" "$( rigHeaders "$rigS2Chat" ):$( rigHeader "$rigS2Chat" 1 )" "1:$rigConsole -> all:"
rigAssert "its body is the message, whole" "$( rigBody "$rigS2Chat" 1 )" "$rigS2Local"
rigAssert "its index line has no ts, the conversation local, and the console as its origin" "$( rigIndex "$rigS2Chat" 1 )" "1 - local console 1 -"
rigAssert "the message body is in the chat file and in no other file of the workspace" "$( LC_ALL=C grep -rl -F -- "$rigS2Local" "$rigS2Ws" 2> /dev/null | LC_ALL=C sort )" "$rigS2Chat"

## The session's own reader serves it from that file, once.
rigWaitOut after-local
rigAssert "the session's Wait returns the message RECEIVED" "$( LC_ALL=C head -n 1 "$rigS2/after-local.out" ):$( < "$rigS2/after-local.rc" )" "WAIT-RESULT: RECEIVED:0"
rigAssert "it says the message arrived on the local conversation" "$( rigCount "$rigS2/after-local.out" '^# arrived on: local$' )" 1
rigAssert "it carries the message read from the chat file" "$( rigCount "$rigS2/after-local.out" "$rigS2Local" )" 1
rigWaitOut after-local-again
rigAssert "the next Wait returns TIMEOUT: the record is delivered once, never twice" \
	"$( LC_ALL=C head -n 1 "$rigS2/after-local-again.out" ):$( rigCount "$rigS2/after-local-again.out" "$rigS2Local" )" "WAIT-RESULT: TIMEOUT:0"

## The same session, the member's own Slack send -- the other kind.
rigPre=( "MDAT_SESSION_ID=$rigS2Session" )
rigDirect "$rigS2Sc" --slack-send-message --team-member magic-coordinator magic-team "$rigS2Slack" > "$rigS2/slack.out" 2> "$rigS2/slack.err"
rigS2SlackRc=$?
rigPre=()
rigAssert "the member's Slack send succeeds" "$rigS2SlackRc" 0
rigAssert "the external copy is made: Slack was called once" "$( rigCount "$rigS2Sc/calls" 'chat.postMessage' )" 1
rigAssert "the same chat file now holds BOTH kinds, two blocks" "$( rigHeaders "$rigS2Chat" )" 2
rigAssert "block 2 is the member's Slack send, from the member, to all" "$( rigHeader "$rigS2Chat" 2 )" "magic-coordinator -> all:"
rigAssert "its body is the Slack message, whole" "$( rigBody "$rigS2Chat" 2 )" "$rigS2Slack"
rigAssert "its index line carries the ts and the conversation:thread the copy got" "$( rigIndex "$rigS2Chat" 2 )" "2 1760000000.000101 CRIG00001:1760000000.000101 own 4 -"
rigAssert "one index line a block" "$( [ -f "$rigS2Chat.index" ] && LC_ALL=C awk 'END { print NR + 0 ; }' "$rigS2Chat.index" || printf no-index )" 2
rigAssert "the two kinds differ where they must: ts, conversation, origin" \
	"$( LC_ALL=C awk -F'\t' '{ print $2, $3, $4 ; }' "$rigS2Chat.index" | LC_ALL=C tr '\n\t' '/ ' )" "- local console/1760000000.000101 CRIG00001:1760000000.000101 own/"
rigAssert "one session chat file and no per-kind file" "$( find "$rigS2Ws/.local/agents/sessions" -name 'session.chat' -type f 2> /dev/null | LC_ALL=C sort | LC_ALL=C grep -c . )" 1
rigAssert "it is the session's one file, whatever the kind" "$( find "$rigS2Ws/.local/agents/sessions" -name 'session.chat' -type f 2> /dev/null | LC_ALL=C sort )" "$rigS2Chat"
rigAssert "the Slack body is in that file and in no other file of the workspace" "$( LC_ALL=C grep -rl -F -- "$rigS2Slack" "$rigS2Ws" 2> /dev/null | LC_ALL=C sort )" "$rigS2Chat"
rigAssert "the send log is not a second record: it carries no body" "$( LC_ALL=C grep -rl -F -- "$rigS2Slack" "$rigS2Ws" 2> /dev/null | LC_ALL=C sort | LC_ALL=C grep -c 'comms-slack-send' )" 0
rigAssert "the Slack copy's payload holds the body" "$( rigCount "$rigS2Sc/post.1" "$rigS2Slack" )" 1
rigAssert "and the author line it always had" "$( rigCount "$rigS2Sc/post.1" '→' )" 1
rigAssert "and never the chat file's own header" "$( rigCount "$rigS2Sc/post.1" ' -> all:' )" 0
rigAssert "no session thread was opened: the copy went to the channel named" "$( [ -f "$rigS2Ws/.local/agents/sessions/$rigS2Session/session.thread" ] && printf thread || printf none )" none

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION CHAT ONE FILE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_CHAT_ONE_FILE: OK (%d assertions, offline)\n' "$rigPassCount"
