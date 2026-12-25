#!/usr/bin/env bash
## Behavioural check on every call into the CheckList store family standing in code that loaded its include. The family
## is modelled in `sh-lib/harness/AgentsHarnessBatch.decl.include`, and a model-path function that calls into it with no
## guarded load of its own runs `command not found` on the runs that reach it with nothing loaded: a tools-off round
## skips the nudge gate, so the state-on-disk call a restart leg makes is that run's first touch, and the CheckList
## paragraph the fresh leg needs is lost. A rig where the include is reachable cannot see this, so the reading comes
## from the source: every shell file of sh-lib, found by a glob, scanned for a call whose scope has no guarded load.
## Held:
##   1. the tree as it stands: no call into the family in a scope that has not loaded it, with calls found to judge
##   2. the control that makes 1 a reading: a copy with the state-on-disk load taken out names that one call, alone
##   3. the control for the other scope: a copy with the nudge gate's load taken out names that one call, alone
##   4. a family file defining no function stops the scan instead of reporting a clean tree
## Offline: it reads the source tree, and every copy it makes lives in a rig folder its EXIT trap removes.
## Guards: sh-lib/harness/AgentsHarnessBatch.decl.include sh-lib/harness/AgentsUniversalHarness.sh
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents"
rigShLib="$rigHere/sh-lib"
rigScanFile="$rigHere/sh-test/harness/AgentsHarnessBatchIncludeGuardScan.awk"
rigCutFile="$rigHere/sh-test/harness/AgentsHarnessBatchIncludeGuardCut.awk"
rigFamily="$rigShLib/harness/AgentsHarnessBatch.decl.include"
rigHarness="$rigShLib/harness/AgentsUniversalHarness.sh"
rigRefuse(){ ## why -- a rig that could not reach its subject never reaches a PASS line, which reads like a result
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigShLib" ] || rigRefuse "the package is not at the origin this workspace resolves: $rigHere"
for rigNeeded in "$rigScanFile" "$rigCutFile" "$rigFamily" "$rigHarness" ; do
	[ -f "$rigNeeded" ] || rigRefuse "a file this check reads is missing: $rigNeeded"
done
. "$rigHere/sh-test/check-fixtures/rig-temp.include.sh" || rigRefuse "the rig's own folder maker is missing"
rigTmp="$( rigTempDir AgentsHarnessBatchIncludeGuardCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1"
		rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
		rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The subject, by a glob over the tree, so a file added or moved is still read.
LC_ALL=C find "$rigShLib" -type f \( -name '*.include' -o -name '*.sh' \) | LC_ALL=C sort > "$rigTmp/subject.list"
rigSubjectCount="$( LC_ALL=C awk 'END { print NR + 0 ; }' "$rigTmp/subject.list" )"
rigAssert "the tree offers files to scan" "$(( rigSubjectCount > 0 ? 1 : 0 ))" 1

rigScan(){ ## the files to read -- the scan's whole output
	LC_ALL=C awk -v FAMILY_PATH="$rigFamily" -f "$rigScanFile" "$@" 2>&1
}
rigField(){ ## scan output, a field name of its one SCAN line -- that field's number, empty where there is no such line
	LC_ALL=C awk -v fieldName="$2" '
		$1 == "SCAN" { for ( fieldAt = 2 ; fieldAt <= NF ; fieldAt++ ) { if ( index( $(fieldAt), fieldName "=" ) == 1 ) { print substr( $(fieldAt), length( fieldName ) + 2 ) ; exit ; } ; } ; }
	' <<< "$1"
}
rigRows(){ ## scan output, a row's first word -- its rows, each as `file scope called`, the file by its own name
	LC_ALL=C awk -v rowKind="$2" -F'\t' '
		$1 == rowKind {
			partCount = split( $2, pathPart, "/" )
			sub( /:[0-9]+$/, "", pathPart[partCount] )
			print pathPart[partCount] " " $3 " " $4 ;
		}
	' <<< "$1"
}
rigCutAbove(){ ## file, a substring of the line that load serves, a folder for the copy -- the copy's path
	local cutFrom="$1" cutMarker="$2" cutDir="$3" cutTo="$3/$( basename "$1" )"
	mkdir -p "$cutDir" || return 1
	LC_ALL=C awk -v markerText="$cutMarker" -v loadName="AgentsHarnessBatch.decl.include" -v reachLines=3 -f "$rigCutFile" "$cutFrom" > "$cutTo" || return 1
	bash -n "$cutTo" || return 1
	printf '%s' "$cutTo"
}
rigCutControl(){ ## what the copy is for, file, a substring of the line that load serves, a folder for the copy -- its path
	local cutWhat="$1" cutPath=""
	cutPath="$( rigCutAbove "$2" "$3" "$4" )" && { printf '%s' "$cutPath" ; return 0 ; }
	## The tree no longer carries that load, so this control has nothing to remove: counted as the failure it is, never
	## a rig fault, since section 1 is what names the real finding. A green section 1 beside this one is no green run.
	printf '  FAIL  the tree no longer carries the load this control removes (%s), so section 1 must have named it\n' "$cutWhat"
	rigFailCount=$(( rigFailCount + 1 ))
	return 1
}
rigScanWith(){ ## a copy of one file -- the scan over the tree with that one file in its place
	LC_ALL=C awk -v FAMILY_PATH="$rigFamily" -f "$rigScanFile" \
		$( LC_ALL=C awk -v swapName="$1" '$0 == swapName { next ; } { print ; }' "$rigTmp/subject.list" ) "$1" 2>&1
}
rigLoadCount(){ ## file -- how many guarded loads of the family it holds
	LC_ALL=C grep -c 'AgentsHarnessBatch.decl.include' "$1" || :
}

echo "-- 1. every call into the family stands in code that loaded its include --"
rigLive="$( rigScan $( cat "$rigTmp/subject.list" ) )" ; rigLiveRc=$?
rigAssert "the scan answers about the family it was given" "$(( $( rigField "$rigLive" guards ) > 0 ? 1 : 0 ))" 1
rigAssert "and it found calls to judge"                    "$(( $( rigField "$rigLive" calls ) > 0 ? 1 : 0 ))" 1
rigAssert "no call stands without its scope's load"        "$( rigField "$rigLive" violations )" 0
rigAssert "so no call is named"                            "$( rigRows "$rigLive" violation )" ""
rigAssert "the scan itself exits clean"                    "$rigLiveRc" 0

echo "-- 2. the control: with the state-on-disk load taken out, that one call is named --"
rigStateCopy="$( rigCutControl "the state-on-disk load" "$rigHarness" 'if AgentsHarnessBatch 2> /dev/null && [ -s "$harnessCheckListFolder/' "$rigTmp/cut-state" )" || rigStateCopy=""
if [ -n "$rigStateCopy" ] ; then
	rigAssert "the copy lost exactly that one load"            "$( rigLoadCount "$rigStateCopy" )" "$(( $( rigLoadCount "$rigHarness" ) - 1 ))"
	rigStateScan="$( rigScanWith "$rigStateCopy" )"
	rigAssert "one call is named, and no other"                "$( rigField "$rigStateScan" violations )" 1
	rigAssert "it is the state-on-disk call into the family"   "$( rigRows "$rigStateScan" violation )" "AgentsUniversalHarness.sh AgentsHarnessStateOnDiskText AgentsHarnessBatch"
fi

echo "-- 3. the control for the other scope: with the nudge gate's load taken out, that one call is named --"
rigNudgeCopy="$( rigCutControl "the nudge gate's load" "$rigHarness" 'if AgentsHarnessBatch && [ -f "$harnessCheckListFolder/' "$rigTmp/cut-nudge" )" || rigNudgeCopy=""
if [ -n "$rigNudgeCopy" ] ; then
	rigAssert "the copy lost exactly that one load"            "$( rigLoadCount "$rigNudgeCopy" )" "$(( $( rigLoadCount "$rigHarness" ) - 1 ))"
	rigNudgeScan="$( rigScanWith "$rigNudgeCopy" )"
	rigAssert "one call is named, and no other"                "$( rigField "$rigNudgeScan" violations )" 1
	rigAssert "it is the nudge gate's call into the family"    "$( rigRows "$rigNudgeScan" violation )" "AgentsUniversalHarness.sh file AgentsHarnessBatch"
fi

echo "-- 4. a family defining no function stops the scan --"
: > "$rigTmp/empty.family"
rigEmptyOut="$( LC_ALL=C awk -v FAMILY_PATH="$rigTmp/empty.family" -f "$rigScanFile" "$rigHarness" 2>&1 )" ; rigEmptyRc=$?
rigAssert "the scan refuses a family it cannot read"       "$( LC_ALL=C awk 'index( $0, "SCAN-FAILED" ) == 1 { print "refused" ; }' <<< "$rigEmptyOut" )" refused
rigAssert "and says so on its own status"                  "$(( rigEmptyRc != 0 ? 1 : 0 ))" 1
rigAssert "it prints no verdict line for such a family"    "$( LC_ALL=C awk '$1 == "SCAN" { print ; }' <<< "$rigEmptyOut" )" ""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BATCH INCLUDE GUARD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a model-path call into the CheckList store family runs with no include loaded, so it fails on the first run that reaches it before anything loaded it" >&2
	echo "  fix:  guard that call with the load its siblings carry -- never the assertion" >&2
	exit 1
fi
printf 'HARNESS_BATCH_INCLUDE_GUARD: OK (%d assertions, offline)\n' "$rigPassCount"
