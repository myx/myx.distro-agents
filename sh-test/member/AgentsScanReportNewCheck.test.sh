#!/usr/bin/env bash
## Behavioural check on the lines of a scan report that the view a session was given does not hold (AgentsToolsInputScanReportNew, and the view
## it reads, AgentsToolsInputScanReportView, in AgentsTools.InputScanDef.decl.include). A duty is given the scan as its own cycle left it, so the
## model can tell its own work from news: the lines the view it was given lacks are what it looks at. Held:
##   1. with no kept view, nothing is printed and the exit status says so (1)
##   2. a line added is printed, and only that line
##   3. a line changed is printed as the new text
##   4. a line removed prints nothing, with exit status 0
##   5. a block added prints its lines, in the report's order
##   6. a line the kept view holds once and the report holds twice is printed once
##   7. with the session named, a change to the board item of its own run prints nothing
##   8. two real scans of one duty run: the later one, which only lost the table of spawned sessions, holds nothing new against the earlier
##      one, and the earlier one holds those lines against the later
## Offline: the functions are called alone, with no tool and no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigInclude="$rigOrigin/myx/myx.distro-agents/sh-lib/session/AgentsTools.InputScanDef.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the scan include is not at the origin this workspace resolves: $rigInclude"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScanReportNewCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigKeep(){ ## earlier report, the waiting session ('' for none), the kept view file -- the view of the earlier report, kept as a wait keeps it
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		. "$rigInclude"
		AgentsToolsInputScanReportView "$1" "$2" > "$3" )
}
rigNew(){ ## report, the waiting session ('' for none), the kept view file -- the new lines, then `rc=<status>` on the last line
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		. "$rigInclude"
		AgentsToolsInputScanReportNew "$1" "$2" "$3" ; printf 'rc=%s\n' "$?" ) 2> /dev/null
}
rigOwn="rig-duty-run"

