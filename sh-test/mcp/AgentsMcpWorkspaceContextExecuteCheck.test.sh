#!/usr/bin/env bash
## WorkspaceContextExecute is served over MCP as the same tool the harness serves: a real `--intern-mcp-server --run` over stdio, offline, answers a call with
## the combined stdout and stderr of the script, its exit status, the workspace context of the named workspace, its own timeout, and a refusal of a relative workspace.
## With a session in its environment the call is a task underneath: background returns at once with TASK-ID=process-N, a quick call returns its own output, and the timeout with timeout_action kill ends the script and says so.
## Bash stays unserved, as the control that the same server still refuses what it must.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
[ -f "$rigTool" ] || { echo "⛔ ERROR: not found at the origin this workspace resolves: $rigTool -- refusing to report a result" >&2 ; exit 1 ; }

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMcpWorkspaceContextExecuteCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )"
## Whatever a returned task left running is ended on the way out.
trap 'pkill -TERM -f "$rigTmp" 2> /dev/null ; sleep 0.3 ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/.local" "$rigTmp/other/.local" "$rigTmp/task/.local/temp"
rigWire="$rigTmp/wire"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCall(){ ## id, tool, arguments -- one tools/call request line
	printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"%s","arguments":%s}}\n' "$1" "$2" "$3"
}
rigAnswer(){ ## id -- the answer carrying that id
	LC_ALL=C grep "\"id\":$1," "$rigWire" 2> /dev/null || :
}
rigAwait(){ ## id -- until that answer is on the wire, 30 s at most
	rigWaited=0
	until [ -n "$( rigAnswer "$1" )" ] ; do
		rigWaited=$(( rigWaited + 1 ))
		[ "$rigWaited" -le 150 ] || return 0
		sleep 0.2
	done
}
rigHolds(){ ## id, fixed text -- yes when that answer holds it
	rigAnswer "$1" | grep -q -F -- "$2" && printf yes || printf no
}

{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	printf '%s\n' '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
	rigAwait 2
	rigCall 11 WorkspaceContextExecute '{"command":"echo here:$MMDAPP ; echo err-line >&2 ; exit 3"}'
	rigAwait 11
	rigCall 12 WorkspaceContextExecute '{"command":"echo there:$MMDAPP","workspace":"'"$rigTmp"'/other"}'
	rigAwait 12
	rigCall 13 WorkspaceContextExecute '{"command":"true","workspace":"relative/path"}'
	rigAwait 13
	rigCall 14 WorkspaceContextExecute '{"command":"sleep 20","timeout":1}'
	rigAwait 14
	rigCall 15 Bash '{"command":"true"}'
	rigAwait 15
} | env -u MDAT_SPAWN_SESSION_ID MDAT_TOOL_TASK_OFF=yes MMDAPP="$rigTmp" MDLT_ORIGIN="$MDLT_ORIGIN" \
	bash "$rigTool" --intern-mcp-server --run > "$rigTmp/wire" 2> "$rigTmp/err" || :

## The same tool under a session: its own task window, background and kill.
rigWire="$rigTmp/wire2"
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	rigCall 21 WorkspaceContextExecute '{"command":"echo quick-out"}'
	rigAwait 21
	rigCall 22 WorkspaceContextExecute '{"command":"sleep 25","background":true}'
	rigAwait 22
	rigCall 23 WorkspaceContextExecute '{"command":"echo partial ; sleep 25","timeout":1,"timeout_action":"kill"}'
	rigAwait 23
	## A script that outlives the TERM keeps its tool waiting while the task ends it: the output must survive that too.
	rigCall 24 WorkspaceContextExecute '{"command":"trap \"\" TERM ; echo held-out ; sleep 24","timeout":3,"timeout_action":"kill"}'
	rigAwait 24
} | ( cd "$rigTmp/task" && env -i HOME="$rigTmp" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/task" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID=rig-wce-task MDAT_TOOL_TASK_CEILING=60 \
	bash "$rigTool" --intern-mcp-server --run > "$rigTmp/wire2" 2> "$rigTmp/err2" ) || :
rigWire="$rigTmp/wire"

[ -n "$( rigAnswer 2 )" ] || { echo "⛔ ERROR: the server answered no tools/list -- refusing to report a result" >&2 ; sed 's/^/    /' "$rigTmp/err" >&2 ; exit 1 ; }

echo "-- listed and called as the harness's own tool --"
rigAssert "tools/list names WorkspaceContextExecute with its command, workspace and timeout" \
	"$( rigAnswer 2 | grep -c -F '{"name":"WorkspaceContextExecute","description":"Run a shell script with the myx.distro workspace context already established' )" "1"
rigAssert "a call runs the script in the server's workspace: MMDAPP is the fixture" "$( rigHolds 11 "here:$rigTmp" )" yes
rigAssert "stderr is part of the answer" "$( rigHolds 11 'err-line' )" yes
rigAssert "the exit status is part of the answer" "$( rigHolds 11 '(exit status 3)' )" yes
rigAssert "a named workspace is the one the script runs in: MMDAPP is that workspace" "$( rigHolds 12 "there:$rigTmp/other" )" yes
rigAssert "a relative workspace is refused and nothing runs" "$( rigHolds 13 'workspace must be an absolute path' )" yes
rigAssert "the tool's own timeout ends the script and says so" "$( rigHolds 14 'TIMED OUT after 1 seconds' )" yes
rigWire="$rigTmp/wire2"
echo "-- under a session: a task underneath --"
rigAssert "a quick call returns its own output with no task" "$( rigHolds 21 'quick-out' ):$( rigHolds 21 'TASK-ID' )" "yes:no"
rigAssert "background returns at once as a task" "$( rigHolds 22 'TASK-ID=process-' )" yes
rigAssert "timeout with timeout_action kill ends the script and says so" "$( rigHolds 23 'partial' ):$( rigHolds 23 'was ended at your timeout of 1s' )" "yes:yes"
rigAssert "and keeps what a script that ignores TERM had written" "$( rigHolds 24 'held-out' ):$( rigHolds 24 'was ended at your timeout of 3s' )" "yes:yes"
rigWire="$rigTmp/wire"
echo "-- control: Bash stays refused --"
rigAssert "Bash is refused with its own message" "$( rigHolds 15 'Bash is not served by this server' )" yes

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MCP WORKSPACE CONTEXT EXECUTE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	sed 's/^/    err: /' "$rigTmp/err" | head -n 20 >&2
	exit 1
fi
printf 'MCP_WORKSPACE_CONTEXT_EXECUTE: OK (%d assertions, offline)\n' "$rigPassCount"
