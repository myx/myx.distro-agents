#!/usr/bin/env bash
## Behavioural check on RootSession, the one tool of its own that the myx.distro MCP server serves beside execute and that carries the root-harness session of the server instance, with three operations (mint, adopt, info) whose results name the system, never the filesystem; read off the wire, from a real server's own tools/list and tools/call answers (as AgentsMcpSecondaryToolCheck reads them), never by re-applying the dispatch here, which would only report that the two agree.
## Held: mint returns a minted bare session id, the token that proves it and a short instruction on where to use it, with no result carrying a path-shaped value; the minted session is registered, so a new server adopts its id with the token mint printed, and no transcript pointer and no team data are written; a second mint in the same server returns the same id and token and creates nothing new; adopt takes the id and the token, and an id without its token, an unknown id, a wrong token, a path-shaped caller value and an unknown operation are refused without repeating the caller's value and change nothing, while info returns the carried id; no Slack message, board item or team channel is written.
## Offline and self-contained in its scratch: a fake curl first on PATH is the whole of the offline guarantee, every server run writes only under this check's own tree, and the tree under test is whatever MDLT_ORIGIN names. The rig origin is assembled under the scratch (a copy of the tree under test and a stand-in for each sibling the start needs and the origin does not carry: the myx.distro-system context and the settings reader of myx.distro-.local), since a lab origin may carry this package alone; the server, the tool list, the request handler and every file the tool writes are the package's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"

: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigSource="$MDLT_ORIGIN"
rigPackage="$rigSource/myx/myx.distro-agents"
rigHere="$rigPackage/sh-lib"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
for rigField in "$rigHere"/*/AgentsHarnessJsonField.awk ; do break ; done
for rigRequest in "$rigHere"/*/AgentsTools.InternMcpRequest.include ; do break ; done

## Refusing to report is this block's whole job: a run that exercised nothing must never print a pass, and an empty extraction is a fault here rather than a clean result.
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigTool" "$rigField" "$rigRequest" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done

. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRootSessionCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1

rigOrigin="$rigTmp/origin"
rigHome="$rigTmp/home"
rigBin="$rigTmp/bin"
rigSlack="$rigTmp/slack"
mkdir -p "$rigOrigin/myx/myx.distro-system/sh-lib" "$rigOrigin/myx/myx.distro-.local/sh-lib" \
	"$rigHome" "$rigBin" "$rigSlack"
## The ground rule is a copy, never a link: a tool of the rig that writes into its own origin must never reach the package under test.
rigCopyTree "$rigPackage" "$rigOrigin/myx/myx.distro-agents" || rigRefuse "cannot copy the tree under test into the rig origin"
printf '%s\n' '#!/usr/bin/env bash' \
	'## Rig stand-in for the system context: this origin may carry myx.distro-agents alone.' \
	'DistroSystemContext(){ return 0 ; }' \
	'Distro(){ return 1 ; }' \
	'Require(){ return 1 ; }' \
	'Action(){ return 0 ; }' \
	> "$rigOrigin/myx/myx.distro-system/sh-lib/SystemContext.include"
printf '%s\n' '#!/usr/bin/env bash' \
	'## Rig stand-in for the settings reader: this rig has no settings, so every read finds none.' \
	'return 0' \
	> "$rigOrigin/myx/myx.distro-.local/sh-lib/LocalTools.Config.include"
