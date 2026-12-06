#!/usr/bin/env bash
## Behavioural check on the shape of a justification: a line states the rule, never the ruling behind it, the run behind it or the state the
## code once had. A comment, a printed label, a `MAGIC.md` or a skillset line naming an owner beside a bare date is red, and so is a comment
## stating its own red or green outcome against a date. A measurement's own date is not, and neither is an item id, whose date is followed by
## `T`. Every file the shape still stands in is on one known list with its reason. A rig tree and a stale row each prove the scan able to fail.
## Offline: it writes nothing but its own rig.
set -u

rigHere="$( cd "${BASH_SOURCE%/*}" && pwd -P )"
rigPkg="$( cd "$rigHere/../.." && pwd -P )"
rigFamily="$( cd "$rigPkg/.." && pwd -P )"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set, so this rig has no place to live}"
[ -d "$rigFamily/myx.distro-agents" ] || rigRefuse "the family is not beside this check: $rigFamily"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCommentAttributionCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

## The scan: <root> -> a `file:line:line` for each line the shape rules refuse. The first leg reads a code file's own comment lines: one grep
## narrows them to the words either shape needs, and one awk decides which shape each line is. The second reads a document whole, and the
## third a printed label, each with its own grep. A fixture under check-fixtures keeps its shape on purpose, so it is no hit.
rigScan(){ ## root
	LC_ALL=C grep -rInE '^[[:space:]]*#[^!].*(owner|red|green|still|then stood|20[0-9][0-9]-[0-9][0-9]-[0-9][0-9])' \
		--include='*.sh' --include='*.include' --include='*.awk' --include='*.py' "$1" 2>/dev/null \
		| LC_ALL=C grep -v '/check-fixtures/' \
		| LC_ALL=C awk -F: '{
			scanLine = $0 ; sub( /^[^:]*:[0-9]*:/, "", scanLine ) ; scanLow = tolower( scanLine )
			if ( scanLow ~ /(^|[^a-z])(red|green)[[:space:]]+still([^a-z]|$)/ || scanLow ~ /(^|[^a-z])still[[:space:]]+(red|green)([^a-z]|$)/ || index( scanLow, "as it then stood" ) > 0 ) { print $1 ":" $2 ":" scanLine ; next ; }
			if ( scanLow ~ /20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]([^0-9T]|$)/ && scanLow ~ /(^|[^a-z])(red|green)([^a-z]|$)/ ) { print $1 ":" $2 ":" scanLine ; next ; }
			## An owner, then a bare date starting within 80 characters and before any closing paren: the two rules the grep beside states as `[^)]{0,80}`.
			if ( match( scanLine, /(human-)?owner/ ) ) {
				scanRest = substr( scanLine, RSTART + RLENGTH, 95 ) ; sub( /\).*/, "", scanRest )
				if ( match( scanRest, /20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]([^0-9T]|$)/ ) && RSTART <= 81 ) print $1 ":" $2 ":" scanLine
			}
		}'
	LC_ALL=C grep -rInE '(human-)?owner[^)]{0,80}20[0-9]{2}-[0-9]{2}-[0-9]{2}([^0-9T]|$)' \
		--include='MAGIC.md' --include='*.basic.md' --include='*.armed.md' --include='*.routine.md' --include='*.format.md' "$1" 2>/dev/null \
		| LC_ALL=C grep -v '/check-fixtures/'
	LC_ALL=C grep -rInE '^[[:space:]]*echo .*(human-)?owner[^)]{0,80}20[0-9]{2}-[0-9]{2}-[0-9]{2}([^0-9T]|$)' \
		--include='*.sh' --include='*.include' "$1" 2>/dev/null \
		| LC_ALL=C grep -v '/check-fixtures/'
	: true
}

## A scanned path with no row on the list, and a row the scan no longer finds.
rigUnlisted(){ ## list file, scanned paths file
	LC_ALL=C awk -F'|' '
		FILENAME == ARGV[1] { listedRows[$1] = 1 ; next ; }
		{ foundRows[$1] = 1 ; }
		END {
			for ( scanPath in foundRows ) if ( ! ( scanPath in listedRows ) ) print "NOT ON THE LIST: " scanPath ;
			for ( scanPath in listedRows ) if ( ! ( scanPath in foundRows ) ) print "CLEAN ROW: " scanPath ;
		}' "$1" "$2" | LC_ALL=C sort
}

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}

