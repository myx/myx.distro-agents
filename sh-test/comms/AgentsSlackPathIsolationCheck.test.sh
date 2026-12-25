#!/usr/bin/env bash
## Check that a call sources only its own Slack path: the router of the MemberCommsSlack include family holds the stubs and the presence, profile and socket arms, and each --intern-op-comms-slack-<op> lives in an include only its own arm sources.
## A log line at the head of each .include of a package copy records what a call sources. Held: each operation, the stubs, the cheap load of a Wait, the arms already split out, the first search of a process.
## Offline: a Slack-shaped fake curl first on PATH, every workspace this rig's own in a rigTempDir folder.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"

## The names of the family: a regex, and RIG_SLACK_PIECE_<OP>, RIG_SLACK_ROUTER, RIG_SLACK_FAMILY_REGEX or RIG_ROUTER_LIMIT overrides one with no edit of this file.
rigRouter="${RIG_SLACK_ROUTER:-AgentsTools.MemberCommsSlack.decl.include}"
rigRouterLimit="${RIG_ROUTER_LIMIT:-150}"
rigMember="magic-tester"
rigPieceRead="${RIG_SLACK_PIECE_READ:-AgentsTools.InternOpCommsSlackRead.exec.include}"
rigPieceSearch="${RIG_SLACK_PIECE_SEARCH:-AgentsTools.InternOpCommsSlackSearch.exec.include}"
rigPieceReact="${RIG_SLACK_PIECE_REACT:-AgentsTools.InternOpCommsSlackReact.exec.include}"
rigPieceDelete="${RIG_SLACK_PIECE_DELETE:-AgentsTools.InternOpCommsSlackDelete.exec.include}"
rigPieceEdit="${RIG_SLACK_PIECE_EDIT:-AgentsTools.InternOpCommsSlackEdit.exec.include}"
rigPieceFileInfo="${RIG_SLACK_PIECE_FILEINFO:-AgentsTools.InternOpCommsSlackFileInfo.exec.include}"
rigPieceFileFetch="${RIG_SLACK_PIECE_FILEFETCH:-AgentsTools.InternOpCommsSlackFileFetch.exec.include}"
rigPieceFileShare="${RIG_SLACK_PIECE_FILESHARE:-AgentsTools.InternOpCommsSlackFileShare.exec.include}"
rigPieceSend="${RIG_SLACK_PIECE_SEND:-AgentsTools.InternOpCommsSlackSend.exec.include}"
## file-fetch also sources the file-info helper: RIG_SLACK_ALSO_FILEFETCH set empty refuses it.
rigAlsoFileFetch="${RIG_SLACK_ALSO_FILEFETCH-AgentsTools.InternOpCommsSlackFileInfo.exec.include}"

[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: no dispatcher at the origin this workspace resolves: $MDLT_ORIGIN/myx/myx.distro-agents -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/"$rigRouter" ] || { echo "⛔ ERROR: no router at the origin: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/*/$rigRouter -- refusing to report a result" >&2 ; exit 1 ; }
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || { echo "⛔ ERROR: MDAT_SKILLSET_ROOT does not hold $rigMember, so a stub would have no member to act as -- refusing to report a result" >&2 ; exit 1 ; }

## A call that logs an event starts the id thread of the workspace's comms cache, a detached process that outlives the call: the rig ends it, before its tree is removed.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || { echo "⛔ ERROR: the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSlackPathIsolationCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap '[ -n "${RIG_KEEP:-}" ] && echo "kept: $rigTmp" || { rigControlThreadsEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp" ; }' EXIT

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

