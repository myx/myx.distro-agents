#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
## Behavioural check on a lane whose holder is alive while its work is finished (sh-test/AgentsRunTests.sh), run on a fixture machine built here: a HOME holding the machine's line of runs and its lanes, a workspace, and under its .local/temp one copy of the package with the runner under test, its keepers and one tiny check.
## Held: lane 1 (the hand rule's lock) or a numbered lane whose holder process is alive and whose run folder holds as many receipts as its tests.list has lines is given back, and the run behind takes it, runs its check and names the holder it freed in one line; the same lock or lane one receipt short is kept, and the run behind is refused at its own bound; a lock whose holder process is gone is given back whatever its run folder holds; a run of an `## lane: alone` check then a plain check holds every lane for the first and exactly one for the second, and a plain run alone holds one lane of three.
## A holder is judged alive as AgentsRunRunnerAlive reads it (a process whose command line names AgentsRunTests.sh), so a stand-in holder is an idle bash running a file of that name; its lane record is the shape the runner writes plus the `rundir=` line naming its run folder, and a run folder holds a `tests.list` of two checks and two receipts (finished) or one (unfinished). "Names the holder it freed" is exactly one line of the run's output, other than a "waits its turn" or "not started" line (both name the run ahead), that holds the freed holder's session or pid. Nothing here is told by how long a run takes: each run behind has its own bound.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRunner="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/AgentsRunTests.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigRunner" ] || rigRefuse "the runner is not at the origin this workspace resolves: $rigRunner"
[ -f "${MYXROOT:-/usr/local/share/myx.common}/bin/lib/parallel.Common" ] || rigRefuse "myx.common lib/parallel, which the runner runs its checks with, is not at ${MYXROOT:-/usr/local/share/myx.common}"
## A process this rig starts and signals later is noted with when it began, and is signalled only while its pid is still that process.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRunTestsLaneReleaseCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigHolders=""
rigCleanUp(){ ## -- the stand-in holders ended, waited for so the shell reports none of them, and the rig gone
	local cleanPid
	rigProcSignalWithChildren TERM $rigHolders 2> /dev/null
	for cleanPid in $rigHolders ; do wait "$cleanPid" 2> /dev/null ; done
	rm -rf -- "$rigTmp"
}
trap rigCleanUp EXIT
rigHome="$rigTmp/home" ; rigWs="$rigTmp/ws"
rigQueue="$rigHome/.agents/magic-team/suite-queue"
rigLanes="$rigHome/.agents/magic-team/suite-lanes"
rigWorkers="$rigHome/.agents/magic-team/suite-workers"
rigLock="$rigWs/.local/temp/suite-run.lock"
mkdir -p "$rigHome" "$rigWs/.local/temp" "$rigWs/.local/agents/members"
: > "$rigTmp/log"
## The bound of the run behind a lock, in seconds: a run never given its lane ends here, at the second pass of the runner's wait.
rigBound=1

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

