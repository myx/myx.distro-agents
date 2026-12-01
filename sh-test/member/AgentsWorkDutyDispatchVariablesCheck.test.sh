#!/usr/bin/env bash
## Behavioural check on the variables block of a work-duty dispatch (AgentsToolsWorkDutyDispatchVariables, AgentsTools.WorkDutyDispatch.include).
## The dispatch is the task of the run, and a rewind of a duty rebuilds from it, so it holds no scan text: a scan taken at the start would stay
## in every later cycle, ahead of the current one. It names the one file that always holds the current scan. Held:
##   1. for a run with a scan the block holds the fixed `scan-result:` line once
##   2. it holds no line of the scan's body, whatever the size of the scan, and no count of its bytes or lines
##   3. two different scans give the same block, byte for byte
##   4. for a run with no scan the block holds `scan-result: none`, and not the fixed line
##   5. the session id, the spawn id and the started-at line are in it as they were
##   6. for a run with a sandbox the line names the file where the spawner puts it: input-scan.md in the run's own folder of input/, which
##      is named by the spawn id
## Offline: the function is called alone, with no tool and no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigInclude="$rigOrigin/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.WorkDutyDispatch.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the dispatch include is not at the origin this workspace resolves: $rigInclude"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWorkDutyDispatchVariablesCheck )" || exit 1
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
rigCount(){ ## file, text -- how many lines of the file are exactly the text
	LC_ALL=C grep -c -x -F -- "$2" "$1" || :
}
rigHolds(){ ## file, text -- how many lines of the file hold the text
	LC_ALL=C grep -c -F -- "$2" "$1" || :
}
rigVariables(){ ## out file, scan file ('' for none), the run's sandbox root ('' for a call with none)
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		unset MDAT_SPAWN_SANDBOX_ROOT
		[ -z "${3:-}" ] || export MDAT_SPAWN_SANDBOX_ROOT="$3"
		. "$rigInclude"
		AgentsToolsWorkDutyDispatchVariables rig-session rig-spawn "2026-10-26 14:00 UTC" "$2" magic-coordinator ) > "$1"
}
rigFixedOf(){ ## scan file -- the one line the block gives for it
	printf 'scan-result: %s -- the current scan of this duty, kept current by the tooling: read its first two hundred lines with Read, once at the start of each cycle' "$1"
}

## A short scan, and one past the 16384 bytes the block used to copy: each line of its body is a marker no other text holds.
{ printf '# Scan\n\n'; for rigAt in 1 2 3 ; do printf 'RIG-SCAN-BODY-%s the first scan reads this line\n' "$rigAt" ; done ; } > "$rigTmp/small.md"
{ printf '# Scan\n\n'; rigAt=1 ; while [ "$rigAt" -le 700 ] ; do printf 'RIG-BIG-BODY-%s the big scan reads this line, a line of about sixty bytes\n' "$rigAt" ; rigAt=$(( rigAt + 1 )) ; done ; } > "$rigTmp/big.md"
{ printf '# Other\n\n'; printf 'RIG-OTHER-BODY the other scan reads this line\n' ; } > "$rigTmp/other.md"
rigVariables "$rigTmp/small.out" "$rigTmp/small.md"
rigVariables "$rigTmp/big.out" "$rigTmp/big.md"
## The same file with another scan in it: the block names the file, so it must not change.
cp "$rigTmp/other.md" "$rigTmp/small.md"
rigVariables "$rigTmp/other.out" "$rigTmp/small.md"
rigVariables "$rigTmp/none.out" ""
rigVariables "$rigTmp/missing.out" "$rigTmp/no-such-scan.md"

echo "-- 1. the fixed line --"
rigAssert "a run with a scan: the fixed scan-result line, once"                       "$( rigCount "$rigTmp/small.out" "$( rigFixedOf "$rigTmp/small.md" )" )" 1
rigAssert "a scan past the old copy cap: the same line, once"                         "$( rigCount "$rigTmp/big.out" "$( rigFixedOf "$rigTmp/big.md" )" )" 1
echo "-- 2. no scan text and no count --"
rigAssert "no line of a short scan's body is in the block"                            "$( rigHolds "$rigTmp/small.out" 'RIG-SCAN-BODY' )" 0
rigAssert "no line of a long scan's body is in the block"                             "$( rigHolds "$rigTmp/big.out" 'RIG-BIG-BODY' )" 0
rigAssert "no scan heading is in it"                                                  "$( rigHolds "$rigTmp/small.out" 'The input scan of this start' ):$( rigHolds "$rigTmp/small.out" '# Scan' )" 0:0
rigAssert "no count of bytes or lines of the scan is in it"                           "$( LC_ALL=C grep -c -E '[0-9]+ (bytes|lines)' "$rigTmp/big.out" || : )" 0
echo "-- 3. the scan does not change the block --"
rigAssert "another scan in the same file gives the same block, byte for byte"         "$( cmp -s "$rigTmp/small.out" "$rigTmp/other.out" && printf same || printf differs )" same
echo "-- 4. no scan --"
rigAssert "a run with no scan: scan-result: none, and not the fixed line"             "$( rigCount "$rigTmp/none.out" 'scan-result: none' ):$( rigHolds "$rigTmp/none.out" 'kept current by the tooling' )" 1:0
rigAssert "a scan file that is not there is a run with no scan"                       "$( rigCount "$rigTmp/missing.out" 'scan-result: none' ):$( rigHolds "$rigTmp/missing.out" 'kept current by the tooling' )" 1:0
echo "-- 5. the other variables --"
rigAssert "the session, the spawn and the start are in the block, as they were"       "$( rigCount "$rigTmp/small.out" 'session-id: rig-session' ):$( rigCount "$rigTmp/small.out" 'spawn-id: rig-spawn' ):$( rigCount "$rigTmp/small.out" 'started-at: 2026-10-26 14:00 UTC' ):$( rigCount "$rigTmp/small.out" '## This run -- its own variables' )" 1:1:1:1
echo "-- 6. the file is named where the run finds it --"
## The spawner hands this block its own scan file and moves that file into the run's own folder of input/ afterwards: input/<spawn id>/.
rigVariables "$rigTmp/at.out" "$rigTmp/big.md" "$rigTmp/sandbox"
rigAssert "a run with a sandbox: the line names input-scan.md in the run's own folder of input/, once" "$( rigCount "$rigTmp/at.out" "$( rigFixedOf "$rigTmp/sandbox/input/rig-spawn/input-scan.md" )" )" 1
rigAssert "and not the file the spawner handed in"                                      "$( rigHolds "$rigTmp/at.out" "$rigTmp/big.md" )" 0
rigAssert "and not input/ itself, where the spawner puts no scan of the run"            "$( rigHolds "$rigTmp/at.out" "$rigTmp/sandbox/input/input-scan.md" )" 0
## The place is the spawner's to choose, so the two lines of it this block follows are held as they stand: the folder it fills, and the id it hands in.
rigSpawner="$rigOrigin/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include"
rigAssert "the spawner fills that folder, and hands this block the id that names it"  "$( LC_ALL=C grep -c -F -- 'local sandboxInput="$sandboxRoot/input/$MDAT_SPAWN_SESSION_ID"' "$rigSpawner" || : ):$( LC_ALL=C grep -c -F -- 'AgentsToolsWorkDutyDispatchVariables "$sessionId" "$MDAT_SPAWN_SESSION_ID" ' "$rigSpawner" || : )" 1:1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WORK DUTY DISPATCH VARIABLES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WORK_DUTY_DISPATCH_VARIABLES: OK (%d assertions, offline)\n' "$rigPassCount"
