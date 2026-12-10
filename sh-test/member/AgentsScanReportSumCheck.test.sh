#!/usr/bin/env bash
## Check on the sum a scan report is compared by (AgentsToolsInputScanReportSum, AgentsTools.InputScanDef.include): a wait on a scan wakes where the sum differs from the one the session was last given, so the sum leaves out what changes without news.
## Held: the minute of the heading and the token counters are left out; a body line, another member's heading or a board line is summed; of a duty's inbox only its inquiries are summed; blank lines are no change; with the session named, its own row of the spawned-sessions table and its own board block are left out; the time of the dependencies heading is left out; the view of a report is the text the sum is the checksum of.
## Offline: the function is called alone, with no tool and no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
for rigInclude in "$rigOrigin/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InputScanDef.include ; do break ; done
[ -f "$rigInclude" ] || { echo "⛔ ERROR: the scan include is not at the origin this workspace resolves: $rigInclude -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScanReportSumCheck )" || exit 1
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
( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin" ; . "$rigInclude" || exit 99 ; type AgentsToolsInputScanReportSum > /dev/null ) || { echo "⛔ ERROR: the sum of a scan report did not load from $rigInclude -- refusing to report a result" >&2 ; exit 1 ; }
rigSumOf(){ ## report file, the waiting session (optional) -- its sum by the one rule
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		. "$rigInclude" || exit 99
		AgentsToolsInputScanReportSum "$1" "${2:-}" )
}
rigTokens='tokens: in=100 cache-read=200 cache-write=30 out=4'
rigBody='title: Item X'

printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' "$rigTokens" "$rigBody" > "$rigTmp/base.md"
printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:07 +0200' "$rigTokens" "$rigBody" > "$rigTmp/minute.md"
printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' '# Work duty input scan: magic-coordinator, taken 2026-10-27 09:30 +0000' "$rigTokens" "$rigBody" > "$rigTmp/day.md"
printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' 'tokens: in=999 cache-read=888 cache-write=77 out=6' "$rigBody" > "$rigTmp/tokens.md"
printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' "$rigTokens" 'title: Item Y' > "$rigTmp/body.md"
printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' '# Work duty input scan: magic-devops, taken 2026-10-26 14:00 +0200' "$rigTokens" "$rigBody" > "$rigTmp/member.md"
printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' "$rigTokens" 'note: the scan was taken 2026-10-26 14:00 +0200' > "$rigTmp/like.md"
printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' "$rigTokens" 'note: the scan was taken 2026-10-26 14:07 +0200' > "$rigTmp/like2.md"

echo "-- the minute of the heading --"
rigAssert "a report taken seven minutes later, the same otherwise: the same sum"       "$( [ "$( rigSumOf "$rigTmp/base.md" )" = "$( rigSumOf "$rigTmp/minute.md" )" ] && printf same || printf differs )" same
rigAssert "a report taken the next day in another zone, the same otherwise: the same sum" "$( [ "$( rigSumOf "$rigTmp/base.md" )" = "$( rigSumOf "$rigTmp/day.md" )" ] && printf same || printf differs )" same
echo "-- the token counters --"
rigAssert "other token counters, the same otherwise: the same sum"                     "$( [ "$( rigSumOf "$rigTmp/base.md" )" = "$( rigSumOf "$rigTmp/tokens.md" )" ] && printf same || printf differs )" same
echo "-- the body --"
rigAssert "another line in the body: another sum"                                      "$( [ "$( rigSumOf "$rigTmp/base.md" )" = "$( rigSumOf "$rigTmp/body.md" )" ] && printf same || printf differs )" differs
echo "-- only the heading's own time is left out --"
rigAssert "the heading of another member: another sum"                                 "$( [ "$( rigSumOf "$rigTmp/base.md" )" = "$( rigSumOf "$rigTmp/member.md" )" ] && printf same || printf differs )" differs
rigAssert "a body line that names a time is summed: another time, another sum"         "$( [ "$( rigSumOf "$rigTmp/like.md" )" = "$( rigSumOf "$rigTmp/like2.md" )" ] && printf same || printf differs )" differs

## A duty's report as the coordinator's scan gives it: its own state note whole, then the board, then the inbox in four sections, an item a line.
rigDuty(){ ## out file, the note's state, a line of the note's body, the inquiry section, the reflections, the notes, the others, a board line
	{
		printf '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200\n\n'
		printf '## inbox/note-20261020T000000Z-work-duty-state-and-lock.md\ntype: note\nstate: %s\nrecheck-date: 2026-10-26 14:00 +0000\nbody-lines: 4\n\n# note-20261020T000000Z-work-duty-state-and-lock\n## Round 1\n%s\n\n' "$2" "$3"
		printf '## board digest\n%s\n\n## Inbox: items not yet processed\n\n' "$8"
		printf '## Active Inbox Inquiry Items\nscope: inboxes/magic-coordinator/ -- its incoming items, none processed\ncap: 64\n\n%s\n\n' "$4"
		printf '## Current Inbox Reflections\nscope: inboxes/magic-coordinator/ -- its incoming items, none processed\ncap: 5\n\n%s\n\n' "$5"
		printf '## Current Inbox Notes\nscope: inboxes/magic-coordinator/ -- its incoming items, none processed\ncap: 64\n\n%s\n\n' "$6"
		printf '## Other Inbox Items\nscope: inboxes/magic-coordinator/ -- its incoming items, none processed\ncap: 64\n\n%s\n\n-- (end of scan) --\n' "$7"
	} > "$1"
}
rigHandle='inbox items: handle each item, then trash it with --trash-inbox-item, or --mark-inbox-processed where the record must stay. An item that is no inquiry may stay with a stated reason. An inquiry never stays: it leaves the inbox answered with --answer-inbox-inquiry, placed on a board item that names it, marked with its reason where it is routed on, or trashed.'
printf -v rigNoInq '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' 'Active Inbox Inquiry Items' 1 inquiry ; printf -v rigNoRef '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' 'Current Inbox Reflections' 1 reflection
printf -v rigNoNote '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' 'Current Inbox Notes' 1 note ; printf -v rigNoOther '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' 'Other Inbox Items' 1 other
rigDuty "$rigTmp/duty.md"        work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-state.md"  work-duty-finished 'cycle two, with a line more than cycle one had' "$rigNoInq" "$rigNoRef" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-ref.md"    work-duty-running  'cycle one' "$rigNoInq" "$( printf -- '- inbox/%s | from magic-librarian | 2026-10-26 13:00 +0200 | # Rig item\n\n%s' reflection-20261026T1200Z-rig.md "$rigHandle" )" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-note.md"   work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$( printf -- '- inbox/%s | from magic-librarian | 2026-10-26 13:00 +0200 | # Rig item\n\n%s' note-20260812T231137Z-sweep-state.md "$rigHandle" )" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-other.md"  work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$rigNoNote" "$( printf -- '- inbox/%s | from magic-librarian | 2026-10-26 13:00 +0200 | # Rig item\n\n%s' memo-20261026T1200Z-rig.md "$rigHandle" )" "$rigBody"
## A member's lean notes: one line each, the section ending on the call that reads one (the whole block of a note new since the previous scan is held in the blocks case below).
rigDuty "$rigTmp/duty-lean.md"   work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "- inbox/note-20261026T1200Z-rig.md | from magic-librarian | 2026-10-26 13:00 +0200 | # Rig note
- inbox/note-20261026T1100Z-rig.md | from magic-librarian | 2026-10-26 12:00 +0200 | # Rig older note

$rigHandle

Each note is one line: file name, sender, date and first body line. A note is read with --get-inbox-item <file name>." "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-count.md"  work-duty-running  'cycle one' "$( printf '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' 'Active Inbox Inquiry Items' 4 inquiry )" "$( printf '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' 'Current Inbox Reflections' 4 reflection )" "$( printf '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' 'Current Inbox Notes' 4 note )" "$( printf '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' 'Other Inbox Items' 4 other )" "$rigBody"
rigDuty "$rigTmp/duty-inq.md"    work-duty-running  'cycle one' "$( printf -- '- inbox/%s | from magic-librarian | 2026-10-26 13:00 +0200 | # Rig item\n\n%s' inquiry-20261026T1200Z-which-state.md "$rigHandle" )" "$rigNoRef" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-inq2.md"   work-duty-running  'cycle one' "$( printf -- '- inbox/%s | from magic-librarian | 2026-10-26 13:00 +0200 | # Rig item\n\n%s' inquiry-20261026T1300Z-who-owns.md "$rigHandle" )" "$rigNoRef" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-board.md"  work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$rigNoNote" "$rigNoOther" 'title: Item Y'

echo "-- of a duty's inbox only its inquiries are summed --"
rigAssert "its own state note rewritten, with another state and body: the same sum"   "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-state.md" )" ] && printf same || printf differs )" same
rigAssert "a reflection listed: the same sum"                                         "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-ref.md" )" ] && printf same || printf differs )" same
rigAssert "a note listed: the same sum"                                               "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-note.md" )" ] && printf same || printf differs )" same
rigAssert "a document of another kind listed: the same sum"                           "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-other.md" )" ] && printf same || printf differs )" same
rigAssert "notes listed one line each, with the call that reads one: the same sum"    "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-lean.md" )" ] && printf same || printf differs )" same
rigAssert "another count of items scanned, no inquiry among them: the same sum"       "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-count.md" )" ] && printf same || printf differs )" same
echo "-- an inquiry, and the board, are summed --"
rigAssert "an inquiry listed: another sum"                                            "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-inq.md" )" ] && printf same || printf differs )" differs
rigAssert "another inquiry in its place: another sum"                                 "$( [ "$( rigSumOf "$rigTmp/duty-inq.md" )" = "$( rigSumOf "$rigTmp/duty-inq2.md" )" ] && printf same || printf differs )" differs
rigAssert "another line of the board: another sum"                                    "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-board.md" )" ] && printf same || printf differs )" differs
echo "-- the rule is the duty report's alone --"
LC_ALL=C sed '1s/.*/# Another input scan: magic-coordinator/' "$rigTmp/duty.md" > "$rigTmp/plain.md"
LC_ALL=C sed '1s/.*/# Another input scan: magic-coordinator/' "$rigTmp/duty-note.md" > "$rigTmp/plain-note.md"
rigAssert "under another heading a listed note gives another sum"                     "$( [ "$( rigSumOf "$rigTmp/plain.md" )" = "$( rigSumOf "$rigTmp/plain-note.md" )" ] && printf same || printf differs )" differs
echo "-- inbox items shown as blocks --"
## A member's scan shows each item as a block: its heading, its header lines up to the count of its body lines, then that many lines.
rigBlocks(){ ## out file, a body line of the note, a body line of the inquiry
	{
		printf '# Work duty input scan: magic-devops, taken 2026-10-26 14:00 +0200\n\n## Inbox: items not yet processed\n\n'
		printf '## Active Inbox Inquiry Items\nscope: inboxes/magic-devops/ -- its incoming items, none processed\ncap: 64\n\n'
		printf '## inbox/inquiry-20261026T1200Z-which-state.md\ntype: inquiry\nfrom: magic-librarian\nbody-lines: 3\n\n## A heading in the body\n%s\n\n' "$3"
		printf '## Current Inbox Notes\nscope: inboxes/magic-devops/ -- its incoming items, none processed\ncap: 64\n\n'
		printf '## inbox/note-20261026T1200Z-rig.md\ntype: note\nfrom: magic-librarian\nbody-lines: 3\n\n## A heading in the body\n%s\n\n' "$2"
		printf '## Handbacks ready for the duty\n\n(none)\n# ready: 0\n'
	} > "$1"
}
rigBlocks "$rigTmp/blocks.md"      'RIG-NOTE-BODY one' 'RIG-INQUIRY-BODY one'
rigBlocks "$rigTmp/blocks-note.md" 'RIG-NOTE-BODY two' 'RIG-INQUIRY-BODY one'
rigBlocks "$rigTmp/blocks-inq.md"  'RIG-NOTE-BODY one' 'RIG-INQUIRY-BODY two'
LC_ALL=C sed 's/^# ready: 0$/# ready: 1/' "$rigTmp/blocks.md" > "$rigTmp/blocks-ready.md"
rigAssert "another body in a note's block: the same sum"                              "$( [ "$( rigSumOf "$rigTmp/blocks.md" )" = "$( rigSumOf "$rigTmp/blocks-note.md" )" ] && printf same || printf differs )" same
rigAssert "another body in an inquiry's block: another sum"                           "$( [ "$( rigSumOf "$rigTmp/blocks.md" )" = "$( rigSumOf "$rigTmp/blocks-inq.md" )" ] && printf same || printf differs )" differs
rigAssert "a line after the note's section is summed: another count of handbacks ready, another sum" "$( [ "$( rigSumOf "$rigTmp/blocks.md" )" = "$( rigSumOf "$rigTmp/blocks-ready.md" )" ] && printf same || printf differs )" differs