cp "$rigPackage/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigBin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package"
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
rigBare(){ ## value -- yes when it is a bare name this package takes as a session
	case "$1" in
		''|.|..|*/*|*[[:space:]]*) printf no ;;
		*) printf yes ;;
	esac
}
rigPathless(){ ## text -- yes when it carries no path-shaped value (a slash)
	case "$1" in
		*/*) printf no ;;
		*) printf yes ;;
	esac
}
rigIsError(){ ## answer line file -- yes when the call was refused
	case "$( LC_ALL=C awk -v path=result.isError -v optional=1 -f "$rigField" < "$1" 2> /dev/null || : )" in
		true) printf yes ;;
		*)    [ -n "$( LC_ALL=C awk -v path=error.message -v optional=1 -f "$rigField" < "$1" 2> /dev/null || : )" ] && printf yes || printf no ;;
	esac
}
rigCall(){ ## id, operation, extra arguments JSON (empty for none) -- one tools/call request
	if [ -z "${3:-}" ] ; then
		printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"RootSession","arguments":{"operation":"%s"}}}\n' "$1" "$2"
	else
		printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"RootSession","arguments":{"operation":"%s",%s}}}\n' "$1" "$2" "$3"
	fi
}
rigSequence(){ ## wire file, workspace, then request lines -- each sent once the one before is answered
	local seqWire="$1" seqWs="$2" seqLine="" seqId="" seqWait=0
	shift 2
	: > "$seqWire"
	for seqLine in "$@" ; do
		printf '%s\n' "$seqLine"
		seqId="${seqLine#*\"id\":}"
		seqId="${seqId%%,*}"
		seqWait=0
		while ! LC_ALL=C grep -q "\"id\":$seqId," "$seqWire" 2> /dev/null && [ "$seqWait" -lt 1200 ] ; do
			sleep 0.1
			seqWait=$(( seqWait + 1 ))
		done
	done | rigServer "$seqWire" "$seqWs"
}
rigServer(){ ## wire file, workspace -- one real server run, its stdin read to the end
	mkdir -p "$2/.local" || rigRefuse "cannot make the workspace $2"
	env -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_DATA_ROOT \
		-u MDAT_MCP_SERVED_MARKER \
		MMDAPP="$2" MDLT_ORIGIN="$rigOrigin" HOME="$rigHome" \
		RIG_SCENARIO="$rigSlack" PATH="$rigBin:$PATH" \
		bash "$rigTool" --intern-mcp-server --run > "$1" 2> "$1.err" || :
}
rigReply(){ ## wire file, request id -- path of the line carrying that answer, empty when none
	local replyFile="$1.id$2"
	: > "$replyFile"
	LC_ALL=C grep "\"id\":$2," "$1" > "$replyFile" 2> /dev/null || :
	printf '%s' "$replyFile"
}
rigToolIndex(){ ## tools/list line file, tool name -- its index in result.tools, rc 1 when absent
	local indexAt=0 indexName=""
	while : ; do
		indexName="$( LC_ALL=C awk -v path="result.tools.$indexAt.name" -v mode=raw -f "$rigField" < "$1" 2> /dev/null || : )"
		[ -n "$indexName" ] || return 1
		[ "$indexName" != "\"$2\"" ] || { printf '%s' "$indexAt" ; return 0 ; }
		indexAt=$(( indexAt + 1 ))
	done
}

echo "-- mint returns an id, its token and a short instruction, and no path --"
rustWs="$rigTmp/s1/ws"
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	printf '%s\n' '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
	rigCall 3 mint
} | rigServer "$rigTmp/s1.wire" "$rustWs"

rustList="$( rigReply "$rigTmp/s1.wire" 2 )"
rustAt="$( rigToolIndex "$rustList" RootSession )" || :
rigAssert "the server answered tools/list" "$( [ -s "$rustList" ] && printf yes || printf no )" yes
rigAssert "the server lists a RootSession tool" "$( [ -n "$rustAt" ] && printf yes || printf no )" yes
if [ -n "$rustAt" ] ; then
	rustProps="$( LC_ALL=C awk -v path="result.tools.$rustAt.inputSchema.properties" -v mode=keys -f "$rigField" < "$rustList" 2> /dev/null || : )"
	rigAssert "it declares the 'operation' argument" "$( printf '%s\n' "$rustProps" | LC_ALL=C grep -qx -- operation && printf yes || printf no )" yes
	rigAssert "it declares the 'session' argument" "$( printf '%s\n' "$rustProps" | LC_ALL=C grep -qx -- session && printf yes || printf no )" yes
	rigAssert "it declares the 'token' argument" "$( printf '%s\n' "$rustProps" | LC_ALL=C grep -qx -- token && printf yes || printf no )" yes
	rigAssert "it declares the call's intent 'description'" "$( printf '%s\n' "$rustProps" | LC_ALL=C grep -qx -- description && printf yes || printf no )" yes
	rigAssert "it requires the operation" "$( LC_ALL=C awk -v path="result.tools.$rustAt.inputSchema.required.0" -v optional=1 -f "$rigField" < "$rustList" 2> /dev/null || : )" operation
