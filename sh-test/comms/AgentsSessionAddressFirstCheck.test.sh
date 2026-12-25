#!/usr/bin/env bash
## Address first: a message naming an address goes there and is recorded, one naming none goes on the session's own channel, in a none, a track and a full session. Offline: fake curl, rig origin copy.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"

rigSource="${MDLT_ORIGIN:=$MMDAPP/.local}"
rigPackage="$rigSource/myx/myx.distro-agents"
rigField="$rigPackage/sh-lib/harness/AgentsHarnessJsonField.awk"
rigFixtures="$rigPackage/sh-test/check-fixtures"
rigRootMember="magic-coordinator"
rigHelperMember="rig-helper"

## A run that exercised nothing must never print a pass, so an empty extraction is a fault.
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" "$rigField" "$rigFixtures/session-address-first.curl.stub.sh" "$rigFixtures/rig-temp.include.sh" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done

. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionAddressFirstCheck )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1

## THE RIG ORIGIN: a COPY of the tree under test, and copies of the real siblings.
rigOrigin="$rigTmp/origin"
rigBin="$rigTmp/bin"
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
mkdir -p "$rigOrigin/myx" "$rigBin" "$rigHome" "$rigSkills" || rigRefuse "cannot make the rig's own tree"
rigCopyTree "$rigPackage" "$rigOrigin/myx/myx.distro-agents" || rigRefuse "cannot copy the tree under test into the rig origin"
for rigSibling in myx.distro-system myx.distro-.local ; do
	[ -d "$rigSource/myx/$rigSibling" ] || rigRefuse "this check runs the real $rigSibling read-only beside the package, and none is at $rigSource/myx/$rigSibling"
	rigCopyTree "$rigSource/myx/$rigSibling" "$rigOrigin/myx/$rigSibling" || rigRefuse "cannot copy the real $rigSibling beside the rig's package"
done
rigRigPackage="$rigOrigin/myx/myx.distro-agents"
rigRigTool="$rigRigPackage/sh-scripts/DistroAgentsTools.fn.sh"
for rigMember in "$rigRootMember" "$rigHelperMember" ; do
	mkdir -p "$rigSkills/$rigMember"
	printf -- '---\nname: %s\n---\nrig member\n' "$rigMember" > "$rigSkills/$rigMember/$rigMember.basic.md"
done
cp "$rigFixtures/session-address-first.curl.stub.sh" "$rigBin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigBin/curl"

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
rigTextCount(){ ## text, then the grep options and the pattern -- matching lines, 0 when none
	local rigTextCountText="$1"
	shift
	rigTextCountText="$( printf '%s\n' "$rigTextCountText" | LC_ALL=C grep -c "$@" 2> /dev/null )" || :
	printf '%s' "${rigTextCountText:-0}"
}
rigDash(){ ## value -- `dash` when it is the index's no-value mark, `value` otherwise
	case "$1" in -) printf dash ;; *) printf value ;; esac
}

