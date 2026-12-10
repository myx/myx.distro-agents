#!/usr/bin/env bash
## Behavioural check on the runner's net under what a test leaves running (sh-test/AgentsRunTests.sh and its slot keeper), run on a fixture machine built here: a HOME with its own line and worker budget, a workspace, and one copy of the package holding the runner under test and tiny tests.
## Held: a test that starts nothing, and one that ends what it starts, pass; a test that leaves a process FAILS and the run says so, naming that process by pid and command line; the process is ended with the test, also at the time limit; no stand-in spins in a sleep loop; the keeper needs no os.waitid; a lane is given back however the run ends; a process in a group of its own is found by the rig it names.
## Offline: every tree is the rig's own, and every process this check starts is ended by it.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRunner="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/AgentsRunTests.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigRunner" ] || rigRefuse "the runner is not at the origin this workspace resolves: $rigRunner"
[ -f "${MYXROOT:-/usr/local/share/myx.common}/bin/lib/parallel.Common" ] || rigRefuse "myx.common lib/parallel, which the runner runs its tests with, is not at ${MYXROOT:-/usr/local/share/myx.common}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-blocking-stand-in.include.sh" || rigRefuse "the rig's stand-in helper is missing from the package"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRunTestsLeakCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigHome="$rigTmp/home" rigWs="$rigTmp/ws"
rigPkg="$rigWs/.local/temp/rig-lane/source/myx/myx.distro-agents"
rigLaneDir="$rigHome/.agents/magic-team/suite-lanes"
mkdir -p "$rigHome" "$rigWs/.local/temp" "$rigPkg/sh-test/check-fixtures"
rsync -t "$rigRunner" "$rigPkg/sh-test/AgentsRunTests.sh" || rigRefuse "the runner under test could not be copied into the rig"
rsync -t "${rigRunner%/*}/check-fixtures"/runner-*.py "$rigPkg/sh-test/check-fixtures/" || rigRefuse "the runner's keepers could not be copied into the rig"
mkdir -p "$rigPkg/sh-test/runner" && rsync -t "${rigRunner%/*}"/runner/*.sh "$rigPkg/sh-test/runner/" || rigRefuse "the runner's parts could not be copied into the rig"

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
## The machine's lanes as this rig's own: a lane count it fixes, and a pace floor so fast that the count is that number on any host; lane 1 is the hand rule's lock and lane.<n> a folder of its own (sh-test/AgentsRunTests.sh).
rigLanes(){ ## number -- how many lanes this rig's machine allows: fixed by the rig, so the count is that number on any host
	mkdir -p "$rigLaneDir" && printf '%s\n' "$1" > "$rigLaneDir/max" && printf '%s\n' "$1" > "$rigLaneDir/count"
}
rigLaneHeld(){ ## -- the pids holding any lane now, whether as lane.<n> or as the hand rule's lock, sorted, on one line
	{ for rigLaneFile in "$rigLaneDir"/lane.*/pid ; do [ ! -f "$rigLaneFile" ] || LC_ALL=C sed -n 's/^pid=//p' "$rigLaneFile" | LC_ALL=C sed -n 1p ; done
	  LC_ALL=C sed -n 's/^runner-pid: //p' "$rigWs/.local/temp/suite-run.lock/holder.txt" 2> /dev/null | LC_ALL=C sed -n 1p ; } | LC_ALL=C sort | LC_ALL=C tr '\n' ' '
}