## The classifier: a log is the files one call sourced, a path a line.
rigFamilyOf(){ ## log -- the family's files it names, once each, a basename a line
	nameRegex="${RIG_SLACK_FAMILY_REGEX:-^AgentsTools\.(MemberCommsSlack|InternOpCommsSlack|SlackSocketLog).*\.include$}" awk '{ partCount = split( $0, pathPart, "/" ) ; if ( pathPart[ partCount ] ~ ENVIRON[ "nameRegex" ] ) { print pathPart[ partCount ] ; } ; }' "$1" | LC_ALL=C sort -u
}
rigClassify(){ ## log, the operation's own include (empty: the router alone is allowed), own-required|own-optional|router-optional -- `ok`, or what is wrong, in a line
	local classFamily classExtra classOwn="${2%% *}"
	classFamily="$( rigFamilyOf "$1" )"
	classExtra="$( printf '%s\n' "$classFamily" | awk -v routerName="$rigRouter" -v allowedList=" $2 " 'NF && $0 != routerName && index( allowedList, " " $0 " " ) == 0 { printf "%s ", $0 ; }' )"
	[ "$3" = "router-optional" ] || case $'\n'"$classFamily"$'\n' in *$'\n'"$rigRouter"$'\n'*) ;; *) printf 'the router was not sourced' ; return 0 ;; esac
	[ -z "$classExtra" ] || { printf 'sourced besides the router and its own: %s' "${classExtra% }" ; return 0 ; }
	if [ "$3" = "own-required" ] && [ -n "$classOwn" ] ; then
		case $'\n'"$classFamily"$'\n' in *$'\n'"$classOwn"$'\n'*) ;; *) printf 'its own include was not sourced: %s' "$classOwn" ; return 0 ;; esac
	fi
	printf 'ok'
}
rigLinesOfFamily(){ ## log -- the lines of the family's files it names, as they stand in the package under check
	rigFamilyOf "$1" | while IFS= read -r linesName ; do wc -l < "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/"$linesName" ; done | awk '{ lineSum += $1 ; } END { print lineSum + 0 ; }'
}

echo "-- the instrument: the classifier on logs made by hand --"
printf '/x/sh-lib/comms/%s\n/x/sh-lib/comms/%s\n/x/sh-lib/comms/Other.include\n' "$rigRouter" "$rigPieceReact" > "$rigTmp/log.good"
printf '/x/sh-lib/comms/%s\n/x/sh-lib/comms/%s\n/x/sh-lib/comms/%s\n' "$rigRouter" "$rigPieceReact" "$rigPieceSend" > "$rigTmp/log.extra"
printf '/x/sh-lib/comms/%s\n' "$rigRouter" > "$rigTmp/log.routeronly"
printf '/x/sh-lib/comms/%s\n' "$rigPieceReact" > "$rigTmp/log.norouter"
rigAssert "classifier: the router and the operation's own include pass" "$( rigClassify "$rigTmp/log.good" "$rigPieceReact" own-required )" ok
rigAssert "classifier: another operation's include is named" "$( rigClassify "$rigTmp/log.extra" "$rigPieceReact" own-required )" "sourced besides the router and its own: $rigPieceSend"
rigAssert "classifier: no include of its own is named" "$( rigClassify "$rigTmp/log.routeronly" "$rigPieceReact" own-required )" "its own include was not sourced: $rigPieceReact"
rigAssert "classifier: the router alone passes where an own include is not required" "$( rigClassify "$rigTmp/log.routeronly" "$rigPieceReact" own-optional )" ok
rigAssert "classifier: no router is named" "$( rigClassify "$rigTmp/log.norouter" "$rigPieceReact" own-required )" "the router was not sourced"
rigAssert "classifier: a log of nothing is no router" "$( : > "$rigTmp/log.empty" ; rigClassify "$rigTmp/log.empty" "" own-optional )" "the router was not sourced"
rigAssert "classifier: a log of nothing passes where the router is optional" "$( rigClassify "$rigTmp/log.empty" "" router-optional )" ok
rigAssert "classifier: another operation's include is named where the router is optional" "$( rigClassify "$rigTmp/log.extra" "" router-optional )" "sourced besides the router and its own: $rigPieceReact $rigPieceSend"

echo "-- the rig: a copy of the package under check, a log line at the head of each include, a fake curl --"
mkdir -p "$rigTmp/origin/myx" "$rigTmp/bin" "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents" "$rigTmp/data" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-copy.include.sh" || exit 1
for rigPkg in "$MDLT_ORIGIN"/myx/myx.distro-* "$MDLT_ORIGIN"/myx/myx.common ; do
	[ -d "$rigPkg" ] || continue
	rigCopyTree "$rigPkg" "$rigTmp/origin/myx/${rigPkg##*/}" || { echo "⛔ ERROR: the copy of ${rigPkg##*/} failed -- refusing to report a result" >&2 ; exit 1 ; }
done
[ -z "$( find "$rigTmp/origin" -type l )" ] || { echo "⛔ ERROR: the copy holds a link, so a rig could reach the real tree -- refusing to report a result" >&2 ; exit 1 ; }
find "$rigTmp/origin" -name .git -prune -exec rm -rf {} +
find "$rigTmp/origin/myx/myx.distro-agents/sh-lib" -name '*.include' -type f | while IFS= read -r rigFile ; do
	rigLogLine='[ -z "${RIG_SOURCED_LOG:-}" ] || printf '"'"'%s\n'"'"' "${BASH_SOURCE[0]}" >> "$RIG_SOURCED_LOG"' awk 'NR == 1 && $0 !~ /^#!/ { print ENVIRON[ "rigLogLine" ] ; } { print ; } NR == 1 && $0 ~ /^#!/ { print ENVIRON[ "rigLogLine" ] ; }' "$rigFile" > "$rigFile.rigtmp" \
		&& cat "$rigFile.rigtmp" > "$rigFile" && rm -f "$rigFile.rigtmp" || exit 1