## ---- wire readers, as the root-session checks read their servers ----
rigValue(){ ## wire line file, json path -- decoded scalar, empty when absent
	LC_ALL=C awk -v jsonPath="$2" -v optionalFlag=1 -f "$rigField" < "$1" 2> /dev/null || :
}
rigText(){ ## answer line file -- the first text part of the result
	rigValue "$1" result.content.0.text
}
rigIsError(){ ## answer line file -- yes when the call was refused
	case "$( rigValue "$1" result.isError )" in
		true) printf yes ;;
		*)    [ -n "$( rigValue "$1" error.message )" ] && printf yes || printf no ;;
	esac
}
rigFieldOf(){ ## text, key -- the value of the `<key>: ` line, first one
	printf '%s\n' "$1" | LC_ALL=C sed -n "s/^$2: //p" | sed -n 1p
}
rigFirstLine(){ ## text -- its first line
	printf '%s\n' "$1" | sed -n '1p'
}
rigReply(){ ## wire file, request id -- path of the line carrying that answer, empty when none
	local rigReplyFile="$1.id$2"
	LC_ALL=C grep "\"id\":$2," "$1" > "$rigReplyFile" 2> /dev/null || :
	printf '%s' "$rigReplyFile"
}
## One real server process, its stdin read to the end and its wire kept; a served call adopts the minted session, as the root's own server does.
rigServer(){ ## wire file, workspace, scenario
	mkdir -p "$2/.local/temp" "$2/.local/.agents" || rigRefuse "cannot make the workspace $2"
	env -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_AGENT \
		-u MDAT_DATA_ROOT -u MDAT_MCP_SERVED_MARKER -u SUDO_USER -u SLACK_USER_TOKEN -u MDAT_SESSION_THREAD \
		MMDAPP="$2" MDLT_ORIGIN="$rigOrigin" HOME="$rigHome" \
		MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$3" PATH="$rigBin:$PATH" \
		bash "$rigRigTool" --intern-mcp-server --run > "$1" 2> "$1.err" || :
}
rigSend(){ ## json line, id -- write it to the server, wait until that request is answered
	printf '%s\n' "$1"
	rigWaitAt=0
	while ! LC_ALL=C grep -q "\"id\":$2," "$rigServerWire" 2> /dev/null && [ "$rigWaitAt" -lt 4000 ] ; do
		sleep 0.1
		rigWaitAt=$(( rigWaitAt + 1 ))
	done
}
rigStarted(){ ## wire file, label -- refuse when the server never answered initialize
	local rigStartedAnswer="$( rigReply "$1" 1 )"
	[ -s "$rigStartedAnswer" ] || {
		echo "-- $2: the server answered no initialize, so its stderr follows --" >&2
		sed 's/^/    /' "$1.err" >&2
		rigRefuse "$2: the server never started"
	}
}
rigInit(){ printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' ; }
rigRootCall(){ ## id, operation -- one RootSession request
	printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"RootSession","arguments":{"operation":"%s"}}}' "$1" "$2"
}
rigRootAdopt(){ ## id, session, token -- the RootSession adopt that makes a new server carry the minted session
	printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"RootSession","arguments":{"operation":"adopt","session":"%s","token":"%s"}}}' "$1" "$2" "$3"
}
rigSendMessageCall(){ ## id, arguments json -- one served SendMessage
	printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"SendMessage","arguments":%s}}' "$1" "$2"
}