## The leaked stand-in: a process in a subshell of its own, blocked on a pipe nobody writes, so the test's process ends while it runs and nothing of the test ends it.
cat > "$rigPkg/sh-test/RigLeaker.test.sh" <<'RIGLEAKER'
#!/usr/bin/env bash
mkfifo "$RIG_SHARED/leak.$RIG_MARK.fifo" 2> /dev/null
( bash -c 'exec 0<"$1" ; IFS= read -r rigLeakLine' "rig-leak-$RIG_MARK" "$RIG_SHARED/leak.$RIG_MARK.fifo" > /dev/null 2>&1 < /dev/null & )
[ -z "${RIG_HOLD:-}" ] || sleep 30
echo "RIG_LEAKER: OK"
RIGLEAKER
## A test that starts one and ends it before it ends: the control, so a runner that failed every test would be caught.
cat > "$rigPkg/sh-test/RigTidy.test.sh" <<'RIGTIDY'
#!/usr/bin/env bash
mkfifo "$RIG_SHARED/tidy.$RIG_MARK.fifo" 2> /dev/null
bash -c 'exec 0<"$1" ; IFS= read -r rigTidyLine' "rig-tidy-$RIG_MARK" "$RIG_SHARED/tidy.$RIG_MARK.fifo" > /dev/null 2>&1 < /dev/null &
rigTidyPid=$!
exec 9> "$RIG_SHARED/tidy.$RIG_MARK.fifo"
printf 'go\n' >&9
exec 9>&-
wait "$rigTidyPid" 2> /dev/null
echo "RIG_TIDY: OK"
RIGTIDY
## A test that starts nothing at all: the other control.
cat > "$rigPkg/sh-test/RigQuiet.test.sh" <<'RIGQUIET'
#!/usr/bin/env bash
echo "RIG_QUIET: OK"
RIGQUIET
## A test that gives its stand-in a group of its own and leaves it, so init is its parent: its command names a rig the test listed.
cat > "$rigPkg/sh-test/RigDetacher.test.sh" <<'RIGDETACHER'
#!/usr/bin/env bash
rigDetachRig="$MMDAPP/.local/agents/scratch/sh-test/RigDetacher.$RIG_MARK"
mkdir -p "$rigDetachRig" && printf '%s\n' "$rigDetachRig" >> "$MDAT_SUITE_RIG_LIST"
mkfifo "$rigDetachRig/detach.fifo" 2> /dev/null
( set -m ; bash -c 'exec 0<"$1" ; IFS= read -r rigDetachLine' "rig-detach-$RIG_MARK" "$rigDetachRig/detach.fifo" > /dev/null 2>&1 < /dev/null & )
echo "RIG_DETACHER: OK"
RIGDETACHER
chmod +x "$rigPkg/sh-test"/Rig*.test.sh

rigMark="m${rigTmp##*/}"
rigRc="" rigOut="" rigFolder=""
rigRun(){ ## the runner's own options, then the test names -- its output in rigOut, its status in rigRc, its run folder in rigFolder
	rigRc=0
	rigOut="$( cd "$rigWs" && env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigWs/.local/temp/rig-lane/source" MYXROOT="${MYXROOT:-}" \
		RIG_SHARED="$rigTmp" RIG_MARK="$rigMark" RIG_HOLD="${rigHold:-}" bash "$rigPkg/sh-test/AgentsRunTests.sh" -w 1 "$@" 2>&1 )" || rigRc=$?
	rigFolder="$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n 's/^# AgentsRunTests\.sh: .* run folder: //p' | LC_ALL=C sed -n 1p )"
}
rigVerdict(){ ## test name -- PASS or FAIL, the word its summary line starts with
	[ -n "$rigFolder" ] || return 0
	LC_ALL=C awk -v wantTest="$1" '$1 == "PASS" || $1 == "FAIL" { if ( $2 == wantTest ) { print $1 ; exit ; } ; }' "$rigFolder/summary.txt" 2> /dev/null
}
rigLeft(){ ## mark -- the pids of the processes with that mark in their command line, read at this moment, on one line; the awk of this very call is left out
	ps -A -o pid= -o command= 2> /dev/null | LC_ALL=C awk -v leakMark="$1" 'index( $0, leakMark ) && !index( $0, "awk" ) { printf "%s ", $1 ; }'
}
rigEndMarked(){ ## mark -- ends what is left of that mark, read at this very moment, and only while it is that same process
	local endPids
	endPids="$( rigLeft "$1" )"
	## The mark alone makes a process this check's own: it is noted as it is now, since the end signals only a noted process.
	rigProcNote $endPids
	rigBlockingStandInEnd $endPids
	return 0
}

echo "-- control: a test that starts nothing, and one that ends what it starts --"
rigHold=""
rigRun -t 60 RigQuiet RigTidy
rigAssert "the quiet test passes" "$( rigVerdict RigQuiet )" PASS
rigAssert "the tidy test passes, and the run's own status is 0 with it" "$( rigVerdict RigTidy ):$rigRc" "PASS:0"
rigAssert "and neither is named as a leak" "$( LC_ALL=C grep -c -F -e 'leak-pid' "$rigFolder/RigQuiet.log" 2> /dev/null || : )$( LC_ALL=C grep -c -F -e 'leak-pid' "$rigFolder/RigTidy.log" 2> /dev/null || : )" "00"

echo "-- a test that ends leaving a process running fails --"
rigRun -t 60 RigLeaker
rigAssert "the leaker fails" "$( rigVerdict RigLeaker )" FAIL
rigAssert "and the run's own status is a failure" "$rigRc" 1
rigAssert "its receipt carries a status that is no pass" "$( LC_ALL=C sed -n 's/^rc=//p' "$rigFolder/RigLeaker.receipt" 2> /dev/null | LC_ALL=C sed -n 1p )" 1
rigAssert "control: the test itself said it was well, so the FAIL is the leak and nothing else" "$( LC_ALL=C grep -c -F -e 'RIG_LEAKER: OK' "$rigFolder/RigLeaker.log" 2> /dev/null || : )" 1

