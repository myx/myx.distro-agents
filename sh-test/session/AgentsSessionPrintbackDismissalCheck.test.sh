#!/usr/bin/env bash
## Check of handback and dismissal over a root session's printback channel, with no Slack call and no thread. See MAGIC.md.
## S3.3: the seat and authority layer is exercised on printback; the root's Wait takes the member's seat and the dismissal path exercises authority.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"

rigSource="${MDLT_ORIGIN:=$MMDAPP/.local}"
rigPackage="$rigSource/myx/myx.distro-agents"
for rigHarness in "$rigPackage/sh-lib"/*/AgentsUniversalHarness.sh ; do break ; done
for rigField in "$rigPackage/sh-lib"/*/AgentsHarnessJsonField.awk ; do break ; done

## a run that exercised nothing never prints a pass
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" "$rigHarness" "$rigField" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done

. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionPrintbackDismissalCheck )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1

## the rig origin: a copy of the tree under test, beside copies of the real sibling packages
rigOrigin="$rigTmp/origin"
rigBin="$rigTmp/bin"
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
rigWs="$rigTmp/ws"
rigScn="$rigTmp/slack"
rigRootMember="magic-coordinator"
rigHelperMember="rig-helper"
mkdir -p "$rigOrigin/myx" "$rigBin" "$rigHome" "$rigSkills/$rigRootMember" "$rigSkills/$rigHelperMember" \
	"$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigScn" || rigRefuse "cannot make the rig's own tree"
rigCopyTree "$rigPackage" "$rigOrigin/myx/myx.distro-agents" || rigRefuse "cannot copy the tree under test into the rig origin"
for rigSibling in myx.distro-system myx.distro-.local ; do
	[ -d "$rigSource/myx/$rigSibling" ] || rigRefuse "this check runs the real $rigSibling read-only beside the package, and none is at $rigSource/myx/$rigSibling"
	rigCopyTree "$rigSource/myx/$rigSibling" "$rigOrigin/myx/$rigSibling" || rigRefuse "cannot copy the real $rigSibling beside the rig's package"
done
rigRigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
cp "$rigPackage/sh-test/check-fixtures/session-chat.curl.stub.sh" "$rigBin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigBin/curl"
printf -- '---\nname: %s\n---\nrig root member\n' "$rigRootMember" > "$rigSkills/$rigRootMember/$rigRootMember.basic.md"
printf -- '---\nname: %s\n---\nrig helper member\n' "$rigHelperMember" > "$rigSkills/$rigHelperMember/$rigHelperMember.basic.md"
## Slack settings stand on purpose: a Slack path taken would reach the fake curl, whose log is asserted absent
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
## the stand-in console keeps the dispatch and starts no model; the proxy greps it for the two names before launching
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: records the dispatch and marks the launch.' \
	'cat > "$RIG_SCENARIO/dispatch"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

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
rigCount(){ ## file, pattern -- matching lines, 0 when the file is absent
	local rigCountText=""
	rigCountText="$( LC_ALL=C grep -c "$2" "$1" 2> /dev/null )" || :
	printf '%s' "${rigCountText:-0}"
}
rigTextCount(){ ## text, then the grep options and the pattern -- matching lines, 0 when none
	local rigTextCountText="$1"
	shift
	rigTextCountText="$( printf '%s\n' "$rigTextCountText" | LC_ALL=C grep -c "$@" 2> /dev/null )" || :
	printf '%s' "${rigTextCountText:-0}"
}
rigExists(){ ## path -- `yes` when it is there, `no` otherwise
	[ -e "$1" ] && printf yes || printf no
}

