#!/usr/bin/env bash
## Behavioural check that a served request writes no file to parse itself. The parse prints one `<field><TAB><value>` line a field
## and the request takes each into a variable, so no request folder is made, filled and removed on a call. Held:
##   1. a served Read makes and removes no request folder, and still answers with the file's text
##   2. the parse keeps every value exact: a script of several lines with a tab and a backslash, and an empty value beside a full one
## Red before the change: each request made req.<seq>/ with a file per field, and removed it.
## Offline: requests answered by this rig's own server scratch, outside any session of the caller; nothing is requested.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMcpRequestNoFolderCheck )" || exit 1
rigServerPid=$$
rigScratch="$MMDAPP/.local/temp/agent-mcp.$rigServerPid"
mkdir -p "$rigScratch/inflight" || exit 1
trap 'rm -rf -- "$rigTmp" "$rigScratch"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
## A skillset file: the skillset is a read root wherever the package lives, so the Read is answered in any copy.
rigRead='{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"Read","arguments":{"file_path":"'"$rigPkg"'/skillset/magic-team/magic-team/SKILL.md","limit":3}}}'

echo "-- 1. a served Read makes no request folder --"
## The answer from an untraced call, the trace from a second one: a traced harness writes its own trace into the answer.
rigWire="$( printf '%s\n' "$rigRead" | env -u MDAT_SPAWN_SANDBOX_ROOT -u MDAT_MCP_SERVED_MARKER -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u harnessSessionId MDAT_SPAWN_SESSION_ID="" \
	"$rigPkg/sh-scripts/DistroAgentsTools.fn.sh" --intern-mcp-request "$rigServerPid" 900901 3>&1 > /dev/null 2> /dev/null )"
printf '%s\n' "$rigRead" | env -u MDAT_SPAWN_SANDBOX_ROOT -u MDAT_MCP_SERVED_MARKER -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u harnessSessionId MDAT_SPAWN_SESSION_ID="" SHELLOPTS=xtrace PS4='+ ' \
	"$rigPkg/sh-scripts/DistroAgentsTools.fn.sh" --intern-mcp-request "$rigServerPid" 900902 3> /dev/null > /dev/null 2> "$rigTmp/trace"
rigAssert "request folders made or removed" "$( LC_ALL=C grep -cE '^\++ (mkdir|rm) .*/req\.' "$rigTmp/trace" )" 0
rigAssert "the Read answers with the file's text" "$( case "$rigWire" in (*'name: magic-team'*) echo carried ;; (*) echo "other: ${rigWire:0:200}" ;; esac )" carried

echo "-- 2. the parse keeps every value exact --"
rigReq='{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"execute","arguments":{"command":"echo a\tb\nprintf %s \\\\ end\n","empty":"","after":"full"}}}'
rigEmpty="unset" ; rigAfter="unset" ; rigCommand="unset"
while IFS=$'\t' read -r rigName rigValue ; do
	[ -z "$rigValue" ] || printf -v rigValue '%b' "$rigValue"
	case "$rigName" in arg_command) rigCommand="$rigValue" ;; arg_empty) rigEmpty="$rigValue" ;; arg_after) rigAfter="$rigValue" ;; esac
done < <( printf '%s\n' "$rigReq" | LC_ALL=C awk -f "$rigPkg/sh-lib/mcp/AgentsMcpJsonParseRequest.awk" 2> /dev/null )
rigAssert "the script, its newlines, tab and backslash" "$( printf '%s' "$rigCommand" | od -An -c | tr -s ' ' )" "$( printf 'echo a\tb\nprintf %%s \\\\ end\n' | od -An -c | tr -s ' ' )"
rigAssert "an empty value beside a full one" "[$rigEmpty][$rigAfter]" "[][full]"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MCP REQUEST NO FOLDER CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'MCP_REQUEST_NO_FOLDER: OK (%d assertions, offline)\n' "$rigPass"
