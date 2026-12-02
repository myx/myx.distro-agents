#!/usr/bin/env bash
## Behavioural check on the sum a scan report is compared by (AgentsToolsInputScanReportSum, AgentsTools.InputScanDef.include).
## A wait on a scan wakes where the report's sum differs from the one the session was last given. The work-duty scan heads its
## report with the minute it was taken, so a sum that held that line would differ at every pass in a new minute, and a waiting
## duty would be given the same scan again as a change. Held:
##   1. two reports that differ only in the minute their heading names have the same sum
##   2. two reports that differ only in their token counters have the same sum, as before
##   3. a report with another line in its body has another sum
##   4. a heading of another member has another sum, and a line that only looks like the heading is summed
##   5. a duty waits on inquiries alone, so of the inbox a duty's report shows only its inquiries are summed: a state note rewritten, a
##      reflection, a note or another document listed, and the count of items scanned, leave the sum as it was
##   6. an inquiry listed, or another one, gives another sum, and so does a line of the board
##   7. the rule is the duty report's: under another heading a listed note gives another sum
##   8. the same for a report that shows inbox items as blocks: a note's block changes nothing, an inquiry's block does
##   9. a blank line more or fewer is no change: the first scan of a run has one more than the later ones
##  10. the row of the waiting session itself, in the table of spawned sessions, is its own state and no input: with the session named,
##      its row is left out, and the row of another session is summed. The wait's probe and the spawner's seed both name the session
##  11. the board item of the waiting session's own run is its own work and no input: with the session named, its block (from its `## ` heading,
##      holding the line `session-id: <session>`, to the next `## ` heading) and every later line that names its file are left out; the block of
##      another session, and any block with no session named, are summed
##  12. the time in the heading `## board dependencies (recomputed <stamp>)` is left out, with or without a session named, and a line under it is summed
##  13. the view of a report (AgentsToolsInputScanReportView) is the text the sum is the checksum of, and a report with none of these has the sum it had
## Offline: the function is called alone, with no tool and no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigInclude="$rigOrigin/myx/myx.distro-agents/sh-lib/session/AgentsTools.InputScanDef.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the scan include is not at the origin this workspace resolves: $rigInclude"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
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
rigReport(){ ## out file, heading line, token line, body line
	printf '%s\n\n## board digest\n%s\n%s\n## Inbox: items not yet processed\n(none)\n' "$2" "$3" "$4" > "$1"
}
rigSum(){ ## report file -- its sum by the one rule
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		. "$rigInclude"
		AgentsToolsInputScanReportSum "$1" )
}
rigSame(){ ## two report files -- same or differs
	[ "$( rigSum "$1" )" = "$( rigSum "$2" )" ] && printf same || printf differs
}
rigTokens='tokens: in=100 cache-read=200 cache-write=30 out=4'
rigBody='title: Item X'

rigReport "$rigTmp/base.md"   '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' "$rigTokens" "$rigBody"
rigReport "$rigTmp/minute.md" '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:07 +0200' "$rigTokens" "$rigBody"
rigReport "$rigTmp/day.md"    '# Work duty input scan: magic-coordinator, taken 2026-10-27 09:30 +0000' "$rigTokens" "$rigBody"
rigReport "$rigTmp/tokens.md" '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' 'tokens: in=999 cache-read=888 cache-write=77 out=6' "$rigBody"
rigReport "$rigTmp/body.md"   '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' "$rigTokens" 'title: Item Y'
rigReport "$rigTmp/member.md" '# Work duty input scan: magic-devops, taken 2026-10-26 14:00 +0200' "$rigTokens" "$rigBody"
rigReport "$rigTmp/like.md"   '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' "$rigTokens" 'note: the scan was taken 2026-10-26 14:00 +0200'
rigReport "$rigTmp/like2.md"  '# Work duty input scan: magic-coordinator, taken 2026-10-26 14:00 +0200' "$rigTokens" 'note: the scan was taken 2026-10-26 14:07 +0200'

echo "-- 1. the minute of the heading --"
rigAssert "a report taken seven minutes later, the same otherwise: the same sum"       "$( rigSame "$rigTmp/base.md" "$rigTmp/minute.md" )" same
rigAssert "a report taken the next day in another zone, the same otherwise: the same sum" "$( rigSame "$rigTmp/base.md" "$rigTmp/day.md" )" same
echo "-- 2. the token counters, as before --"
rigAssert "other token counters, the same otherwise: the same sum"                     "$( rigSame "$rigTmp/base.md" "$rigTmp/tokens.md" )" same
echo "-- 3. the body --"
rigAssert "another line in the body: another sum"                                      "$( rigSame "$rigTmp/base.md" "$rigTmp/body.md" )" differs
echo "-- 4. only the heading's own time is left out --"
rigAssert "the heading of another member: another sum"                                 "$( rigSame "$rigTmp/base.md" "$rigTmp/member.md" )" differs
rigAssert "a body line that names a time is summed: another time, another sum"         "$( rigSame "$rigTmp/like.md" "$rigTmp/like2.md" )" differs