## ---- the session's own records and the chat file, as the check reads them ----
rigSessionDir(){ printf '%s' "$1/.local/agents/sessions/$2" ; }
rigChatFile(){ printf '%s/session.chat' "$( rigSessionDir "$1" "$2" )" ; }
rigKindOf(){ ## workspace, session -- the recorded kind, `none` when no record
	local rigKindValue=""
	[ ! -f "$( rigSessionDir "$1" "$2" )/root-session.kind" ] || IFS= read -r rigKindValue < "$( rigSessionDir "$1" "$2" )/root-session.kind" || :
	printf '%s' "${rigKindValue:-none}"
}
rigThreadOf(){ ## workspace, session, record name -- the recorded thread, `none` when absent
	local rigThreadValue=""
	[ ! -f "$( rigSessionDir "$1" "$2" )/$3" ] || IFS= read -r rigThreadValue < "$( rigSessionDir "$1" "$2" )/$3" || :
	printf '%s' "${rigThreadValue:-none}"
}
rigHeaders(){ ## chat file -- how many header lines it holds, `no-file` when there is none
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { headerCount++ ; } END { print headerCount + 0 ; }' "$1"
}
rigBody(){ ## chat file, N -- the body of the Nth block, blank lines trimmed at its end
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk -v wantBlock="$2" '
		/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { headerCount++ ; inBlock = ( headerCount == wantBlock ) ; if ( inBlock ) { next ; } ; }
		inBlock { bodyLines[++lineCount] = $0 ; }
		END { while ( lineCount > 0 && bodyLines[lineCount] == "" ) { lineCount-- ; } for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) { print bodyLines[lineAt] ; } ; }' "$1"
}
rigBlockOf(){ ## chat file, fixed text -- the number of the one block whose body holds it
	[ -f "$1" ] || return 0
	LC_ALL=C awk -v wantMarker="$2" '
		/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { headerCount++ ; next ; }
		headerCount > 0 && index($0, wantMarker) > 0 { print headerCount ; exit ; }' "$1"
}
rigIndexField(){ ## chat file, N, field 1..6 -- that field of the block's line in the RESOLVED index
	## A post's ts and conversation go into session.chat.stamps, the index keeps its `-`: the package's own resolver is read, never the pre-stamp file.
	[ -f "$1.index" ] || { printf 'no-index' ; return 0 ; }
	( type AgentsToolsSessionChat > /dev/null 2>&1 || . "$rigRigPackage/sh-lib/session/AgentsTools.SessionChat.decl.include" ; \
		AgentsToolsSessionChatResolve "$1.index" "$1.stamps" ) \
		| awk -F'\t' -v wantBlock="$2" -v wantField="$3" '$1 == wantBlock && ! hitFound { print $wantField ; hitFound = 1 ; } END { if ( ! hitFound ) { print "no-such-block" ; } ; }'
}
rigChats(){ ## workspace -- every session chat file in it, one a line
	find "$1/.local/agents/sessions" -name 'session.chat' -type f 2> /dev/null | LC_ALL=C sort || :
}
rigChatFilesWith(){ ## workspace, fixed text -- how many session chat files hold it
	local rigWithFound=0 rigWithFile
	for rigWithFile in "$1"/.local/agents/sessions/*/session.chat ; do
		[ -f "$rigWithFile" ] || continue
		grep -q -F -- "$2" "$rigWithFile" && rigWithFound=$(( rigWithFound + 1 ))
	done
	printf '%s' "$rigWithFound"
}

## ---- the fake Slack, as the offline copy of every Slack call ----
rigCalls(){ ## scenario -- how many calls the fake curl was given, 0 when none
	[ -f "$1/calls" ] || { printf 0 ; return 0 ; }
	awk '/./ { lineCount++ ; } END { print lineCount + 0 ; }' "$1/calls"
}
rigPostCount(){ ## scenario, fixed text -- how many posted payloads hold the text
	local rigPostFile="" rigPostSeen=0
	for rigPostFile in "$1"/post.* ; do
		[ -f "$rigPostFile" ] || continue
		grep -q -F -- "$2" "$rigPostFile" && rigPostSeen=$(( rigPostSeen + 1 ))
	done
	printf '%s' "$rigPostSeen"
}
rigPostBody(){ ## scenario, fixed text -- the first posted payload holding the text, `no-post` for none
	local rigPostFile=""
	for rigPostFile in "$1"/post.* ; do
		[ -f "$rigPostFile" ] || continue
		grep -q -F -- "$2" "$rigPostFile" && { printf '%s' "$rigPostFile" ; return 0 ; }
	done
	printf 'no-post'
}
rigPostField(){ ## scenario, fixed text, json key -- the first value of that key in the payload holding the text
	local rigPostHit="$( rigPostBody "$1" "$2" )"
	[ "$rigPostHit" != "no-post" ] || { printf 'no-post' ; return 0 ; }
	sed -n 's/.*"'"$3"'":"\([^"]*\)".*/\1/p' "$rigPostHit" | sed -n 1p
}
rigLogFile(){ ## workspace -- the one monthly Slack send log, empty when there is none
	local rigLogFound=""
	for rigLogFound in "$1"/.local/agents/comms-slack-send.*.log ; do
		[ -f "$rigLogFound" ] && { printf '%s' "$rigLogFound" ; return 0 ; }
	done
	printf ''
}
rigLogRows(){ ## workspace, target, channel, member (optional) -- how many log lines name them
	## The rows naming this send are the measure: the tooling appends rows of its own while a check runs, so a whole-log total moves for one send.
	local rigLogPath="$( rigLogFile "$1" )"
	[ -n "$rigLogPath" ] || { printf 0 ; return 0 ; }
	awk -F'\t' -v wantTarget="$2" -v wantChannel="$3" -v wantMember="${4:-}" '($3 == wantTarget && $4 == wantChannel) && (wantMember == "" || $2 == wantMember) { rowCount++ ; } END { print rowCount + 0 ; }' "$rigLogPath"
}
rigLogLine(){ ## workspace, target, channel, member (optional) -- the send log's line naming them, `none` when absent
	local rigLogPath="$( rigLogFile "$1" )"
	[ -n "$rigLogPath" ] || { printf 'no-log' ; return 0 ; }
	awk -F'\t' -v wantTarget="$2" -v wantChannel="$3" -v wantMember="${4:-}" '($3 == wantTarget && $4 == wantChannel) && (wantMember == "" || $2 == wantMember) { print ; hitFound = 1 ; exit ; } END { if ( ! hitFound ) { print "no-such-line" ; } ; }' "$rigLogPath"
}

