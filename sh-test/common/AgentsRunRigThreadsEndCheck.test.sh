#!/usr/bin/env bash
## Behavioural check on the runner ending the tooling threads a check left in its rigs (sh-test/runner/AgentsRunExecute.sh), run
## rather than read. A copy of the runner under test runs two tiny tests, one that passes and one that fails. Each makes a rig through
## rigTempDir and starts in it a stand-in thread: detached into its own process group, named by `<pid> <start>` in the rig's
## .local/agents/comms/lock, as the comms reader writes it, and a second under a session's control/lock, as a control thread writes it. Each also starts a control that no lock names as itself: a thread.lock
## of the rig names its pid with another start. Held: after the run, both stand-ins are gone, both controls still run, and the
## passed check's rig is removed.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigRunner="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-test/AgentsRunTests.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigRunner" ] || rigRefuse "the runner is not at the origin this workspace resolves: $rigRunner"
[ -f "${MYXROOT:-/usr/local/share/myx.common}/bin/lib/parallel.Common" ] || rigRefuse "myx.common lib/parallel, which the runner runs its tests with, is not at ${MYXROOT:-/usr/local/share/myx.common}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRunRigThreadsEndCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## Every stand-in and control is noted by its tiny test in rigTmp/*.noted, and ended here while it is still that process.
trap 'rigProcNoteFrom "$rigTmp"/*.noted ; rigProcSignal TERM $( LC_ALL=C awk "{ print \$1 }" "$rigTmp"/*.noted 2> /dev/null ) ; rm -rf -- "$rigTmp"' EXIT
rigHome="$rigTmp/home" ; rigWs="$rigTmp/ws"
rigTests="$rigWs/.local/temp/rig-scratch-x/source/myx/myx.distro-agents/sh-test"
mkdir -p "$rigHome/.agents/magic-team/suite-lanes" "$rigWs/.local/temp" "$rigTests/runner" "$rigTests/check-fixtures"
## One lane, fixed by the rig, so nothing here waits on how busy this host is.
printf '1\n' > "$rigHome/.agents/magic-team/suite-lanes/max" && printf '1\n' > "$rigHome/.agents/magic-team/suite-lanes/count"
## THE RUNNER IS A ROUTER: its parts travel with it, or the rig copy finds none and runs nothing.
cp "$rigRunner" "$rigTests/AgentsRunTests.sh" && cp "$( dirname "$rigRunner" )"/runner/*.sh "$rigTests/runner"/ && cp "$( dirname "$rigRunner" )"/check-fixtures/runner-*.py "$rigTests/check-fixtures"/ \
	|| rigRefuse "the runner and its parts could not be copied into the rig"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

## The tiny test: its rig through rigTempDir of this check's origin, a stand-in thread under the rig's comms lock, and a control whose
## pid a thread.lock of the rig names with another start. RigThreadsFail ends with rc 1.
cat > "$rigTests/RigThreadsPass.test.sh" <<'RIGTINY'
#!/usr/bin/env bash
rigTinyName="${0##*/}" ; rigTinyName="${rigTinyName%.test.sh}"
MDLT_ORIGIN="$RIG_ORIGIN"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTinyRig="$( rigTempDir "$rigTinyName" )" || exit 1
mkdir -p "$rigTinyRig/ws/.local/agents/comms" "$rigTinyRig/ws/.local/agents/schedule-thread" "$rigTinyRig/ws/.local/agents/sessions/rig-session-x/control" || exit 1
printf '%s\n' "$rigTinyRig" > "$RIG_SHARED/$rigTinyName.rig"
set -m
bash -c 'while : ; do sleep 1 ; done' RigThreadStandIn "$rigTinyRig/ws" < /dev/null > /dev/null 2>&1 &
rigTinyStand=$!
bash -c 'while : ; do sleep 1 ; done' RigControlStandIn < /dev/null > /dev/null 2>&1 &
rigTinyCtrlStand=$!
bash -c 'while : ; do sleep 1 ; done' RigThreadControl < /dev/null > /dev/null 2>&1 &
rigTinyControl=$!
set +m
disown -a
## `<pid> <start>` of each, and the two stand-in locks, by the tooling's own reader and lock taker.
for rigTinyFunction in AgentsToolsRunProcessesBegan AgentsToolsThreadLockTake ; do
	rigTinyLib="$( LC_ALL=C grep -l "^$rigTinyFunction()" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
	[ -f "$rigTinyLib" ] || { echo "no include of the package defines $rigTinyFunction" >&2 ; exit 1 ; }
	. "$rigTinyLib" || exit 1
