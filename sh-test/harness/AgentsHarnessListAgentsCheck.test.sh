#!/usr/bin/env bash
## Behavioural check on the ListAgents tool (3329): it lists from the spawn sandbox
## registry, not the board. An empty sandbox is a row with no session record; a record
## on this host is running while a process runs as it, its own --session-id word, in a process
## list of this rig's own (a ps first on PATH lists the rig's runs only), and gone after;
## another host's record is remote; no MMDAPP is a stated ERROR, never an empty list.
## Served through --intern-tool; every run goes through one `env -i` whose child refuses
## to start outside this rig's mktemp tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHarness="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found: $rigHarness"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessListAgentsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
## THE RIG'S OWN PROCESS LIST. A spawn is found running by a process list read from the host
## (ps -A). A rig that read the real one would take whatever command line of this host holds
## one of its ids for a run of its own, and another copy of this check for its own. So the ps
## first on PATH answers the whole-host listing from the rig's own list, beside it, one
## `<pid> <command line>` line a process, and hands every other call to the real ps.
mkdir -p "$rigTmp/bin"
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
cat > "$rigTmp/bin/ps" <<'RIGPS'
#!/bin/sh
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "${0%/*}/../ps.list" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "${0%/*}/../ps.list" 2> /dev/null ;;
		esac
		exit 0
	;;
esac
exec "${0%/*}/ps.real" "$@"
RIGPS
chmod +x "$rigTmp/bin/ps"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigWs="$rigTmp/ws"
rigSpawned="$rigWs/.local/agents/spawned"
rigThisHost="$( hostname -s 2>/dev/null || echo unknown )"
rigSession="rig-sess-$$-live"
mkdir -p "$rigSpawned/rig-empty/input"
rigRecord(){ ## tracking name, session id, host, status (default started)
	mkdir -p "$rigSpawned/$1/input"
	## spawn-id, not just session-id: liveness is matched on spawn-id since the
	## id split, and a lone spawn's own spawn-id equals its session-id, the same
	## shape this fixture already gives session-id. Missing this made every row
	## read unknown regardless of a real live process.
	printf -- '---\nsession-id: %s\nspawn-id: %s\ntracking-name: %s\nhost: %s\nowner: rig-member\nstatus: %s\n---\n' "$2" "$2" "$1" "$3" "${4:-started}" > "$rigSpawned/$1/$2.spawn.md"
	rm -f "$rigWs/.local/agents"/spawned-sessions.render.*
}
rigRecord rig-local "$rigSession" "$rigThisHost"
rigRecord rig-remote rig-sess-remote rig-elsewhere
## A board item the old lister would have read; the registry lister must not need it.
rigOwnerData="$rigWs/data" rigOwnerBoardWrite running "dispatch-rig-board-only.md" -- '---\nstatus: dispatch-started\n---\n'

## A ready row: a live run in its Wait (its process here, its activity mark `tool Wait`, S27.4), with an open ask against
## its session. Waiting is a live run's activity: a started record with no process is no waiting run.
## and a finished row (status written by AgentsToolsSpawnProxyCloseSandbox on close),
## for the running/waiting/finished state filter proof below.
rigRecord rig-waiting rig-sess-waiting "$rigThisHost"
mkdir -p "$rigWs/.local/agents/sessions/rig-sess-waiting" && printf '2026-10-19T10:05:00Z 1 tool Wait\n' > "$rigWs/.local/agents/sessions/rig-sess-waiting/activity"
mkdir -p "$rigWs/.local/agents/pending"
printf -- '---\nsession-id: rig-sess-waiting\nowner: rig-member\nstatus: reply-pending\nblocked-on: -\ncommunication-channel-id: -\n---\n' > "$rigWs/.local/agents/pending/rig-ask-waiting.md"
rigRecord rig-finished rig-sess-finished "$rigThisHost" spawn-succeeded