echo "-- 1. each shape is told from the one beside it, on a rig of this check's own --"
rigRig="$rigTmp/rig"
mkdir -p "$rigRig" || exit 1
printf '## A RULE by the owner, 2026-01-01: the rule, with its author and its date.\n' > "$rigRig/bad.include" || exit 1
printf '## A RULE: the rule.\n## Measured 2026-01-01: three calls, 3 ms each.\n' > "$rigRig/good.include" || exit 1
printf '# A note carrying a board item, board task 2026-01-01T0101Z, and no ruling.\n' > "$rigRig/MAGIC.md" || exit 1
printf '%s\n' 'echo "-- a case for the owner, 2026-01-01 --"' > "$rigRig/bad-label.sh" || exit 1
printf "%s\n" "rigItem x 'approved-by: human-owner (rig-session, 2026-01-01T01:00:00Z)'" > "$rigRig/rig-item.include" || exit 1
printf '## Green on 2026-11-25, with every row of the run passing.\n' > "$rigRig/run-log.include" || exit 1
printf '## Red still at 2026-11-25 23:40: the third row of the run fails.\n' > "$rigRig/red-still.include" || exit 1
printf '## The header as it then stood carried four rows.\n' > "$rigRig/then-stood.include" || exit 1
printf '## Measured 2026-11-25: the record failed at 46,365 bytes, and the provider refused it.\n' > "$rigRig/measurement.include" || exit 1
printf '#!/bin/sh\n# The rule: a value that fits in a variable is never a temp file.\n' > "$rigRig/plain.sh" || exit 1
rigHits="$( rigScan "$rigRig" )"
rigCount(){ printf '%s\n' "$1" | LC_ALL=C grep -c -- "$2" ; }

rigAssert "a comment naming an owner and a bare date is one hit" \
	"$( rigCount "$rigHits" 'bad\.include' )" "1"
rigAssert "the same rule stated plainly, and a measurement's own date, are no hit" \
	"$( rigCount "$rigHits" 'good\.include' )" "0"
rigAssert "a date an item id carries is no hit" \
	"$( rigCount "$rigHits" 'MAGIC\.md' )" "0"
rigAssert "a printed label naming an owner and a date is one hit" \
	"$( rigCount "$rigHits" 'bad-label\.sh' )" "1"
rigAssert "a fixture's approved-by header, whose date an id carries, is no hit" \
	"$( rigCount "$rigHits" 'rig-item\.include' )" "0"
rigAssert "a comment stating a dated run outcome is one hit" \
	"$( rigCount "$rigHits" 'run-log\.include' )" "1"
rigAssert "a comment stating red still at a date is one hit" \
	"$( rigCount "$rigHits" 'red-still\.include' )" "1"
rigAssert "a comment stating a past state as it then stood is one hit" \
	"$( rigCount "$rigHits" 'then-stood\.include' )" "1"
rigAssert "a measurement whose own date carries a failed reading is no hit" \
	"$( rigCount "$rigHits" 'measurement\.include' )" "0"
rigAssert "a comment stating a rule, with no run and no date, is no hit" \
	"$( rigCount "$rigHits" 'plain\.sh' )" "0"

echo "-- 2. control: the list's guard names a file carrying the shape with no row, and a row its file left behind --"
printf '%s\n' 'run-log.include|@rework' 'gone.include|@rework' > "$rigTmp/foundRig"
printf '%s\n' 'run-log.include|@rework' 'stale.include|@rework' > "$rigTmp/listRig"
rigAssert "the guard names both directions of a disagreement" \
	"$( rigUnlisted "$rigTmp/listRig" "$rigTmp/foundRig" | LC_ALL=C tr '\n' ' ' )" \
	"CLEAN ROW: stale.include NOT ON THE LIST: gone.include "

echo "-- 3. the family beside this check carries no new shape: every file that still does stands on the known list --"
rigScan "$rigFamily" | LC_ALL=C awk -v rootPrefix="$rigFamily/" '{ scanPath = $0 ; sub( /:[0-9]*:.*/, "", scanPath ) ; sub( /^\.\//, "", scanPath ) ; sub( rootPrefix, "", scanPath ) ; if ( scanPath != "" ) print scanPath ; }' \
	| LC_ALL=C sort -u > "$rigTmp/rigLiveScan"