done || { echo "⛔ ERROR: the log line could not be put at the head of the includes -- refusing to report a result" >&2 ; exit 1 ; }
for rigRouterCopy in "$rigTmp/origin/myx/myx.distro-agents/sh-lib"/*/"$rigRouter" ; do break ; done
[ "$( LC_ALL=C sed -n 2p "$rigRouterCopy" | LC_ALL=C cut -c1-40 )" = '[ -z "${RIG_SOURCED_LOG:-}" ] || printf ' ] || { echo "⛔ ERROR: the router of the copy carries no log line -- refusing to report a result" >&2 ; exit 1 ; }

cat > "$rigTmp/bin/curl" <<'RIG_CURL'
#!/usr/bin/env bash
## Slack-shaped fake curl: logs each method and answers it from a table. Opens no socket.
cat > /dev/null
rigMethod="no-method"
for rigArg in "$@" ; do
	case "$rigArg" in
		https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ; rigMethod="${rigMethod%%\?*}" ;;
		http://*|https://*) rigMethod="url:$rigArg" ;;
	esac
done
printf '%s\n' "$rigMethod" >> "$RIG_CURL_LOG"
case "$rigMethod" in
	auth.test) printf '{"ok":true,"user_id":"URIGSELF1"}\n' ;;
	conversations.history) printf '{"ok":true,"messages":[],"has_more":false}\n' ;;
	## The delete reads its target's own thread first: one message, no reply_count.
	conversations.replies) printf '{"ok":true,"messages":[{"ts":"1700000000.000100","user":"URIGSELF1","text":"rig message"}]}\n' ;;
	search.messages) printf '{"ok":true,"messages":{"total":1,"paging":{"count":100,"total":1,"page":1,"pages":1},"matches":[{"ts":"1700000900.000100","user":"URIGOTHER","text":"plain","permalink":"https://rig.slack.com/archives/CRIG00001/p1700000900000100"}]}}\n' ;;
	conversations.info) printf '{"ok":true,"channel":{"id":"CRIG00001","is_channel":true,"is_member":true,"name":"rig"}}\n' ;;
	files.getUploadURLExternal) printf '{"ok":true,"upload_url":"https://files.slack.com/upload/rig","file_id":"F0RIG00001"}\n' ;;
	files.info) printf '{"ok":true,"file":{"id":"F0RIG00001","name":"rig.txt","size":3,"url_private":"https://files.slack.com/rig","url_private_download":"https://files.slack.com/rig-dl"}}\n' ;;
	*) printf '{"ok":true}\n' ;;
esac
RIG_CURL
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || { echo "⛔ ERROR: the fake curl is not first on PATH, so this check could issue real requests -- refusing to report a result" >&2 ; exit 1 ; }
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigTmp/ws/.local/.agents/$rigMember.agent.env"
printf 'rig share body\n' > "$rigTmp/share.txt"
export RIG_CURL_LOG="$rigTmp/curl.log" RIG_SOURCED_LOG="$rigTmp/sourced.log"

rigCall(){ ## arguments of the dispatcher -- one call in a process of its own, its sourced files in $RIG_SOURCED_LOG, its Slack methods in $RIG_CURL_LOG, its status returned
	: > "$RIG_CURL_LOG" ; : > "$RIG_SOURCED_LOG"
	( cd "$rigTmp/ws" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID \
		MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigTmp/origin" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SPAWN_AGENT="$rigMember" bash "$rigTmp/origin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ) \
		> "$rigTmp/call.out" 2> "$rigTmp/call.err" < /dev/null
}

echo "-- the operations, called by the stub of the member --"
rigOne(){ ## operation, its include, the Slack method it must reach, the stub's arguments
	local oneOp="$1" oneMethod="$3" oneRc
	rigCall "--slack-$oneOp" "${@:4}" ; oneRc=$?
	[ -z "${RIG_DEBUG:-}" ] || { echo "== $oneOp rc=$oneRc methods: $( LC_ALL=C tr '\n' ' ' < "$RIG_CURL_LOG" )" ; head -4 "$rigTmp/call.err" | LC_ALL=C cut -c1-300 ; }
	rigAssert "$oneOp: the call reached $oneMethod" "$( grep -q -x -F "$oneMethod" "$RIG_CURL_LOG" && printf reached || printf not-reached )" reached
	rigAssert "$oneOp: it sourced the router and its own include, and no other of the family" "$( rigClassify "$RIG_SOURCED_LOG" "$2$( [ "$oneOp" != file-fetch ] || printf ' %s' "$rigAlsoFileFetch" )" own-required )" ok
}
rigOne read "$rigPieceRead" conversations.history CRIG00001 --oldest 1700000000
rigOne search-messages "$rigPieceSearch" search.messages CRIG00001 --comms-since-utime 1700000000
rigOne react "$rigPieceReact" reactions.add CRIG00001:1700000000.000100 eyes
rigOne delete-message "$rigPieceDelete" chat.delete CRIG00001:1700000000.000100
rigOne edit-message "$rigPieceEdit" chat.update CRIG00001:1700000000.000100 RIG-BODY
rigOne file-info "$rigPieceFileInfo" files.info F0RIG00001
rigOne file-fetch "$rigPieceFileFetch" files.info F0RIG00001 "$rigTmp/fetched.txt"
rigOne file-share "$rigPieceFileShare" files.getUploadURLExternal CRIG00001 --from-file "$rigTmp/share.txt"
rigOne send-message "$rigPieceSend" chat.postMessage CRIG00001 RIG-BODY

echo "-- the stubs, with --print-required-scopes --"
rigStubs(){ ## operation, its include, the scopes it prints
	local stubRc
	rigCall "--client-comms-slack-$1" --print-required-scopes ; stubRc=$?
	rigAssert "client stub $1: the router and at most its own include, no other of the family; the scopes it prints; ended 0" \
		"$( rigClassify "$RIG_SOURCED_LOG" "$2" own-optional ):$stubRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/call.out" | sed 's/ $//' )" "ok:0:$3"
	rigCall "--slack-$1" --print-required-scopes ; stubRc=$?
	rigAssert "member stub $1: the same" "$( rigClassify "$RIG_SOURCED_LOG" "$2" own-optional ):$stubRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/call.out" | sed 's/ $//' )" "ok:0:$3"
}
rigStubs read "$rigPieceRead" 'channels:read channels:history groups:read groups:history im:read im:history mpim:read mpim:history im:write'
rigStubs search-messages "$rigPieceSearch" 'search:read'
rigStubs react "$rigPieceReact" 'reactions:write reactions:read im:write'
rigStubs delete-message "$rigPieceDelete" 'chat:write im:write'
rigStubs edit-message "$rigPieceEdit" 'chat:write im:write'
rigStubs file-info "$rigPieceFileInfo" 'files:read'
rigStubs file-fetch "$rigPieceFileFetch$( [ -z "$rigAlsoFileFetch" ] || printf ' %s' "$rigAlsoFileFetch" )" 'files:read'
rigStubs file-share "$rigPieceFileShare" 'files:write chat:write im:write channels:read im:read'
rigStubs send-message "$rigPieceSend" "chat:write users:read channels:read channels:join|channels:write im:write mpim:write"

echo "-- the cheap load every Wait makes --"
: > "$RIG_CURL_LOG" ; : > "$RIG_SOURCED_LOG"
( cd "$rigTmp/ws" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID \
	MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigTmp/origin" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SPAWN_AGENT="$rigMember" \
	bash -c '. "$1" ; printf "rc=%s\n" "$?"' rig "$rigRouterCopy" ) \
	> "$rigTmp/call.out" 2> "$rigTmp/call.err" < /dev/null
IFS= read -r rigPlainOut < "$rigTmp/call.out" || :
rigAssert "a plain source of the router defines its functions, prints nothing and ends 0" \
	"$rigPlainOut" "rc=0"
rigAssert "the plain source parsed no more than the router's lines (limit $rigRouterLimit)" \
	"$( [ "$( rigLinesOfFamily "$RIG_SOURCED_LOG" )" -le "$rigRouterLimit" ] && printf within || printf 'over: %s lines parsed' "$( rigLinesOfFamily "$RIG_SOURCED_LOG" )" )" within
: > "$RIG_CURL_LOG" ; : > "$RIG_SOURCED_LOG"
( cd "$rigTmp/ws" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID \
	MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigTmp/origin" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SPAWN_AGENT="$rigMember" \
	bash -c '. "$1" ; AgentsToolsMemberCommsSlack --intern-op-comms-slack-read --print-required-scopes' rig "$rigRouterCopy" ) \
	> "$rigTmp/call.out" 2> "$rigTmp/call.err" < /dev/null
rigAssert "the Run function answers the scopes, by the router alone" "$( LC_ALL=C tr '\n' ' ' < "$rigTmp/call.out" | sed 's/ $//' ):$( rigClassify "$RIG_SOURCED_LOG" "" own-optional )" \
	"channels:read channels:history groups:read groups:history im:read im:history mpim:read mpim:history im:write:ok"
printf 'quiet\n' > "$rigTmp/quiet.txt"
rigCall --wait-for-input --team-member "$rigMember" --wait-source "file:$rigTmp/quiet.txt" --wait-timeout 2 --wait-poll-interval 1
rigAssert "control of the wait: it ran its rounds" "$( grep -q 'poll round' "$rigTmp/call.out" && printf ran || printf did-not-run )" ran
rigAssert "a Wait over a file source sourced nothing of the family but the router, which it may leave unloaded" "$( rigClassify "$RIG_SOURCED_LOG" "" router-optional )" ok
rigAssert "and its cheap load parsed no more than the router's lines (limit $rigRouterLimit)" \
	"$( [ "$( rigLinesOfFamily "$RIG_SOURCED_LOG" )" -le "$rigRouterLimit" ] && printf within || printf 'over: %s lines parsed' "$( rigLinesOfFamily "$RIG_SOURCED_LOG" )" )" within

echo "-- the control: the arms split out already --"
rigControl(){ ## operation, its include, the scopes it prints
	local controlRc
	rigCall "--intern-op-comms-slack-$1" --print-required-scopes ; controlRc=$?
	rigAssert "control, intern arm $1: the router and its own include, no other of the family; the scopes; ended 0" \
		"$( rigClassify "$RIG_SOURCED_LOG" "$2" own-required ):$controlRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/call.out" | sed 's/ $//' )" "ok:0:$3"
	rigStubs "$1" "$2" "$3"
}
rigControl presence-status AgentsTools.MemberCommsSlackPresence.exec.include 'rtm:stream users:read'
rigControl socket-status AgentsTools.SlackSocketLog.decl.include 'app_mentions:read'
## The profile-get arm sources the shared profile file, then its own include: one operation per file.
rigControl profile-get "AgentsTools.MemberCommsSlackProfile.decl.include AgentsTools.InternOpCommsSlackProfileGet.exec.include" 'users.profile:read users.profile:write users:read users:write dnd:read dnd:write'

echo "-- the first search of a process --"
rigCall --slack-search-messages CRIG00001 --comms-since-utime 1700000000 ; rigSearchRc=$?
rigAssert "a first search in a fresh process: ended 0, and asked search.messages once" \
	"$rigSearchRc:$( grep -c -x 'search.messages' "$RIG_CURL_LOG" )" "0:1"
## The control: the same search in a process that loaded the router before, as a Wait does; only an order fault differs.
: > "$RIG_CURL_LOG"
( cd "$rigTmp/ws" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID \
	MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigTmp/origin" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SPAWN_AGENT="$rigMember" \
	bash -c '. "$1" ; set +e ; . "$2" --intern-op-comms-slack-read --print-required-scopes > /dev/null ; DistroAgentsTools --slack-search-messages CRIG00001 --comms-since-utime 1700000100 > /dev/null ; echo "rc=$?"' \
	rig "$rigTmp/origin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$rigRouterCopy" "$rigMember" ) > "$rigTmp/loaded.out" 2> "$rigTmp/loaded.err" < /dev/null
rigAssert "control, the same search in a process that loaded the router before: ended 0, and asked search.messages once" \
	"$( sed -n 's/^rc=//p' "$rigTmp/loaded.out" ):$( grep -c -x 'search.messages' "$RIG_CURL_LOG" )" "0:1"

echo "-- a finding beside the split: the search arm loads the comms cache it files its answer in --"
if [ -z "${RIG_FINDINGS:-}" ] ; then
	echo "   skipped: a finding beside the split (RIG_FINDINGS=1 runs it)"
else
	rigAssert "a first search in a fresh process left no \"command not found\" on its error stream: $( LC_ALL=C sed -n 's/.*: \([A-Za-z]*\): command not found.*/\1/p' "$rigTmp/call.err" | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" \
		"$( grep -c 'command not found' "$rigTmp/call.err" )" 0
	rigAssert "control: nor did the same search in a process that loaded the router before: $( LC_ALL=C sed -n 's/.*: \([A-Za-z]*\): command not found.*/\1/p' "$rigTmp/loaded.err" | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" \
		"$( grep -c 'command not found' "$rigTmp/loaded.err" )" 0
fi

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SLACK PATH ISOLATION CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SLACK_PATH_ISOLATION: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