rigList(){ ## result file, then env assignments for this call -- reads $rigListBody (default {}) as the tool argument JSON
	local listOut="$1" listBody='{}' ; shift
	[ -z "${rigListBody:-}" ] || listBody="$rigListBody"
	printf '%s' "$listBody" | env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigWs/data" \
		HARNESS_PROVIDER_NAME=rig HARNESS_SELF_NAME=rig RIG_TMP="$rigTmp" RIG_HARNESS="$rigHarness" "$@" \
		bash -c '
			[ -z "${MMDAPP:-}" ] || case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			cd "$RIG_TMP" && exec bash "$RIG_HARNESS" --intern-tool ListAgents --access-read-root "$RIG_TMP"
		' > "$listOut" 2> "$listOut.err"
}
rigRow(){ ## result file, tracking name -- that row's live column, or none
	## live is second-to-last: state (section 12) was appended after it, so the
	## column this rig actually asserts on moved from the last field to $(NF-1).
	awk -v wantName="$2" '$1 == wantName { print $(NF-1) ; foundFlag = 1 ; } END { if ( ! foundFlag ) print "no-row" ; }' "$1"
}
rigState(){ ## result file, tracking name -- that row's own state column, or none
	awk -v wantName="$2" '$1 == wantName { print $NF ; foundFlag = 1 ; } END { if ( ! foundFlag ) print "no-row" ; }' "$1"
}
rigHasSession(){ ## result file, session id -- yes or no, for the sessions view
	awk -v wantSession="$2" '$1 == wantSession { foundFlag = 1 ; } END { print ( foundFlag ? "yes" : "no" ) ; }' "$1"
}

echo "-- with a live process that runs as the session id --"
printf '900001 rig-run --session-id %s\n900002 rig-run --session-id rig-sess-waiting\n' "$rigSession" > "$rigTmp/ps.list"
rigList "$rigTmp/l1" MMDAPP="$rigWs"
## Full row, all thirteen fields: the empty-sandbox row's own columns, then
	## live (unknown, since it carries no spawn-id at all) and state
	## (unclosed: not finished, not running/remote, no open ask to wait on).
	rigAssert "an empty sandbox is listed with no session record" "$( grep -c -x 'rig-empty - - - - no-session-record - - - - - unknown unclosed' "$rigTmp/l1" || : )" 1
rigAssert "this host's record with its process is running" "$( rigRow "$rigTmp/l1" rig-local )" running
rigAssert "another host's record is remote"            "$( rigRow "$rigTmp/l1" rig-remote )" remote
rigAssert "a board item alone is not a listed session" "$( rigRow "$rigTmp/l1" dispatch-rig-board-only.md )" no-row

echo "-- state filter: running keeps ready, ready and finished stay exact --"
rigListBody='{"state":"running"}'
rigList "$rigTmp/lRunning" MMDAPP="$rigWs"
rigListBody='{"state":"ready"}'
rigList "$rigTmp/lWaiting" MMDAPP="$rigWs"
rigListBody='{"state":"finished"}'
rigList "$rigTmp/lFinished" MMDAPP="$rigWs"
rigListBody=""
rigAssert "running keeps the row with a process: it reads thinking" "$( rigState "$rigTmp/lRunning" rig-local )" thinking
rigAssert "running also keeps the ready row"               "$( rigState "$rigTmp/lRunning" rig-waiting )" ready
rigAssert "running drops the finished row"                 "$( rigState "$rigTmp/lRunning" rig-finished )" no-row
rigAssert "ready keeps only the ready row"                 "$( rigState "$rigTmp/lWaiting" rig-waiting )" ready
rigAssert "ready drops the running row"                    "$( rigState "$rigTmp/lWaiting" rig-local )" no-row
rigAssert "finished keeps only the finished row"           "$( rigState "$rigTmp/lFinished" rig-finished )" finished
rigAssert "finished drops the running row"                 "$( rigState "$rigTmp/lFinished" rig-local )" no-row

