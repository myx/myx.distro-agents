#!/usr/bin/env bash
## Behavioural check of a served call's own processes (code-craft: no process per call where a builtin answers). One request of a
## served Read, the second on the same server scratch so the tool list is the kept one, through --intern-mcp-request; cat, tr and rm
## counted by the file that calls them, as shell functions exported to the request, so the count costs no fork:
##   1. the request reads its message and the kept list, and joins names, with no cat and no tr
##   2. control: the answer carries the file's text
##   3. no rm of the kill file or the heartbeat stop file, which a call that ends in time never makes, on a served call and on execute
##   4. a served Glob that finds its files starts no cat of its empty error output
## Red before the change: four cat and a tr a call: the message, and the three pieces of the kept list.
## Offline: a rig file read through the real request; nothing is requested.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMcpRequestForkCheck )" || exit 1
rigServerPid=$$
rigScratch="$MMDAPP/.local/temp/agent-mcp.$rigServerPid"
mkdir -p "$rigScratch/inflight" || exit 1
trap 'rm -rf -- "$rigTmp" "$rigScratch"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigMsg='{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"Read","arguments":{"file_path":"'"$MMDAPP"'/source/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh"}}}'
rigCall(){ ## seq: one served Read, its wire on stdout
	printf '%s\n' "$rigMsg" | env -u MDAT_SPAWN_SANDBOX_ROOT MDAT_SPAWN_SESSION_ID="" \
		"$rigPkg/sh-scripts/DistroAgentsTools.fn.sh" --intern-mcp-request "$rigServerPid" "$1" 3>&1 > /dev/null 2> /dev/null
}
rigCall 900091 > /dev/null
rigCount="$rigTmp/count.log" ; : > "$rigCount"
cat(){ printf '%s cat\n' "${BASH_SOURCE[1]##*/}" >> "$RIG_COUNT" ; command cat "$@" ; }
tr(){ printf '%s tr\n' "${BASH_SOURCE[1]##*/}" >> "$RIG_COUNT" ; command tr "$@" ; }
rm(){ printf '%s rm %s\n' "${BASH_SOURCE[1]##*/}" "$*" >> "$RIG_COUNT" ; command rm "$@" ; }
export -f cat tr rm ; export RIG_COUNT="$rigCount"
rigWire="$( rigCall 900092 )"
rigMsg='{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"execute","arguments":{"command":"echo rig-executed"}}}'
## The execute call counts into a file of its own, so the served call's rows read only that call. With no task it runs under its own kill file.
rigExecCount="$rigTmp/count-exec.log" ; : > "$rigExecCount" ; RIG_COUNT="$rigExecCount"
export MDAT_TOOL_TASK_OFF=yes
rigExecWire="$( rigCall 900093 )"
unset MDAT_TOOL_TASK_OFF
## A Glob of the rig's own fixtures folder, its cat calls named by their file: the empty error output is never read.
rigGlobCount="$rigTmp/count-glob.log" ; : > "$rigGlobCount" ; RIG_COUNT="$rigGlobCount"
cat(){ printf '%s cat %s\n' "${BASH_SOURCE[1]##*/}" "$*" >> "$RIG_COUNT" ; command cat "$@" ; }
export -f cat
rigMsg='{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"Glob","arguments":{"pattern":"rig-temp.include.sh","path":"'"$MMDAPP"'/source/myx/myx.distro-agents/sh-test/check-fixtures"}}}'
rigGlobWire="$( rigCall 900094 )"
unset -f cat tr rm
rigOf(){ LC_ALL=C grep -cE "^AgentsTools\.(InternMcpRequest|McpToolList)\.include $1\$" "$rigCount" ; }

echo "-- 1. no cat and no tr --"
rigAssert "cat and tr of the request and its tool list" "$( rigOf cat ) $( rigOf tr )" "0 0"
echo "-- 2. control: the answer --"
rigAssert "the answer carries the file's text" "$( case "$rigWire" in (*'for syntax checking in the editor only'*) echo carried ;; (*) echo "other: ${rigWire:0:900}" ;; esac )" carried
echo "-- 3. no rm of a file the call never made --"
## Counted by the file names, which only the request includes use: the caller's file reads empty past the call's own job.
rigAssert "rm of the kill file and the heartbeat stop file" "$( LC_ALL=C awk '/ rm .*(killed[.]|[.]beatstop)/ { rmCount++ ; } END { print rmCount + 0 ; }' "$rigCount" "$rigExecCount" )" "0"
rigAssert "control: execute ran its command" "$( case "$rigExecWire" in (*rig-executed*) echo ran ;; (*) echo "other: ${rigExecWire:0:300}" ;; esac )" ran
rigAssert "control: the request removes its own output file" "$( LC_ALL=C awk '/ rm .*tool[.]900092$/ { rmCount++ ; } END { print rmCount + 0 ; }' "$rigCount" )" "1"
echo "-- 4. a Glob reads no empty error output --"
rigAssert "cat of the Glob's error output" "$( LC_ALL=C awk '/ cat .*glob[.]err/ { catCount++ ; } END { print catCount + 0 ; }' "$rigGlobCount" )" "0"
rigAssert "control: the Glob found its file" "$( case "$rigGlobWire" in (*rig-temp.include.sh*) echo found ;; (*) echo "other: ${rigGlobWire:0:300}" ;; esac )" found

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MCP REQUEST FORK CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'MCP_REQUEST_FORK: OK (%d assertions, offline)\n' "$rigPass"