## ---- wire readers ----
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
	: > "$rigReplyFile"
	LC_ALL=C grep "\"id\":$2," "$1" > "$rigReplyFile" 2> /dev/null || :
	printf '%s' "$rigReplyFile"
}
## one server process: a helper's session and spawn ids give it that identity, none gives the root's
rigServer(){ ## wire file, workspace, scenario, helper session/spawn words (empty: the root's server), conversation threads (optional)
	mkdir -p "$2/.local/temp" "$2/.local/.agents" || rigRefuse "cannot make the workspace $2"
	if [ -n "$4" ] ; then
		env -u MDAT_DATA_ROOT -u MDAT_MCP_SERVED_MARKER -u SUDO_USER -u SLACK_USER_TOKEN -u MDAT_SPAWN_AGENT \
			-u CLAUDE_CODE_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
			${6:+-u MDAT_CONVERSATION_THREADS} \
			MMDAPP="$2" MDLT_ORIGIN="$rigOrigin" HOME="$rigHome" \
			MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$3" RIG_CHAT="$3/chat" PATH="$rigBin:$PATH" \
			MDAT_SPAWN_AGENT="$rigHelperMember" MDAT_SESSION_ID="$4" MDAT_SPAWN_SESSION_ID="$5" \
			${6:+MDAT_CONVERSATION_THREADS="$6"} \
			bash "$rigRigTool" --intern-mcp-server --run > "$1" 2> "$1.err" || :
		return 0
	fi
	env -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_AGENT \
		-u MDAT_DATA_ROOT -u MDAT_MCP_SERVED_MARKER -u SUDO_USER -u SLACK_USER_TOKEN \
		MMDAPP="$2" MDLT_ORIGIN="$rigOrigin" HOME="$rigHome" \
		MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$3" RIG_CHAT="$3/chat" PATH="$rigBin:$PATH" \
		bash "$rigRigTool" --intern-mcp-server --run > "$1" 2> "$1.err" || :
}
rigSend(){ ## json line, id -- write it to the server, wait until that request is answered
	local sendRounds=0
	printf '%s\n' "$1"
	while ! LC_ALL=C grep -q "\"id\":$2," "$rigServerWire" 2> /dev/null && [ "$sendRounds" -lt 4000 ] ; do
		sleep 0.1
		sendRounds=$(( sendRounds + 1 ))
	done
}
rigStarted(){ ## wire file, label -- refuse when the server never answered initialize
	local rigStartedAnswer=""
	rigStartedAnswer="$( rigReply "$1" 1 )"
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
rigWaitCall(){ ## id, timeout -- one served Wait, default mode, on this run's session
	printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"Wait","arguments":{"timeout":%s}}}' "$1" "$2"
}
## ---- the chat file and the session's own records, as the check reads them ----
rigSessionDir(){ printf '%s' "${2:-$rigWs}/.local/agents/sessions/$1" ; }
rigChatFile(){ printf '%s/session.chat' "$( rigSessionDir "$1" "${2:-}" )" ; }
rigHeaders(){ ## chat file -- how many header lines it holds, `no-file` when there is none
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { blockCount++ ; } END { print blockCount + 0 ; }' "$1"
}
rigHeader(){ ## chat file, N -- the Nth header line without its time
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk -v wantBlock="$2" '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { blockCount++ ; if ( blockCount == wantBlock ) { sub(/^[^ ]* /, "") ; print ; exit ; } ; }' "$1"
}
rigBody(){ ## chat file, N -- the body of the Nth block, blank lines trimmed at its end
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk -v wantNo="$2" -f "$rigPackage/sh-test/session/AgentsChatBlockBody.awk" "$1"
}
rigIndexKind(){ ## chat file, N -- its index line without the header line number: block, ts, conversation, origin, seen
	awk -F'\t' -v wantBlock="$2" '$1 == wantBlock { print $1, $2, $3, $4, $6 ; hasBlock = 1 ; exit ; } END { if ( ! hasBlock ) { print "no-such-block" ; } ; }' "$1.index" 2> /dev/null
}
rigChats(){ ## workspace -- every session chat file in it, one a line
	find "$1/.local/agents/sessions" -name 'session.chat' -type f 2> /dev/null | LC_ALL=C sort || :
}
rigThreadFile(){ ## session id -- `thread` when the session has a session.thread, `none` otherwise
	[ ! -f "$( rigSessionDir "$1" )/session.thread" ] && printf none || printf thread
}
rigSlackReached(){ ## `file` when the fake curl was reached at all, `none` when it never was
	[ -f "$1/calls" ] && printf file || printf none
}
## the resolver as an include sources it: "rc=<n> " and its lines joined by |; no helper session gives the root's env
rigResolve(){ ## helper session (empty: the root's), spawn id, target
	local rigResolveRc=0 rigResolveOut=""
	(
		set +u
		unset MDAT_SESSION_THREAD MDAT_SESSION_ID MDAT_SPAWN_SESSION_ID CLAUDE_CODE_SESSION_ID MDAT_SPAWN_AGENT
		export MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin"
		[ -z "$1" ] || export MDAT_SESSION_ID="$1" MDAT_SPAWN_SESSION_ID="$2" MDAT_SPAWN_AGENT="$rigHelperMember"
		[ -n "$1" ] || export MDAT_SPAWN_SESSION_ID="$rigRootSession"
		. "$rigOrigin/myx/myx.distro-agents/sh-lib/slack/AgentsTools.CommsSlack.decl.include" ; . "$rigOrigin/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsResolveTarget.decl.include"
		rigResolveOut="$( AgentsToolsCommsResolveTargetAddress "$3" )" || rigResolveRc=$?
		printf 'rc=%s %s' "$rigResolveRc" "$( printf '%s' "$rigResolveOut" | LC_ALL=C tr '\n' '|' )"
	)
}