## THE LIST. One line a file, its path under the family, and the reason it still carries the shape. A file carrying the shape with no row
## fails the check. The rework pass drops a row as it cleans that file.
printf '%s\n' \
	'myx.distro-agents/MAGIC.md|@ruling' \
	'myx.distro-agents/sh-test/atlassian/AgentsBoardJiraReflectKeepCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/board/AgentsBoardItemsContextCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/board/AgentsReviewRestartJoinCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/common/AgentsOnDemandThreadSetECheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/comms/AgentsAtlassianMemberWriteGateCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/harness/AgentsHarnessGrepFifoCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/magic/AgentsProvidesRedactionCheck.test.sh|@ruling' \
	'myx.distro-agents/sh-test/magic/AgentsTasksReadKeptCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/manager/AgentsManagerActiveRowsKeptCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/manager/AgentsManagerSessionRecentCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/member/AgentsIdleWaitForkCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/member/AgentsWaitConsoleMessageCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/runner/AgentsRunExecute.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsDismissOtherSessionCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsDutyScanStartableCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsMemberRootCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsScheduleHoldingFlagCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsScheduleManualSupervisionCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsScheduleStartReportCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsScheduleTermStartCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsSchedulerFlagsCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsSpawnDataRootCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsSpawnedRecordRowsBoundCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsStopSessionsCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsSupervisePidFileCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/session/AgentsTranscriptLastToolCheck.test.sh|@rework' \
	'myx.distro-agents/sh-test/spawn/AgentsSpawnJoinSessionIdCheck.test.sh|@rework' \
	'todo-sketchpad/magic-team-scratchpad/backlog/20261123-recovery.inputs/sessions/recovered-files/myx.distro-agents/sh-lib/session/AgentsTools.ScheduleThread.include|@archive' \
	'todo-sketchpad/magic-team-scratchpad/backlog/20261123-recovery.inputs/sessions/recovered-files/myx.distro-agents/sh-test/session/AgentsSpawnBriefFloorCheck.test.sh|@archive' \
	'todo-sketchpad/magic-team-scratchpad/backlog/20261123-recovery.inputs/sessions/recovered-files/myx.distro-agents/sh-test/session/AgentsSpawnDataRootCheck.test.sh|@archive' \
	'todo-sketchpad/magic-team-scratchpad/backlog/20261123-recovery.inputs/tests-comms/recovered-files/myx.distro-agents/sh-test/comms/AgentsCommsCacheCleanupCheck.test.sh|@archive' \
	'todo-sketchpad/magic-team-scratchpad/backlog/20261123-recovery.inputs/tests-comms/recovered-files/myx.distro-agents/sh-test/comms/AgentsCommsCacheSearchCheck.test.sh|@archive' \
	'todo-sketchpad/magic-team-scratchpad/backlog/20261123-recovery.inputs/tests-comms/recovered-files/myx.distro-agents/sh-test/comms/AgentsCommsEmailCacheCheck.test.sh|@archive' \
	| LC_ALL=C sort -u > "$rigTmp/rigListRows"

## THE REASONS a file stands on the list, each by its name.
printf '%s\n' \
	'@rework|a check header or a comment narrating its own red and green runs against a date; the rework pass rewrites it, as a piece of work of its own' \
	'@ruling|a comment or a document line naming an owner, a ruling or a measurement with its date; the rework pass rewrites it' \
	'@archive|a recovered copy under todo-sketchpad, kept whole as evidence and never edited' > "$rigTmp/rigReasonRows"

rigAssert "control: the family is read, and files of it carry the shape" \
	"$( [ -s "$rigTmp/rigLiveScan" ] && [ -s "$rigTmp/rigListRows" ] && echo read )" "read"
rigAssert "every file carrying the shape stands on the list" \
	"$( rigUnlisted "$rigTmp/rigListRows" "$rigTmp/rigLiveScan" | LC_ALL=C grep -c '^NOT ON THE LIST: ' || : )" "0"
rigAssert "the list holds no file the scan does not find" \
	"$( rigUnlisted "$rigTmp/rigListRows" "$rigTmp/rigLiveScan" | LC_ALL=C grep -c '^CLEAN ROW: ' || : )" "0"
rigAssert "every row's reason is a named one" \
	"$( LC_ALL=C awk -F'|' 'FNR == NR { reasonNamed[$1] = 1 ; next ; } { if ( ! ( $2 in reasonNamed ) ) reasonUnknown++ ; } END { print reasonUnknown + 0 ; }' "$rigTmp/rigReasonRows" "$rigTmp/rigListRows" )" "0"
rigAssert "every named reason is used by a row" \
	"$( LC_ALL=C awk -F'|' 'FNR == NR { reasonUsed[$2] = 1 ; next ; } { if ( ! ( $1 in reasonUsed ) ) reasonUnused++ ; } END { print reasonUnused + 0 ; }' "$rigTmp/rigListRows" "$rigTmp/rigReasonRows" )" "0"
printf 'the debt: %s file(s) carry the shape, %s on the list as @rework, %s @ruling, %s @archive\n' \
	"$( LC_ALL=C awk 'END { print NR + 0 ; }' "$rigTmp/rigLiveScan" )" \
	"$( LC_ALL=C awk -F'|' '$2 == "@rework" { reworkRows++ ; } END { print reworkRows + 0 ; }' "$rigTmp/rigListRows" )" \
	"$( LC_ALL=C awk -F'|' '$2 == "@ruling" { rulingRows++ ; } END { print rulingRows + 0 ; }' "$rigTmp/rigListRows" )" \
	"$( LC_ALL=C awk -F'|' '$2 == "@archive" { archiveRows++ ; } END { print archiveRows + 0 ; }' "$rigTmp/rigListRows" )"

if [ "$rigFails" -gt 0 ] ; then
	echo "⛔ COMMENT ATTRIBUTION CHECK FAILED: $rigFails of $(( rigFails + rigPasses )) assertion(s)" >&2
	exit 1
fi
echo "COMMENT_ATTRIBUTION: OK ($rigPasses assertions, offline)"