## A duty's report in the form the coordinator's scan gives it: its own state note whole, with a heading inside its body, then the board,
## then the inbox in four sections, an item a line.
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
rigNone(){ ## section name, the kind it matches, the count of items scanned -- the line of a section that lists nothing
	printf '**NOTE:** no new %s -- scanned %s items, 0 matched %s-* in inboxes/magic-coordinator/ (excluding processed)' "$1" "$3" "$2"
}
rigHandle='inbox items: handle each item, then trash it with --trash-inbox-item, or --mark-inbox-processed where the record must stay. An item that is no inquiry may stay with a stated reason. An inquiry never stays: it leaves the inbox answered with --answer-inbox-inquiry, placed on a board item that names it, marked with its reason where it is routed on, or trashed.'
rigLine(){ ## file name -- the line of one listed item, with the line every listing ends on
	printf -- '- inbox/%s | from magic-librarian | 2026-10-26 13:00 +0200 | # Rig item\n\n%s' "$1" "$rigHandle"
}
rigNoInq="$( rigNone 'Active Inbox Inquiry Items' inquiry 1 )" rigNoRef="$( rigNone 'Current Inbox Reflections' reflection 1 )"
rigNoNote="$( rigNone 'Current Inbox Notes' note 1 )" rigNoOther="$( rigNone 'Other Inbox Items' other 1 )"
rigDuty "$rigTmp/duty.md"        work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-state.md"  work-duty-finished 'cycle two, with a line more than cycle one had' "$rigNoInq" "$rigNoRef" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-ref.md"    work-duty-running  'cycle one' "$rigNoInq" "$( rigLine reflection-20261026T1200Z-rig.md )" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-note.md"   work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$( rigLine note-20260812T231137Z-sweep-state.md )" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-other.md"  work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$rigNoNote" "$( rigLine memo-20261026T1200Z-rig.md )" "$rigBody"
## A member's lean notes: one line each, the section ending on the call that reads one (the whole block of a note new since the previous scan is held in section 8).
rigLean="- inbox/note-20261026T1200Z-rig.md | from magic-librarian | 2026-10-26 13:00 +0200 | # Rig note
- inbox/note-20261026T1100Z-rig.md | from magic-librarian | 2026-10-26 12:00 +0200 | # Rig older note

$rigHandle

Each note is one line: file name, sender, date and first body line. A note is read with --get-inbox-item <file name>."
rigDuty "$rigTmp/duty-lean.md"   work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$rigLean" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-count.md"  work-duty-running  'cycle one' "$( rigNone 'Active Inbox Inquiry Items' inquiry 4 )" "$( rigNone 'Current Inbox Reflections' reflection 4 )" "$( rigNone 'Current Inbox Notes' note 4 )" "$( rigNone 'Other Inbox Items' other 4 )" "$rigBody"
rigDuty "$rigTmp/duty-inq.md"    work-duty-running  'cycle one' "$( rigLine inquiry-20261026T1200Z-which-state.md )" "$rigNoRef" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-inq2.md"   work-duty-running  'cycle one' "$( rigLine inquiry-20261026T1300Z-who-owns.md )" "$rigNoRef" "$rigNoNote" "$rigNoOther" "$rigBody"
rigDuty "$rigTmp/duty-board.md"  work-duty-running  'cycle one' "$rigNoInq" "$rigNoRef" "$rigNoNote" "$rigNoOther" 'title: Item Y'

