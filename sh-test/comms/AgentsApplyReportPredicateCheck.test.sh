#!/usr/bin/env bash
## Behavioural check on the one predicate both apply-report refusals stand on (AgentsApplyReportCheck.awk, and
## AgentsTools.ApplyReport.include over it): a line that says a file was applied and gives no file path, no
## workspace, or no read-back, is a fault; a line that claims no apply is not measured at all. A file is named by
## its absolute path or by a place path. The workspace is named by a `workspace: <name>` field, or by the place path
## itself, which is a tree. Offline, no rig tree, no network. Held:
##   1. control: a line with the place path and cmp is clean
##   2. a line with the absolute path, its workspace field and its read-back is clean, which is the item's own form
##   3. a bare file name and a line number is three faults, one for the path, one for the workspace, one for the read-back
##   4. a place path with no read-back is exactly one fault, the read-back's
##   5. an absolute path with its workspace field and no read-back is exactly one fault, the read-back's
##   6. a read-back with a relative path and its workspace field is exactly one fault, the path's
##   7. a line claiming no apply is not measured, whatever it holds, a fraction of 3/4 included
##   8. an absolute path with no extension, its workspace field and no read-back is exactly one fault, the read-back's
##   9. the include prints the faults, and returns 1
##  10. the fault kinds are the three the scope names, and nothing else
##  11. the workspace is a marked field: clean with it, refused with only `in <name>`
##  12. an absolute path and its read-back with no workspace is exactly one fault, the workspace's
##  13. `in place` names no workspace, so that line carries the workspace fault
##  14. a place path and its read-back with no separate workspace is clean: the place names the tree
##  15. a workspace whose name holds a dot or a hyphen is read whole
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigComms="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms"
rigAwk="$rigComms/AgentsApplyReportCheck.awk"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigAwk" ] || rigRefuse "the predicate is not in the tree under test: $rigAwk"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRun(){ ## the text -- prints the faults, sets rigRc
	rigFaults="$( printf '%s\n' "$1" | LC_ALL=C awk -f "$rigAwk" )" ; rigRc=$?
}

echo "-- 1. control: the place path and its read-back --"
rigRun 'put in place (base): myx/style.css.tpl -> ws-sample:source/myx/style.css.tpl; read-back: ws-sample:source/myx/style.css.tpl, cmp clean against the staged file'
rigAssert "clean, and no fault printed" "$rigRc:[$rigFaults]" "0:[]"

echo "-- 2. the absolute path, its workspace and its read-back: the item's own form --"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/myx/style.css.tpl, workspace: ws-sample, read-back: cmp clean against the staged file'
rigAssert "clean, and no fault printed" "$rigRc:[$rigFaults]" "0:[]"

echo "-- 3. a bare name and a line number: all three faults --"
rigRun 'applied: style.css.tpl:1314'
rigAssert "rc 1, and one fault of each kind" \
	"$rigRc:$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-file-path: ' ):$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-workspace: ' ):$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-read-back: ' )" "1:1:1:1"

echo "-- 4. the place path, no read-back: the read-back's fault only --"
rigRun 'applied: ws-myx-devops:source/myx/style.css.tpl'
rigAssert "rc 1, one read-back fault, no path fault" \
	"$rigRc:$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-file-path: ' ):$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-read-back: ' )" "1:0:1"

echo "-- 5. an absolute path and its workspace, no read-back: the read-back's fault only --"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/myx/style.css.tpl, workspace: ws-sample'
rigAssert "rc 1, one read-back fault, no other" \
	"$rigRc:$( printf '%s\n' "$rigFaults" | grep -c -e '^applied-without-file-path: ' -e '^applied-without-workspace: ' ):$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-read-back: ' )" "1:0:1"

echo "-- 6. a read-back with a relative path: the path's fault only --"
rigRun 'applied: source/myx/style.css.tpl, workspace: ws-sample, cksum 1234-99'
rigAssert "rc 1, one path fault, no other" \
	"$rigRc:$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-file-path: ' ):$( printf '%s\n' "$rigFaults" | grep -c -e '^applied-without-workspace: ' -e '^applied-without-read-back: ' )" "1:1:0"

echo "-- 7. no apply claimed: not measured --"
rigRun 'style.css.tpl:1314 is where the rule stands, and the checks pass.'
rigAssert "clean, though the line holds a file and a line number" "$rigRc:[$rigFaults]" "0:[]"
rigRun 'applying the fix now, ws-myx-devops:source/myx/style.css.tpl open'
rigAssert "a gerund is no apply claimed either" "$rigRc:[$rigFaults]" "0:[]"
rigRun 'applied the fix and 3/4 checks are green'
rigAssert "a fraction is no file path, so the line is not measured" "$rigRc:[$rigFaults]" "0:[]"