fi
rustAnswer="$( rigReply "$rigTmp/s1.wire" 3 )"
rigAssert "the server answered the mint" "$( [ -s "$rustAnswer" ] && printf yes || printf no )" yes
rustText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustAnswer" 2> /dev/null || : )"
rustId="$( printf '%s\n' "$rustText" | LC_ALL=C sed -n "s/^SESSION: //p" | LC_ALL=C head -n 1 )"
rustToken="$( printf '%s\n' "$rustText" | LC_ALL=C sed -n "s/^TOKEN: //p" | LC_ALL=C head -n 1 )"
rustUse="$( printf '%s\n' "$rustText" | LC_ALL=C sed -n "s/^USE: //p" | LC_ALL=C head -n 1 )"
rigAssert "the mint is not an error" "$( rigIsError "$rustAnswer" )" no
rigAssert "it returns a session id" "$( [ -n "$rustId" ] && printf yes || printf no )" yes
rigAssert "the id is a bare name" "$( rigBare "$rustId" )" yes
rigAssert "it returns the token mint printed" "$( [ -n "$rustToken" ] && printf yes || printf no )" yes
rigAssert "the token is a bare value" "$( rigBare "$rustToken" )" yes
rigAssert "it returns a short instruction on where to use it" \
	"$( printf '%s\n' "$rustUse" | LC_ALL=C grep -q 'RootSession' && printf yes || printf no )" yes
rigAssert "the instruction is one line" "$( printf '%s\n' "$rustUse" | LC_ALL=C grep -c . )" 1
rigAssert "no result carries a path-shaped value" "$( rigPathless "$rustText" )" yes

echo "-- a new server adopts the minted id with the token, and nothing else is written --"
rustWs="$rigTmp/s2/ws"
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	rigCall 3 mint
} | rigServer "$rigTmp/s2a.wire" "$rustWs"
rustMintAnswer="$( rigReply "$rigTmp/s2a.wire" 3 )"
rigAssert "the server answered the mint" "$( [ -s "$rustMintAnswer" ] && printf yes || printf no )" yes
rustMintText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustMintAnswer" 2> /dev/null || : )"
rustId="$( printf '%s\n' "$rustMintText" | LC_ALL=C sed -n "s/^SESSION: //p" | LC_ALL=C head -n 1 )"
rustToken="$( printf '%s\n' "$rustMintText" | LC_ALL=C sed -n "s/^TOKEN: //p" | LC_ALL=C head -n 1 )"
rigAssert "the mint is not an error" "$( rigIsError "$rustMintAnswer" )" no
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	rigCall 3 adopt "\"session\":\"$rustId\",\"token\":\"$rustToken\""
} | rigServer "$rigTmp/s2b.wire" "$rustWs"
rustAdoptAnswer="$( rigReply "$rigTmp/s2b.wire" 3 )"
rigAssert "a new server answered the adopt" "$( [ -s "$rustAdoptAnswer" ] && printf yes || printf no )" yes
rustAdoptText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustAdoptAnswer" 2> /dev/null || : )"
rigAssert "the adopt is not an error" "$( rigIsError "$rustAdoptAnswer" )" no
rigAssert "the new server adopted the id minted before it" "$( printf '%s\n' "$rustAdoptText" | LC_ALL=C sed -n "s/^SESSION: //p" | LC_ALL=C head -n 1 )" "$rustId"
rigAssert "the session's own record folder exists" "$( [ -d "$rustWs/.local/agents/sessions/$rustId" ] && printf yes || printf no )" yes
rigAssert "the token mint printed is kept for a later process" \
	"$( [ -s "$rustWs/.local/agents/sessions/$rustId/root-session.token" ] && IFS= read -r rustKept < "$rustWs/.local/agents/sessions/$rustId/root-session.token" ; printf '%s' "${rustKept:-}" )" "$rustToken"