echo "-- blank lines --"
LC_ALL=C awk '{ print ; } NR == 2 { print "" ; }' "$rigTmp/base.md" > "$rigTmp/blank.md"
LC_ALL=C awk '{ print ; } /^## Inbox: items not yet processed$/ { print "" ; }' "$rigTmp/duty.md" > "$rigTmp/duty-blank.md"
rigAssert "a blank line more in a report: the same sum"                               "$( [ "$( rigSumOf "$rigTmp/base.md" )" = "$( rigSumOf "$rigTmp/blank.md" )" ] && printf same || printf differs )" same
rigAssert "a blank line more in a duty's report: the same sum"                        "$( [ "$( rigSumOf "$rigTmp/duty.md" )" = "$( rigSumOf "$rigTmp/duty-blank.md" )" ] && printf same || printf differs )" same

echo "-- the waiting session's own row --"
## The table as the scan prints it: the session id is the second column and the spawn id the eighth, and the last two say what the run does now.
rigRows(){ ## out file, what the duty's own run does now, what the worker's run does now
	{
		printf '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200\n\n## spawned sessions\n\n'
		printf 'columns: tracking-name session-id parent-spawn-id host owner status exit-code spawn-id agent-log-thread session-thread workspace live state\n'
		printf 'rig-duty-run rig-duty-run none rig-host magic-coordinator spawn-started - rig-duty-run CRIG:1.1 - ws running %s\n' "$2"
		printf 'rig-worker-run rig-worker-run rig-duty-run rig-host magic-developer spawn-started - rig-worker-run CRIG:1.2 - ws running %s\n' "$3"
		printf '\n## pending replies\n\nrig-duty-run rig-duty-run a row of another table that names the session\n'
	} > "$1"
}
rigRows "$rigTmp/rows.md"        tool   tool
rigRows "$rigTmp/rows-own.md"    idling tool
rigRows "$rigTmp/rows-worker.md" tool   finished
LC_ALL=C sed 's/a row of another table that names the session/a row of another table, changed/' "$rigTmp/rows.md" > "$rigTmp/rows-table.md"
rigAssert "its own row says idling where it said tool: the same sum"                 "$( [ "$( rigSumOf "$rigTmp/rows.md" rig-duty-run )" = "$( rigSumOf "$rigTmp/rows-own.md" rig-duty-run )" ] && printf same || printf differs )" same
rigAssert "the row of another session changed: another sum"                          "$( [ "$( rigSumOf "$rigTmp/rows.md" rig-duty-run )" = "$( rigSumOf "$rigTmp/rows-worker.md" rig-duty-run )" ] && printf same || printf differs )" differs
rigAssert "a row that names the session in another table is summed"                  "$( [ "$( rigSumOf "$rigTmp/rows.md" rig-duty-run )" = "$( rigSumOf "$rigTmp/rows-table.md" rig-duty-run )" ] && printf same || printf differs )" differs
rigAssert "with no session named every row is summed"                     "$( [ "$( rigSumOf "$rigTmp/rows.md" )" = "$( rigSumOf "$rigTmp/rows-own.md" )" ] && printf same || printf differs )" differs
## Both readers of the sum name the waiting session by one expression, so the seed of a start and the wait after it sum alike.
rigAssert "the wait's probe and the spawner's seed both name the waiting session"     "$( LC_ALL=C grep -c -F 'AgentsToolsInputScanReportSum "$probeOut.report" "${MDAT_SPAWN_SESSION_ID:-' "$rigOrigin/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWaitChat.include || : ):$( LC_ALL=C grep -c -F 'AgentsToolsInputScanReportSum "$seedFile" "${MDAT_SPAWN_SESSION_ID:-' "$rigInclude" || : )" 1:1

echo "-- the board item of the waiting session's own run --"
rigOwnRun="rig-duty-run"
rigBoard(){ ## out file, the own item's status, the own item's recheck date, the other item's status, the dependencies stamp, a dependencies line
	{
		printf '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200\n\n## board digest\n\n'
		printf '## running/dispatch-20261026T1000Z-rig-own.md\ntitle: Rig own dispatch\nsession-id: %s\nstatus: %s\ntokens-total: in=1 cache-read=0 cache-write=0 out=2\n\n' "$rigOwnRun" "$2"
		printf '## running/dispatch-20261026T1100Z-rig-other.md\ntitle: Rig other dispatch\nsession-id: rig-other-run\nstatus: %s\n\n' "$4"
		printf '## recheck dates due\n\n- running/dispatch-20261026T1000Z-rig-own.md recheck-date %s\n- running/dispatch-20261026T1100Z-rig-other.md recheck-date -\n\n' "$3"
		printf '## board dependencies (recomputed %s)\n\ncycles: none\n%s\n' "$5" "$6"
	} > "$1"
}
rigBoard "$rigTmp/bd.md"          dispatch-started  -           dispatch-started  2026-10-26T14:00:00Z 'independent: 0'
rigBoard "$rigTmp/bd-own.md"      dispatch-finished -           dispatch-started  2026-10-26T14:00:00Z 'independent: 0'
rigBoard "$rigTmp/bd-recheck.md"  dispatch-started  2026-10-27    dispatch-started  2026-10-26T14:00:00Z 'independent: 0'
rigBoard "$rigTmp/bd-other.md"    dispatch-started  -           dispatch-finished 2026-10-26T14:00:00Z 'independent: 0'
rigBoard "$rigTmp/bd-stamp.md"    dispatch-started  -           dispatch-started  2026-10-27T09:30:15Z 'independent: 0'
rigBoard "$rigTmp/bd-dep.md"      dispatch-started  -           dispatch-started  2026-10-26T14:00:00Z 'independent: 1'
## The report with no block of the own run at all, and no line that names its file.
LC_ALL=C awk '/^## running\/dispatch-20261026T1000Z-rig-own.md$/ { ownSkip = 1 ; next ; } ownSkip && /^## / { ownSkip = 0 ; } ownSkip { next ; } /rig-own.md/ { next ; } { print ; }' "$rigTmp/bd.md" > "$rigTmp/bd-none.md"
rigAssert "control: the report with no own block holds no line of the own run"                 "$( LC_ALL=C grep -c -e 'rig-own' -e 'Rig own' "$rigTmp/bd-none.md" || : )" 0
rigAssert "with the session named, its own block changed: the same sum"                           "$( [ "$( rigSumOf "$rigTmp/bd.md" "$rigOwnRun" )" = "$( rigSumOf "$rigTmp/bd-own.md" "$rigOwnRun" )" ] && printf same || printf differs )" same
rigAssert "with the session named, its own block added: the same sum"                            "$( [ "$( rigSumOf "$rigTmp/bd-none.md" "$rigOwnRun" )" = "$( rigSumOf "$rigTmp/bd.md" "$rigOwnRun" )" ] && printf same || printf differs )" same
rigAssert "with the session named, a later line that names its file changed: the same sum"       "$( [ "$( rigSumOf "$rigTmp/bd.md" "$rigOwnRun" )" = "$( rigSumOf "$rigTmp/bd-recheck.md" "$rigOwnRun" )" ] && printf same || printf differs )" same
rigAssert "with the session named, the block of another session changed: another sum"            "$( [ "$( rigSumOf "$rigTmp/bd.md" "$rigOwnRun" )" = "$( rigSumOf "$rigTmp/bd-other.md" "$rigOwnRun" )" ] && printf same || printf differs )" differs
rigAssert "with another session named, the own block changed: another sum"                       "$( [ "$( rigSumOf "$rigTmp/bd.md" rig-other-run )" = "$( rigSumOf "$rigTmp/bd-own.md" rig-other-run )" ] && printf same || printf differs )" differs
rigAssert "with no session named, the own block changed: another sum"                            "$( [ "$( rigSumOf "$rigTmp/bd.md" )" = "$( rigSumOf "$rigTmp/bd-own.md" )" ] && printf same || printf differs )" differs
rigAssert "with no session named, a line that names the file changed: another sum"               "$( [ "$( rigSumOf "$rigTmp/bd.md" )" = "$( rigSumOf "$rigTmp/bd-recheck.md" )" ] && printf same || printf differs )" differs
echo "-- the time of the dependencies heading --"
rigAssert "another recompute time, a session named: the same sum"                                "$( [ "$( rigSumOf "$rigTmp/bd.md" "$rigOwnRun" )" = "$( rigSumOf "$rigTmp/bd-stamp.md" "$rigOwnRun" )" ] && printf same || printf differs )" same
rigAssert "another recompute time, no session named: the same sum"                               "$( [ "$( rigSumOf "$rigTmp/bd.md" )" = "$( rigSumOf "$rigTmp/bd-stamp.md" )" ] && printf same || printf differs )" same
rigAssert "a dependencies line changed, a session named: another sum"                            "$( [ "$( rigSumOf "$rigTmp/bd.md" "$rigOwnRun" )" = "$( rigSumOf "$rigTmp/bd-dep.md" "$rigOwnRun" )" ] && printf same || printf differs )" differs
rigAssert "a dependencies line changed, no session named: another sum"                           "$( [ "$( rigSumOf "$rigTmp/bd.md" )" = "$( rigSumOf "$rigTmp/bd-dep.md" )" ] && printf same || printf differs )" differs
echo "-- the view, and the recorded sums --"
rigViewSum(){ ## report file, the waiting session (optional) -- the checksum of the report's view, in the form of a sum
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		. "$rigInclude" || exit 99
		AgentsToolsInputScanReportView "$1" "${2:-}" | LC_ALL=C cksum | LC_ALL=C awk '{ print $1 "-" $2 ; }' )
}
rigAssert "the checksum of the view is the sum: a heading report"                                "$( rigViewSum "$rigTmp/base.md" ):$( rigViewSum "$rigTmp/base.md" "$rigOwnRun" )" "$( rigSumOf "$rigTmp/base.md" ):$( rigSumOf "$rigTmp/base.md" "$rigOwnRun" )"
rigAssert "the checksum of the view is the sum: a duty report"                                   "$( rigViewSum "$rigTmp/duty-inq.md" ):$( rigViewSum "$rigTmp/duty-inq.md" "$rigOwnRun" )" "$( rigSumOf "$rigTmp/duty-inq.md" ):$( rigSumOf "$rigTmp/duty-inq.md" "$rigOwnRun" )"
rigAssert "the checksum of the view is the sum: a report with the own block"                     "$( rigViewSum "$rigTmp/bd.md" "$rigOwnRun" ):$( rigViewSum "$rigTmp/rows.md" "$rigOwnRun" )" "$( rigSumOf "$rigTmp/bd.md" "$rigOwnRun" ):$( rigSumOf "$rigTmp/rows.md" "$rigOwnRun" )"
rigAssert "the view leaves the own block out and holds the other"                               "$( rigViewSum "$rigTmp/bd-none.md" "$rigOwnRun" ):$( ( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin" ; . "$rigInclude" || exit 99 ; AgentsToolsInputScanReportView "$rigTmp/bd.md" "$rigOwnRun" | LC_ALL=C grep -c 'Rig other dispatch' || : ) )" "$( rigViewSum "$rigTmp/bd.md" "$rigOwnRun" ):1"
## The recorded sums of reports with none of these.
rigAssert "a report with none of these has its recorded sum, with and without a session named"  "$( rigSumOf "$rigTmp/base.md" ):$( rigSumOf "$rigTmp/base.md" "$rigOwnRun" ):$( rigSumOf "$rigTmp/rows.md" ):$( rigSumOf "$rigTmp/rows.md" "$rigOwnRun" )" "274119758-113:274119758-113:546742599-533:3916315887-419"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCAN REPORT SUM CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SCAN_REPORT_SUM: OK (%d assertions, offline)\n' "$rigPassCount"