## ---- the rig's own workspaces, mint and spawn ----
rigMakeWorkspace(){ ## kind -- makes the workspace, its settings and its fake console
	local rigMakeKind="$1"
	rigWs="$rigTmp/ws-$rigMakeKind"
	rigScn="$rigTmp/scn-$rigMakeKind"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigScn" || rigRefuse "cannot make the $rigMakeKind workspace"
	{
		printf 'ROOT_HARNESS_VERBOSITY=%s\n' "$rigMakeKind"
		printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n'
		## The tooling thread exists only where an event-track conversation is configured, and `none` has no thread of either kind.
		[ "$rigMakeKind" = "none" ] || printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n'
		## A session records the tier its start settles, and the tier names the channel before the kind does: the full kind is the shared tier, its session thread.
		[ "$rigMakeKind" != "full" ] || printf 'SECURITY_TIER_DEFAULT=shared\n'
	} > "$rigWs/.local/.agents/magic-team.agent.env"
	## The console the spawn proxy launches records the dispatch and starts no model.
	printf '%s\n' '#!/usr/bin/env bash' '## --cli-configured stand-in: records the dispatch and marks the launch.' \
		'cat > "$RIG_SCENARIO/dispatch"' 'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
	chmod +x "$rigWs/DistroAgentsConsole.sh"
}
rigMint(){ ## workspace, scenario -- mints one session; keeps rigSession and rigToken
	local rigMintWs="$1" rigMintScn="$2"
	rigServerWire="$rigTmp/wire-mint-${rigMintWs##*/}"
	: > "$rigServerWire"
	{
		rigSend "$( rigInit )" 1
		rigSend "$( rigRootCall 2 mint )" 2
	} | rigServer "$rigServerWire" "$rigMintWs" "$rigMintScn"
	rigStarted "$rigServerWire" "the mint server of ${rigMintWs##*/}"
	local rigMintText="$( rigText "$( rigReply "$rigServerWire" 2 )" )"
	rigSession="$( rigFieldOf "$rigMintText" SESSION )"
	rigToken="$( rigFieldOf "$rigMintText" TOKEN )"
	[ -n "$rigSession" ] && [ -n "$rigToken" ] || rigRefuse "the RootSession mint printed no session id and token, so nothing below would be measured: $rigMintText"
}
rigSpawn(){ ## workspace, scenario, session -- a real spawn proxy run, fake console, no model
	local rigSpawnWs="$1" rigSpawnScn="$2" rigSpawnSession="$3" rigSpawnOut="$rigTmp/spawn-${rigSpawnWs##*/}.out"
	( cd "$rigSpawnWs" && env -i PATH="$rigBin:/usr/bin:/bin" HOME="$rigHome" MMDAPP="$rigSpawnWs" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$rigSpawnScn" RIG_CHAT="$rigSpawnScn/chat" \
		MDAT_SPAWN_SESSION_ID="$rigSpawnSession" MDAT_SPAWN_AGENT="$rigRootMember" \
		bash "$rigRigTool" --intern-op-agent-spawn-proxy "$rigHelperMember" --from-stdin --dispatch-doc:none \
			--context Agent --calling-member "$rigRootMember" --wait ) > "$rigSpawnOut" 2> "$rigSpawnOut.err" <<< "RIG-TASK dispatch a helper into the $rigSpawnSession session"
	rigSpawnRc=$?
	[ -f "$rigSpawnScn/dispatch" ] || rigRefuse "the fake console never received a dispatch in ${rigSpawnWs##*/}, so the session's channel was never opened: $( LC_ALL=C grep 'ERROR' "$rigSpawnOut" "$rigSpawnOut.err" 2> /dev/null | sed -n 1,2p | LC_ALL=C tr '\n' ' ' )"
}
rigSendMessage(){ ## workspace, scenario, session, token, arguments json, label -- one served SendMessage from the root
	local rigSendWs="$1" rigSendScn="$2" rigSendSession="$3" rigSendToken="$4" rigSendArgs="$5" rigSendLabel="$6"
	rigServerWire="$rigTmp/wire-send-$rigSendLabel"
	: > "$rigServerWire"
	{
		rigSend "$( rigInit )" 1
		rigSend "$( rigRootAdopt 2 "$rigSendSession" "$rigSendToken" )" 2
		rigSend "$( rigSendMessageCall 3 "$rigSendArgs" )" 3
	} | rigServer "$rigServerWire" "$rigSendWs" "$rigSendScn"
	rigStarted "$rigServerWire" "the root's $rigSendLabel send server"
	rigSendAnswer="$( rigReply "$rigServerWire" 3 )"
	rigSendText="$( rigText "$rigSendAnswer" )"
	rigSendErr="$( rigIsError "$rigSendAnswer" )"
}
rigOpDefaultSend(){ ## workspace, scenario, session, marker, label -- the send operation's own default, target `""`
	local rigOpWs="$1" rigOpScn="$2" rigOpSession="$3" rigOpMarker="$4" rigOpLabel="$5"
	( cd "$rigOpWs" && env -i PATH="$rigBin:/usr/bin:/bin" HOME="$rigHome" MMDAPP="$rigOpWs" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$rigOpScn" MDAT_SPAWN_SESSION_ID="$rigOpSession" \
		bash "$rigRigTool" --slack-send-message --team-member "$rigRootMember" "" --address-to "$rigHelperMember" --from-stdin ) \
		> "$rigTmp/op-default-$rigOpLabel.out" 2> "$rigTmp/op-default-$rigOpLabel.err" <<< "$rigOpMarker"
	rigOpRc=$?
	## The Slack fields go to stderr beside the send's diagnostics, and the printback copy is stdout.
	rigOpText="$( cat "$rigTmp/op-default-$rigOpLabel.out" "$rigTmp/op-default-$rigOpLabel.err" )"
}

## ============================== the three workspaces ==============================
## One case per kind: the same four messages in every workspace, each shown against that kind's own channel.
for rigKind in none track full ; do
	echo "-- $rigKind: the session's own channel, an addressed message, and the record's route --"
	rigMakeWorkspace "$rigKind"
	rigMint "$rigWs" "$rigScn"
	rigKindSession="$rigSession"
	rigKindToken="$rigToken"
	rigKindChat="$( rigChatFile "$rigWs" "$rigKindSession" )"
	rigAssert "$rigKind: the mint records the channel kind" "$( rigKindOf "$rigWs" "$rigKindSession" )" "$rigKind"

	## The session's own channel: printback for `none`, the recorded tooling thread for `track`, the session thread for `full`.
	case "$rigKind" in
		none)
			rigOwnChannel="printback:$rigKindSession"
			rigAssert "$rigKind: no session thread and no tooling thread were created" \
				"$( rigThreadOf "$rigWs" "$rigKindSession" session.thread )/$( rigThreadOf "$rigWs" "$rigKindSession" event-track.thread )" "none/none"
		;;
		track)
			rigSpawn "$rigWs" "$rigScn" "$rigKindSession"
			rigAssert "$rigKind: the spawn succeeds and opens the session's tooling thread" \
				"$rigSpawnRc:$( rigThreadOf "$rigWs" "$rigKindSession" event-track.thread | sed 's/:.*//' )" "0:CRIGTRACK"
			rigOwnChannel="$( rigThreadOf "$rigWs" "$rigKindSession" event-track.thread )"
			rigAssert "$rigKind: no session thread was created" "$( rigThreadOf "$rigWs" "$rigKindSession" session.thread )" "none"
		;;
		full)
			rigSpawn "$rigWs" "$rigScn" "$rigKindSession"
			rigAssert "$rigKind: the spawn succeeds and opens the session's team-channel thread" \
				"$rigSpawnRc:$( rigThreadOf "$rigWs" "$rigKindSession" session.thread | sed 's/:.*//' )" "0:CRIG00001"
			rigOwnChannel="$( rigThreadOf "$rigWs" "$rigKindSession" session.thread )"
		;;
	esac
	[ "$rigOwnChannel" != "none" ] && [ -n "$rigOwnChannel" ] || rigRefuse "the $rigKind session's own channel is not there, so nothing below would be measured"

	## ---- a message that names no address goes on the session's own channel and is recorded ----
	rigSendMessage "$rigWs" "$rigScn" "$rigKindSession" "$rigKindToken" \
		"{\"message\":\"RIG-UNADDRESSED-$rigKind\"}" "unaddressed-$rigKind"
	rigAssert "$rigKind: an unaddressed message is sent, never refused" "$rigSendErr" "no"
	rigAssert "$rigKind: it goes to the session's own channel" \
		"$( rigFirstLine "$rigSendText" )" "Sent to $rigOwnChannel as $rigRootMember. What the operation reported follows:"
	rigBareBlock="$( rigBlockOf "$rigKindChat" "RIG-UNADDRESSED-$rigKind" )"
	rigAssert "$rigKind: it is recorded in the session's one chat file, and in no other" \
		"$( rigChatFilesWith "$rigWs" "RIG-UNADDRESSED-$rigKind" )" "1"
	rigBareTs="$( rigIndexField "$rigKindChat" "$rigBareBlock" 2 )"
	rigAssert "$rigKind: the record is a real block with the message's body" \
		"$( [ -n "$rigBareBlock" ] && printf 'block' || printf 'no-block' ):$( rigTextCount "$( rigBody "$rigKindChat" "$rigBareBlock" )" -F -- "RIG-UNADDRESSED-$rigKind" )" "block:1"
	rigAssert "$rigKind: the record's conversation is that channel, and its origin says how it got there" \
		"$( rigIndexField "$rigKindChat" "$rigBareBlock" 3 ):$( rigIndexField "$rigKindChat" "$rigBareBlock" 4 )" \
		"$rigOwnChannel:$( [ "$rigKind" = "none" ] && printf printback || printf own )"
	if [ "$rigKind" = "none" ] ; then
		rigAssert "$rigKind: the printback block has no ts, and its own output names the channel and block" \
			"$( rigDash "$rigBareTs" ):$( rigTextCount "$rigSendText" -F -- "# printback: $rigOwnChannel -- block $rigBareBlock of the session chat file" )" "dash:1"
	else
		rigAssert "$rigKind: the Slack block carries the ts of its post" "$( rigDash "$rigBareTs" )" "value"
		rigAssert "$rigKind: the result names the channel and the thread it went to" \
			"$( rigTextCount "$rigSendText" -x -F -- "SENT_MESSAGE_CHANNEL=${rigOwnChannel%%:*}" ):$( rigTextCount "$rigSendText" -x -F -- "SENT_MESSAGE_THREAD_TS=${rigOwnChannel#*:}" )" "1:1"
		rigAssert "$rigKind: the send log's own line names the target and the channel it went to" \
			"$( rigTextCount "$( rigLogLine "$rigWs" "$rigOwnChannel" "${rigOwnChannel%%:*}" "$rigRootMember" )" -F -- "$rigOwnChannel" )" "1"
	fi

	## ---- at the operation's own layer: a direct send with no target takes the same rule ----
	rigOpDefaultSend "$rigWs" "$rigScn" "$rigKindSession" "RIG-OPDEFAULT-$rigKind" "$rigKind"
	rigAssert "$rigKind: the send operation with no target is sent, never refused" "$rigOpRc" "0"
	rigOpBlock="$( rigBlockOf "$rigKindChat" "RIG-OPDEFAULT-$rigKind" )"
	rigAssert "$rigKind: its record is on the session's own channel, with the body and the origin" \
		"$( rigIndexField "$rigKindChat" "$rigOpBlock" 3 ):$( rigIndexField "$rigKindChat" "$rigOpBlock" 4 ):$( rigTextCount "$( rigBody "$rigKindChat" "$rigOpBlock" )" -F -- "RIG-OPDEFAULT-$rigKind" )" \
		"$rigOwnChannel:$( [ "$rigKind" = "none" ] && printf printback || printf own ):1"
	rigAssert "$rigKind: the operation's own output names the channel it went to" \
		"$( if [ "$rigKind" = "none" ] ; then
			rigTextCount "$rigOpText" -F -- "# printback: $rigOwnChannel"
		else
			printf '%s:%s' "$( rigTextCount "$rigOpText" -x -F -- "SENT_MESSAGE_CHANNEL=${rigOwnChannel%%:*}" )" "$( rigTextCount "$rigOpText" -x -F -- "SENT_MESSAGE_THREAD_TS=${rigOwnChannel#*:}" )"
		fi )" "$( [ "$rigKind" = "none" ] && printf 1 || printf 1:1 )"

	## ---- an addressed message goes where it names, whatever the kind -- here a team conversation ----
	rigSendMessage "$rigWs" "$rigScn" "$rigKindSession" "$rigKindToken" \
		"{\"to\":\"human-owner\",\"address_to\":\"$rigHelperMember\",\"message\":\"RIG-ADDRESSED-$rigKind\"}" "addressed-$rigKind"
	rigAssert "$rigKind: the addressed message is sent, never gated by the kind" "$rigSendErr" "no"
	rigAssert "$rigKind: the result names its address" \
		"$( rigFirstLine "$rigSendText" )" "Sent to human-owner as $rigRootMember. What the operation reported follows:"
	rigAssert "$rigKind: the address receives it, once" \
		"$( rigPostCount "$rigScn" "RIG-ADDRESSED-$rigKind" )" "1"
	rigAssert "$rigKind: it is a top-level post in that conversation, and no thread" \
		"$( rigPostField "$rigScn" "RIG-ADDRESSED-$rigKind" channel ):$( rigTextCount "$( cat "$( rigPostBody "$rigScn" "RIG-ADDRESSED-$rigKind" )" 2> /dev/null )" -F -- '"thread_ts"' )" "URIGOWNER:0"
	rigAddressedBlock="$( rigBlockOf "$rigKindChat" "RIG-ADDRESSED-$rigKind" )"
	rigAddressedTs="$( rigIndexField "$rigKindChat" "$rigAddressedBlock" 2 )"
	rigAssert "$rigKind: it is recorded in the session's one chat file, and in no other" \
		"$( rigChatFilesWith "$rigWs" "RIG-ADDRESSED-$rigKind" )" "1"
	rigAssert "$rigKind: the record names the address, and never the session's own channel" \
		"$( rigIndexField "$rigKindChat" "$rigAddressedBlock" 3 ):$( rigIndexField "$rigKindChat" "$rigAddressedBlock" 4 )" \
		"URIGOWNER:$rigAddressedTs:own"
	rigAssert "$rigKind: the send log names the same target and channel, and the send appended its one line" \
		"$( rigLogRows "$rigWs" human-owner URIGOWNER "$rigRootMember" )" "1"

	## ---- printback is an address, not only the fallback of an unaddressed message ----
	rigSendMessage "$rigWs" "$rigScn" "$rigKindSession" "$rigKindToken" \
		"{\"to\":\"printback:$rigKindSession\",\"address_to\":\"$rigHelperMember\",\"message\":\"RIG-PRINTBACK-$rigKind\"}" "printback-$rigKind"
	rigAssert "$rigKind: an explicit printback address is honoured, whatever the kind" "$rigSendErr" "no"
	rigAssert "$rigKind: the result names the printback channel" \
		"$( rigFirstLine "$rigSendText" )" "Sent to printback:$rigKindSession as $rigRootMember. What the operation reported follows:"
	rigAssert "$rigKind: the printback address makes no Slack call of its own" \
		"$( rigPostCount "$rigScn" "RIG-PRINTBACK-$rigKind" ):$( rigLogRows "$rigWs" "printback:$rigKindSession" "printback:$rigKindSession" )" "0:0"
	rigPrintbackBlock="$( rigBlockOf "$rigKindChat" "RIG-PRINTBACK-$rigKind" )"
	rigAssert "$rigKind: the record is a printback block of that channel, with its origin and no ts" \
		"$( rigIndexField "$rigKindChat" "$rigPrintbackBlock" 2 ):$( rigIndexField "$rigKindChat" "$rigPrintbackBlock" 3 ):$( rigIndexField "$rigKindChat" "$rigPrintbackBlock" 4 )" \
		"-:printback:$rigKindSession:printback"
	rigAssert "$rigKind: the printed copy names the channel and the block the record holds" \
		"$( rigTextCount "$rigSendText" -F -- "# printback: printback:$rigKindSession -- block $rigPrintbackBlock of the session chat file" )" "1"
	rigAssert "$rigKind: that record is the session's, and in no other chat file" \
		"$( rigChatFilesWith "$rigWs" "RIG-PRINTBACK-$rigKind" )" "1"

	## ---- the floor of this kind: one chat file a session, the joined line where there is a thread ----
	rigJoinedBlock="$( rigBlockOf "$rigKindChat" "$rigHelperMember joined" )"
	rigAssert "$rigKind: the joined line is in the session's own chat file where the session has a thread, and in no other chat file" \
		"$( [ -n "$rigJoinedBlock" ] && printf 'block' || printf 'no-block' ):$( rigChatFilesWith "$rigWs" "$rigHelperMember joined" )" \
		"$( [ "$rigKind" = "full" ] && printf 'block:1' || printf 'no-block:0' )"
	rigAssert "$rigKind: the session's own chat file holds the four records this check sent, and the joined line" \
		"$( rigHeaders "$rigKindChat" )" "$( [ "$rigKind" = "full" ] && printf 5 || printf 4 )"
	if [ "$rigKind" != "full" ] ; then
		rigAssert "$rigKind: the workspace holds exactly one chat file, the session's own" \
			"$( rigChats "$rigWs" )" "$rigKindChat"
	fi
	if [ "$rigKind" = "none" ] ; then
		rigAssert "none: the printback messages made no Slack call -- the addressed one is the only call" \
			"$( rigCalls "$rigScn" ):$( rigTextCount "$( cat "$rigScn/calls" 2> /dev/null )" -F -- 'URIGOWNER' )" "1:1"
	fi
	rigAssert "$rigKind: no result carried the settings file or a session-folder path" \
		"$( cat "$rigTmp"/wire-send-*-"$rigKind" 2> /dev/null | grep -c -e 'magic-team.agent.env' -e '/sessions/' )" "0"
done

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION ADDRESS FIRST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_ADDRESS_FIRST: OK (%d assertions, offline)\n' "$rigPassCount"
