#!/usr/bin/env bash
## Behavioural check on the sum a scan report is compared by (AgentsToolsInputScanReportSum, AgentsTools.InputScanDef.include).
## A wait on a scan wakes where the report's sum differs from the one the session was last given. The work-duty scan heads its
## report with the minute it was taken, so a sum that held that line would differ at every pass in a new minute, and a waiting
## duty would be given the same scan again as a change. Held:
##   1. two reports that differ only in the minute their heading names have the same sum
##   2. two reports that differ only in their token counters have the same sum, as before
##   3. a report with another line in its body has another sum
##   4. a heading of another member has another sum, and a line that only looks like the heading is summed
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

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCAN REPORT SUM CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SCAN_REPORT_SUM: OK (%d assertions, offline)\n' "$rigPassCount"
