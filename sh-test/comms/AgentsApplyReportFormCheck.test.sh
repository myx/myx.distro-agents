#!/usr/bin/env bash
## Behavioural check on the apply report form (task-20261117T2241Z), sh-lib/templates/epic-apply-report.document.format.md
## read as its own file: its `# Contract` states the three things each applied line carries, and the refusal for a line
## that leaves one out. The predicate (AgentsApplyReportCheck.awk) measures exactly what this contract states, so the
## two are read against each other here: the marker the form names is the marker the predicate reads.
## Offline, the package's own files only, no rig tree. Held:
##   1. control: the form is in the tree under test, and its `# Contract` holds rule lines
##   2. the `{{applied}}` rule names all three: the absolute path, the workspace as `workspace: <name>`, and the read-back
##   3. the `{{applied}}` rule states the place path as its own tree, which is the one form needing no separate workspace
##   4. a refusal rule names the workspace among what is missing, so the reader is told what a refusal asks for
##   5. the marker the form names is the one the predicate reads, so the two cannot drift apart
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPkg/sh-lib/templates/epic-apply-report.document.format.md" ] || rigRefuse "the apply report form is not in the tree under test"
[ -f "$rigPkg/sh-lib/comms/AgentsApplyReportCheck.awk" ] || rigRefuse "the apply report predicate is not in the tree under test"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The rule lines of the form's own `# Contract`, which is where its normative text lives.
rigRules="$( LC_ALL=C awk '/^# Contract$/ { inContract = 1 ; next ; } inContract && /^- rule: / { print ; }' "$rigPkg/sh-lib/templates/epic-apply-report.document.format.md" )"
rigAppliedRule="$( printf '%s\n' "$rigRules" | LC_ALL=C grep -F -- '`{{applied}}` is what the apply tool applied' )"

echo "-- 1. control: the form is there, and its contract holds rule lines --"
rigAssert "the form's contract holds rule lines" "$( printf '%s\n' "$rigRules" | LC_ALL=C awk 'NF { ruleCount++ ; } END { print ( ruleCount > 0 ? "some" : "none" ) ; }' )" "some"
rigAssert "and the applied rule is one of them" "$( printf '%s\n' "$rigAppliedRule" | LC_ALL=C awk 'END { print NR ; }' )" "1"

echo "-- 2. the applied rule names the path, the workspace and the read-back --"
rigAssert "the absolute path" "$( printf '%s' "$rigAppliedRule" | LC_ALL=C grep -c -F 'absolute path' )" "1"
rigAssert "the workspace as the marker the predicate reads" "$( printf '%s' "$rigAppliedRule" | LC_ALL=C grep -c -F 'workspace: <name>' )" "1"
rigAssert "the read-back" "$( printf '%s' "$rigAppliedRule" | LC_ALL=C grep -c -F 'read-back' )" "1"

echo "-- 3. the place path is stated as its own tree --"
rigAssert "the place path needs no separate workspace" \
	"$( printf '%s' "$rigAppliedRule" | LC_ALL=C grep -c -F 'A line naming the file as `<place>:<relative path>` already names its tree' )" "1"

echo "-- 4. a refusal rule names the workspace among what is missing --"
rigAssert "the refusal rule names the workspace" \
	"$( printf '%s\n' "$rigRules" | LC_ALL=C grep -F 'is refused by the handback and by a declared relay' | LC_ALL=C grep -c -F 'without its workspace' )" "1"

echo "-- 5. the form's marker is the predicate's marker --"
rigAssert "the predicate reads the same marker, and prints its fault kind" \
	"$( LC_ALL=C grep -c -F 'applied-without-workspace' "$rigPkg/sh-lib/comms/AgentsApplyReportCheck.awk" ):$( LC_ALL=C grep -c 'workspace:' "$rigPkg/sh-lib/comms/AgentsApplyReportCheck.awk" )" "2:2"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ APPLY REPORT FORM CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'APPLY_REPORT_FORM: OK (%d assertions, offline)\n' "$rigPassCount"