rigAssert "no transcript pointer is written" "$( [ ! -e "$rustWs/.local/agents/sessions/$rustId/transcript" ] && printf yes || printf no )" yes
rigAssert "no team data is written" "$( [ ! -e "$rustWs/.local/agents/team-data-root" ] && printf yes || printf no )" yes
rigAssert "the adopt result carries no path" "$( rigPathless "$rustAdoptText" )" yes

echo "-- a second mint in the same server returns the same id and token and creates nothing --"
rustWs="$rigTmp/s3/ws"
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	rigCall 3 mint
	rigCall 4 mint
} | rigServer "$rigTmp/s3.wire" "$rustWs"
rustFirstAnswer="$( rigReply "$rigTmp/s3.wire" 3 )"
rustSecondAnswer="$( rigReply "$rigTmp/s3.wire" 4 )"
rigAssert "the server answered both mints" "$( [ -s "$rustFirstAnswer" ] && printf yes || printf no ):$( [ -s "$rustSecondAnswer" ] && printf yes || printf no )" "yes:yes"
rustFirst="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustFirstAnswer" 2> /dev/null || : )"
rustSecond="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustSecondAnswer" 2> /dev/null || : )"
rigAssert "both mints returned the facts" "$( [ -n "$rustFirst" ] && [ -n "$rustSecond" ] && printf yes || printf no )" yes
rigAssert "the second mint returns the same id and token" "$rustSecond" "$rustFirst"
rigAssert "the second mint created no second session folder" "$( find "$rustWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 -type d 2> /dev/null | LC_ALL=C grep -c . )" 1
rigAssert "the second mint created no second token record" "$( find "$rustWs/.local/agents/sessions" -name root-session.token -type f 2> /dev/null | LC_ALL=C grep -c . )" 1
rigAssert "the second mint result carries no path" "$( rigPathless "$rustSecond" )" yes

echo "-- adopt takes the token; tokenless, unknown and wrong-token adopts are refused --"
rustWs="$rigTmp/s4/ws"
rustUnknown="99999999-8888-7777-6666-555555555555"
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	rigCall 3 mint
} | rigServer "$rigTmp/s4a.wire" "$rustWs"
rustMintAnswer="$( rigReply "$rigTmp/s4a.wire" 3 )"
rigAssert "the server answered the mint" "$( [ -s "$rustMintAnswer" ] && printf yes || printf no )" yes
rustMintText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustMintAnswer" 2> /dev/null || : )"
rustId="$( printf '%s\n' "$rustMintText" | LC_ALL=C sed -n "s/^SESSION: //p" | LC_ALL=C head -n 1 )"
rustToken="$( printf '%s\n' "$rustMintText" | LC_ALL=C sed -n "s/^TOKEN: //p" | LC_ALL=C head -n 1 )"
## A second server adopts, then refuses, in order: each call needs what the one before it printed, and the server answers requests in parallel.
rigSequence "$rigTmp/s4b.wire" "$rustWs" \
	'{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' \
	"$( rigCall 3 adopt "\"session\":\"$rustId\",\"token\":\"$rustToken\"" )" \
	"$( rigCall 4 adopt "\"session\":\"$rustId\"" )" \
	"$( rigCall 5 adopt "\"session\":\"$rustUnknown\",\"token\":\"$rustUnknown\"" )" \
	"$( rigCall 6 adopt "\"session\":\"$rustId\",\"token\":\"$rustUnknown\"" )" \
	"$( rigCall 7 info )" \
	"$( rigCall 8 no-such-operation )" > /dev/null
