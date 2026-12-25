#!/usr/bin/env bash
## The Config Checker run on the testing system (C1 of the refactorings epic): a group of tests
## that run the checker against the ACTUAL installation, not a stand-in, and hold that it checks
## every setting in place, working and connecting. `--manager-check-run` runs each domain's own
## read-only diagnosis (`--owner-setup-<domain> --check`), which changes nothing; the CLI sign-in
## gate of claude and the team token of slack are checked with the others.
## Held:
##   1. the call ends 0, and every domain answers, domain by domain in the one order; a domain may
##      print a row for each of its settings, each row eight TAB fields, its state one of
##      ok, warn, fail, skipped
##   2. the two domains whose check asks outside the machine are not one `skipped` row: their
##      checks run
##   3. one `summary` row, the last, sums every row: checks, ok, warn, fail, skipped, seconds, and
##      its counts add up
##   4. nothing is written: the run folder the checker keeps in the workspace's scratch is gone
##      after the call
## Live: the real owner-setup checks run, so how many settings each domain reports, and what it
## says of them, depends on this machine; the shape, the order and the summing do not.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTool="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
mkdir -p "$MMDAPP/.local/agents/scratch" || rigRefuse "no workspace scratch could be made for what the checks print"
rigOut="$( ( cd "$MMDAPP" && env MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" bash "$rigTool" --manager-check-run --seconds 90 ) 2> /dev/null < /dev/null )" || rigRc=$?
rigRc="${rigRc:-0}"
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}

echo "-- 1. every domain answers, in the one order, each row a known state --"
rigAssert "the call ends 0 though a check may fail: a diagnosis that finds a setting wrong is a row, not an error" "$rigRc" "0"
rigAssert "every domain answers, domain by domain in the order of the operation" "$( printf '%s\n' "$rigOut" | awk -F'\t' '$1 == "check" && !seenSet[$2]++ { printf "%s ", $2 ; }' )" "claude copilot grok scaleway slack storage "
rigAssert "each row has eight fields, and each state is one of ok, warn, fail, skipped" "$( printf '%s\n' "$rigOut" | awk -F'\t' '$1 == "check" { if ( NF != 8 ) badCount++ ; if ( $6 != "ok" && $6 != "warn" && $6 != "fail" && $6 != "skipped" ) badCount++ ; } END { print badCount + 0 ; }' )" "0"
rigAssert "the two domains whose check asks outside the machine are not skipped: their checks run" "$( printf '%s\n' "$rigOut" | awk -F'\t' '$1 == "check" && ($2 == "claude" || $2 == "slack") { if (!($2 in seenSet)) { seenSet[$2] = 1 ; if ($6 == "skipped") skippedSet[$2] = 1 ; else checkedSet[$2] = 1 ; } ; } END { printf "claude:%s slack:%s ", (checkedSet["claude"] ? "checked" : (skippedSet["claude"] ? "skipped" : "missing")), (checkedSet["slack"] ? "checked" : (skippedSet["slack"] ? "skipped" : "missing")) ; }' )" "claude:checked slack:checked "

echo "-- 2. the one summing row, the last --"
rigAssert "the summary sums every row: ok, warn, fail and skipped add up to the checks" "$( printf '%s\n' "$rigOut" | awk -F'\t' '$1 == "summary" { print ( ($2 + 0) == ($3 + $4 + $5 + $6) ) ; }' )" "1"
rigAssert "it counts every domain's rows, so at least six, one a domain" "$( printf '%s\n' "$rigOut" | awk -F'\t' '$1 == "summary" { print ( ($2 + 0) >= 6 ) ; }' )" "1"
rigAssert "and it is the last row, after every check row, naming the seconds it took" "$( printf '%s\n' "$rigOut" | awk -F'\t' '$1 == "summary" { print $1, NF, ( ($7 + 0) >= 0 ) ; }' | tail -1 ) $( printf '%s\n' "$rigOut" | awk -F'\t' '{ lastText = $1 ; } END { print lastText ; }' )" "summary 7 1 summary"

echo "-- 3. read-only, and the run folder gone after --"
rigAssert "the checker names the owner's read-only check alone, no apply and no set of its own" "$( grep -c -F -- '"--owner-setup-$runName" --check' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.ManagerCheck.decl.include" ) $( grep -c -F -e '"--owner-setup-$runName" --apply' -e '"--owner-setup-$runName" --set' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.ManagerCheck.decl.include" )" "1 0"
rigAssert "the run folder it kept in the workspace's scratch is gone after the call" "$( ls -1 "$MMDAPP/.local/agents/scratch" | grep -c '^AgentsManagerCheck\.' )" "0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ CONFIG CHECKER LIVE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'CONFIG_CHECKER_LIVE: OK (%d assertions, live, the real owner-setup checks)\n' "$rigPasses"
