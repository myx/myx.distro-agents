#!/usr/bin/env bash
## Behavioural check on the variables block of a work-duty dispatch (AgentsToolsWorkDutyDispatchVariables, AgentsTools.WorkDutyDispatch.include).
## The dispatch is the task of the run, and a rewind of a duty rebuilds from it, so it holds no scan text: a scan taken at the start would stay
## in every later cycle, ahead of the current one. It names the one file that holds the current scan: the tooling brings it current at the start of
## every cycle, and its first line says when it was taken. Held:
##   1. for a run with a scan the block holds the fixed `scan-result:` line once, which says when the file is brought current and where its time is
##   2. it holds no line of the scan's body, whatever the size of the scan, and no count of its bytes or lines
##   3. two different scans give the same block, byte for byte
##   4. for a run with no scan the block holds `scan-result: none`, and not the fixed line
##   5. the session id, the spawn id and the started-at line are in it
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
	printf 'scan-result: %s -- the current scan of this duty. The tooling brings this file current at the start of every cycle, and says in the return text when it could not. The first line of the file says when it was taken. The input of a cycle carries the scan, whole up to 300000 bytes, or says why not. The file holds the same report, for reading on from the line the input names' "$1"
}

## A short scan, and one past 16384 bytes: each line of its body is a marker no other text holds.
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
rigAssert "a scan past 16384 bytes: the same line, once"                         "$( rigCount "$rigTmp/big.out" "$( rigFixedOf "$rigTmp/big.md" )" )" 1
rigAssert "the line says when the file is brought current, and where its time is"     "$( rigHolds "$rigTmp/small.out" 'at the start of every cycle' ):$( rigHolds "$rigTmp/small.out" 'The first line of the file says when it was taken' ):$( rigHolds "$rigTmp/small.out" 'kept current by the tooling' )" 1:1:0
rigAssert "it says what a later cycle is given, and the number of lines is the include's one number"  "$( rigHolds "$rigTmp/small.out" 'The input of a cycle carries the scan, whole up to 300000 bytes, or says why not.' ):$( LC_ALL=C grep -c -x 'agentsDutyScanInlineBytes=300000' "$rigInclude" || : ):$( rigHolds "$rigTmp/small.out" 'Read its first' )" 1:1:0
echo "-- 2. no scan text and no count --"
rigAssert "no line of a short scan's body is in the block"                            "$( rigHolds "$rigTmp/small.out" 'RIG-SCAN-BODY' )" 0
rigAssert "no line of a long scan's body is in the block"                             "$( rigHolds "$rigTmp/big.out" 'RIG-BIG-BODY' )" 0
rigAssert "no scan heading is in it"                                                  "$( rigHolds "$rigTmp/small.out" 'The input scan of this start' ):$( rigHolds "$rigTmp/small.out" '# Scan' )" 0:0
rigAssert "no count of bytes or lines of the scan is in it"                           "$( LC_ALL=C sed 's/up to [0-9][0-9]* bytes//' "$rigTmp/big.out" | LC_ALL=C grep -c -E '[0-9]+ (bytes|lines)' || : )" 0
echo "-- 3. the scan does not change the block --"
rigAssert "another scan in the same file gives the same block, byte for byte"         "$( cmp -s "$rigTmp/small.out" "$rigTmp/other.out" && printf same || printf differs )" same
echo "-- 4. no scan --"
rigAssert "a run with no scan: scan-result: none, and not the fixed line"             "$( rigCount "$rigTmp/none.out" 'scan-result: none' ):$( rigHolds "$rigTmp/none.out" 'kept current by the tooling' )" 1:0
rigAssert "a scan file that is not there is a run with no scan"                       "$( rigCount "$rigTmp/missing.out" 'scan-result: none' ):$( rigHolds "$rigTmp/missing.out" 'kept current by the tooling' )" 1:0
echo "-- 5. the other variables --"
rigAssert "the session, the spawn and the start are in the block"       "$( rigCount "$rigTmp/small.out" 'session-id: rig-session' ):$( rigCount "$rigTmp/small.out" 'spawn-id: rig-spawn' ):$( rigCount "$rigTmp/small.out" 'started-at: 2026-10-26 14:00 UTC' ):$( rigCount "$rigTmp/small.out" '## This run -- its own variables' )" 1:1:1:1
echo "-- 6. the file is named where the run finds it --"
## The spawner hands this block its own scan file and moves that file into the run's own folder of input/ afterwards: input/<spawn id>/.
rigVariables "$rigTmp/at.out" "$rigTmp/big.md" "$rigTmp/sandbox"
rigAssert "a run with a sandbox: the line names input-scan.md in the run's own folder of input/, once" "$( rigCount "$rigTmp/at.out" "$( rigFixedOf "$rigTmp/sandbox/input/rig-spawn/input-scan.md" )" )" 1
rigAssert "and not the file the spawner handed in"                                      "$( rigHolds "$rigTmp/at.out" "$rigTmp/big.md" )" 0
rigAssert "and not input/ itself, where the spawner puts no scan of the run"            "$( rigHolds "$rigTmp/at.out" "$rigTmp/sandbox/input/input-scan.md" )" 0
## The place is the spawner's to choose, so the two lines of it this block follows are held as they stand: the folder it fills, and the id it hands in.
rigSpawner="$rigOrigin/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include"
rigAssert "the spawner fills that folder, and hands this block the id that names it"  "$( LC_ALL=C grep -c -F -- 'local sandboxInput="$sandboxRoot/input/$MDAT_SPAWN_SESSION_ID"' "$rigSpawner" || : ):$( LC_ALL=C grep -c -F -- 'AgentsToolsWorkDutyDispatchVariables "$sessionId" "$MDAT_SPAWN_SESSION_ID" ' "$rigSpawner" || : )" 1:1

