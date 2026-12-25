#!/usr/bin/env bash
## A served Wait: the return bound and the progress heartbeat of the myx.distro MCP server.
## Drives a real `--intern-mcp-server --run` over stdio, offline: the only source is a
## file path that never appears, so every wait runs to its bound. Bounds and the beat
## interval are shrunk through their own knobs (MDAT_MCP_WAIT_BOUND,
## MDAT_MCP_WAIT_BOUND_PROGRESS, MDAT_MCP_PROGRESS_SECONDS) so the rig takes seconds.
##   - no progressToken: no frame at all, and the Wait returns by MDAT_MCP_WAIT_BOUND;
##   - a string or a numeric token: notifications/progress frames carrying that token,
##     progress strictly increasing, each one whole JSON-RPC line, none after the result,
##     and the Wait returns by MDAT_MCP_WAIT_BOUND_PROGRESS instead;
##   - the TIMEOUT result is the one line `WAIT-RESULT: TIMEOUT (<s>s) NEXT: run --idle-wait, if you are waiting for new work or a dismissal`.
## Which bound a Wait returned by is read off the whole seconds that line names. A wait runs its
## bound, then the rest of the clock second it began in and the work of its last round, so the
## seconds it reports are the bound or a little more, the more the busier the host: read as
## equal to the bound they failed under load (a 2s bound came back as 3s, a 5s one as 6s). The
## two bounds here are 3s apart, so a reading from one bound up to the other is that bound's.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTool="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
[ -f "$rigTool" ] || { echo "⛔ ERROR: not found at the origin this workspace resolves: $rigTool -- refusing to report a result" >&2 ; exit 1 ; }

. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMcpWaitProgressCheck )" || exit 1
trap '[ -n "${RIG_KEEP:-}" ] || rm -rf -- "$rigTmp"' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )"
mkdir -p "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/skills/magic-coordinator"
printf 'rig\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The two bounds of this rig, in seconds: with no progress token, and with one.
rigBoundSafe=2
rigBoundRaised=5

## One server life: initialize, then one Wait (id 2) whose _meta is the second argument.
rigServe(){ ## scenario name, _meta JSON or empty
	local rigMeta=""
	[ -z "$2" ] || rigMeta=",\"_meta\":$2"
	{
		printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
		printf '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"Wait","arguments":{"sources":"file:%s"}%s}}\n' "$rigTmp/never-there" "$rigMeta"
	} | (
		unset MDAT_MCP_SERVED_MARKER MDAT_SPAWN_AGENT MDAT_HARNESS_WAIT_TIMEOUT MDAT_SPAWN_SESSION_ID
		cd "$rigTmp/ws" && HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
			MDAT_MCP_WAIT_BOUND="$rigBoundSafe" MDAT_MCP_WAIT_BOUND_PROGRESS="$rigBoundRaised" MDAT_MCP_PROGRESS_SECONDS=1 MDAT_WAIT_POLL_SECONDS=1 \
			bash "$rigTool" --intern-mcp-server --run > "$rigTmp/$1.wire" 2> "$rigTmp/$1.err"
	) || :
	grep -q '"id":2,' "$rigTmp/$1.wire" 2>/dev/null || {
		sed 's/^/    /' "$rigTmp/$1.err" >&2
		echo "⛔ ERROR: the server gave no reply to the Wait in scenario $1 -- refusing to report a result" >&2 ; exit 1
	}
}
rigFrames(){ ## scenario name -- how many progress frames
	grep -c '"method":"notifications/progress"' "$rigTmp/$1.wire" | tr -d ' '
}
## The rig has no Slack, so the two default sources (the team channel, the owner DM) stand in WAIT-NEVER-READ beside the one line,
## and the CheckList's own line may stand after them (a Wait adds it on every return).
rigTimeoutLine(){ ## scenario name -- the result text, with its seconds masked
	## The NEXT words depend on the member's CheckList (AgentsHarnessWait.decl.include: `finish your CheckList, then run --idle-wait`
	## while it has open items, `run --idle-wait` otherwise), which is the CheckList's business, not this check's: both forms
	## are the one line, and read here as the plain one. The lines the Wait may add under it -- a source never read, a source
	## in error (the member's default mentions source has no token in this rig), the CheckList's and the background tasks'
	## lines -- are each the Wait's own and pass over; the one line is what is compared.
	LC_ALL=C grep '"id":2,' "$rigTmp/$1.wire" | LC_ALL=C sed -n 's/.*"text":"\(WAIT-RESULT: TIMEOUT ([0-9]*s) NEXT: \(finish your CheckList, then \)\{0,1\}run --idle-wait, if you are waiting for new work or a dismissal\)\(\\nWAIT-NEVER-READ: [^"]*\)*\(\\nWAIT-SOURCE-ERROR: [^"]*\)*\(\\nCHECKLIST: [^"\\]*\)*\(\\nBACKGROUND: [^"\\]*\)*\(\\n\)*".*/\1/p' | LC_ALL=C sed 's/([0-9]*s)/(Ns)/; s/NEXT: finish your CheckList, then run/NEXT: run/'
}
rigWaited(){ ## scenario name -- the seconds the TIMEOUT line names
	LC_ALL=C grep '"id":2,' "$rigTmp/$1.wire" | LC_ALL=C sed -n 's/.*WAIT-RESULT: TIMEOUT (\([0-9]*\)s).*/\1/p'
}
## The bound a Wait returned by: `safe` for a reading from MDAT_MCP_WAIT_BOUND up to the raised
## bound, `raised` for one from MDAT_MCP_WAIT_BOUND_PROGRESS up to as far above it again, and the
## reading itself where it is neither, so a wait that kept no bound, or the other one, is told.
rigBoundOf(){ ## scenario name
	local boundWaited
	boundWaited="$( rigWaited "$1" )"
	case "$boundWaited" in ''|*[!0-9]*) printf 'unread:%s' "$boundWaited" ; return 0 ;; esac
	if [ "$boundWaited" -ge "$rigBoundSafe" ] && [ "$boundWaited" -lt "$rigBoundRaised" ] ; then
		printf 'safe'
	elif [ "$boundWaited" -ge "$rigBoundRaised" ] && [ "$boundWaited" -lt $(( rigBoundRaised + rigBoundRaised - rigBoundSafe )) ] ; then
		printf 'raised'
	else
		printf '%ss' "$boundWaited"
	fi
}
## Every frame on the wire is one whole JSON-RPC line, the progress values strictly rise,
## and nothing follows the result.
rigWireShape(){ ## scenario name
	LC_ALL=C awk '
		!/^\{"jsonrpc":"2\.0",.*\}$/ { badFlag = 1 ; }
		/"id":2,/ { doneFlag = 1 ; next ; }
		/notifications\/progress/ {
			if ( doneFlag ) { badFlag = 1 ; }
			valueText = $0 ; sub(/.*"progress":/, "", valueText) ; sub(/[^0-9].*/, "", valueText)
			if ( valueText + 0 <= lastValue ) { badFlag = 1 ; } ; lastValue = valueText + 0
		}
		END { print ( badFlag ? "broken" : "whole" ) ; }' "$rigTmp/$1.wire"
}