echo "-- 5. of a duty's inbox only its inquiries are summed --"
rigAssert "its own state note rewritten, with another state and body: the same sum"   "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-state.md" )" same
rigAssert "a reflection listed: the same sum"                                         "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-ref.md" )" same
rigAssert "a note listed: the same sum"                                               "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-note.md" )" same
rigAssert "a document of another kind listed: the same sum"                           "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-other.md" )" same
rigAssert "notes listed one line each, with the call that reads one: the same sum"    "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-lean.md" )" same
rigAssert "another count of items scanned, no inquiry among them: the same sum"       "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-count.md" )" same
echo "-- 6. an inquiry, and the board, are summed --"
rigAssert "an inquiry listed: another sum"                                            "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-inq.md" )" differs
rigAssert "another inquiry in its place: another sum"                                 "$( rigSame "$rigTmp/duty-inq.md" "$rigTmp/duty-inq2.md" )" differs
rigAssert "another line of the board: another sum"                                    "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-board.md" )" differs
echo "-- 7. the rule is the duty report's alone --"
LC_ALL=C sed '1s/.*/# Another input scan: magic-coordinator/' "$rigTmp/duty.md" > "$rigTmp/plain.md"
LC_ALL=C sed '1s/.*/# Another input scan: magic-coordinator/' "$rigTmp/duty-note.md" > "$rigTmp/plain-note.md"
rigAssert "under another heading a listed note gives another sum"                     "$( rigSame "$rigTmp/plain.md" "$rigTmp/plain-note.md" )" differs
echo "-- 8. inbox items shown as blocks --"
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
rigAssert "another body in a note's block: the same sum"                              "$( rigSame "$rigTmp/blocks.md" "$rigTmp/blocks-note.md" )" same
rigAssert "another body in an inquiry's block: another sum"                           "$( rigSame "$rigTmp/blocks.md" "$rigTmp/blocks-inq.md" )" differs
rigAssert "a line after the note's section is summed: another count of handbacks ready, another sum" "$( rigSame "$rigTmp/blocks.md" "$rigTmp/blocks-ready.md" )" differs

echo "-- 9. blank lines --"
LC_ALL=C awk '{ print ; } NR == 2 { print "" ; }' "$rigTmp/base.md" > "$rigTmp/blank.md"
LC_ALL=C awk '{ print ; } /^## Inbox: items not yet processed$/ { print "" ; }' "$rigTmp/duty.md" > "$rigTmp/duty-blank.md"
rigAssert "a blank line more in a report: the same sum"                               "$( rigSame "$rigTmp/base.md" "$rigTmp/blank.md" )" same
rigAssert "a blank line more in a duty's report: the same sum"                        "$( rigSame "$rigTmp/duty.md" "$rigTmp/duty-blank.md" )" same