echo "-- and the run names the process it left: its pid, and the command line of that very process --"
rigLeakPid="$( LC_ALL=C sed -n 's/^leak-pids: *//p' "$rigFolder/RigLeaker.log" 2> /dev/null | LC_ALL=C awk 'NF { print $1 ; exit ; }' )"
rigAssert "a leak-pids line names a pid" "$( case "$rigLeakPid" in (''|*[!0123456789]*) printf 'no-pid' ;; (*) printf 'pid' ;; esac )" pid
rigAssert "a leak-pid line holds that pid's own command line, the marker included" \
	"$( LC_ALL=C grep -c -E "^leak-pid: $rigLeakPid .*rig-leak-$rigMark" "$rigFolder/RigLeaker.log" 2> /dev/null || : )" 1

echo "-- what it left is ended with the test: a FAIL costs no orphan --"
rigAssert "the pid the run named is gone" "$( case "$rigLeakPid" in (''|*[!0123456789]*) printf 'no-pid' ;; (*) kill -0 "$rigLeakPid" 2> /dev/null && printf alive || printf gone ;; esac )" gone
rigAssert "and no process of that mark is left running" "$( rigLeft "rig-leak-$rigMark" )" ""

echo "-- a test ended at its time limit: it fails for the limit, and leaves nothing running either --"
rigHold=1
rigRun -t 3 RigLeaker
rigAssert "the timed-out leaker fails" "$( rigVerdict RigLeaker )" FAIL
rigAssert "with the status a time limit gives, not the one a leak gives" "$( LC_ALL=C sed -n 's/^rc=//p' "$rigFolder/RigLeaker.receipt" 2> /dev/null | LC_ALL=C sed -n 1p )" 142
rigAssert "and no process of that mark is left running" "$( rigLeft "rig-leak-$rigMark" )" ""
rigHold=""
rigEndMarked "rig-leak-$rigMark" ; rigEndMarked "rig-tidy-$rigMark"