done
rigTinyBegan="$( printf '%s\n' "$rigTinyStand" "$rigTinyCtrlStand" "$rigTinyControl" | AgentsToolsRunProcessesBegan )"
printf '%s\n' "$rigTinyBegan" > "$RIG_SHARED/$rigTinyName.noted"
AgentsToolsThreadLockTake "$rigTinyRig/ws/.local/agents/comms/lock" "$( printf '%s\n' "$rigTinyBegan" | LC_ALL=C awk -v standPid="$rigTinyStand" '$1 == standPid' )" > /dev/null || exit 1
AgentsToolsThreadLockTake "$rigTinyRig/ws/.local/agents/sessions/rig-session-x/control/lock" "$( printf '%s\n' "$rigTinyBegan" | LC_ALL=C awk -v standPid="$rigTinyCtrlStand" '$1 == standPid' )" > /dev/null || exit 1
printf '%s Mon_Jan_1_00:00:00_2001' "$rigTinyControl" > "$rigTinyRig/ws/.local/agents/schedule-thread/thread.lock"
printf 'STAND %s %s\nCTRLSTAND %s %s\nCONTROL %s %s\n' "$rigTinyName" "$rigTinyStand" "$rigTinyName" "$rigTinyCtrlStand" "$rigTinyName" "$rigTinyControl" >> "$RIG_SHARED/log"
echo "RIG_THREADS: started"
case "$rigTinyName" in *Fail) exit 1 ;; esac
exit 0
RIGTINY
cp "$rigTests/RigThreadsPass.test.sh" "$rigTests/RigThreadsFail.test.sh"

( cd "$rigWs" && exec env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="${rigTests%/myx/myx.distro-agents/sh-test}" MYXROOT="${MYXROOT:-}" \
	RIG_SHARED="$rigTmp" RIG_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="rig-session-x" \
	bash "$rigTests/AgentsRunTests.sh" --wait RigThreadsPass RigThreadsFail ) > "$rigTmp/run.out" 2>&1
rigRc=$?

echo "-- 1. the runner ran both: the one passed, the other failed --"
rigAssert "the run: rc not 0, one PASS and one FAIL line" "$( [ "$rigRc" = 0 ] && printf 0 || printf not-0 ) $( LC_ALL=C grep -c '^PASS  RigThreadsPass ' "$rigTmp/run.out" ) $( LC_ALL=C grep -c '^FAIL  RigThreadsFail ' "$rigTmp/run.out" )" "not-0 1 1"
[ -s "$rigTmp/RigThreadsPass.noted" ] && [ -s "$rigTmp/RigThreadsFail.noted" ] || { sed 's/^/  run: /' "$rigTmp/run.out" ; rigRefuse "a tiny test never started its stand-in and control, so nothing below would be measured" ; }
rigProcNoteFrom "$rigTmp"/*.noted

echo "-- 2. every stand-in under a rig lock is ended, passed check or failed, and a process no lock names as itself is left alone --"
for rigName in RigThreadsPass RigThreadsFail ; do
	rigStand="$( LC_ALL=C sed -n "s/^STAND $rigName //p" "$rigTmp/log" )"
	rigCtrlStand="$( LC_ALL=C sed -n "s/^CTRLSTAND $rigName //p" "$rigTmp/log" )"
	rigControl="$( LC_ALL=C sed -n "s/^CONTROL $rigName //p" "$rigTmp/log" )"
	rigAssert "$rigName: its stand-in, named by the comms lock of its rig, is gone" "$( [ -n "$( rigProcStill "$rigStand" )" ] && printf running || printf gone )" "gone"
	rigAssert "$rigName: its second stand-in, named by a session control lock of its rig, is gone" "$( [ -n "$( rigProcStill "$rigCtrlStand" )" ] && printf running || printf gone )" "gone"
	rigAssert "$rigName: its control, whose pid a thread.lock names with another start, still runs" "$( [ -n "$( rigProcStill "$rigControl" )" ] && printf running || printf gone )" "running"
done

echo "-- 3. the runner says what it ended, and the passed check's rig goes --"
rigAssert "the runner's line names each check that left threads, and both kinds" "$( LC_ALL=C awk 'index( $0, "# AgentsRunTests.sh: ended 2 thread(s) the check left in its rigs: " ) == 1 && /comms-reader/ && /session-control/ { seen++ ; } END { print seen + 0 ; }' "$rigTmp/run.out" )" "2"
rigAssert "the passed check's rig is removed, the failed check's kept" "$( [ -e "$( cat "$rigTmp/RigThreadsPass.rig" )" ] && printf kept || printf removed ) $( [ -e "$( cat "$rigTmp/RigThreadsFail.rig" )" ] && printf kept || printf removed )" "removed kept"

if [ "$rigFails" -gt 0 ] ; then
	sed 's/^/  run: /' "$rigTmp/run.out"
	printf 'RUN_RIG_THREADS_END: FAILED (%d of %d assertions)\n' "$rigFails" "$(( rigFails + rigPasses ))"
	exit 1
fi
printf 'RUN_RIG_THREADS_END: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