echo "-- 8. an absolute path with no extension, its workspace and no read-back: the read-back's fault only --"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/Makefile, workspace: ws-sample'
rigAssert "rc 1, one read-back fault, no other" \
	"$rigRc:$( printf '%s\n' "$rigFaults" | grep -c -e '^applied-without-file-path: ' -e '^applied-without-workspace: ' ):$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-read-back: ' )" "1:0:1"

echo "-- 9. the include prints what the awk found, and returns 1 --"
type AgentsToolsApplyReportFaults > /dev/null 2>&1 || . "$rigComms/AgentsTools.ApplyReport.include" || rigRefuse "the include did not load"
rigIncludeFaults="$( printf 'applied: style.css.tpl:1314\n' | AgentsToolsApplyReportFaults )" ; rigIncludeRc=$?
rigAssert "the include answers 1 with the same three faults" \
	"$rigIncludeRc:$( printf '%s\n' "$rigIncludeFaults" | grep -c '^applied-without-' )" "1:3"
rigIncludeFaults="$( printf 'nothing was applied, the checks pass\n' | AgentsToolsApplyReportFaults )" ; rigIncludeRc=$?
rigAssert "and 0 for a report that claims no apply" "$rigIncludeRc:[$rigIncludeFaults]" "0:[]"

echo "-- 10. only the three fault kinds are named --"
rigRun 'applied: style.css.tpl:1314'
rigKinds="$( printf '%s\n' "$rigFaults" | awk -F: 'NF > 1 { print $1 ; }' )"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/myx/style.css.tpl, read-back: cmp clean against the staged file'
rigAssert "the kinds are the scope's three" \
	"$( printf '%s\n%s\n' "$rigKinds" "$( printf '%s\n' "$rigFaults" | awk -F: 'NF > 1 { print $1 ; }' )" | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" "applied-without-file-path applied-without-read-back applied-without-workspace "

echo "-- 11. the workspace is a marked field: clean with it, the workspace fault alone for the bare in-name form --"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/myx/style.css.tpl, workspace: ws-sample, read-back: cmp clean against the staged file'
rigAssert "clean with the marked field" "$rigRc:[$rigFaults]" "0:[]"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/myx/style.css.tpl in ws-sample, read-back: cmp clean against the staged file'
rigAssert "rc 1, the workspace fault alone, for the bare in-name form" \
	"$rigRc:$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-workspace: ' ):$( printf '%s\n' "$rigFaults" | grep -c -e '^applied-without-file-path: ' -e '^applied-without-read-back: ' )" "1:1:0"

echo "-- 12. an absolute path and its read-back with no workspace: the workspace fault only --"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/myx/style.css.tpl, read-back: cmp clean against the staged file'
rigAssert "rc 1, one workspace fault, no other" \
	"$rigRc:$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-workspace: ' ):$( printf '%s\n' "$rigFaults" | grep -c -e '^applied-without-file-path: ' -e '^applied-without-read-back: ' )" "1:1:0"

echo "-- 13. the phrase in place names no workspace --"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/myx/style.css.tpl in place, read-back: cmp clean against the staged file'
rigAssert "rc 1, the workspace fault, and no other" \
	"$rigRc:$( printf '%s\n' "$rigFaults" | grep -c '^applied-without-workspace: ' ):$( printf '%s\n' "$rigFaults" | grep -c -e '^applied-without-file-path: ' -e '^applied-without-read-back: ' )" "1:1:0"

echo "-- 14. a place path names its own tree --"
rigRun 'put in place (base): myx/style.css.tpl -> ws-sample:source/myx/style.css.tpl; read-back: ws-sample:source/myx/style.css.tpl, cmp clean against the staged file'
rigAssert "clean, with no separate workspace field" "$rigRc:[$rigFaults]" "0:[]"

echo "-- 15. a workspace name with a dot or a hyphen is read whole --"
rigRun 'applied /Users/myx/Workspaces/ws-sample/source/myx/style.css.tpl, workspace: ws-myx.ae3-devel, read-back: cksum 1234-99'
rigAssert "clean" "$rigRc:[$rigFaults]" "0:[]"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ APPLY REPORT PREDICATE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'APPLY_REPORT_PREDICATE: OK (%d assertions, offline)\n' "$rigPassCount"
