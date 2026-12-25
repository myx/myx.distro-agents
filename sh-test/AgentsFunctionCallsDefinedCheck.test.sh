#!/usr/bin/env bash
## Behavioural check that every package function a shell file calls is defined by some file. A rename sweep that misses a caller leaves a call to nothing: the shell
## dies at that call with status 127, and only on the path that reaches it. One scanner (AgentsFunctionCallsDefinedScan.awk) reads every shell file of sh-lib,
## sh-scripts and sh-test, taken by a find and never a typed list. Held:
##   1. THE SCANNER CAN FAIL: a constructed file calling names no file defines is reported, once each, for a call at command position, inside a `$( )`, after
##      `if`, after rigRun, and as the operand of `type`
##   2. WHAT IS NOT A CALL IS LEFT ALONE: a defined name, a comment, prose in a string, a variable, a file name and a case label
##   3. AN APPROVED NAME IS SKIPPED, and only that name
##   4. A STUB A CHECK DEFINES COVERS A CHECK ONLY: a call in sh-lib or sh-scripts needs a definition in sh-lib or sh-scripts
##   5. THE TREE IS CLEAN: no call in sh-lib, sh-scripts or sh-test names a function that no file defines
## Offline; only the rig's own tree is written.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigScan="$rigPackage/sh-test/AgentsFunctionCallsDefinedScan.awk"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigScan" ] || rigRefuse "the scanner is not at $rigScan"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsFunctionCallsDefinedCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
## Names that no file defines and that are called or named on purpose, one reason each.
rigApproved="$( printf '%s\t%s\n' \
	AgentsHarnessRootsOriginTools 'a function the roots index makes at run time, by eval of a copy of DistroAgentsTools' \
	AgentsCommonSyntaxRow 'a function AgentsCommonSyntaxIndex.awk prints into the index file the first call writes' \
	AgentsExchangeBearer 'the one function every exchange adapter owes; the adapter is sourced at run time and declare -F tests for it' \
	AgentsWireStream 'a script name inside an awk regular expression of a multi-line single-quoted program' \
	AgentsFixtureDefinedNowhere 'the name the undefined-call check builds a package around, defined nowhere on purpose' \
	AgentsToolsX 'a line of a probe include the hot-path check writes, never run' \
	AgentsSpawnedStoreNewestInto 'a line of a probe include the hot-path check writes, never run' )"
rigScanList(){ ## list file, approved rows -- the rows the scan prints, in rigRows
	LISTFILE="$1" APPROVED="$2" LC_ALL=C timeout 60 awk -f "$rigScan" > "$rigTmp/rows.txt" 2> "$rigTmp/rows.err" || rigRefuse "the scan failed or ran over 60 seconds: $( head -n 3 "$rigTmp/rows.err" )"
	rigRows="$( sed 's/^[^ ]* //; s/ is called here.*$//' "$rigTmp/rows.txt" | sort | tr '\n' ' ' )"
}

echo "-- 1. the scanner can fail --"
mkdir -p "$rigTmp/fx"
printf '%s\n' \
	'AgentsToolsRigDefined(){ :; }' \
	'AgentsToolsRigDefined "$1"' \
	'AgentsToolsRigMissingOne "$1"' \
	'rigValue="$( AgentsToolsRigMissingTwo a )"' \
	'type AgentsToolsRigMissingThree > /dev/null 2>&1 || . "$1"' \
	'if AgentsToolsRigMissingFour ; then :; fi' \
	'rigRun '"'"'AgentsToolsRigMissingFive a'"'" \
	> "$rigTmp/fx/lib.include"
printf 'lib\t%s\n' "$rigTmp/fx/lib.include" > "$rigTmp/list.tsv"
rigScanList "$rigTmp/list.tsv" ""
rigAssert "each name no file defines is reported, once" "$rigRows" "AgentsToolsRigMissingFive AgentsToolsRigMissingFour AgentsToolsRigMissingOne AgentsToolsRigMissingThree AgentsToolsRigMissingTwo "

echo "-- 2. what is not a call --"
printf '%s\n' \
	'AgentsToolsRigDefined(){ :; }' \
	'## AgentsToolsRigComment is named in a comment' \
	'echo "AgentsToolsRigProse is named in a message"' \
	'AgentsToolsRigVariable="x"' \
	'rigValue="$AgentsToolsRigVariable ${AgentsToolsRigVariable:-}"' \
	'. "$rigHere/AgentsToolsRigFile.decl.include"' \
	'case "$1" in' \
	'AgentsToolsRigCaseLabel) : ;;' \
	'esac' \
	'rigValue="$( grep -c -E '"'"'a|AgentsToolsRigPattern'"'"' "$1" )"' \
	'AgentsToolsRigDefined' \
	> "$rigTmp/fx/quiet.include"
printf 'lib\t%s\n' "$rigTmp/fx/quiet.include" > "$rigTmp/list.tsv"
rigScanList "$rigTmp/list.tsv" ""
rigAssert "nothing is reported" "$rigRows" ""

echo "-- 3. an approved name --"
printf 'lib\t%s\n' "$rigTmp/fx/lib.include" > "$rigTmp/list.tsv"
rigScanList "$rigTmp/list.tsv" "$( printf '%s\t%s' AgentsToolsRigMissingOne 'a reason' )"
rigAssert "only the approved name is skipped" "$rigRows" "AgentsToolsRigMissingFive AgentsToolsRigMissingFour AgentsToolsRigMissingThree AgentsToolsRigMissingTwo "

echo "-- 4. a stub of a check --"
printf '%s\n' 'AgentsToolsRigStub(){ :; }' 'AgentsToolsRigStub' > "$rigTmp/fx/stub.sh"
printf '%s\n' 'AgentsToolsRigStub' > "$rigTmp/fx/caller.include"
printf 'test\t%s\nlib\t%s\n' "$rigTmp/fx/stub.sh" "$rigTmp/fx/caller.include" > "$rigTmp/list.tsv"
rigScanList "$rigTmp/list.tsv" ""
rigAssert "a call in a lib file is not covered by a stub in a check" "$rigRows" "AgentsToolsRigStub "
printf 'test\t%s\ntest\t%s\n' "$rigTmp/fx/stub.sh" "$rigTmp/fx/caller.include" > "$rigTmp/list.tsv"
rigScanList "$rigTmp/list.tsv" ""
rigAssert "a call in a check is covered by a stub in a check" "$rigRows" ""

echo "-- 5. the tree is clean --"
{ find "$rigPackage/sh-lib" "$rigPackage/sh-scripts" -type f \( -name '*.include' -o -name '*.sh' \) | awk '{ print "lib\t" $0 ; }' ; find "$rigPackage/sh-test" -type f \( -name '*.include' -o -name '*.sh' \) | awk '{ print "test\t" $0 ; }' ; } > "$rigTmp/list.tsv"
rigAssert "the population is read, not none" "$( [ "$( wc -l < "$rigTmp/list.tsv" )" -gt 500 ] && printf many || printf few )" many
rigScanList "$rigTmp/list.tsv" "$rigApproved"
rigAssert "no file calls a function that no file defines$( [ ! -s "$rigTmp/rows.txt" ] || printf '\n%s' "$( sed "s|^$rigPackage/||" "$rigTmp/rows.txt" )" )" "$( wc -l < "$rigTmp/rows.txt" | tr -d ' ' )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ FUNCTION CALLS DEFINED CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'FUNCTION_CALLS_DEFINED: OK (%d assertions, offline)\n' "$rigPass"