echo "-- the guard: no file of sh-test spins a stand-in round a sleep, in a loop that never ends by itself --"
## A stand-in that polls a bare loop costs a wake-up a second and outlives a killed check, so it blocks on a pipe instead (check-fixtures/rig-blocking-stand-in.include.sh).
## This guard flags a loop whose whole body is waits: blank lines, comments, a bare `:`, a `sleep`, a nested `do`/`done`.
rigSpinAwk='
	{ sourceLine[NR] = $0 ; }
	END {
		for ( lineNo = 1 ; lineNo <= NR ; lineNo++ ) {
			if ( sourceLine[lineNo] ~ /^[[:space:]]*#/ ) continue
			if ( !match( sourceLine[lineNo], /^[[:space:]]*(while[[:space:]]*(:[[:space:]]*;|true[[:space:]]*;)|until[[:space:]]+false[[:space:]]*;)[[:space:]]*do/ ) ) continue
			loopClosed = 0 ; loopBody = substr( sourceLine[lineNo], RLENGTH + 1 )
			if ( match( loopBody, /done[[:space:]]*;?[[:space:]]*$/ ) ) {
				loopBody = substr( loopBody, 1, RSTART - 1 ) ; loopClosed = lineNo
			} else {
				loopDepth = 1
				for ( innerNo = lineNo + 1 ; innerNo <= NR ; innerNo++ ) {
					if ( sourceLine[innerNo] ~ /^[[:space:]]*#/ ) continue
					if ( sourceLine[innerNo] ~ /(^|[[:space:]])(while|until)[[:space:]]/ && sourceLine[innerNo] ~ /do[[:space:]]*;?[[:space:]]*$/ ) loopDepth++
					if ( sourceLine[innerNo] ~ /^[[:space:]]*done([[:space:]]|;|$)/ ) { loopDepth-- ; if ( loopDepth == 0 ) { loopClosed = innerNo ; break ; } ; continue ; }
					loopBody = loopBody sourceLine[innerNo] "\n"
				}
			}
			if ( !loopClosed ) continue
			waitsOnly = 1
			bodyCount = split( loopBody, bodyRows, /[;\n]/ )
			for ( partNo = 1 ; partNo <= bodyCount ; partNo++ ) {
				bodyPart = bodyRows[partNo]
				if ( bodyPart ~ /^[[:space:]]*$/ ) continue
				if ( bodyPart ~ /^[[:space:]]*#/ ) continue
				if ( bodyPart ~ /^[[:space:]]*:[[:space:]]*$/ ) continue
				if ( bodyPart ~ /^[[:space:]]*sleep[[:space:]]/ ) continue
				waitsOnly = 0 ; break
			}
			if ( waitsOnly ) printf "%d\t%s\n", lineNo, sourceLine[lineNo]
		}
	}'
rigShTest="$( cd "${rigRunner%/*}" && pwd -P )"
rigAssert "no file of sh-test waits in a spinning loop: a stand-in blocks on a pipe, which costs nothing and ends with its check" \
	"$( ( cd "$rigShTest" && find . -type f -name '*.sh' | LC_ALL=C sort ) | while IFS= read -r rigOne ; do
		[ "$rigOne" != "./common/AgentsRunTestsLeakCheck.test.sh" ] || continue
		LC_ALL=C awk "$rigSpinAwk" "$rigShTest/$rigOne" 2> /dev/null | LC_ALL=C sed "s|^|${rigOne#./}:|"
	done | LC_ALL=C tr '\n' ' ' | LC_ALL=C sed 's/ $//' )" ""
## Both directions: a loop whose body is only waits is flagged, however it is laid out, and a bounded poll is not.
printf '%s\n' \
	'while : ; do sleep 1 ; done' \
	'while : ; do' \
	'sleep 1' \
	'done' \
	'while true ; do' \
	': ' \
	'sleep 1' \
	'done' \
	'while [ "$left" -gt 0 ] ; do' \
	'sleep 1' \
	'left=$(( left - 1 ))' \
	'done' \
	'while : ; do' \
	'rigPoll=$( rigProbe )' \
	'sleep 1' \
	'done' \
	'## a comment: while : ; do sleep 1 ; done' \
	> "$rigTmp/spin.sh"
rigAssert "control: the guard flags a bare-wait loop in either layout, and neither a bounded poll nor a polling loop nor a comment" \
	"$( LC_ALL=C awk "$rigSpinAwk" "$rigTmp/spin.sh" | LC_ALL=C awk -F'\t' '{ printf "%s ", $1 ; }' | LC_ALL=C sed 's/ $//' )" "1 2 5"

echo "-- the keeper runs on the python this machine has, not only on the one on PATH --"
## The keeper reads an ended and unreaped leader from the process table, which needs no waitid, no WNOWAIT and no python 3.10: the machine's /usr/bin/python3 (3.9.6) has no os.waitid.
rigPyOldly=""
for rigPy in /usr/bin/python3 /usr/local/bin/python3 ; do
	[ -x "$rigPy" ] || continue
	"$rigPy" -c 'import sys ; sys.exit( 0 if sys.version_info < (3, 10) else 1 )' 2> /dev/null && { rigPyOldly="$rigPy" ; break ; }
done
rigAssert "control: this machine has a python older than 3.10, so the portability below is measured and not assumed" \
	"$([ -n "$rigPyOldly" ] && printf found || printf none)" found
rigAssert "the keeper calls no waitid, and no WNOWAIT either: neither is on every python this estate runs" \
	"$( LC_ALL=C grep -v '^[[:space:]]*#' "$rigPkg/sh-test/check-fixtures/runner-slot-keeper.py" | LC_ALL=C grep -c -e 'os\.waitid' -e 'WNOWAIT' )" 0
rigPyRc=0
rigPyOut="$( cd "$rigWs" && env -i HOME="$rigHome" PATH="$rigPyOldly:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigWs/.local/temp/rig-lane/source" MYXROOT="${MYXROOT:-}" \
	RIG_SHARED="$rigTmp" RIG_MARK="$rigMark" bash "$rigPkg/sh-test/AgentsRunTests.sh" -w 1 -t 60 RigQuiet 2>&1 )" || rigPyRc=$?
rigAssert "a passing test reports PASS under that python, with the run's own status 0" \
	"$( printf '%s\n' "$rigPyOut" | LC_ALL=C awk '$1 == "PASS" && $2 == "RigQuiet" { hitCount++ ; } END { print hitCount + 0 ; }' ):$rigPyRc" "1:0"
rigAssert "and no traceback of the keeper is in its log" \
	"$( LC_ALL=C grep -c 'Traceback' "$( printf '%s\n' "$rigPyOut" | LC_ALL=C sed -n 's/^# AgentsRunTests\.sh: .* run folder: //p' | LC_ALL=C sed -n 1p )/RigQuiet.log" 2> /dev/null || : )" 0

echo "-- a lane is given back when the run ends, however the run ends --"
## A lane left held is a run that can never start: an ended run gives its lane back, and a run killed outright leaves its lane file, which the next run to ask takes.
rigLanes 2
rigHold=""
rigRun -t 60 RigQuiet
rigAssert "a run that ends by itself leaves no lane held, and no lane folder behind" "$rigRc $( rigLaneHeld )|$( find "$rigLaneDir" -mindepth 1 -maxdepth 1 -name 'lane.*' 2> /dev/null | LC_ALL=C grep -c . )" "0 |0"
## A lane whose holder is gone is given back by whoever asks for a lane next, so a run killed outright holds nothing.
mkdir -p "$rigLaneDir/lane.2"
rigDeadPid="$( ( exit 0 ) & printf '%s' "$!" ; wait 2> /dev/null )"
printf 'pid=%s\nrunner-pid: %s\n' "$rigDeadPid" "$rigDeadPid" > "$rigLaneDir/lane.2/pid"
rigRun -t 60 RigQuiet
rigAssert "a lane listed for a process that no longer exists: the run takes a lane at once, says nothing of waiting, and runs" \
	"$rigRc $( LC_ALL=C grep -c 'waits its turn' <<< "$rigOut" || : ) $( rigVerdict RigQuiet )" "0 0 PASS"
rigAssert "and the stale lane is gone: a dead run holds no lane" "$( find "$rigLaneDir" -mindepth 1 -maxdepth 1 -name 'lane.*' 2> /dev/null | LC_ALL=C grep -c . )" 0
## A test that measures its own timing takes every lane; it says so in its header alone, and its run leaves every lane free again.
cat > "$rigPkg/sh-test/RigTimed.test.sh" <<'RIGTIMED'
#!/usr/bin/env bash
## lane: alone
rigTimedFirst=0
LC_ALL=C grep -q '^runner-pid: ' "$MMDAPP/.local/temp/suite-run.lock/holder.txt" 2> /dev/null && rigTimedFirst=1
rigTimedRest="$( find "$HOME/.agents/magic-team/suite-lanes" -mindepth 1 -maxdepth 1 -name 'lane.*' 2> /dev/null | LC_ALL=C grep -c . )"
case "$rigTimedRest" in ''|*[!0123456789]*) rigTimedRest=0 ;; esac
printf 'TIMED_LANES %s\n' "$(( rigTimedFirst + rigTimedRest ))" >> "$RIG_SHARED/timed"
echo "RIG_TIMED: OK"
RIGTIMED
chmod +x "$rigPkg/sh-test/RigTimed.test.sh"
rigLanes 3
: > "$rigTmp/timed"
rigRun -t 60 RigTimed
rigAssert "a test whose header says it measures its own timing takes every one of the machine's lanes" \
	"$( LC_ALL=C sed -n 's/^TIMED_LANES //p' "$rigTmp/timed" 2> /dev/null | LC_ALL=C sed -n 1p ) $( rigVerdict RigTimed )" "3 PASS"
rigAssert "and every lane is given back when it ends" "$( rigLaneHeld )" ""
rigLanes 1
: > "$rigTmp/timed"
rigRun -t 60 RigTimed
rigAssert "with one lane the machine is as it was: the alone test takes that one lane, and runs" \
	"$( LC_ALL=C sed -n 's/^TIMED_LANES //p' "$rigTmp/timed" 2> /dev/null | LC_ALL=C sed -n 1p ) $( rigVerdict RigTimed )" "1 PASS"

echo "-- a process the test gave a group of its own and left is its leak too: named, failed for, and ended --"
rigRun -t 60 RigDetacher
rigAssert "control: the detacher itself said it was well, so a FAIL is the leak and nothing else" "$( LC_ALL=C grep -c -F -e 'RIG_DETACHER: OK' "$rigFolder/RigDetacher.log" 2> /dev/null || : )" 1
rigAssert "the detacher fails for what it left" "$( rigVerdict RigDetacher )" FAIL
rigAssert "a leak-pid line holds the detached process's own command line, the rig it names included" \
	"$( LC_ALL=C grep -c -E "^leak-pid: [0-9]+ .*rig-detach-$rigMark .*/RigDetacher\.$rigMark/" "$rigFolder/RigDetacher.log" 2> /dev/null || : )" 1
rigAssert "and no process of that mark is left running" "$( rigLeft "rig-detach-$rigMark" )" ""
rigEndMarked "rig-detach-$rigMark"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ RUN TESTS LEAK CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'RUN_TESTS_LEAK: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