## ---- 1. the root session: a real server mints it ----
echo "-- the root session: minted by RootSession through a real server process --"
rigRootWire="$rigTmp/wire-root-mint"
: > "$rigRootWire"
rigServerWire="$rigRootWire"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigRootCall 2 mint )" 2
} | rigServer "$rigRootWire" "$rigWs" "$rigScn" ""
rigStarted "$rigRootWire" "the mint server"
rigMintText="$( rigText "$( rigReply "$rigRootWire" 2 )" )"
rigRootSession="$( rigFieldOf "$rigMintText" SESSION )"
rigRootToken="$( rigFieldOf "$rigMintText" TOKEN )"
[ -n "$rigRootSession" ] && [ -n "$rigRootToken" ] || rigRefuse "the RootSession mint printed no session id and token, so nothing below would be measured: $rigMintText"
rigChat="$( rigChatFile "$rigRootSession" )"
rigAssert "the minted root session is the root-harness one, with the one chat record folder" "$( rigExists "$( rigSessionDir "$rigRootSession" )" ):$( rigExists "$( rigSessionDir "$rigRootSession" )/root-session.token" )" "yes:yes"

## ---- 2. the dispatch: one helper into the root's session ----
echo "-- S3: the dispatch into the root session, as the root's own session env makes it --"
rigSpawnRc=0
( cd "$rigWs" && env -i PATH="$rigBin:/usr/bin:/bin" HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
	MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$rigScn" RIG_CHAT="$rigScn/chat" \
	MDAT_SPAWN_SESSION_ID="$rigRootSession" MDAT_SPAWN_AGENT="$rigRootMember" \
	bash "$rigRigTool" --intern-op-agent-spawn-proxy "$rigHelperMember" --from-stdin --dispatch-doc:none \
		--context Agent --calling-member "$rigRootMember" --wait ) > "$rigTmp/spawn.out" 2> "$rigTmp/spawn.err" <<< "RIG-TASK dispatch this helper into the root session" || rigSpawnRc=$?
[ -f "$rigScn/dispatch" ] || rigRefuse "the fake console never received a dispatch, so nothing of S3 would be measured: $( LC_ALL=C grep 'ERROR' "$rigTmp/spawn.out" "$rigTmp/spawn.err" | sed -n 1,2p | LC_ALL=C tr '\n' ' ' )"
rigDispatch="$( cat "$rigScn/dispatch" )"
## by owner: the root's own record is in the same session, and the random ids decide which the glob reads first
rigSpawnId="$( for rigRecord in "$rigWs"/.local/agents/spawned/*/*.spawn.md ; do
	grep -qx -F "session-id: $rigRootSession" "$rigRecord" 2> /dev/null && grep -qx -F "owner: $rigHelperMember" "$rigRecord" && sed -n 's/^spawn-id: //p' "$rigRecord"
done | sed -n 1p )"
[ -n "$rigSpawnId" ] || rigRefuse "the spawn made no record in the root session, so the helper could not be served: $( head -3 "$rigTmp/spawn.err" | LC_ALL=C tr '\n' ' ' )"
rigAssert "the spawn succeeds and puts the helper in the root's session" "$rigSpawnRc:$( sed -n 's/^SESSION_ID=//p' "$rigTmp/spawn.out" | sed -n 1p )" "0:$rigRootSession"
rigAssert "the root's own run record and the helper's are the two runs of the root session" "$( for rigRecord in "$rigWs"/.local/agents/spawned/*/*.spawn.md ; do
	grep -qx -F "session-id: $rigRootSession" "$rigRecord" 2> /dev/null && printf '%s|%s\n' "${rigRecord##*/}" "$( sed -n 's/^owner: //p' "$rigRecord" | sed -n 1p )"