## A report: a heading, then the lines given, one a line.
rigMake(){ ## out file, lines...
	local makeOut="$1"
	shift
	{ printf '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200\n' ; [ $# -eq 0 ] || printf '%s\n' "$@" ; } > "$makeOut"
}
rigMake "$rigTmp/a.md" 'line one' 'line two' '(none)' 'line three'
rigMake "$rigTmp/added.md" 'line one' 'line two' 'line added' '(none)' 'line three'
rigMake "$rigTmp/changed.md" 'line one' 'line 2 changed' '(none)' 'line three'
rigMake "$rigTmp/removed.md" 'line one' '(none)' 'line three'
rigMake "$rigTmp/block.md" 'line one' 'line two' '(none)' 'line three' '## a new block' 'first of the block' 'second of the block'
rigMake "$rigTmp/twice.md" 'line one' 'line two' '(none)' '(none)' 'line three'
rigKeep "$rigTmp/a.md" "" "$rigTmp/a.view"

echo "-- 1. no kept view --"
rigAssert "nothing is printed but the exit status 1"                                       "$( rigNew "$rigTmp/added.md" "" "$rigTmp/never-kept.view" )" "rc=1"
echo "-- 2 to 6. against a kept view --"
rigAssert "the same report: nothing new, exit status 0"                                     "$( rigNew "$rigTmp/a.md" "" "$rigTmp/a.view" )" "rc=0"
rigAssert "a line added: that line"                                                         "$( rigNew "$rigTmp/added.md" "" "$rigTmp/a.view" | tr '\n' '|' )" "line added|rc=0|"
rigAssert "a line changed: the new text"                                                    "$( rigNew "$rigTmp/changed.md" "" "$rigTmp/a.view" | tr '\n' '|' )" "line 2 changed|rc=0|"
rigAssert "a line removed: nothing, exit status 0"                                          "$( rigNew "$rigTmp/removed.md" "" "$rigTmp/a.view" )" "rc=0"
rigAssert "a block added: its lines, in the report's order"                                 "$( rigNew "$rigTmp/block.md" "" "$rigTmp/a.view" | tr '\n' '|' )" "## a new block|first of the block|second of the block|rc=0|"
rigAssert "a line the view holds once and the report twice: printed once"                   "$( rigNew "$rigTmp/twice.md" "" "$rigTmp/a.view" | tr '\n' '|' )" "(none)|rc=0|"

echo "-- 7. the own item of the waiting session --"
rigOwnReport(){ ## out file, the own item's status, another line
	{
		printf '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200\n\n## running/dispatch-20261026T1000Z-rig-own.md\nsession-id: %s\nstatus: %s\n\n## recheck dates due\n\n- running/dispatch-20261026T1000Z-rig-own.md recheck-date %s\n%s\n' "$rigOwn" "$2" "$2" "$3"
	} > "$1"
}
rigOwnReport "$rigTmp/own1.md" started "other line"
rigOwnReport "$rigTmp/own2.md" finished "other line"
rigOwnReport "$rigTmp/own3.md" finished "other line changed"
rigKeep "$rigTmp/own1.md" "$rigOwn" "$rigTmp/own1.view"
rigAssert "the own item changed, the session named: nothing new"                            "$( rigNew "$rigTmp/own2.md" "$rigOwn" "$rigTmp/own1.view" )" "rc=0"
rigAssert "the own item changed and another line: only the other line"                      "$( rigNew "$rigTmp/own3.md" "$rigOwn" "$rigTmp/own1.view" | tr '\n' '|' )" "other line changed|rc=0|"

echo "-- 8. two real scans of one duty run --"
## The scans as the wait returned them to a duty, trimmed to the heading, the table of spawned sessions and the board digest; the paths and the host are the rig's.
rigWake1(){ cat << 'RIG_WAKE_ONE'
# Work duty input scan: magic-coordinator, taken 2026-11-30 12:11 +0200
## spawned sessions

registry: /rig/ws/ws/.local/agents/spawned-sessions.registry -- rebuilt by this scan
this-host: rig-host
this-workspace: ws
columns: tracking-name session-id parent-spawn-id host owner status exit-code spawn-id agent-log-thread session-thread workspace live state
live and state: measured/derived during this scan and NOT stored in the registry file, which has the eleven columns before them. live is a process of this host that runs as the spawn: the value of its own --session-id or --resume argument is the spawn-id, matched whole, or it is the process the spawn's record names as the one its launch started, still living; an id standing anywhere else on a command line is no run. live reads running, gone (no such process here), remote (the record names another host) or unknown (it names no host or no run). state is thinking/tool/waiting/idling/busy/paused for a run whose live is running, else parked/failed/finished/unclosed (starting, and waiting for a gone run with an open ask, as before) -- failed and finished are read straight from status and stand regardless of live.

24e1926f-7c12-447d-9471-7e9ebbf19515 24e1926f-7c12-447d-9471-7e9ebbf19515 none rig-host magic-coordinator spawn-started - 24e1926f-7c12-447d-9471-7e9ebbf19515 CRIGTRACK:1760000000.000101 - ws gone starting
rig-run-done rig-run-done - - magic-developer spawn-succeeded 0 rig-run-done - - - unknown finished

Compare these rows against the board `running/` items before acting on either: a row whose status is still started with no live process and no open ask is state unclosed, a row whose live is running is busy, a row on another host reads live remote, and a `running/` item whose session appears in no row has no spawn record behind it at all.
## board digest

## Board Items
scope: board/<state>/*.md -- pending|running|review|blocked|parked, all types, any owner, tree: /rig/ws/data/board

## blocked/task-20261130T095927Z-rig-item-x.md
title: Item X
type: task
owner: magic-developer
condition: waits for run rig-run-done to be closed and accepted
handler-routine (resolved): magic-team.verify.routine.md (default)

## running/dispatch-20261130T100038Z-spawn-proxy-86092-24e1926f.md
title: Spawn-proxy dispatch: magic-coordinator
type: dispatch
owner: magic-coordinator
outcome: no-action
execution-receipt: no-action:own-dispatch-in-flight
session-id: 24e1926f-7c12-447d-9471-7e9ebbf19515
started-at: 2026-11-30 12:00 +0200
status: dispatch-started
handler-routine (resolved): - (default)
held (by magic-coordinator (24e1926f-7c12-447d-9471-7e9ebbf19515))
tokens-total: in=4363582 cache-read=0 cache-write=0 out=19967


## recheck dates due

- running/dispatch-20261130T100038Z-spawn-proxy-86092-24e1926f.md recheck-date - last-round-at -
- blocked/task-20261130T095927Z-rig-item-x.md recheck-date - last-round-at -

## board dependencies (recomputed 2026-11-30T09:59:58Z)

cycles: none
must happen first: 
waiting (item <- blockers still on the board):
- none
blocked with no blocker on the board: 
blocked with no recorded edge: task-20261130T095927Z-rig-item-x
independent: 0

RIG_WAKE_ONE
}
rigWake2(){ cat << 'RIG_WAKE_TWO'
# Work duty input scan: magic-coordinator, taken 2026-11-30 12:27 +0200
## spawned sessions

registry: /rig/ws/ws/.local/agents/spawned-sessions.registry -- rebuilt by this scan
this-host: rig-host
this-workspace: ws
## board digest

## Board Items
scope: board/<state>/*.md -- pending|running|review|blocked|parked, all types, any owner, tree: /rig/ws/data/board

## blocked/task-20261130T095927Z-rig-item-x.md
title: Item X
type: task
owner: magic-developer
condition: waits for run rig-run-done to be closed and accepted
handler-routine (resolved): magic-team.verify.routine.md (default)

## running/dispatch-20261130T100038Z-spawn-proxy-86092-24e1926f.md
title: Spawn-proxy dispatch: magic-coordinator
type: dispatch
owner: magic-coordinator
outcome: no-action
execution-receipt: no-action:own-dispatch-in-flight
session-id: 24e1926f-7c12-447d-9471-7e9ebbf19515
started-at: 2026-11-30 12:00 +0200
status: dispatch-started
handler-routine (resolved): - (default)
held (by magic-coordinator (24e1926f-7c12-447d-9471-7e9ebbf19515))
tokens-total: in=7977755 cache-read=0 cache-write=0 out=47824


## recheck dates due

- running/dispatch-20261130T100038Z-spawn-proxy-86092-24e1926f.md recheck-date - last-round-at -
- blocked/task-20261130T095927Z-rig-item-x.md recheck-date - last-round-at -

## board dependencies (recomputed 2026-11-30T09:59:58Z)

cycles: none
must happen first: 
waiting (item <- blockers still on the board):
- none
blocked with no blocker on the board: 
blocked with no recorded edge: task-20261130T095927Z-rig-item-x
independent: 0

RIG_WAKE_TWO
}
rigWake1 > "$rigTmp/wake-1.md"
rigWake2 > "$rigTmp/wake-2.md"
rigDutyRun="24e1926f-7c12-447d-9471-7e9ebbf19515"
rigKeep "$rigTmp/wake-1.md" "$rigDutyRun" "$rigTmp/wake-1.view"
rigKeep "$rigTmp/wake-2.md" "$rigDutyRun" "$rigTmp/wake-2.view"
rigAssert "control: the two scans are not the same report"                                  "$( cmp -s "$rigTmp/wake-1.md" "$rigTmp/wake-2.md" && printf same || printf differs )" differs
rigAssert "the later scan, which only lost lines, holds nothing new against the earlier one" "$( rigNew "$rigTmp/wake-2.md" "$rigDutyRun" "$rigTmp/wake-1.view" )" "rc=0"
rigAssert "the earlier scan against the later one: the four lines of the table of spawned sessions" "$( rigNew "$rigTmp/wake-1.md" "$rigDutyRun" "$rigTmp/wake-2.view" | grep -c -v '^rc=' )" 4

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCAN REPORT NEW CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SCAN_REPORT_NEW: OK (%d assertions, offline)\n' "$rigPassCount"