rustAdoptAnswer="$( rigReply "$rigTmp/s4b.wire" 3 )"
rigAssert "adopt with the minted id and token is not an error" "$( rigIsError "$rustAdoptAnswer" )" no
rigAssert "it adopts the id minted before it" "$( printf '%s\n' "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustAdoptAnswer" 2> /dev/null || : )" | LC_ALL=C sed -n "s/^SESSION: //p" | LC_ALL=C head -n 1 )" "$rustId"
rigAssert "the adopt result carries no path" "$( rigPathless "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustAdoptAnswer" 2> /dev/null || : )" )" yes
rustNoTokenAnswer="$( rigReply "$rigTmp/s4b.wire" 4 )"
rustNoTokenText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustNoTokenAnswer" 2> /dev/null || : )"
rigAssert "an id without its token is refused" "$( rigIsError "$rustNoTokenAnswer" )" yes
rigAssert "the tokenless refusal says the token is missing" \
	"$( printf '%s\n' "$rustNoTokenText" | LC_ALL=C grep -qi 'token' && printf yes || printf no )" yes
rigAssert "the tokenless refusal carries no path" "$( rigPathless "$rustNoTokenText" )" yes
rustUnknownAnswer="$( rigReply "$rigTmp/s4b.wire" 5 )"
rigAssert "an unknown id is refused" "$( rigIsError "$rustUnknownAnswer" )" yes
rigAssert "the unknown-id refusal carries no path" "$( rigPathless "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustUnknownAnswer" 2> /dev/null || : )" )" yes
rustWrongTokenAnswer="$( rigReply "$rigTmp/s4b.wire" 6 )"
rigAssert "a wrong token is refused" "$( rigIsError "$rustWrongTokenAnswer" )" yes
rigAssert "the wrong-token refusal carries no path" "$( rigPathless "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustWrongTokenAnswer" 2> /dev/null || : )" )" yes
rigAssert "the refusals changed nothing: the server still carries the adopted id" \
	"$( printf '%s\n' "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$( rigReply "$rigTmp/s4b.wire" 7 )" 2> /dev/null || : )" | LC_ALL=C sed -n "s/^SESSION: //p" | LC_ALL=C head -n 1 )" "$rustId"
rigAssert "info prints no token" "$( printf '%s\n' "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$( rigReply "$rigTmp/s4b.wire" 7 )" 2> /dev/null || : )" | LC_ALL=C sed -n "s/^TOKEN: //p" | LC_ALL=C head -n 1 )" ""
rigAssert "info carries no path" "$( rigPathless "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$( rigReply "$rigTmp/s4b.wire" 7 )" 2> /dev/null || : )" )" yes
rustOpAnswer="$( rigReply "$rigTmp/s4b.wire" 8 )"
rigAssert "an unknown operation is refused" "$( rigIsError "$rustOpAnswer" )" yes
rigAssert "the unknown-operation refusal is fixed text, not the caller's value" \
	"$( printf '%s\n' "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustOpAnswer" 2> /dev/null || : )" | LC_ALL=C grep -q 'not one of mint, adopt, info' && printf yes || printf no )" yes
rigAssert "the refused id created no session folder" "$( [ ! -e "$rustWs/.local/agents/sessions/$rustUnknown" ] && printf yes || printf no )" yes

echo "-- path-shaped caller values are refused without being repeated --"
rustWs="$rigTmp/s4b/ws"
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	rigCall 3 mint
} | rigServer "$rigTmp/s4b-a.wire" "$rustWs"
rustPathMint="$( rigReply "$rigTmp/s4b-a.wire" 3 )"
rustPathId="$( printf '%s\n' "$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustPathMint" 2> /dev/null || : )" | LC_ALL=C sed -n "s/^SESSION: //p" | LC_ALL=C head -n 1 )"
rigAssert "control: the mint for the path cases returned a session" "$( rigIsError "$rustPathMint" ):$( [ -n "$rustPathId" ] && printf yes || printf no )" "no:yes"
rigSequence "$rigTmp/s4b-b.wire" "$rustWs" \
	'{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' \
	"$( rigCall 3 '../../mint' )" \
	"$( rigCall 4 adopt "\"session\":\"../../etc/passwd\",\"token\":\"rig-token\"" )" \
	"$( rigCall 5 adopt "\"session\":\"a/b\",\"token\":\"rig-token\"" )" \
	"$( rigCall 6 adopt "\"session\":\"$rustPathId\",\"token\":\"../../token\"" )" > /dev/null
