#!/usr/bin/env bash
## Behavioural check on every call into the CheckList store family standing in code that loaded its include. The family
## is modelled in `sh-lib/harness/AgentsHarnessBatch.include`, and a model-path function that calls into it with no
## guarded load of its own runs `command not found` on exactly the runs that reached it with nothing loaded: a tools-off
## round skips the nudge gate, so the state-on-disk call a restart leg makes is that run's first touch, and the CheckList
## paragraph the fresh leg needs is lost. A rig where the include is reachable cannot see this, so the reading is taken
## from the source: every shell file of sh-lib, found by a glob, scanned for a call whose scope has no guarded load.
## Held:
##   1. the tree as it stands: no call into the family in a scope that has not loaded it, and calls were found to judge
##   2. the control that makes 1 a reading: a copy with the state-on-disk guard taken out names that one call, alone
##   3. the control for a nested scope: a copy with the nudge gate's guard taken out names that one call, alone
##   4. a family file defining no function stops the scan instead of reporting a clean tree
## Offline: it reads the source tree, and every copy it makes lives in a rig folder the EXIT trap removes.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents"
rigShLib="$rigHere/sh-lib"
rigScanFile="$rigHere/sh-test/harness/AgentsHarnessBatchIncludeGuardScan.awk"
rigFamily="$rigShLib/harness/AgentsHarnessBatch.include"
rigHarness="$rigShLib/harness/AgentsUniversalHarness.sh"
rigRefuse(){ ## why -- a rig that could not reach its subject never reaches a PASS line, which reads like a result
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigShLib" ] || rigRefuse "the package is not at the origin this workspace resolves: $rigHere"
[ -f "$rigScanFile" ] || rigRefuse "the scan this check runs is missing: $rigScanFile"
[ -f "$rigFamily" ] || rigRefuse "the CheckList store family is missing: $rigFamily"
[ -f "$rigHarness" ] || rigRefuse "the harness this check judges is missing: $rigHarness"
. "$rigHere/sh-test/check-fixtures/rig-temp.include.sh" || rigRefuse "the rig's own folder maker is missing"
rigTmp="$( rigTempDir AgentsHarnessBatchIncludeGuardCheck )" || exit 1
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

## The subject, by a glob over the tree, so a file added or moved is still read.
LC_ALL=C find "$rigShLib" -type f \( -name '*.include' -o -name '*.sh' \) | LC_ALL=C sort > "$rigTmp/subject.list"
rigSubjectCount="$( awk 'END { print NR + 0 ; }' "$rigTmp/subject.list" )"
rigAssert "the tree offers files to scan"                       "$(( rigSubjectCount > 0 ? 1 : 0 ))" 1

rigScan(){ ## family file, files... -- the scan's whole output, its own status passed on
	LC_ALL=C awk -v FAMILY_PATH="$1" -f "$rigScanFile" "${@:2}" 2>&1
}
rigField(){ ## scan output, the name of a field of its one SCAN line -- that field's number
	LC_ALL=C awk -v field="$2" '
		$1 == "SCAN" { for ( at = 2 ; at <= NF ; at++ ) { if ( index( $(at), field "=" ) == 1 ) { print substr( $(at), length( field ) + 2 ) ; exit } } }
	' <<< "$1"
}
rigRows(){ ## scan output, a row's first word -- its rows, one a line, each as `file <TAB> scope <TAB> called`
	LC_ALL=C awk -v kind="$2" '$1 == kind { sub( /^[^\t]*\t/, "" ) ; print ; }' <<< "$1"
}
## A copy of one file with the guarded load above a named line taken out: the load that serves that very call.
rigCutGuardAbove(){ ## file, a substring of the line the guard stands above -- the copy's path, published
	local cutFrom="$1" cutMarker="$2" cutTo="$rigTmp/cut/$( basename "$1" )" cutKept=""
	mkdir -p "${cutTo%/*}" || return 1
	LC_ALL=C awk -v marker="$cutMarker" '
		index( $0, "AgentsHarnessBatch.include" ) > 0 { buffered = $0 ; bufferedAt = NR ; next }
		buffered != "" && index( $0, marker ) > 0 { buffered = "" ; bufferedAt = 0 ; next }
		buffered != "" { print buffered ; buffered = "" ; bufferedAt = 0 }
		{ print }
		END { if ( buffered != "" ) print buffered }
	' "$cutFrom" > "$cutTo" || return 1
	[ -f "$cutTo" ] || return 1
	bash -n "$cutTo" || return 1
	printf '%s' "$cutTo"
}
rigScanWith(){ ## a copy's path -- the scan over the tree with that one file in its place
	LC_ALL=C awk -v FAMILY_PATH="$rigFamily" -f "$rigScanFile" \
		$( LC_ALL=C awk -v swap="$1" '$0 == swap { next } { print }' "$rigTmp/subject.list" ) "$1" 2>&1
}
rigGuardCount(){ ## file -- how many guarded loads of the family it holds
	LC_ALL=C grep -c 'AgentsHarnessBatch.include' "$1" || :
}

echo "-- 1. every call into the family stands in code that loaded its include --"
rigLive="$( rigScan "$rigFamily" $( cat "$rigTmp/subject.list" ) )" ; rigLiveRc=$?
rigAssert "the scan answers about the family it was given"      "$(( $( rigField "$rigLive" guards ) > 0 ? 1 : 0 ))" 1
rigAssert "and it found calls to judge"                         "$(( $( rigField "$rigLive" calls ) > 0 ? 1 : 0 ))" 1
rigAssert "no call stands without its scope's load"             "$( rigField "$rigLive" violations )" 0
rigAssert "so no call is named"                                 "$( rigRows "$rigLive" violation )" ""
rigAssert "the scan itself exits clean"                         "$rigLiveRc" 0

echo "-- 2. the control: with the state-on-disk guard taken out, that one call is named --"
rigStateCopy="$( rigCutGuardAbove "$rigHarness" 'if AgentsHarnessCheckListPlace 2> /dev/null && [ -s "$harnessCheckListFolder/' )" \
	|| rigRefuse "the state-on-disk copy could not be built"
rigAssert "the copy lost exactly that one load"                 "$( rigGuardCount "$rigStateCopy" )" "$(( $( rigGuardCount "$rigHarness" ) - 1 ))"
rigStateScan="$( rigScanWith "$rigStateCopy" )"
rigAssert "one call is named, and no other"                     "$( rigField "$rigStateScan" violations )" 1
rigAssert "it is the state-on-disk call into the family"        "$( rigRows "$rigStateScan" violation | LC_ALL=C awk -F'\t' '{ print $2, $3 ; }' )" "AgentsHarnessStateOnDiskText AgentsHarnessCheckListPlace"

echo "-- 3. the control for a nested scope: with the nudge gate's guard taken out, that one call is named --"
rigNudgeCopy="$( rigCutGuardAbove "$rigHarness" 'if AgentsHarnessCheckListPlace && [ -f "$harnessCheckListFolder/' )" \
	|| rigRefuse "the nudge gate copy could not be built"
rigAssert "the copy lost exactly that one load"                 "$( rigGuardCount "$rigNudgeCopy" )" "$(( $( rigGuardCount "$rigHarness" ) - 1 ))"
rigNudgeScan="$( rigScanWith "$rigNudgeCopy" )"
rigAssert "one call is named, and no other"                     "$( rigField "$rigNudgeScan" violations )" 1
rigAssert "it is the nudge gate's call into the family"         "$( rigRows "$rigNudgeScan" violation | LC_ALL=C awk -F'\t' '{ print $3 ; }' )" AgentsHarnessCheckListPlace
rigAssert "and it is no function's, which is where the gate stands" "$( rigRows "$rigNudgeScan" violation | LC_ALL=C awk -F'\t' '{ print $2 ; }' )" file

echo "-- 4. a family defining no function stops the scan --"
: > "$rigTmp/empty.family"
rigEmptyOut="$( rigScan "$rigTmp/empty.family" "$rigHarness" )" ; rigEmptyRc=$?
rigAssert "the scan refuses a family it cannot read"            "$( LC_ALL=C awk 'index( $0, "SCAN-FAILED" ) == 1 { print "refused" ; }' <<< "$rigEmptyOut" )" refused
rigAssert "and says so on its own status"                       "$(( rigEmptyRc != 0 ? 1 : 0 ))" 1
rigAssert "it prints no verdict line for an unread family"      "$( LC_ALL=C awk '$1 == "SCAN" { print }' <<< "$rigEmptyOut" )" ""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BATCH INCLUDE GUARD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a model-path call into the CheckList store family runs with no include loaded, so it fails on the first run that reaches it with nothing loaded" >&2
	echo "  fix:  guard that call with the load its siblings carry -- never the assertion" >&2
	exit 1
fi
printf 'HARNESS_BATCH_INCLUDE_GUARD: OK (%d assertions, offline)\n' "$rigPassCount"
