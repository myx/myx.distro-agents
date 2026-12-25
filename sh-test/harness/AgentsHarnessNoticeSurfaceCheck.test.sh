#!/usr/bin/env bash
## Behavioural check on background notices, run rather than read, on a `none` session with `track` and `full` as guards. S1: a real spawn proxy run records a helper's start notice and its no-handback end notice as `notice` blocks of the session's one chat file, on the printback channel, and posts nothing. S2: the next foreground call of a real `--intern-mcp-server --run` carries one line per notice as a content part of its own, the tool's output unchanged. S3: a surfaced notice is marked in the chat index for the root member and never surfaced twice. `track` and `full` gain no notice block.
## Every run is a copy of the package in the rig's origin beside the real myx.distro-system and myx.distro-.local; every workspace, its session mint and its helper's spawn run are real, and the console is a fake that starts no model. Offline: a Slack-shaped fake curl is first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"

rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigField="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk"
rigSlackStub="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/session-address-first.curl.stub.sh"
rigRootMember="magic-coordinator"
rigHelperMember="rig-helper"

## A run that exercised nothing never prints a pass: an empty extraction is a fault here, not a clean result.
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" "$rigField" "$rigSlackStub" "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done

. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessNoticeSurfaceCheck )" || exit 1
trap 'exec 7>&- ; rigControlThreadsEnd "$rigTmp" ; for rigClean in 1 2 3 4 5 ; do sleep 0.5 ; chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp" 2> /dev/null ; [ -e "$rigTmp" ] || break ; done' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1

## THE RIG ORIGIN: a COPY of the tree under test, and read-only links to the real siblings.
rigOrigin="$rigTmp/origin"
rigBin="$rigTmp/bin"
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
mkdir -p "$rigOrigin/myx" "$rigBin" "$rigHome" "$rigSkills" || rigRefuse "cannot make the rig's own tree"
rigCopyTree "$rigPackage" "$rigOrigin/myx/myx.distro-agents" || rigRefuse "cannot copy the tree under test into the rig origin"
for rigSibling in myx.distro-system myx.distro-.local ; do
	[ -d "$MDLT_ORIGIN/myx/$rigSibling" ] || rigRefuse "this check runs the real $rigSibling read-only beside the package, and none is at $MDLT_ORIGIN/myx/$rigSibling"
	rigCopyTree "$MDLT_ORIGIN/myx/$rigSibling" "$rigOrigin/myx/$rigSibling" || rigRefuse "cannot copy the real $rigSibling beside the rig's package"
done
rigRigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
for rigMember in "$rigRootMember" "$rigHelperMember" ; do
	mkdir -p "$rigSkills/$rigMember"
	printf -- '---\nname: %s\n---\nrig member\n' "$rigMember" > "$rigSkills/$rigMember/$rigMember.basic.md"