echo "-- 7. the scan as the end of a cycle's input, and the first input of a started duty --"
rigBlock(){ ## scan file, the byte bound ('' for the include's own)
	( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin"
		. "$rigInclude"
		[ -z "${2:-}" ] || agentsDutyScanInlineBytes="$2"
		AgentsToolsWorkDutyScanBlock "$1" )
}
{ printf '# Work duty input scan: magic-coordinator, taken 2026-12-01 04:05 +0200\n' ; rigAt=1 ; while [ "$rigAt" -le 19 ] ; do printf 'RIG-BLOCK-LINE-%02d 123456789\n' "$rigAt" ; rigAt=$(( rigAt + 1 )) ; done ; } > "$rigTmp/block.md"
rigBlock "$rigTmp/block.md" > "$rigTmp/block.whole"
rigAssert "a scan under the bound: a heading with the time, the whole scan, and the line that says all of it is shown"  "$( LC_ALL=C sed -n 3p "$rigTmp/block.whole" ):$( LC_ALL=C sed -n 5,24p "$rigTmp/block.whole" | cksum ):$( LC_ALL=C tail -n 1 "$rigTmp/block.whole" )" "## Your scan file, taken 2026-12-01 04:05 +0200:$( cksum < "$rigTmp/block.md" ):... KEPT: the whole scan, $( LC_ALL=C wc -c < "$rigTmp/block.md" | LC_ALL=C tr -d ' ' ) bytes in 20 lines, is in $rigTmp/block.md -- all of it is shown above ..."
## A first line of 72 bytes and nineteen of 28, newline included: a bound of 200 bytes holds the first line and four more, cut at a whole line.
rigBlock "$rigTmp/block.md" 200 > "$rigTmp/block.cut"
rigAssert "a scan over the bound: whole lines up to it, and the two KEPT lines that name the line to read on from"  "$( LC_ALL=C sed -n 5,9p "$rigTmp/block.cut" | cksum ):$( LC_ALL=C tail -n 2 "$rigTmp/block.cut" )" "$( LC_ALL=C head -n 5 "$rigTmp/block.md" | cksum ):... KEPT: the whole scan, $( LC_ALL=C wc -c < "$rigTmp/block.md" | LC_ALL=C tr -d ' ' ) bytes in 20 lines, is in $rigTmp/block.md -- lines 1 to 5 are shown above ...
... read the rest, lines 6 to 20, by line range: Read file_path=$rigTmp/block.md offset=6 limit=15 ..."
## The spawner writes the first input of a duty with the one line that holds its text, over the scan in the run's own folder of input/: that line is run as it stands.
cp "$rigTmp/block.md" "$rigTmp/input-scan.md"
rigFirst="$( export MMDAPP="$rigTmp" MDLT_ORIGIN="$rigOrigin" ; . "$rigInclude" ; sandboxInput="$rigTmp" ; sandboxRoot="$rigTmp" ; MDAT_SPAWN_SESSION_ID=rig-first ; eval "$( LC_ALL=C grep -F -- 'Your first cycle starts here' "$rigSpawner" )" ; cat "$rigTmp/.first-input.rig-first.md" ; printf '\nARRIVAL=%s\n' "$MDAT_HARNESS_RESTART_ARRIVAL_FILE" )"
rigAssert "the first input names the file, says it was taken for the start, and carries the scan whole"  "$( case "$rigFirst" in (*"Your first cycle starts here. Your scan file, $rigTmp/input-scan.md, was taken for this start"*) printf yes ;; (*) printf no ;; esac ):$( printf '%s\n' "$rigFirst" | LC_ALL=C grep -c '^RIG-BLOCK-LINE-' || : )" yes:19
rigAssert "the start task of that duty holds none of it: the variables block holds no line of the scan"  "$( rigHolds "$rigTmp/small.out" 'RIG-BLOCK' )" 0
## The spawner hands the first input to the harness by the file the harness already takes as the input of a first cycle.
rigAssert "the spawner writes the first input once, and names the file it wrote for the harness"  "$( LC_ALL=C grep -c -F -- 'Your first cycle starts here' "$rigSpawner" || : ):$( printf '%s\n' "$rigFirst" | LC_ALL=C grep -c -x -F -- "ARRIVAL=$rigTmp/.first-input.rig-first.md" || : )" 1:1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WORK DUTY DISPATCH VARIABLES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WORK_DUTY_DISPATCH_VARIABLES: OK (%d assertions, offline)\n' "$rigPassCount"