rigPackage(){ ## session -- that copy: the runner under test, its keepers and one tiny check that logs when it begins and ends and what lanes 1 to 3 held then
	local packageTests ; packageTests="$rigWs/.local/temp/rig-scratch-$1/source/myx/myx.distro-agents/sh-test"
	mkdir -p "$packageTests/check-fixtures" || rigRefuse "the copy could not be made: $1"
	cp "$rigRunner" "$packageTests/AgentsRunTests.sh" && cp "$( dirname "$rigRunner" )/check-fixtures"/runner-*.py "$packageTests/check-fixtures"/ || rigRefuse "the runner could not be copied: $1"
	## The runner is a router: its parts travel with it, or the rig copy finds none and runs nothing.
	mkdir -p "$packageTests/runner" && cp "$( dirname "$rigRunner" )"/runner/* "$packageTests/runner"/ || rigRefuse "the runner parts could not be copied into the rig"
	cat > "$packageTests/RigTiny.test.sh" <<'RIGTINY'
#!/usr/bin/env bash
printf 'BEGIN %s\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
printf 'LANE %s lock-pid=%s lock-session=%s lane2-pid=%s lane2-session=%s lane3-pid=%s lane3-session=%s\n' "$RIG_SUITE" \
	"$( sed -n 's/^runner-pid: //p' "$MMDAPP/.local/temp/suite-run.lock/holder.txt" 2> /dev/null | sed -n 1p )" \
	"$( sed -n 's/^session=//p' "$MMDAPP/.local/temp/suite-run.lock/holder.txt" 2> /dev/null | sed -n 1p )" \
	"$( sed -n 's/^pid=//p' "$HOME/.agents/magic-team/suite-lanes/lane.2/pid" 2> /dev/null | sed -n 1p )" \
	"$( sed -n 's/^session=//p' "$HOME/.agents/magic-team/suite-lanes/lane.2/pid" 2> /dev/null | sed -n 1p )" \
	"$( sed -n 's/^pid=//p' "$HOME/.agents/magic-team/suite-lanes/lane.3/pid" 2> /dev/null | sed -n 1p )" \
	"$( sed -n 's/^session=//p' "$HOME/.agents/magic-team/suite-lanes/lane.3/pid" 2> /dev/null | sed -n 1p )" >> "$RIG_SHARED/log"
printf 'END %s\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
echo "RIG_TINY: OK"
RIGTINY
	## The alone and plain checks log their begin, the lanes held then and their end once their let file is there.
	cat > "$packageTests/RigLaneAlone.test.sh" <<'RIGALONE'
#!/usr/bin/env bash
## lane: alone
printf 'BEGIN %s.alone\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
printf 'LANES %s.alone %s\n' "$RIG_SUITE" "$(( $( grep -c '^runner-pid: ' "$MMDAPP/.local/temp/suite-run.lock/holder.txt" 2> /dev/null || : ) + $( find "$HOME/.agents/magic-team/suite-lanes" -maxdepth 1 -name 'lane.*' 2> /dev/null | grep -c . || : ) ))" >> "$RIG_SHARED/log"
while [ ! -e "$RIG_SHARED/let.$RIG_SUITE.alone" ] ; do sleep 0.2 ; done
printf 'END %s.alone\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
echo "RIG_ALONE: OK"
RIGALONE
	cat > "$packageTests/RigLanePlain.test.sh" <<'RIGPLAIN'
#!/usr/bin/env bash
printf 'BEGIN %s.plain\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
printf 'LANES %s.plain %s\n' "$RIG_SUITE" "$(( $( grep -c '^runner-pid: ' "$MMDAPP/.local/temp/suite-run.lock/holder.txt" 2> /dev/null || : ) + $( find "$HOME/.agents/magic-team/suite-lanes" -maxdepth 1 -name 'lane.*' 2> /dev/null | grep -c . || : ) ))" >> "$RIG_SHARED/log"
while [ ! -e "$RIG_SHARED/let.$RIG_SUITE.plain" ] ; do sleep 0.2 ; done
printf 'END %s.plain\n' "$RIG_SUITE" >> "$RIG_SHARED/log"
echo "RIG_PLAIN: OK"
RIGPLAIN
}
rigPackage a
rigPackage b

rigRun(){ ## session, runner args... -- that session's runner, started in the background from its own copy with --wait; its output in <session>.out
	( cd "$rigWs" && exec env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigWs/.local/temp/rig-scratch-$1/source" \
		MYXROOT="${MYXROOT:-/usr/local/share/myx.common}" RIG_SHARED="$rigTmp" RIG_SUITE="$1" \
		MDAT_SPAWN_SESSION_ID="rig-session-$1" MDAT_SUITE_QUEUE_LIMIT="$rigBound" \
		bash "$rigWs/.local/temp/rig-scratch-$1/source/myx/myx.distro-agents/sh-test/AgentsRunTests.sh" "${@:2}" ) > "$rigTmp/$1.out" 2>&1 &
	rigLast=$!
	rigProcNote "$rigLast"
}
rigFresh(){ ## lanes -- a clean machine of this rig at that many lanes: no line, no lock, no lane, no slot state, no log
	rm -rf "$rigQueue" "$rigLanes" "$rigLock" "$rigWorkers" ; : > "$rigTmp/log" ; rm -f "$rigTmp/a.out"
	mkdir -p "$rigLanes" && printf '%s\n' "$1" > "$rigLanes/max" && printf '%s\n' "$1" > "$rigLanes/count"
	mkdir -p "$rigWorkers" && printf '2\n' > "$rigWorkers/budget"
}
rigRunFolder(){ ## folder, list lines, receipts -- a run folder of that shape: what a holder's work leaves behind
	local folderPath="$1" folderAll="$2" folderHave="$3" folderIndex=1
	mkdir -p "$folderPath" || rigRefuse "a run folder could not be made: $folderPath"
	: > "$folderPath/tests.list"
	while [ "$folderIndex" -le "$folderAll" ] ; do printf 'RigTiny%s 60\n' "$folderIndex" >> "$folderPath/tests.list" ; folderIndex=$(( folderIndex + 1 )) ; done
	folderIndex=1
	while [ "$folderIndex" -le "$folderHave" ] ; do
		printf 'rc=0\nseconds=1\nlast=RIG_TINY: OK\n' > "$folderPath/RigTiny$folderIndex.receipt"
		folderIndex=$(( folderIndex + 1 ))
	done
}
rigHolderPid=""
rigLiveHolder(){ ## -- sets rigHolderPid to a live idle runner: a bash process running a file named AgentsRunTests.sh that sleeps, its streams none of this shell's
	local holderDir ; holderDir="$( mktemp -d "$rigTmp/holder.XXXXXXXX" )" || rigRefuse "a stand-in holder could not be made"
	printf '#!/usr/bin/env bash\nsleep 600\n' > "$holderDir/AgentsRunTests.sh" || rigRefuse "a stand-in holder could not be written"
	bash "$holderDir/AgentsRunTests.sh" > /dev/null 2>&1 < /dev/null &
	rigHolderPid=$!
	rigHolders="$rigHolders $rigHolderPid"
	rigProcNote "$rigHolderPid"
}
rigHandLock(){ ## runner pid, session, run folder (or nothing) -- lane 1's holder record, as the runner writes it
	mkdir -p "$rigLock" || rigRefuse "the hand rule's lock could not be made: $rigLock"
	{
		printf 'runner-pid: %s\n' "$1"
		printf 'session=%s\n' "$2"
		[ -z "${3:-}" ] || printf 'rundir=%s\n' "$3"
		printf 'agent: AgentsRunTests.sh, a run from %s\n' "$rigWs/.local/temp/rig-scratch-a/source"
		printf 'lanes: yes\n'
		printf 'taken: %s\n' "$( date -u +%Y-%m-%dT%H:%M:%SZ )"
	} > "$rigLock/holder.txt"
}
rigLaneRecord(){ ## lane number, runner pid, session, run folder (or nothing) -- that numbered lane's holder record, as the runner writes it
	mkdir -p "$rigLanes/lane.$1" || rigRefuse "numbered lane $1 could not be made under $rigLanes"
	{
		printf 'pid=%s\n' "$2"
		printf 'runner-pid: %s\n' "$2"
		printf 'session=%s\n' "$3"
		[ -z "${4:-}" ] || printf 'rundir=%s\n' "$4"
		printf 'origin=%s\n' "$rigWs/.local/temp/rig-scratch-a/source"
		printf 'taken: %s\n' "$( date -u +%Y-%m-%dT%H:%M:%SZ )"
	} > "$rigLanes/lane.$1/pid"
}
rigFreed(){ ## holder session, holder pid -- how many lines of the run's output name that holder, leaving out the lines that say the run waits its turn or was not started
	LC_ALL=C grep -F -e "$1" -e "$2" "$rigTmp/a.out" 2> /dev/null \
		| LC_ALL=C grep -v -F -e 'waits its turn behind' -e 'not started:' | grep -c . || :
}
rigUntil(){ ## line -- rc 0 once the shared log holds that whole line, 1 after a bound of five minutes
	local untilLeft=1500
	while [ "$untilLeft" -gt 0 ] ; do
		! grep -q -x -F -- "$1" "$rigTmp/log" 2> /dev/null || return 0
		sleep 0.2 ; untilLeft=$(( untilLeft - 1 ))
	done
	return 1
}

echo "-- lane 1, its holder alive and its work finished: the lane comes back, and the holder is named --"
rigFresh 1
rigRunFolder "$rigTmp/run-1" 2 2
rigAssert "the fixture stands: the run folder given to the lock has as many receipts as its list has lines" "$( printf '%s %s\n' "$( LC_ALL=C grep -c . "$rigTmp/run-1/tests.list" 2> /dev/null || : )" "$( find "$rigTmp/run-1" -maxdepth 1 -name '*.receipt' 2> /dev/null | grep -c . || : )" )" "2 2"
rigLiveHolder ; rigHolderFinished="$rigHolderPid"
rigHandLock "$rigHolderFinished" rig-finished-1 "$rigTmp/run-1"
rigRun a --wait -w 1 -t 60 RigTiny ; rigRc=0 ; wait "$rigLast" 2> /dev/null || rigRc=$?
rigAssert "the run behind took lane 1 and ran its one check: rc 0, its check passed and ended once" "$rigRc $( grep -c '^PASS  Rig' "$rigTmp/a.out" 2> /dev/null || : ) $( grep -c -x 'END a' "$rigTmp/log" 2> /dev/null || : )" "0 1 1"
rigFoundOne="$( LC_ALL=C sed -n "s/^LANE a //p" "$rigTmp/log" | sed -n 1p )"
rigAssert "while its check ran, lane 1 was the run's own: another runner than the finished holder, and its own session" "$( [ -n "$( printf '%s\n' "$rigFoundOne" | LC_ALL=C tr ' ' '\n' | sed -n "s/^lock-pid=//p" | sed -n 1p )" ] && [ "$( printf '%s\n' "$rigFoundOne" | LC_ALL=C tr ' ' '\n' | sed -n "s/^lock-pid=//p" | sed -n 1p )" != "$rigHolderFinished" ] && printf another-runner || printf the-finished-holder ) $( printf '%s\n' "$rigFoundOne" | LC_ALL=C tr ' ' '\n' | sed -n "s/^lock-session=//p" | sed -n 1p )" "another-runner rig-session-a"
rigAssert "it names the holder it freed, in one line" "$( rigFreed rig-finished-1 "$rigHolderFinished" )" 1

echo "-- control: the same lock one receipt short is kept, and the run behind is refused at its own bound --"
rigFresh 1
rigRunFolder "$rigTmp/run-2" 2 1
rigLiveHolder ; rigHolderShort="$rigHolderPid"
rigHandLock "$rigHolderShort" rig-unfinished-2 "$rigTmp/run-2"
rigRun a --wait -w 1 -t 60 RigTiny ; rigRc=0 ; wait "$rigLast" 2> /dev/null || rigRc=$?
rigAssert "the run behind was refused at its own bound: rc 1, and one line says its turn had not come" "$rigRc $( grep -c -F -- 'not started: its turn in the machine' "$rigTmp/a.out" 2> /dev/null || : ) $( grep -c -F -- "had not come within ${rigBound}s" "$rigTmp/a.out" 2> /dev/null || : )" "1 1 1"
rigAssert "its check never began" "$( grep -c -x 'BEGIN a' "$rigTmp/log" 2> /dev/null || : ) $( grep -c '^PASS  Rig' "$rigTmp/a.out" 2> /dev/null || : )" "0 0"
rigAssert "and lane 1 still names its holder: the lane was not given back" "$( sed -n 's/^runner-pid: //p' "$rigLock/holder.txt" 2> /dev/null | sed -n 1p )" "$rigHolderShort"

echo "-- control: a lock whose holder process is gone is given back, as it is today --"
rigFresh 1
rigRunFolder "$rigTmp/run-3" 2 0
rigHandLock "$( ( exit 0 ) & deadPid=$! ; wait "$deadPid" 2> /dev/null ; printf '%s\n' "$deadPid" )" rig-dead-3 "$rigTmp/run-3"
rigRun a --wait -w 1 -t 60 RigTiny ; rigRc=0 ; wait "$rigLast" 2> /dev/null || rigRc=$?
rigAssert "the lane came back to the run behind: rc 0, and its check passed and ended once" "$rigRc $( grep -c '^PASS  Rig' "$rigTmp/a.out" 2> /dev/null || : ) $( grep -c -x 'END a' "$rigTmp/log" 2> /dev/null || : )" "0 1 1"

echo "-- a numbered lane whose live holder's work is finished is given back, and one receipt short is kept --"
rigFresh 3
rigRunFolder "$rigTmp/run-4" 2 2
rigRunFolder "$rigTmp/run-4b" 2 1
rigLiveHolder ; rigHolderLane1="$rigHolderPid"
rigLiveHolder ; rigHolderLane2="$rigHolderPid"
rigLiveHolder ; rigHolderLane3="$rigHolderPid"
rigHandLock "$rigHolderLane1" rig-unfinished-1 "$rigTmp/run-4b"
rigLaneRecord 2 "$rigHolderLane2" rig-finished-2 "$rigTmp/run-4"
rigLaneRecord 3 "$rigHolderLane3" rig-unfinished-3 "$rigTmp/run-4b"
rigRun a --wait -w 1 -t 60 RigTiny ; rigRc=0 ; wait "$rigLast" 2> /dev/null || rigRc=$?
rigAssert "the run behind took lane 2 and ran its one check: rc 0, its check passed and ended once" "$rigRc $( grep -c '^PASS  Rig' "$rigTmp/a.out" 2> /dev/null || : ) $( grep -c -x 'END a' "$rigTmp/log" 2> /dev/null || : )" "0 1 1"
rigFoundFour="$( LC_ALL=C sed -n "s/^LANE a //p" "$rigTmp/log" | sed -n 1p )"
rigAssert "while its check ran, lane 2 was the run's own: another runner than the finished holder, and its own session" "$( [ -n "$( printf '%s\n' "$rigFoundFour" | LC_ALL=C tr ' ' '\n' | sed -n "s/^lane2-pid=//p" | sed -n 1p )" ] && [ "$( printf '%s\n' "$rigFoundFour" | LC_ALL=C tr ' ' '\n' | sed -n "s/^lane2-pid=//p" | sed -n 1p )" != "$rigHolderLane2" ] && printf another-runner || printf the-finished-holder ) $( printf '%s\n' "$rigFoundFour" | LC_ALL=C tr ' ' '\n' | sed -n "s/^lane2-session=//p" | sed -n 1p )" "another-runner rig-session-a"
rigAssert "lane 3's holder, one receipt short, kept its lane" "$( LC_ALL=C sed -n "s/^session=//p" "$rigLanes/lane.3/pid" 2> /dev/null | sed -n 1p ) $( LC_ALL=C sed -n "s/^pid=//p" "$rigLanes/lane.3/pid" 2> /dev/null | sed -n 1p )" "rig-unfinished-3 $rigHolderLane3"
rigAssert "and lane 1's, also one short, kept its own" "$( sed -n 's/^session=//p' "$rigLock/holder.txt" 2> /dev/null | sed -n 1p ) $( sed -n 's/^runner-pid: //p' "$rigLock/holder.txt" 2> /dev/null | sed -n 1p )" "rig-unfinished-1 $rigHolderLane1"
rigAssert "it names the holder it freed, in one line" "$( rigFreed rig-finished-2 "$rigHolderLane2" )" 1

echo "-- an alone check then a plain one: every lane while the alone check runs, one while the plain one runs --"
rigFresh 3
rigRun a --wait -w 1 -t 60 RigLaneAlone RigLanePlain ; rigPidA=$rigLast
rigUntil 'BEGIN a.alone' || rigRefuse "the alone check of the run never began, so its lanes below would be nobody's"
rigUntil 'LANES a.alone 3' || rigRefuse "the alone check did not find all three lanes held for it"
rigAssert "while the alone check runs, the run holds every lane of the machine" "$( grep -c -x -F -- 'LANES a.alone 3' "$rigTmp/log" 2> /dev/null || : )" 1
: > "$rigTmp/let.a.alone"
rigUntil 'BEGIN a.plain' || rigRefuse "the plain check never began once the alone check had ended"
rigAssert "while the plain check runs, the run holds exactly one lane" "$( grep -c -x -F -- 'LANES a.plain 1' "$rigTmp/log" 2> /dev/null || : )" 1
rigAssert "and that one lane is lane 1, the run's own, with no numbered lane left" "$( sed -n 's/^runner-pid: //p' "$rigLock/holder.txt" 2> /dev/null | sed -n 1p ) $( find "$rigLanes" -maxdepth 1 -name 'lane.*' 2> /dev/null | grep -c . || : )" "$rigPidA 0"
rigRun b --wait -w 1 -t 60 RigTiny ; rigRc=0 ; wait "$rigLast" 2> /dev/null || rigRc=$?
rigAssert "a second run queued behind it ran on a freed lane, its check passed, while the first run's plain check was still running" "$rigRc $( grep -c '^PASS  Rig' "$rigTmp/b.out" 2> /dev/null || : ) $( grep -c -x -F -- 'END a.plain' "$rigTmp/log" 2> /dev/null || : )" "0 1 0"
: > "$rigTmp/let.a.plain"
rigRc=0 ; wait "$rigPidA" 2> /dev/null || rigRc=$?
rigAssert "the first run passed both its checks, and every lane is given back" "$rigRc $( grep -c '^PASS  Rig' "$rigTmp/a.out" 2> /dev/null || : ) $( find "$rigLanes" -maxdepth 1 -name 'lane.*' 2> /dev/null | grep -c . || : ) $( [ -d "$rigLock" ] && printf held || printf free )" "0 2 0 free"

echo "-- control: a run of a plain check alone holds one lane of three, never more --"
rigFresh 3
: > "$rigTmp/let.a.plain"
rigRun a --wait -w 1 -t 60 RigLanePlain ; rigRc=0 ; wait "$rigLast" 2> /dev/null || rigRc=$?
rigAssert "a plain run holds one lane while its check runs, and passes" "$rigRc $( grep -c '^PASS  Rig' "$rigTmp/a.out" 2> /dev/null || : ) $( grep -c -x -F -- 'LANES a.plain 1' "$rigTmp/log" 2> /dev/null || : )" "0 1 1"

echo "-- a numbered lane whose record carries no pid line is given back while lane 1 has a live unfinished runner --"
rigFresh 2
rigRunFolder "$rigTmp/run-5b" 2 1
rigLiveHolder ; rigHolderLane1="$rigHolderPid"
rigHandLock "$rigHolderLane1" rig-unfinished-1 "$rigTmp/run-5b"
mkdir -p "$rigLanes/lane.2"
printf 'checks=1\nrundir=%s\n' "$rigTmp/run-5" > "$rigLanes/lane.2/pid"
rigRun a --wait -w 1 -t 60 RigTiny ; rigRc=0 ; wait "$rigLast" 2> /dev/null || rigRc=$?
rigAssert "the run behind took the record-less lane and passed its one check: rc 0 and one PASS" "$rigRc $( grep -c '^PASS  Rig' "$rigTmp/a.out" 2> /dev/null || : )" "0 1"
rigAssert "lane 1's unfinished runner kept its lane" "$( sed -n 's/^session=//p' "$rigLock/holder.txt" 2> /dev/null | sed -n 1p )" "rig-unfinished-1"

echo "-- a numbered lane that is an empty directory is given back the same way --"
rigFresh 2
rigRunFolder "$rigTmp/run-5c" 2 1
rigLiveHolder ; rigHolderLane1="$rigHolderPid"
rigHandLock "$rigHolderLane1" rig-unfinished-1 "$rigTmp/run-5c"
mkdir -p "$rigLanes/lane.2"
rigRun a --wait -w 1 -t 60 RigTiny ; rigRc=0 ; wait "$rigLast" 2> /dev/null || rigRc=$?
rigAssert "the run behind took the empty numbered lane and passed its one check: rc 0 and one PASS" "$rigRc $( grep -c '^PASS  Rig' "$rigTmp/a.out" 2> /dev/null || : )" "0 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ RUN TESTS LANE RELEASE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'RUN_TESTS_LANE_RELEASE: OK (%d assertions, offline, rig machine only)\n' "$rigPasses"