done
cp "$rigSlackStub" "$rigBin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigBin/curl"
[ "$( PATH="$rigBin:$PATH" command -v curl )" = "$rigBin/curl" ] || rigRefuse "the fake curl is not first on its PATH"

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
rigValue(){ ## wire line file, json path -- decoded scalar, empty when absent
	LC_ALL=C awk -v jsonPath="$2" -v optionalFlag=1 -f "$rigField" < "$1" 2> /dev/null || :
}
rigText(){ ## answer line file -- the first text part of the result
	rigValue "$1" result.content.0.text
}
rigPartCount(){ ## answer line file -- how many text parts the result content has, 0 when none
	local rigParts="$( rigValue "$1" result.content.__count )"
	case "$rigParts" in ''|*[!0-9]*) rigParts=0 ;; esac
	printf '%s' "$rigParts"
}
rigPartText(){ ## answer line file, index -- that content part's text
	rigValue "$1" "result.content.$2.text"
}
rigPartHas(){ ## answer line file, fixed text -- how many text parts hold it
	local rigHasAt=0 rigHasCount=0 rigHasParts="$( rigPartCount "$1" )" rigHasText
	while [ "$rigHasAt" -lt "$rigHasParts" ] ; do
		rigHasText="$( rigPartText "$1" "$rigHasAt" )"
		case "$rigHasText" in *"$2"*) rigHasCount=$(( rigHasCount + 1 )) ;; esac
		rigHasAt=$(( rigHasAt + 1 ))
	done
	printf '%s' "$rigHasCount"
}
rigPartLineCount(){ ## answer line file, fixed text -- the non-empty lines of the one part that holds it
	local rigPartAt=0 rigPartParts="$( rigPartCount "$1" )" rigPartFound=""
	while [ "$rigPartAt" -lt "$rigPartParts" ] ; do
		rigPartFound="$( rigPartText "$1" "$rigPartAt" )"
		case "$rigPartFound" in
			*"$2"*) printf '%s\n' "$rigPartFound" | awk 'NF { lineCount++ ; } END { print lineCount + 0 ; }' ; return 0 ;;
		esac
		rigPartAt=$(( rigPartAt + 1 ))
	done
	printf 'no-part'
}
rigPartTextOf(){ ## answer line file, fixed text -- the text of the one part that holds it, `no-part` for none
	local rigPartAt=0 rigPartParts="$( rigPartCount "$1" )" rigPartFound=""
	while [ "$rigPartAt" -lt "$rigPartParts" ] ; do
		rigPartFound="$( rigPartText "$1" "$rigPartAt" )"
		case "$rigPartFound" in
			*"$2"*) printf '%s' "$rigPartFound" ; return 0 ;;
		esac
		rigPartAt=$(( rigPartAt + 1 ))
	done
	printf 'no-part'
}
rigReply(){ ## wire file, request id -- path of the line carrying that answer, empty when none
	local rigReplyFile="$1.id$2"
	: > "$rigReplyFile"
	LC_ALL=C grep "\"id\":$2," "$1" > "$rigReplyFile" 2> /dev/null || :
	printf '%s' "$rigReplyFile"
}
rigStarted(){ ## wire file, label -- refuse when the server never answered initialize
	local rigStartedAnswer="$( rigReply "$1" 1 )"
	[ -s "$rigStartedAnswer" ] || {
		echo "-- $2: the server answered no initialize, so its stderr follows --" >&2
		sed 's/^/    /' "$1.err" >&2
		rigRefuse "$2: the server never started"
	}
}
rigSend(){ ## json line, id -- write it to the server, wait until that request is answered
	printf '%s\n' "$1"
	rigWaitAt=0
	while ! LC_ALL=C grep -q "\"id\":$2," "$rigServerWire" 2> /dev/null && [ "$rigWaitAt" -lt 6000 ] ; do
		sleep 0.1
		rigWaitAt=$(( rigWaitAt + 1 ))
	done
}
## One real server process, its stdin read to the end and its wire kept: it carries no run of its own, and a served call adopts the minted session.
rigServer(){ ## wire file, workspace, scenario
	mkdir -p "$2/.local/temp" "$2/.local/.agents" || rigRefuse "cannot make the workspace $2"
	env -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_AGENT \
		-u MDAT_DATA_ROOT -u MDAT_MCP_SERVED_MARKER -u SUDO_USER -u SLACK_USER_TOKEN -u MDAT_SESSION_THREAD \
		MMDAPP="$2" MDLT_ORIGIN="$rigOrigin" HOME="$rigHome" \
		MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$3" PATH="$rigBin:$PATH" \
		bash "$rigRigTool" --intern-mcp-server --run > "$1" 2> "$1.err" || :
}
rigInit(){ printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' ; }

## ---- the session's own records, as the check reads them ----
rigKindOf(){ ## workspace, session -- the recorded kind
	local rigKindFile="$1/.local/agents/sessions/$2/root-session.kind" rigKindValue=""
	[ ! -f "$rigKindFile" ] || IFS= read -r rigKindValue < "$rigKindFile" || :
	printf '%s' "$rigKindValue"
}
rigThreadOf(){ ## workspace, session, record name -- the recorded thread, `none` when absent
	local rigThreadFile="$1/.local/agents/sessions/$2/$3" rigThreadValue=""
	[ ! -f "$rigThreadFile" ] || IFS= read -r rigThreadValue < "$rigThreadFile" || :
	printf '%s' "${rigThreadValue:-none}"
}
rigIndexField(){ ## chat file, block, field 1..6 -- that field of the block's index line
	[ -f "$1.index" ] || { printf 'no-index' ; return 0 ; }
	awk -F'\t' -v wantBlock="$2" -v fieldNum="$3" '$1 == wantBlock { print $fieldNum ; foundBlock = 1 ; exit ; } END { if ( ! foundBlock ) { print "no-such-block" ; } ; }' "$1.index"
}
## Who a block has reached: a mark is an appended line beside the index, so the index is read resolved, never raw.
rigMarkedTo(){ ## workspace, session, block -- the sixth field of that block's resolved index line
	MMDAPP="$1" bash -c '. "$1" || exit 1 ; AgentsToolsSessionChatResolvedStream "$2"' rig "$rigPackage/sh-lib/session/AgentsTools.SessionChat.decl.include" "$2" 2> /dev/null \
		| awk -F'\t' -v wantBlock="$3" '$1 == wantBlock { markedTo = $6 ; foundBlock = 1 ; } END { print ( foundBlock ) ? markedTo : "no-such-block" ; }'
}
rigNoticeCount(){ ## workspace, session -- index blocks recorded as notices on the printback channel
	local rigNoticeIndex="$1/.local/agents/sessions/$2/session.chat.index"
	[ -f "$rigNoticeIndex" ] || { printf 0 ; return 0 ; }
	awk -F'\t' -v chatWhere="printback:$2" '$3 == chatWhere && $4 == "notice" { noticeCount++ ; } END { print noticeCount + 0 ; }' "$rigNoticeIndex"
}
rigPrintbackCount(){ ## chat file -- index lines whose conversation is a printback channel
	[ -f "$1.index" ] || { printf 0 ; return 0 ; }
	awk -F'\t' '$3 ~ /^printback:/ { lineCount++ ; } END { print lineCount + 0 ; }' "$1.index"
}
rigNoticeBody(){ ## workspace, session, notice number (1-based among the notice blocks) -- its body, one line
	local rigBodyIndex="$1/.local/agents/sessions/$2/session.chat.index" rigBodyChat="$1/.local/agents/sessions/$2/session.chat"
	[ -f "$rigBodyIndex" ] && [ -f "$rigBodyChat" ] || { printf 'no-file' ; return 0 ; }
	awk -F'\t' -v chatWhere="printback:$2" -v wantNum="$3" '
		FILENAME == ARGV[1] { if ( $3 == chatWhere && $4 == "notice" ) { noticeSeen++ ; if ( noticeSeen == wantNum ) { headLine = $5 ; foundNotice = 1 ; } ; } next ; }
		foundNotice && FNR >= headLine { if ( FNR == headLine ) { bodyText = "" ; next ; } if ( $0 ~ /^[ \t]*$/ ) { if ( bodyText != "" ) { exit ; } next ; } bodyText = ( bodyText == "" ) ? $0 : bodyText " " $0 ; }
		END { print ( bodyText == "" ) ? "no-body" : bodyText ; }
	' "$rigBodyIndex" "$rigBodyChat"
}
rigWaitNotices(){ ## workspace, session, count, tries -- yes when the chat index has that many notice blocks
	local rigWaitTries="${4:-80}" rigWaitAt=0
	while [ "$rigWaitAt" -lt "$rigWaitTries" ] ; do
		[ "$( rigNoticeCount "$1" "$2" )" -ge "$3" ] && { printf yes ; return 0 ; }
		sleep 0.5
		rigWaitAt=$(( rigWaitAt + 1 ))
	done
	printf no
}

## ---- the fake Slack, as the offline copy of every Slack call ----
rigPostCount(){ ## scenario, fixed text -- how many posted payloads hold the text
	local rigPostFile="" rigPostSeen=0
	for rigPostFile in "$1"/post.* ; do
		[ -f "$rigPostFile" ] || continue
		grep -q -F -- "$2" "$rigPostFile" && rigPostSeen=$(( rigPostSeen + 1 ))
	done
	printf '%s' "$rigPostSeen"
}

## ---- the rig's own workspaces, mint and spawn ----
rigWorkspace(){ ## kind -- makes the workspace, its settings and its fake console; keeps rigWs and rigScn
	local rigMakeKind="$1"
	rigWs="$rigTmp/ws-$rigMakeKind"
	rigScn="$rigTmp/scn-$rigMakeKind"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigScn" || rigRefuse "cannot make the $rigMakeKind workspace"
	{
		printf 'ROOT_HARNESS_VERBOSITY=%s\n' "$rigMakeKind"
		printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n'
		## Every workspace keeps the team's tracking channel: the spawn's handback check, which records the end notice, runs only where a tracking thread exists.
		printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n'
	} > "$rigWs/.local/.agents/magic-team.agent.env"
	## The console the spawn proxy launches records the dispatch and starts no model; it names --cli-configured and MDAT_SPAWN_LAUNCH_MARKER, which the proxy greps for before it launches anything.
	printf '%s\n' '#!/usr/bin/env bash' '## --cli-configured stand-in: records the dispatch and marks the launch.' \
		'cat > "$RIG_SCENARIO/dispatch"' 'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
	chmod +x "$rigWs/DistroAgentsConsole.sh"
}
## The server that mints a session is that session's own process: it stays open while the session's runs do, as a native client's does, and its stdin is this check's descriptor 7.
rigRootPid=""
rigRootClose(){ ## -- the open root server is let end, and waited for
	[ -n "$rigRootPid" ] || return 0
	exec 7>&-
	wait "$rigRootPid" 2> /dev/null || :
	rigRootPid=""
}
rigMint(){ ## workspace, scenario -- mints one session, on a root server left open; keeps rigSession, rigToken and rigChat
	local rigMintText="" rigFeed="$rigTmp/root-feed-${1##*/}"
	rigRootClose
	rigServerWire="$rigTmp/wire-mint-${1##*/}"
	: > "$rigServerWire"
	mkfifo "$rigFeed" || rigRefuse "cannot make the feed of the root server of ${1##*/}"
	rigServer "$rigServerWire" "$1" "$2" < "$rigFeed" &
	rigRootPid=$!
	exec 7> "$rigFeed"
	{
		rigSend "$( rigInit )" 1
		rigSend '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"RootSession","arguments":{"operation":"mint"}}}' 2
	} >&7
	rigStarted "$rigServerWire" "the mint server of ${1##*/}"
	rigMintText="$( rigText "$( rigReply "$rigServerWire" 2 )" )"
	rigSession="$( printf '%s\n' "$rigMintText" | sed -n 's/^SESSION: //p' | sed -n 1p )"
	rigToken="$( printf '%s\n' "$rigMintText" | sed -n 's/^TOKEN: //p' | sed -n 1p )"
	[ -n "$rigSession" ] && [ -n "$rigToken" ] || rigRefuse "the RootSession mint printed no session id and token: $rigMintText"
	rigChat="$1/.local/agents/sessions/$rigSession/session.chat"
}
rigSpawn(){ ## workspace, scenario, session, `wait` or `detach` -- a real spawn proxy run, fake console, no model
	local rigSpawnWs="$1" rigSpawnScn="$2" rigSpawnSession="$3" rigSpawnOut="$rigTmp/spawn-${1##*/}.out" rigSpawnWait="" rigSpawnAt=0
	[ "$4" != "wait" ] || rigSpawnWait="--wait"
	( cd "$rigSpawnWs" && env -i PATH="$rigBin:/usr/bin:/bin" HOME="$rigHome" MMDAPP="$rigSpawnWs" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$rigSpawnScn" RIG_CHAT="$rigSpawnScn/chat" \
		MDAT_SPAWN_SESSION_ID="$rigSpawnSession" MDAT_SPAWN_AGENT="$rigRootMember" \
		bash "$rigRigTool" --intern-op-agent-spawn-proxy "$rigHelperMember" --from-stdin --dispatch-doc:none \
			--context Agent --calling-member "$rigRootMember" $rigSpawnWait ) 7>&- > "$rigSpawnOut" 2> "$rigSpawnOut.err" <<< "RIG-TASK bring $rigHelperMember into the $rigSpawnSession session"
	rigSpawnRc=$?
	## A detached spawn returns before its background run has started the console: the dispatch is the evidence that it ran, so it is waited for, bounded.
	while [ ! -f "$rigSpawnScn/dispatch" ] && [ "$rigSpawnAt" -lt 200 ] ; do
		sleep 0.1
		rigSpawnAt=$(( rigSpawnAt + 1 ))
	done
	[ -f "$rigSpawnScn/dispatch" ] || rigRefuse "the fake console never received a dispatch in ${rigSpawnWs##*/}, so the spawn was not exercised: $( LC_ALL=C grep 'ERROR' "$rigSpawnOut" "$rigSpawnOut.err" 2> /dev/null | sed -n 1,2p | LC_ALL=C tr '\n' ' ' )"
	rigSpawnSessionOut="$( sed -n 's/^SESSION_ID=//p' "$rigSpawnOut" | sed -n 1p )"
	## A post into the tracking channel is queued and drained apart by a job of its own, which outlives the spawn call.
	local rigSettleAt=0
	while compgen -G "$rigSpawnWs/.local/agents/event-track-send/*/[0-9]*" > /dev/null && [ "$rigSettleAt" -lt 600 ] ; do
		sleep 0.2
		rigSettleAt=$(( rigSettleAt + 1 ))
	done
}
rigServed(){ ## workspace, scenario, session, token, label, then the calls as id:marker pairs -- one server, in order
	local rigServedWs="$1" rigServedScn="$2" rigServedSession="$3" rigServedToken="$4" rigServedLabel="$5"
	shift 5
	rigServerWire="$rigTmp/wire-served-$rigServedLabel"
	: > "$rigServerWire"
	{
		rigSend "$( rigInit )" 1
		rigSend "$( printf '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"RootSession","arguments":{"operation":"adopt","session":"%s","token":"%s"}}}' "$rigServedSession" "$rigServedToken" )" 2
		while [ $# -ge 2 ] ; do
			rigSend "$( printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"execute","arguments":{"command":"echo %s"}}}' "$1" "$2" )" "$1"
			shift 2
		done
	} | rigServer "$rigServerWire" "$rigServedWs" "$rigServedScn"
	rigStarted "$rigServerWire" "the root's $rigServedLabel server"
}

## ============================== S1-S3: none ==============================
echo "-- S1: a spawn proxy notice is recorded in the chat file of a none session --"
rigWorkspace none
rigMint "$rigWs" "$rigScn"
rigAssert "the minted session records the kind none" "$( rigKindOf "$rigWs" "$rigSession" )" "none"
rigSpawn "$rigWs" "$rigScn" "$rigSession" detach
rigAssert "the spawn starts the helper detached" "$rigSpawnRc:$rigSpawnSessionOut" "0:$rigSession"
## The start notice is recorded by the spawn call itself and the end notice by the detached close, so the check waits for it, bounded.
rigAssert "the start and end notices are both recorded, within the bound" \
	"$( rigWaitNotices "$rigWs" "$rigSession" 2 80 )" "yes"
rigAssert "the chat file records exactly two notice blocks, on the session's printback channel" \
	"$( rigNoticeCount "$rigWs" "$rigSession" ):$( rigIndexField "$rigChat" 1 3 ):$( rigIndexField "$rigChat" 1 4 ):$( rigIndexField "$rigChat" 2 4 )" \
	"2:printback:$rigSession:notice:notice"
rigAssert "the first notice is the helper's start, one line" \
	"$( rigNoticeBody "$rigWs" "$rigSession" 1 )" "$rigHelperMember joined"
rigAssert "the second is its end with no handback, one line" \
	"$( printf '%s' "$( rigNoticeBody "$rigWs" "$rigSession" 2 )" | grep -c -F -- 'posted no handback' )" "1"
rigAssert "no session thread was created (none's external side is the printback channel)" \
	"$( rigThreadOf "$rigWs" "$rigSession" session.thread )" "none"
rigAssert "no Slack post carries either notice line: the record is the chat file's" \
	"$( rigPostCount "$rigScn" "$rigHelperMember joined" ):$( rigPostCount "$rigScn" 'posted no handback' )" "0:0"
rigAssert "the notices are marked delivered to nobody yet" \
	"$( rigMarkedTo "$rigWs" "$rigSession" 1 ):$( rigMarkedTo "$rigWs" "$rigSession" 2 )" "-:-"

echo "-- S2/S3: the next foreground call surfaces one line per notice, once --"
## The root's process is replaced: the next server adopts the session.
rigRootClose
rigServed "$rigWs" "$rigScn" "$rigSession" "$rigToken" none 3 CALL-ONE 4 CALL-TWO
rigFirstAnswer="$( rigReply "$rigServerWire" 3 )"
rigSecondAnswer="$( rigReply "$rigServerWire" 4 )"
rigAssert "S2: the first call's own result is exactly what the tool printed" "$( rigText "$rigFirstAnswer" )" "CALL-ONE"
rigAssert "S2: the notices are a content part of their own, one line each" \
	"$( rigPartHas "$rigFirstAnswer" "$rigHelperMember joined" ):$( rigPartLineCount "$rigFirstAnswer" "$rigHelperMember joined" )" "1:2"
rigAssert "S2: that part holds the end notice's line too" \
	"$( printf '%s' "$( rigPartTextOf "$rigFirstAnswer" "$rigHelperMember joined" )" | grep -c -F -- 'posted no handback' )" "1"
rigAssert "S2: the notices are not inside the tool's own output" \
	"$( printf '%s' "$( rigText "$rigFirstAnswer" )" | grep -c -F -- 'joined' )" "0"
rigAssert "S3: the first call carries each notice line exactly once" \
	"$( printf '%s\n' "$( rigPartTextOf "$rigFirstAnswer" "$rigHelperMember joined" )" | grep -c -x -F -- "$rigHelperMember joined" )" "1"
rigAssert "S3: the second call carries no notice line at all" \
	"$( rigPartHas "$rigSecondAnswer" "$rigHelperMember joined" ):$( rigPartHas "$rigSecondAnswer" 'posted no handback' )" "0:0"
rigAssert "S3: the chat index marks each notice as surfaced to the root member" \
	"$( rigMarkedTo "$rigWs" "$rigSession" 1 ):$( rigMarkedTo "$rigWs" "$rigSession" 2 )" "$rigRootMember:$rigRootMember"

## ============================== track and full: unchanged ==============================
echo "-- track: the tooling thread, and no notice block --"
rigWorkspace track
rigMint "$rigWs" "$rigScn"
rigSpawn "$rigWs" "$rigScn" "$rigSession" wait
rigAssert "track: the spawn succeeds and opens the session's tooling thread" \
	"$rigSpawnRc:$( rigThreadOf "$rigWs" "$rigSession" event-track.thread | sed 's/:.*//' )" "0:CRIGTRACK"
rigAssert "track: no notice block and no printback conversation are recorded" \
	"$( rigNoticeCount "$rigWs" "$rigSession" ):$( rigPrintbackCount "$rigChat" )" "0:0"
rigServed "$rigWs" "$rigScn" "$rigSession" "$rigToken" track 3 CALL-TRACK
rigAssert "track: the served call carries no notice part" "$( rigPartHas "$( rigReply "$rigServerWire" 3 )" "$rigHelperMember joined" )" "0"

echo "-- full: the session thread, and no notice block --"
rigWorkspace full
rigMint "$rigWs" "$rigScn"
rigSpawn "$rigWs" "$rigScn" "$rigSession" wait
rigAssert "full: the spawn succeeds and opens the session's team-channel thread" \
	"$rigSpawnRc:$( rigThreadOf "$rigWs" "$rigSession" session.thread | sed 's/:.*//' )" "0:CRIG00001"
rigAssert "full: the join is still posted into the session thread" "$( rigPostCount "$rigScn" "$rigHelperMember joined" )" "1"
rigAssert "full: no notice block and no printback conversation are recorded" \
	"$( rigNoticeCount "$rigWs" "$rigSession" ):$( rigPrintbackCount "$rigChat" )" "0:0"
rigServed "$rigWs" "$rigScn" "$rigSession" "$rigToken" full 3 CALL-FULL
rigAssert "full: the served call carries no notice part" "$( rigPartHas "$( rigReply "$rigServerWire" 3 )" "$rigHelperMember joined" )" "0"

echo
rigTotal=$(( rigPassCount + rigFailCount ))
if [ "$rigFailCount" -eq 0 ] ; then
	printf 'HARNESS NOTICE SURFACE: OK (%d assertions, offline)\n' "$rigTotal"
	exit 0
fi
printf '⛔ HARNESS NOTICE SURFACE CHECK FAILED: %d of %d assertion(s)\n%d PASS, %d FAIL\n' \
	"$rigFailCount" "$rigTotal" "$rigPassCount" "$rigFailCount"
exit 1