for rustPathAt in 3 4 5 6 ; do
	rustPathAnswer="$( rigReply "$rigTmp/s4b-b.wire" "$rustPathAt" )"
	rustPathText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustPathAnswer" 2> /dev/null || : )"
	rigAssert "request $rustPathAt with a path-shaped caller value is refused" "$( rigIsError "$rustPathAnswer" )" yes
	rigAssert "and its decoded result carries no slash" "$( rigPathless "$rustPathText" )" yes
done
rustPathOpText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$( rigReply "$rigTmp/s4b-b.wire" 3 )" 2> /dev/null || : )"
rigAssert "the unknown-operation refusal is its fixed text" \
	"$( printf '%s\n' "$rustPathOpText" | LC_ALL=C grep -q 'not one of mint, adopt, info' && printf yes || printf no )" yes
rustPathIdText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$( rigReply "$rigTmp/s4b-b.wire" 4 )" 2> /dev/null || : )"
rigAssert "the unknown-id refusal does not repeat 'etc'" \
	"$( printf '%s\n' "$rustPathIdText" | LC_ALL=C grep -q 'etc' && printf no || printf yes )" yes
rigAssert "and does not repeat 'passwd'" \
	"$( printf '%s\n' "$rustPathIdText" | LC_ALL=C grep -q 'passwd' && printf no || printf yes )" yes
rustPathTokenText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$( rigReply "$rigTmp/s4b-b.wire" 6 )" 2> /dev/null || : )"
rigAssert "the wrong-token refusal does not repeat the token's path" \
	"$( printf '%s\n' "$rustPathTokenText" | LC_ALL=C grep -q '\.\.' && printf no || printf yes )" yes
rigAssert "no path-shaped caller value created a session folder" "$( find "$rustWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 -type d 2> /dev/null | LC_ALL=C grep -c . )" 1

echo "-- no Slack message, no board item and no team channel is written --"
rustWs="$rigTmp/s5/ws"
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	rigCall 3 mint
} | rigServer "$rigTmp/s5.wire" "$rustWs"
rustAnswer="$( rigReply "$rigTmp/s5.wire" 3 )"
rigAssert "the server answered the mint" "$( [ -s "$rustAnswer" ] && printf yes || printf no )" yes
rustText="$( LC_ALL=C awk -v path="result.content.0.text" -v optional=1 -f "$rigField" < "$rustAnswer" 2> /dev/null || : )"
rustId="$( printf '%s\n' "$rustText" | LC_ALL=C sed -n "s/^SESSION: //p" | LC_ALL=C head -n 1 )"
rigAssert "control: the mint returned a session" "$( rigIsError "$rustAnswer" ):$( [ -n "$rustId" ] && printf yes || printf no )" "no:yes"
rigAssert "no Slack call was made" "$( [ ! -s "$rigSlack/calls" ] && printf yes || printf no )" yes
rigAssert "no Slack body was sent" "$( [ ! -s "$rigSlack/bodies" ] && printf yes || printf no )" yes
rigAssert "no board item was written" "$( find "$rustWs" -path '*/board/*' -type f 2> /dev/null | LC_ALL=C grep -c . )" 0
rigAssert "no team channel (session thread) was opened" "$( [ ! -e "$rustWs/.local/agents/sessions/$rustId/session.thread" ] && printf yes || printf no )" yes
rigAssert "no team data is written" "$( [ ! -e "$rustWs/.local/agents/team-data-root" ] && printf yes || printf no )" yes

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ROOT SESSION CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  fix:  repair the RootSession tool in sh-lib/mcp/" >&2
	echo "        (AgentsTools.RootSession.include and the arm in AgentsTools.InternMcpRequest.include)," >&2
	echo "        never the assertion" >&2
	exit 1
fi
printf 'ROOT_SESSION: OK (%d assertions, offline)\n' "$rigPassCount"