done | LC_ALL=C sort )" "$( printf '%s\n' "$rigRootSession.spawn.md|$rigRootMember" "$rigSpawnId.spawn.md|$rigHelperMember" | LC_ALL=C sort )"
rigAssert "the dispatch names the channel kind in use" "$( rigTextCount "$rigDispatch" -- 'channel kind: printback' )" 1
rigAssert "and the channel-id the kind is named by" "$( rigTextCount "$rigDispatch" -F -- "printback:$rigRootSession" )" 1
rigAssert "the dispatch hands over no session thread" "$( rigTextCount "$rigDispatch" -- '^session_thread_ts: none' )" 1
rigAssert "the spawn opened no session thread" "$( rigThreadFile "$rigRootSession" )" none
rigAssert "and made no Slack call: the fake curl is never reached at all" "$( rigSlackReached "$rigScn" )" none

## ---- 3. S1: the report over printback ----
echo "-- S1: the helper's report reaches the root over the printback channel --"
## A client's server lives as long as its session, and each rig server ends with its script: the root's run record is
## written again, by its own writer, with this live process, before a helper's matter is routed to the root.
rigRootLive(){
	(
		set +u
		export MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin"
		. "$rigOrigin/myx/myx.distro-agents/sh-lib/mcp/AgentsTools.RootSession.decl.include" && AgentsToolsRootSessionRecord "$rigRootSession" "$$" "$rigRootMember"
	) && grep -q "^run-process: $$ " "$rigWs"/.local/agents/spawned/*/"$rigRootSession.spawn.md" || rigRefuse "the root's run record could not be written as a live run"
}
rigRootLive
rigAssert "the helper's session-parent resolves to the session's printback channel" \
	"$( rigResolve "$rigRootSession" "$rigSpawnId" session-parent )" "rc=0 CHANNEL=printback:$rigRootSession|THREAD_TS=|PARENT_SESSION_ID=$rigRootSession"
rigAssert "the helper's session-current resolves to it too" \
	"$( rigResolve "$rigRootSession" "$rigSpawnId" session-current )" "rc=0 CHANNEL=printback:$rigRootSession|THREAD_TS="
rigAssert "and so does the root's own session-current" \
	"$( rigResolve "" "" session-current )" "rc=0 CHANNEL=printback:$rigRootSession|THREAD_TS="
rigAssert "a message ts after either name is refused, naming the kind" \
	"$( rigResolve "$rigRootSession" "$rigSpawnId" "session-parent:1700000001.000001" | LC_ALL=C cut -c1-5 )" "rc=3 "

## the root takes its floor before the report exists: what is there at first contact is not new
rigRootWaitEmpty="$rigTmp/wire-root-wait1"
: > "$rigRootWaitEmpty"
rigServerWire="$rigRootWaitEmpty"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigRootAdopt 2 "$rigRootSession" "$rigRootToken" )" 2
	rigSend "$( rigWaitCall 3 0 )" 3
} | rigServer "$rigRootWaitEmpty" "$rigWs" "$rigScn" ""
rigStarted "$rigRootWaitEmpty" "the root's first wait server"
rigAssert "the root's Wait on the empty record is a TIMEOUT, not an error" "$( rigFirstLine "$( rigText "$( rigReply "$rigRootWaitEmpty" 3 )" )" | LC_ALL=C cut -c1-20 )" "WAIT-RESULT: TIMEOUT"

## the helper takes its floor too, before anything is addressed to it
rigHelperWaitEmpty="$rigTmp/wire-helper-wait1"
: > "$rigHelperWaitEmpty"
rigServerWire="$rigHelperWaitEmpty"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigWaitCall 2 0 )" 2
} | rigServer "$rigHelperWaitEmpty" "$rigWs" "$rigScn" "$rigRootSession" "$rigSpawnId"
rigStarted "$rigHelperWaitEmpty" "the helper's first wait server"
rigAssert "the helper's Wait on the empty record is a TIMEOUT, not an error" "$( rigFirstLine "$( rigText "$( rigReply "$rigHelperWaitEmpty" 2 )" )" | LC_ALL=C cut -c1-20 )" "WAIT-RESULT: TIMEOUT"

## the report: the helper's own handback, to the parent session's channel by default
rigRootLive
rigHandbackWire="$rigTmp/wire-helper-handback"
: > "$rigHandbackWire"
rigServerWire="$rigHandbackWire"
rigReportBody="RIG-HELPER-REPORT"
{
	rigSend "$( rigInit )" 1
	## one served PostHandback, its default target (session-parent)
	rigSend "$( printf '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"PostHandback","arguments":{"outcome":"%s"}}}' "$rigReportBody" )" 2
} | rigServer "$rigHandbackWire" "$rigWs" "$rigScn" "$rigRootSession" "$rigSpawnId"
rigStarted "$rigHandbackWire" "the helper's handback server"
rigHandbackAnswer="$( rigReply "$rigHandbackWire" 2 )"
rigHandbackText="$( rigText "$rigHandbackAnswer" )"
rigAssert "the served PostHandback is not an error" "$( rigIsError "$rigHandbackAnswer" )" no
rigAssert "it names the printback channel it sent on, and it is the parent session's" \
	"$( rigTextCount "$rigHandbackText" -x -F -- "Sent to printback:$rigRootSession (the printback channel of parent session $rigRootSession) as $rigHelperMember. What the operation reported follows:" )" 1
rigAssert "the printback Wait takes the member's seat" "$( cat "$rigWs/.local/agents/sessions/$rigRootSession/seats/$rigRootMember" 2> /dev/null )" "$rigRootSession"
rigAssert "it names who the report is from and to" "$( rigTextCount "$rigHandbackText" -x -F -- "$rigHelperMember -> $rigRootMember:" )" 1
rigAssert "the session keeps one chat file, the mint's" "$( rigChats "$rigWs" )" "$rigChat"
## the helper's join is a recorded notice of a printback session: block 1, so the report is block 2
rigAssert "it holds the join notice and the report: two blocks" "$( rigHeaders "$rigChat" )" 2
rigAssert "the first is the join notice, recorded on the printback channel" \
	"$( rigIndexKind "$rigChat" 1 | awk '{ print $4 ; }' )" "notice"
rigAssert "the report's header names the helper and the root" "$( rigHeader "$rigChat" 2 )" "$rigHelperMember -> $rigRootMember:"
rigAssert "the body is the handback, the report in it" "$( rigTextCount "$( rigBody "$rigChat" 2 )" -F -- "$rigReportBody" )" 1
rigAssert "the report's index names the conversation as the printback channel-id, origin printback" \
	"$( rigIndexKind "$rigChat" 2 )" "2 - printback:$rigRootSession printback -"

## the root's Wait now reads it
rigRootWaitGot="$rigTmp/wire-root-wait2"
: > "$rigRootWaitGot"
rigServerWire="$rigRootWaitGot"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigRootAdopt 2 "$rigRootSession" "$rigRootToken" )" 2
	rigSend "$( rigWaitCall 3 10 )" 3
} | rigServer "$rigRootWaitGot" "$rigWs" "$rigScn" ""
rigStarted "$rigRootWaitGot" "the root's second wait server"
rigRootWaitGotText="$( rigText "$( rigReply "$rigRootWaitGot" 3 )" )"
rigAssert "the root's Wait returns the report RECEIVED" "$( rigFirstLine "$rigRootWaitGotText" ):$( rigTextCount "$rigRootWaitGotText" -F -- "$rigReportBody" )" "WAIT-RESULT: RECEIVED:1"
rigAssert "and says it arrived on the printback kind" "$( rigTextCount "$rigRootWaitGotText" -x -F -- '# arrived on: printback' )" 1
rigAssert "and carries the block, addressed as the report was" "$( rigTextCount "$rigRootWaitGotText" -F -- " $rigHelperMember -> $rigRootMember:" )" 1

## delivered once: a later Wait of the root has nothing
rigRootWaitAgain="$rigTmp/wire-root-wait3"
: > "$rigRootWaitAgain"
rigServerWire="$rigRootWaitAgain"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigRootAdopt 2 "$rigRootSession" "$rigRootToken" )" 2
	rigSend "$( rigWaitCall 3 0 )" 3
} | rigServer "$rigRootWaitAgain" "$rigWs" "$rigScn" ""
rigStarted "$rigRootWaitAgain" "the root's third wait server"
rigRootWaitAgainText="$( rigText "$( rigReply "$rigRootWaitAgain" 3 )" )"
rigAssert "the next Wait of the root returns TIMEOUT: the record is delivered once" \
	"$( rigFirstLine "$rigRootWaitAgainText" | LC_ALL=C cut -c1-20 ):$( rigTextCount "$rigRootWaitAgainText" -F -- "$rigReportBody" )" "WAIT-RESULT: TIMEOUT:0"

## ---- 4. S2: the dismissal over printback, and the helper's DISMISSED ----
echo "-- S2: the root's dismissal reaches the helper, and its wait returns DISMISSED --"
rigDismissWire="$rigTmp/wire-root-dismiss"
: > "$rigDismissWire"
rigServerWire="$rigDismissWire"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigRootAdopt 2 "$rigRootSession" "$rigRootToken" )" 2
	rigSend "$( printf '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"SendMessage","arguments":{"to":"session-current","message":"DISMISSED","address_to":"%s"}}}' "$rigHelperMember" )" 3
} | rigServer "$rigDismissWire" "$rigWs" "$rigScn" ""
rigStarted "$rigDismissWire" "the root's dismissal server"
rigDismissAnswer="$( rigReply "$rigDismissWire" 3 )"
rigDismissText="$( rigText "$rigDismissAnswer" )"
rigAssert "the root's served SendMessage is not an error" "$( rigIsError "$rigDismissAnswer" )" no
rigAssert "it sends on the session's printback channel, addressed to the helper" \
	"$( rigTextCount "$rigDismissText" -x -F -- "Sent to printback:$rigRootSession (the printback channel of this session) as $rigRootMember. What the operation reported follows:" ):$( rigTextCount "$rigDismissText" -x -F -- "$rigRootMember -> $rigHelperMember:" )" "1:1"
rigAssert "the chat file now holds three blocks: the notice, the report and the dismissal" "$( rigHeaders "$rigChat" )" 3
rigAssert "the dismissal's header names the root and the helper" "$( rigHeader "$rigChat" 3 )" "$rigRootMember -> $rigHelperMember:"
rigAssert "its body is the one word of a dismissal" "$( rigBody "$rigChat" 3 )" "DISMISSED"
rigAssert "its index line names the printback channel-id and the kind's origin" \
	"$( rigIndexKind "$rigChat" 3 )" "3 - printback:$rigRootSession printback -"

rigHelperWaitDismissed="$rigTmp/wire-helper-wait2"
: > "$rigHelperWaitDismissed"
rigServerWire="$rigHelperWaitDismissed"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigWaitCall 2 20 )" 2
} | rigServer "$rigHelperWaitDismissed" "$rigWs" "$rigScn" "$rigRootSession" "$rigSpawnId"
rigStarted "$rigHelperWaitDismissed" "the helper's dismissed wait server"
rigHelperWaitDismissedText="$( rigText "$( rigReply "$rigHelperWaitDismissed" 2 )" )"
rigAssert "the helper's Wait returns DISMISSED" "$( rigFirstLine "$rigHelperWaitDismissedText" )" "WAIT-RESULT: DISMISSED"
rigAssert "and names the root as who dismissed it" "$( rigTextCount "$rigHelperWaitDismissedText" -F -- "WAIT-DISMISSED-BY: " ):$( rigTextCount "$rigHelperWaitDismissedText" -F -- " | $rigRootMember" )" "1:1"
rigAssert "what arrived follows the outcome, as on RECEIVED" "$( rigTextCount "$rigHelperWaitDismissedText" -x -F -- "DISMISSED" )" 1
rigAssert "the session keeps the dismissal on the helper's own store" \
	"$( rigCount "$rigWs/.local/agents/sessions/$rigSpawnId/dismissed" "| $rigRootMember$" )" 1

## dismissed once: every later Wait is that dismissal, at once, and reads nothing
rigHelperWaitAfter="$rigTmp/wire-helper-wait3"
: > "$rigHelperWaitAfter"
rigServerWire="$rigHelperWaitAfter"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigWaitCall 2 60 )" 2
} | rigServer "$rigHelperWaitAfter" "$rigWs" "$rigScn" "$rigRootSession" "$rigSpawnId"
rigStarted "$rigHelperWaitAfter" "the helper's after-dismissal wait server"
rigHelperWaitAfterText="$( rigText "$( rigReply "$rigHelperWaitAfter" 2 )" )"
rigAssert "the helper's next Wait returns DISMISSED at once, on its stored mark" \
	"$( rigFirstLine "$rigHelperWaitAfterText" ):$( rigTextCount "$rigHelperWaitAfterText" -F -- 'dismissed before this call' )" "WAIT-RESULT: DISMISSED:1"
rigAssert "and reads nothing: the chat file still holds three blocks" "$( rigHeaders "$rigChat" )" 3

## ---- 5. a printback session that continues a conversation: the kind decides before any Slack source ----
echo "-- a printback session carrying a conversation thread: its only default source is its chat file --"
rigConvWs="$rigTmp/conv-ws"
rigConvScn="$rigTmp/conv-slack"
rigConvThread="CRIG00001:1760000000.000101"
mkdir -p "$rigConvWs/.local/.agents" "$rigConvWs/.local/temp" "$rigConvScn" || rigRefuse "cannot make the conversation fixture's workspace"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigConvWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigConvWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigConvWs/.local/.agents/preset-rig-cli.agent.env"
rigConvWire="$rigTmp/wire-conv-mint"
: > "$rigConvWire"
rigServerWire="$rigConvWire"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigRootCall 2 mint )" 2
} | rigServer "$rigConvWire" "$rigConvWs" "$rigConvScn" ""
rigStarted "$rigConvWire" "the conversation fixture's mint server"
rigConvText="$( rigText "$( rigReply "$rigConvWire" 2 )" )"
rigConvSession="$( rigFieldOf "$rigConvText" SESSION )"
[ -n "$rigConvSession" ] || rigRefuse "the conversation fixture's mint printed no session, so nothing below would be measured: $rigConvText"
rigConvChat="$( rigChatFile "$rigConvSession" "$rigConvWs" )"
## a run continuing one conversation, staged: a real --conversation reads history from Slack, which is under test
rigConvSpawn="rig-conv-helper-$$"
printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-spawn-id: %s\nparent-session-id: %s\nparent-member: %s\nowner: %s\nstatus: spawn-started\nconversation-threads: %s\n---\n' \
	"$rigConvSpawn" "$rigConvSession" "$rigConvSession" "$rigConvSession" "$rigRootMember" "$rigHelperMember" "$rigConvThread" \
	| rigOwnerWs="$rigConvWs" rigOwnerSpawnPut "$rigConvSpawn" || rigRefuse "cannot stage the conversation fixture's run"
## a bare Wait's default sources, asked of the one function the harness and the operation both ask
rigConvSources="$(
	cd "$rigConvWs" && set +u
	unset MDAT_SESSION_THREAD MDAT_SESSION_ID MDAT_SPAWN_SESSION_ID CLAUDE_CODE_SESSION_ID MDAT_SPAWN_AGENT MDAT_CONVERSATION_THREADS
	export MMDAPP="$rigConvWs" MDLT_ORIGIN="$rigOrigin" MDAT_SESSION_ID="$rigConvSession" MDAT_SPAWN_SESSION_ID="$rigConvSpawn" MDAT_SPAWN_AGENT="$rigHelperMember" MDAT_CONVERSATION_THREADS="$rigConvThread"
	. "$rigOrigin/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitSourcesDefault.decl.include" || :
	rigDefaultsOut="$( AgentsToolsMemberWaitSourcesDefault 2> /dev/null )" || :
	printf '%s' "${rigDefaultsOut:-<nothing>}"
)"
printf '  ....  default sources with a conversation present: %s\n' "$rigConvSources"
rigAssert "a printback session that continues a conversation defaults to its chat file alone" "$rigConvSources" "chat:$rigConvSession"

## the floor is set before the dismissal, as a run's first Wait leaves it
rigConvWaitEmpty="$rigTmp/wire-conv-wait1"
: > "$rigConvWaitEmpty"
rigServerWire="$rigConvWaitEmpty"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigWaitCall 2 0 )" 2
} | rigServer "$rigConvWaitEmpty" "$rigConvWs" "$rigConvScn" "$rigConvSession" "$rigConvSpawn" "$rigConvThread"
rigStarted "$rigConvWaitEmpty" "the conversation fixture's first wait server"
rigAssert "the helper's first Wait of that session is a TIMEOUT, not an error" "$( rigFirstLine "$( rigText "$( rigReply "$rigConvWaitEmpty" 2 )" )" | LC_ALL=C cut -c1-20 )" "WAIT-RESULT: TIMEOUT"

## the dismissal, put on the chat by the root's own send
rigConvDismissRc=0
( cd "$rigConvWs" && env -i HOME="$rigHome" PATH="$rigBin:/usr/bin:/bin" MMDAPP="$rigConvWs" MDLT_ORIGIN="$rigOrigin" \
	MDAT_SKILLSET_ROOT="$rigSkills" MDAT_COMMS_READER=off RIG_SCENARIO="$rigConvScn" MDAT_SESSION_ID="$rigConvSession" \
	bash "$rigRigTool" --slack-send-message --team-member "$rigRootMember" "printback:$rigConvSession" --address-to "$rigHelperMember" DISMISSED ) \
	> "$rigTmp/conv-dismiss.out" 2> "$rigTmp/conv-dismiss.err" || rigConvDismissRc=$?
rigAssert "the dismissal is recorded on the printback channel" "$rigConvDismissRc:$( rigHeaders "$rigConvChat" )" "0:1"
rigAssert "its header names the root and the helper" "$( rigHeader "$rigConvChat" 1 )" "$rigRootMember -> $rigHelperMember:"

rigConvWaitDismissed="$rigTmp/wire-conv-wait2"
: > "$rigConvWaitDismissed"
rigServerWire="$rigConvWaitDismissed"
{
	rigSend "$( rigInit )" 1
	rigSend "$( rigWaitCall 2 20 )" 2
} | rigServer "$rigConvWaitDismissed" "$rigConvWs" "$rigConvScn" "$rigConvSession" "$rigConvSpawn" "$rigConvThread"
rigStarted "$rigConvWaitDismissed" "the conversation fixture's dismissed wait server"
rigConvWaitDismissedText="$( rigText "$( rigReply "$rigConvWaitDismissed" 2 )" )"
rigConvFilters="$( printf '%s\n' "$rigConvWaitDismissedText" | sed -n 's/^# filters: //p' | sed -n 1p )"
rigAssert "with a conversation present, the helper's Wait still returns DISMISSED from the chat" "$( rigFirstLine "$rigConvWaitDismissedText" )" "WAIT-RESULT: DISMISSED"
rigAssert "the wait's own filters name the chat file and no Slack source" "$( rigTextCount "$rigConvFilters" -F -- "chat:$rigConvSession" ):$( rigTextCount "$rigConvFilters" -F -- 'slack:' )" "1:0"
rigAssert "the fixture's workspace holds one session chat file too" "$( rigChats "$rigConvWs" | grep -c . )" 1
rigAssert "and it reached no Slack either: the fake curl is never reached" "$( rigSlackReached "$rigConvScn" )" none

## ---- 6. no Slack call, no thread, no second record ----
echo "-- no Slack call and no thread, throughout --"
rigAssert "no Slack call was made: the fake curl is never reached at all, in either scenario" "$( rigSlackReached "$rigScn" ):$( rigSlackReached "$rigConvScn" )" "none:none"
rigAssert "no session thread was opened for the session" "$( rigThreadFile "$rigRootSession" )" none
rigAssert "the printback kind left no outbox" "$( rigExists "$( rigSessionDir "$rigRootSession" )/chat.outbox" )" no
rigAssert "and no inbox" "$( rigExists "$( rigSessionDir "$rigRootSession" )/chat.inbox" )" no
rigAssert "no Slack send log was written" "$( find "$rigWs" -name 'comms-slack-send*' -type f 2> /dev/null | grep -c . )" 0
rigAssert "the workspace holds exactly one session chat file" "$( rigChats "$rigWs" | grep -c . )" 1
rigAssert "the report body is recorded in that one file, and the fake console's dispatch is not it" \
	"$( rigCount "$rigChat" "$rigReportBody" ):$( rigCount "$rigScn/dispatch" "$rigReportBody" )" "1:0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION PRINTBACK DISMISSAL CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_PRINTBACK_DISMISSAL: OK (%d assertions, offline)\n' "$rigPassCount"