echo "-- sessions view: same three, running keeps the ready session too --"
rigListBody='{"view":"sessions"}'
rigList "$rigTmp/sAll" MMDAPP="$rigWs"
rigListBody='{"view":"sessions","state":"running"}'
rigList "$rigTmp/sRunning" MMDAPP="$rigWs"
rigListBody='{"view":"sessions","state":"ready"}'
rigList "$rigTmp/sWaiting" MMDAPP="$rigWs"
rigListBody='{"view":"sessions","state":"finished"}'
rigList "$rigTmp/sFinished" MMDAPP="$rigWs"
rigListBody=""
rigAssert "sessions view lists the running session"        "$( rigHasSession "$rigTmp/sAll" "$rigSession" )" yes
rigAssert "sessions view lists the waiting session"        "$( rigHasSession "$rigTmp/sAll" rig-sess-waiting )" yes
rigAssert "sessions view lists the finished session"       "$( rigHasSession "$rigTmp/sAll" rig-sess-finished )" yes
rigAssert "sessions running keeps the running session"     "$( rigHasSession "$rigTmp/sRunning" "$rigSession" )" yes
rigAssert "sessions running also keeps the waiting one"    "$( rigHasSession "$rigTmp/sRunning" rig-sess-waiting )" yes
rigAssert "sessions running drops the finished session"    "$( rigHasSession "$rigTmp/sRunning" rig-sess-finished )" no
rigAssert "sessions ready keeps only the ready one"        "$( rigHasSession "$rigTmp/sWaiting" rig-sess-waiting )" yes
rigAssert "sessions ready drops the running session"       "$( rigHasSession "$rigTmp/sWaiting" "$rigSession" )" no
rigAssert "sessions finished keeps only the finished one"  "$( rigHasSession "$rigTmp/sFinished" rig-sess-finished )" yes
rigAssert "sessions finished drops the running session"    "$( rigHasSession "$rigTmp/sFinished" "$rigSession" )" no

echo "-- a run that failed: state failed, and the reason kept beside its record --"
rigRecord rig-failed rig-sess-failed "$rigThisHost" spawn-failed
printf 'the model refused the call\nno second line is printed\n' > "$rigSpawned/rig-failed/rig-sess-failed.refused"
rigRecord rig-failed-quiet rig-sess-failed-quiet "$rigThisHost" spawn-failed
rigList "$rigTmp/lFailed" MMDAPP="$rigWs"
rigListBody='{"state":"failed"}'
rigList "$rigTmp/lFailedOnly" MMDAPP="$rigWs"
rigListBody=""
rigAssert "a run that failed reads failed, never finished" "$( rigState "$rigTmp/lFailed" rig-failed )" failed
rigAssert "its reason is printed under its row, first line only" "$( grep -c -x 'reason: the model refused the call' "$rigTmp/lFailed" || : ) $( grep -c 'no second line is printed' "$rigTmp/lFailed" || : )" "1 0"
rigAssert "the one failed run that kept a reason is the one that prints it" "$( grep -c '^reason: ' "$rigTmp/lFailed" || : )" 1
rigAssert "the state filter failed keeps it, and drops a finished row" "$( rigState "$rigTmp/lFailedOnly" rig-failed ) $( rigState "$rigTmp/lFailedOnly" rig-finished )" "failed no-row"

echo "-- after the process ends --"
: > "$rigTmp/ps.list"
rm -f "$rigWs/.local/temp/ps-args.txt" "$rigWs/.local/agents"/spawned-sessions.render.*
## A liveness reading is served as measured for AGENTS_LIVENESS_TTL seconds (S23.6): drop the caches so this listing measures again.
rigList "$rigTmp/l2" MMDAPP="$rigWs" AGENTS_LIVENESS_TTL=0
rigAssert "the same record is gone"                    "$( rigRow "$rigTmp/l2" rig-local )" gone

echo "-- control: no MMDAPP --"
rigList "$rigTmp/l3"
## The harness itself refuses first, where it has no workspace to keep its scratch in.
rigAssert "it is a stated ERROR"                       "$( grep -c -E '^ERROR: (MMDAPP is not set in this process|no workspace to keep the scratch of this call in -- MMDAPP names none)' "$rigTmp/l3" || : )" 1
rigAssert "and never an empty list"                    "$( grep -c '^## spawned sessions' "$rigTmp/l3" || : )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ LIST AGENTS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_LIST_AGENTS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