echo "-- no progressToken: no frame, the safe bound --"
rigServe none ""
rigAssert "no progress frame is sent"                         "$( rigFrames none )" 0
rigAssert "the TIMEOUT result is one line"                    "$( rigTimeoutLine none )" "WAIT-RESULT: TIMEOUT (Ns) NEXT: run --idle-wait, if you are waiting for new work or a dismissal"
rigAssert "it returned by MDAT_MCP_WAIT_BOUND (2s)"           "$( rigBoundOf none )" safe
rigAssert "and says nothing of a successful wait in prose"    "$( grep -c 'COMPLETE, SUCCESSFUL' "$rigTmp/none.wire" | tr -d ' ' )" 0

echo "-- a string progressToken: frames, the raised bound --"
rigServe str '{"progressToken":"rig-tok"}'
rigAssert "progress frames are sent while it waits"           "$( [ "$( rigFrames str )" -ge 3 ] && printf yes || printf no )" yes
rigAssert "each carries the token as sent"                    "$( grep -c '"params":{"progressToken":"rig-tok","progress":' "$rigTmp/str.wire" | tr -d ' ' )" "$( rigFrames str )"
rigAssert "whole lines, rising progress, none after the result" "$( rigWireShape str )" whole
rigAssert "it returned by MDAT_MCP_WAIT_BOUND_PROGRESS (5s)"  "$( rigBoundOf str )" raised

echo "-- a numeric progressToken --"
rigServe num '{"progressToken":7}'
rigAssert "frames carry the number unquoted"                  "$( [ "$( grep -c '"progressToken":7,"progress":' "$rigTmp/num.wire" | tr -d ' ' )" -ge 1 ] && printf yes || printf no )" yes
rigAssert "whole lines, rising progress, none after the result" "$( rigWireShape num )" whole

echo "-- a token that is not a JSON string or integer: treated as none --"
rigServe obj '{"progressToken":{"x":1}}'
rigAssert "no progress frame is sent"                         "$( rigFrames obj )" 0
rigAssert "and the safe bound holds"                          "$( rigBoundOf obj )" safe

echo "-- the client goes away mid-wait: the next frame fails, and the call is ended --"
## The wire is closed after two lines (initialize, the first frame; no list_changed is ever sent). With a
## progress bound of 30s, a call that outlived its client would hold the server that long.
rigGoneStart="$( date +%s )"
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	printf '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"Wait","arguments":{"sources":"file:%s"},"_meta":{"progressToken":"rig-gone"}}}\n' "$rigTmp/never-there"
} | (
	unset MDAT_MCP_SERVED_MARKER MDAT_SPAWN_AGENT MDAT_HARNESS_WAIT_TIMEOUT MDAT_SPAWN_SESSION_ID
	cd "$rigTmp/ws" && HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		MDAT_MCP_WAIT_BOUND_PROGRESS=30 MDAT_MCP_PROGRESS_SECONDS=1 MDAT_WAIT_POLL_SECONDS=1 \
		bash "$rigTool" --intern-mcp-server --run 2> "$rigTmp/gone.err"
) | head -n 2 > "$rigTmp/gone.wire"
rigGoneElapsed=$(( $( date +%s ) - rigGoneStart ))
rigAssert "the first frame did reach the client"              "$( grep -c '"progressToken":"rig-gone"' "$rigTmp/gone.wire" | tr -d ' ' )" 1
rigAssert "the call ended well before its 30s bound"          "$( [ "$rigGoneElapsed" -lt 15 ] && printf yes || printf "no-${rigGoneElapsed}s" )" yes

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MCP WAIT PROGRESS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MCP_WAIT_PROGRESS: OK (%d assertions, offline)\n' "$rigPassCount"