echo "-- 10. the waiting session's own row --"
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
rigSumOf(){ ## report file, the waiting session -- its sum with that session named
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		. "$rigInclude"
		AgentsToolsInputScanReportSum "$1" "$2" )
}
rigSameOf(){ ## two report files, the waiting session -- same or differs
	[ "$( rigSumOf "$1" "$3" )" = "$( rigSumOf "$2" "$3" )" ] && printf same || printf differs
}
rigRows "$rigTmp/rows.md"        tool   tool
rigRows "$rigTmp/rows-own.md"    idling tool
rigRows "$rigTmp/rows-worker.md" tool   finished
LC_ALL=C sed 's/a row of another table that names the session/a row of another table, changed/' "$rigTmp/rows.md" > "$rigTmp/rows-table.md"
rigAssert "its own row says idling where it said tool: the same sum"                 "$( rigSameOf "$rigTmp/rows.md" "$rigTmp/rows-own.md" rig-duty-run )" same
rigAssert "the row of another session changed: another sum"                          "$( rigSameOf "$rigTmp/rows.md" "$rigTmp/rows-worker.md" rig-duty-run )" differs
rigAssert "a row that names the session in another table is summed"                  "$( rigSameOf "$rigTmp/rows.md" "$rigTmp/rows-table.md" rig-duty-run )" differs
rigAssert "with no session named every row is summed, as before"                     "$( rigSame "$rigTmp/rows.md" "$rigTmp/rows-own.md" )" differs
## Both readers of the sum name the waiting session by one expression, so the seed of a start and the wait after it sum alike.
rigAssert "the wait's probe and the spawner's seed both name the waiting session"     "$( LC_ALL=C grep -c -F 'AgentsToolsInputScanReportSum "$probeOut.report" "${MDAT_SPAWN_SESSION_ID:-' "$rigOrigin/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitChat.include" || : ):$( LC_ALL=C grep -c -F 'AgentsToolsInputScanReportSum "$seedFile" "${MDAT_SPAWN_SESSION_ID:-' "$rigInclude" || : )" 1:1

echo "-- 11. the board item of the waiting session's own run --"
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
LC_ALL=C awk '/^## running\/dispatch-20261026T1000Z-rig-own.md$/ { skip = 1 ; next ; } skip && /^## / { skip = 0 ; } skip { next ; } /rig-own.md/ { next ; } { print ; }' "$rigTmp/bd.md" > "$rigTmp/bd-none.md"
rigAssert "control: the report with no own block holds no line of the own run"                 "$( LC_ALL=C grep -c -e 'rig-own' -e 'Rig own' "$rigTmp/bd-none.md" || : )" 0
rigAssert "with the session named, its own block changed: the same sum"                           "$( rigSameOf "$rigTmp/bd.md" "$rigTmp/bd-own.md" "$rigOwnRun" )" same
rigAssert "with the session named, its own block added: the same sum"                            "$( rigSameOf "$rigTmp/bd-none.md" "$rigTmp/bd.md" "$rigOwnRun" )" same
rigAssert "with the session named, a later line that names its file changed: the same sum"       "$( rigSameOf "$rigTmp/bd.md" "$rigTmp/bd-recheck.md" "$rigOwnRun" )" same
rigAssert "with the session named, the block of another session changed: another sum"            "$( rigSameOf "$rigTmp/bd.md" "$rigTmp/bd-other.md" "$rigOwnRun" )" differs
rigAssert "with another session named, the own block changed: another sum"                       "$( rigSameOf "$rigTmp/bd.md" "$rigTmp/bd-own.md" rig-other-run )" differs
rigAssert "with no session named, the own block changed: another sum"                            "$( rigSame "$rigTmp/bd.md" "$rigTmp/bd-own.md" )" differs
rigAssert "with no session named, a line that names the file changed: another sum"               "$( rigSame "$rigTmp/bd.md" "$rigTmp/bd-recheck.md" )" differs
echo "-- 12. the time of the dependencies heading --"
rigAssert "another recompute time, a session named: the same sum"                                "$( rigSameOf "$rigTmp/bd.md" "$rigTmp/bd-stamp.md" "$rigOwnRun" )" same
rigAssert "another recompute time, no session named: the same sum"                               "$( rigSame "$rigTmp/bd.md" "$rigTmp/bd-stamp.md" )" same
rigAssert "a dependencies line changed, a session named: another sum"                            "$( rigSameOf "$rigTmp/bd.md" "$rigTmp/bd-dep.md" "$rigOwnRun" )" differs
rigAssert "a dependencies line changed, no session named: another sum"                           "$( rigSame "$rigTmp/bd.md" "$rigTmp/bd-dep.md" )" differs
echo "-- 13. the view, and the sums as they were --"
rigViewSum(){ ## report file, the waiting session (optional) -- the checksum of the report's view, in the form of a sum
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		. "$rigInclude"
		AgentsToolsInputScanReportView "$1" "${2:-}" | LC_ALL=C cksum | LC_ALL=C awk '{ print $1 "-" $2 ; }' )
}
rigAssert "the checksum of the view is the sum: a heading report"                                "$( rigViewSum "$rigTmp/base.md" ):$( rigViewSum "$rigTmp/base.md" "$rigOwnRun" )" "$( rigSum "$rigTmp/base.md" ):$( rigSumOf "$rigTmp/base.md" "$rigOwnRun" )"
rigAssert "the checksum of the view is the sum: a duty report"                                   "$( rigViewSum "$rigTmp/duty-inq.md" ):$( rigViewSum "$rigTmp/duty-inq.md" "$rigOwnRun" )" "$( rigSum "$rigTmp/duty-inq.md" ):$( rigSumOf "$rigTmp/duty-inq.md" "$rigOwnRun" )"
rigAssert "the checksum of the view is the sum: a report with the own block"                     "$( rigViewSum "$rigTmp/bd.md" "$rigOwnRun" ):$( rigViewSum "$rigTmp/rows.md" "$rigOwnRun" )" "$( rigSumOf "$rigTmp/bd.md" "$rigOwnRun" ):$( rigSumOf "$rigTmp/rows.md" "$rigOwnRun" )"
rigAssert "the view leaves the own block out and holds the other"                               "$( rigViewSum "$rigTmp/bd-none.md" "$rigOwnRun" ):$( ( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin" ; . "$rigInclude" ; AgentsToolsInputScanReportView "$rigTmp/bd.md" "$rigOwnRun" | LC_ALL=C grep -c 'Rig other dispatch' || : ) )" "$( rigViewSum "$rigTmp/bd.md" "$rigOwnRun" ):1"
## The sums of reports with none of these, taken before the change and written down: byte for byte the same.
rigAssert "a report with none of these has its sum of before, with and without a session named"  "$( rigSum "$rigTmp/base.md" ):$( rigSumOf "$rigTmp/base.md" "$rigOwnRun" ):$( rigSum "$rigTmp/rows.md" ):$( rigSumOf "$rigTmp/rows.md" "$rigOwnRun" )" "274119758-113:274119758-113:546742599-533:3916315887-419"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCAN REPORT SUM CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SCAN_REPORT_SUM: OK (%d assertions, offline)\n' "$rigPassCount"
