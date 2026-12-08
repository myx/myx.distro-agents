#!/usr/bin/env bash
## AgentsRunExecute.sh -- the run operation of the test runner: the machine's line, the lanes, the worker slots,
## the pass record and the stall watch, and one test after another until the list is done. Reached only through
## AgentsRunTests.sh, which sets MDAT_SUITE_TESTDIR: a part of that runner, not a program of its own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"

runTestDir="${MDAT_SUITE_TESTDIR:?⛔ ERROR: AgentsRunTests.sh: MDAT_SUITE_TESTDIR is not set -- run this through AgentsRunTests.sh}"
runWorkers="" runTimeout=900 runPassed="" runStallMargin=120 runYieldBound=120 runSweep="" runSweepHours=24 runWait=""
## The arguments as given, for the run that goes on detached.
runArgs=( "$@" )
while [ $# -gt 0 ] ; do
	case "$1" in
		--sweep-rigs|--sweep-rigs-list)
			runSweep="$1" ; shift
			if [ $# -gt 0 ] ; then
				case "$1" in ''|*[!0123456789]*) echo "⛔ ERROR: AgentsRunTests.sh: $runSweep takes a number of hours: $1" >&2 ; exit 1 ;; esac
				runSweepHours="$1" ; shift
			fi
		;;
		-w|--workers) runWorkers="$2" ; shift 2 ;;
		-t|--timeout) runTimeout="$2" ; shift 2 ;;
		--stall-margin)
			case "$2" in ''|*[!0123456789]*) echo "⛔ ERROR: AgentsRunTests.sh: --stall-margin takes a number of seconds: $2" >&2 ; exit 1 ;; esac
			runStallMargin="$2" ; shift 2
		;;
		--passed) runPassed=1 ; shift ;;
		--wait) runWait=1 ; shift ;;
		--) shift ; break ;;
		-*) echo "⛔ ERROR: AgentsRunTests.sh: unknown option: $1" >&2 ; exit 1 ;;
		*) break ;;
	esac
done

runQueueDir="${HOME:-}/.agents/magic-team/suite-queue"
## The line's fifo: a move wakes every waiter at once, so a pass forks nothing.
runQueueNap="$runQueueDir/queue.nap" runQueueNapOpen=""
runHandLock="$MMDAPP/.local/temp/suite-run.lock"
runTicket="" runDir="" runCount=""
runSlotDir="${HOME:-}/.agents/magic-team/suite-workers"
runSlotDefault="$( sysctl -n hw.ncpu 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2 )"
case "$runSlotDefault" in ''|*[!0123456789]*) runSlotDefault=2 ;; esac
runSlotDefault=$(( runSlotDefault / 2 ))
[ "$runSlotDefault" -ge 1 ] || runSlotDefault=1
## The workspace's member folder, so the starting session's member set reaches no test or pass key.
runMembers="${MMDAPP%/}/.local/agents/members"
## the folder this run's source root is in, under the workspace's temp: empty for any other tree
runOwnFolder="${MDLT_ORIGIN#"$MMDAPP/.local/temp/"}"
if [ "$runOwnFolder" != "$MDLT_ORIGIN" ] ; then runOwnFolder="${runOwnFolder%%/*}" ; else runOwnFolder="" ; fi
runLaneDir="${HOME:-}/.agents/magic-team/suite-lanes"
runLaneMine="" runLaneAlone="" runLaneCountNow=1 runLaneWhy=""
## A detached run takes its caller's ticket over first, so the caller hands its place on at once.
if [ -n "${MDAT_SUITE_QUEUE_ADOPT:-}" ] && [ -f "$runQueueDir/$MDAT_SUITE_QUEUE_ADOPT" ] ; then
	{ LC_ALL=C grep -v -E '^(pid|pstart)=' "$runQueueDir/$MDAT_SUITE_QUEUE_ADOPT" ; printf 'pid=%s\npstart=%s\n' "$$" "$( ps -o lstart= -p "$$" 2> /dev/null | LC_ALL=C awk '{ $1 = $1 ; print ; }' )" ; } > "$runQueueDir/.$MDAT_SUITE_QUEUE_ADOPT" \
		&& mv -f "$runQueueDir/.$MDAT_SUITE_QUEUE_ADOPT" "$runQueueDir/$MDAT_SUITE_QUEUE_ADOPT" || {
		echo "⛔ ERROR: AgentsRunTests.sh: cannot take over its caller's ticket in the machine's line of test runs: $runQueueDir/$MDAT_SUITE_QUEUE_ADOPT" >&2 ; exit 1
	}
	runTicket="$MDAT_SUITE_QUEUE_ADOPT"
	trap AgentsRunQueueLeave EXIT
	while IFS= read -r runTicketLine ; do case "$runTicketLine" in rundir=*) runDir="${runTicketLine#rundir=}" ; break ;; esac ; done < "$runQueueDir/$runTicket"
	[ -z "$runDir" ] || printf '%s\n' "$$" > "$runDir/runner.pid" 2>/dev/null || :
fi
unset MDAT_SUITE_QUEUE_ADOPT

## The slot keeper holds a slot by the test's own pid; the keepers sit in check-fixtures, else the origin's.
runKeeperDir="$runTestDir/check-fixtures"
[ -f "$runKeeperDir/runner-slot-keeper.py" ] || runKeeperDir="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
runSlotKeeper="$runKeeperDir/runner-slot-keeper.py"

runPassDir="${HOME:-}/.agents/magic-team/suite-results"
runPassAge=$(( 7 * 86400 ))
## What a pass is keyed by: each `<name>=<folder>`, the runner's own parts among them.
runPassRoots=( "package=$( cd "$runTestDir/.." && pwd -P )" "myxroot=${MYXROOT:-/usr/local/share/myx.common}" "members=$runMembers" "runner=${MDAT_SUITE_PARTS:-$runTestDir/runner}" )
for runPassRoot in "$MDLT_ORIGIN"/myx/myx.distro-* "$MDLT_ORIGIN"/myx/myx.common ; do
	[ -d "$runPassRoot" ] || continue
	[ "$( cd "$runPassRoot" 2>/dev/null && pwd -P )" != "${runPassRoots[0]#package=}" ] || continue
	runPassRoots[${#runPassRoots[@]}]="tooling/${runPassRoot##*/}=$runPassRoot"
done
runPassWith="bash $BASH_VERSION, $( uname -srm 2>/dev/null )"

## The pass keeper, the one maker of a key and the one reader of the record.
runPassKeeper="$runKeeperDir/runner-pass-keeper.py"
AgentsRunPassKey(){ ## test name... -- for each, on a line: the test, the key of the state it would run on now, when it passed on that state
	python3 -I -B "$runPassKeeper" key "$runPassDir" "$runPassAge" "$runPassWith" "${runPassRoots[@]}" -- "$@" 2>/dev/null
}
AgentsRunPassKeep(){ ## test name, key, seconds -- that pass on record, whole or not at all
	mkdir -p "$runPassDir/$1" 2>/dev/null || return 1
	printf 'passed=%s\nseconds=%s\norigin=%s\n' "$( date -u +%Y-%m-%dT%H:%M:%SZ )" "$3" "$MDLT_ORIGIN" > "$runPassDir/$1/.$2.$$" 2>/dev/null \
		&& mv -f "$runPassDir/$1/.$2.$$" "$runPassDir/$1/$2" 2>/dev/null || { rm -f "$runPassDir/$1/.$2.$$" 2>/dev/null ; return 1 ; }
}
AgentsRunNames(){ ## name-substring... -- the tests of this copy, one on a line: every *.test.sh of sh-test and of its subfolders, or those whose name contains any of the substrings
	local namesTest namesName namesWant namesPick
	for namesTest in "$runTestDir"/*.test.sh "$runTestDir"/*/*.test.sh ; do
		[ -f "$namesTest" ] || continue
		namesName="${namesTest##*/}" ; namesName="${namesName%.test.sh}"
		if [ $# -gt 0 ] ; then
			namesPick=""
			for namesWant in "$@" ; do
				case "$namesName" in *"$namesWant"*) namesPick=1 ;; esac
			done
			[ -n "$namesPick" ] || continue
		fi
		printf '%s\n' "$namesName"
	done
}
## The file of a test, by its name: in sh-test itself, else in the subfolder that holds it, one level down.
AgentsRunTestPath(){ ## test name
	local pathTest
	for pathTest in "$runTestDir/$1.test.sh" "$runTestDir"/*/"$1.test.sh" ; do
		[ -f "$pathTest" ] && { printf '%s\n' "$pathTest" ; return 0 ; }
	done
	printf '%s\n' "$runTestDir/$1.test.sh"
}

AgentsRunRunnerAlive(){ ## pid -- rc 0 while a process of that pid is running this runner
	case "$1" in ''|*[!0123456789]*) return 1 ;; esac
	## A run starts its script as `bash <script> <args>`, so the second word of its command line names the script.
	local aliveArgs aliveWord
	aliveArgs="$( ps -p "$1" -ww -o args= 2>/dev/null )" || :
	aliveArgs="${aliveArgs#"${aliveArgs%%[![:space:]]*}"}"
	aliveWord="${aliveArgs#* }"
	aliveWord="${aliveWord#"${aliveWord%%[![:space:]]*}"}"
	aliveWord="${aliveWord%%[[:space:]]*}"
	case "${aliveWord##*/}" in AgentsRunTests.sh|AgentsRunExecute.sh) return 0 ;; esac
	return 1
}
AgentsRunHandLockNote(){ ## -- what the hand lock's holder wrote in it, on one line
	local noteText
	noteText="$( cat "$runHandLock"/* 2>/dev/null | LC_ALL=C tr '\n' ' ' | LC_ALL=C cut -c1-240 )"
	noteText="${noteText% }"
	printf '%s' "${noteText:-(no note in it)}"
}
AgentsRunHandLockOwn(){ ## -- rc 0 when the lock was taken by hand by this run's own caller, for this run
	[ -n "$runOwnFolder" ] || return 1
	! LC_ALL=C grep -q '^runner-pid: ' "$runHandLock"/* 2>/dev/null || return 1
	case " $( cat "$runHandLock"/* 2>/dev/null | LC_ALL=C tr -c 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-' ' ' ) " in
		*" $runOwnFolder "*) return 0 ;;
	esac
	return 1
}
## A run's place is its session's, never a pid: a number is reused. Ended, held too long or stalled gives it up.
AgentsRunSessionEnded(){ ## session -- rc 0 where this workspace's records say that run has ended
	local endSession="$1" endRecord endLine endFront endStatus endSeen="" endStarted=""
	case "$endSession" in ''|none|.|..|*/*) return 1 ;; esac
	for endRecord in "$MMDAPP"/.local/agents/spawned/*/"$endSession.spawn.md" ; do
		[ -f "$endRecord" ] || continue
		endSeen=1 ; endFront="" ; endStatus=""
		while IFS= read -r endLine ; do
			case "$endFront:$endLine" in
				':---') endFront=1 ;;
				'1:---') break ;;
				'1:status: '*) [ -n "$endStatus" ] || endStatus="${endLine#status: }" ;;
			esac
		done < "$endRecord"
		case "$endStatus" in
			spawn-started) endStarted=1 ;;
			spawn-succeeded|spawn-failed|spawn-ended-without-close) return 0 ;;
		esac
	done
	[ -z "$endStarted" ] || return 1
	[ -z "$endSeen" ] || return 1
	[ -e "$MMDAPP/.local/agents/sessions/$endSession/ended" ]
}
AgentsRunTicketState(){ ## ticket file, the lane holders now on one line (AgentsRunLaneHolders) -- `alive`, `own`, `gone`, `ended`, `held` or `stalled`
	local ticketSession="" ticketSince="" ticketStamp ticketClock ticketAge ticketBeat="" ticketPid="" ticketPstart="" ticketKind="" ticketKey ticketValue ticketLine
	local ticketHold=${MDAT_SUITE_QUEUE_HOLD_SECONDS:-21600} ticketStall=${MDAT_SUITE_QUEUE_STALL_SECONDS:-3600}
	case "$ticketHold" in ''|*[!0123456789]*) ticketHold=21600 ;; esac
	case "$ticketStall" in ''|*[!0123456789]*) ticketStall=3600 ;; esac
	## Every waiter judges every ticket at every pass: shell reads and at most one process (rigQueueTicketState).
	while IFS='=' read -r ticketKey ticketValue ; do
		case "$ticketKey" in
			session) [ -n "$ticketSession" ] || ticketSession="$ticketValue" ;;
			since) [ -n "$ticketSince" ] || ticketSince="$ticketValue" ;;
			pid) [ -n "$ticketPid" ] || ticketPid="$ticketValue" ;;
			kind) [ -n "$ticketKind" ] || ticketKind="$ticketValue" ;;
			pstart) [ -n "$ticketPstart" ] || ticketPstart="$ticketValue" ;;
		esac
	done 2> /dev/null < "$1"
	## A ticket with no session line was never written whole, and holds nobody's place.
	[ -n "$ticketSession" ] || { printf 'gone' ; return 0 ; }
	case "$ticketSession" in *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]*) printf 'gone' ; return 0 ;; esac
	## This session's own ticket is no place ahead, unless its process died.
	if [ "$ticketSession" = "${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-none}}" ] ; then
		if [ -n "$ticketPid" ] && [ -n "$ticketPstart" ] && [ "$( ps -o lstart= -p "$ticketPid" 2> /dev/null | LC_ALL=C awk '{ $1 = $1 ; print ; }' )" != "$ticketPstart" ] ; then printf 'gone' ; else printf 'own' ; fi
		return 0
	fi
	## The round's clock, set once per pass by the waiting loop; a reader called alone takes its own.
	ticketClock="${runQueueClock:-}"
	case "$ticketClock" in ''|*[!0123456789]*) ticketClock="$( date +%s )" || { printf 'alive' ; return 0 ; } ;; esac
	## A ticket naming `none` has no record, and is judged by its age and beat.
	if [ "$ticketSession" != none ] ; then
		AgentsRunSessionEnded "$ticketSession" && { printf 'ended' ; return 0 ; }
	fi
	## The hold limit, from the epoch in the ticket's name, else its `since`; zero-padded, so base ten.
	ticketStamp="${1##*/}" ; ticketStamp="${ticketStamp#0[abc]-}" ; ticketStamp="${ticketStamp%%.*}"
	case "$ticketStamp" in ''|*[!0123456789]*) ticketStamp="" ;; *) ticketStamp="$(( 10#$ticketStamp ))" ;; esac
	[ -n "$ticketStamp" ] || [ -z "$ticketSince" ] || ticketStamp="$( date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$ticketSince" '+%s' 2> /dev/null || date -u -d "$ticketSince" '+%s' 2> /dev/null )" || :
	case "$ticketStamp" in
		''|*[!0123456789]*) ticketStamp="" ;;
		*) ticketAge=$(( ticketClock - ticketStamp )) ; [ "$ticketAge" -le "$ticketHold" ] || { printf 'held' ; return 0 ; } ;;
	esac
	## A beat under two minutes old is a live waiter, and costs nothing more.
	[ ! -f "$1.beat" ] || while read -r ticketLine ; do ticketBeat="$ticketLine" ; done 2> /dev/null < "$1.beat"
	case "$ticketBeat" in ''|*[!0123456789]*) ticketBeat="" ;; *) [ "$(( ticketClock - ticketBeat ))" -gt 120 ] || { printf 'alive' ; return 0 ; } ;; esac
	## A named process that is gone, or whose number was reused, frees the line.
	if [ -n "$ticketPid" ] && [ -n "$ticketPstart" ] ; then
		[ "$( ps -o lstart= -p "$ticketPid" 2> /dev/null | LC_ALL=C awk '{ $1 = $1 ; print ; }' )" = "$ticketPstart" ] || { printf 'gone' ; return 0 ; }
	fi
	## A run holding one of the machine's lanes is running and not waiting: its lane's own holder record says it is there.
	[ "$ticketKind" != check ] || ticketPid=""
	! AgentsRunTicketHoldsLane "$ticketPid" "$ticketSession" "${2:-}" || { printf 'alive' ; return 0 ; }
	## A ticket with no beat is judged by the hold limit alone.
	[ -n "$ticketBeat" ] || { printf 'alive' ; return 0 ; }
	[ "$(( ticketClock - ticketBeat ))" -le "$ticketStall" ] && printf 'alive' || printf 'stalled'
}

AgentsRunDescribeTicket(){ ## ticket file -- that place named as its own ticket names it: its session, the copy it runs from and how long it has held
	local describeSession describeKind describeOrigin describeSince describeStamp describeClock describeAge describeRunDir describeKey describeValue describeLine describeAll=0 describeDone=0 describeDoing=""
	describeSession="" describeKind="" describeOrigin="" describeSince="" describeRunDir=""
	while IFS='=' read -r describeKey describeValue ; do
		case "$describeKey" in
			session) [ -n "$describeSession" ] || describeSession="$describeValue" ;;
			kind) [ -n "$describeKind" ] || describeKind="$describeValue" ;;
			origin) [ -n "$describeOrigin" ] || describeOrigin="$describeValue" ;;
			since) [ -n "$describeSince" ] || describeSince="$describeValue" ;;
			rundir) [ -n "$describeRunDir" ] || describeRunDir="$describeValue" ;;
		esac
	done 2> /dev/null < "$1"
	describeStamp="$( date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$describeSince" '+%s' 2>/dev/null || date -u -d "$describeSince" '+%s' 2>/dev/null )" || :
	describeClock="$( date +%s )" || describeClock=0
	## the age is made in a variable: a `case` inside `$( )` ends at its own first `)`, so it cannot be written there
	describeAge="an unreadable while"
	case "$describeStamp" in
		''|*[!0123456789]*) ;;
		*) if [ "$describeClock" -ge "$describeStamp" ] ; then describeAge="$(( describeClock - describeStamp ))s" ; else describeAge="no time yet" ; fi ;;
	esac
	## a run at work says how far it is, after its age, so the waiter's "whom changed" test passes over it as it does over the age
	if [ -n "$describeRunDir" ] && [ -f "$describeRunDir/tests.list" ] ; then
		while IFS= read -r describeLine ; do describeAll=$(( describeAll + 1 )) ; done < "$describeRunDir/tests.list"
		[ ! -f "$describeRunDir/progress.txt" ] || while IFS= read -r describeLine ; do case "$describeLine" in PASS*|FAIL*) describeDone=$(( describeDone + 1 )) ;; esac ; done < "$describeRunDir/progress.txt"
		describeDoing=", running: $describeDone of $describeAll checks done"
		[ ! -f "$1.yield" ] || describeDoing=", its lanes given up between two checks: $describeDone of $describeAll checks done"
	fi
	printf 'the %s of session %s%s, in the line for %s%s' \
		"$( [ "$describeKind" = check ] && printf 'check' || printf 'run' )" \
		"${describeSession:-nobody}" "${describeOrigin:+ from $describeOrigin}" "$describeAge" "$describeDoing"
}
## A fifo byte wakes one reader, so one is written per place in the line.
AgentsRunQueuePoke(){ ## -- wakes the waiters of the line now, where this run holds the line's fifo
	local pokeLeft=0 pokeFile
	[ -n "${runQueueNapOpen:-}" ] || return 0
	for pokeFile in "$runQueueDir"/*.ticket ; do
		[ -f "$pokeFile" ] || continue
		pokeLeft=$(( pokeLeft + 1 ))
	done
	[ "$pokeLeft" -gt 0 ] || pokeLeft=1
	while [ "$pokeLeft" -gt 0 ] ; do
		printf '\n' >&6 2> /dev/null || :
		pokeLeft=$(( pokeLeft - 1 ))
	done
	return 0
}
AgentsRunQueueLeave(){ ## -- out of the line, and every lane this run took given back
	local leaveLane
	[ -z "$runTicket" ] || rm -f "$runQueueDir/$runTicket" "$runQueueDir/$runTicket.beat" "$runQueueDir/$runTicket.yield"
	AgentsRunQueuePoke
	## a lane given up between two checks may be another run's by now: only one this runner still holds goes back
	for leaveLane in 1 "$runLaneDir"/lane.* ; do
		leaveLane="${leaveLane##*/lane.}"
		case "$leaveLane" in ''|*[!0123456789]*) continue ;; esac
		[ "$( AgentsRunLaneHolder "$leaveLane" )" != "$$" ] || AgentsRunLaneGive "$leaveLane"
	done
	runTicket="" runLaneMine=""
}
## This rig's own kept pace, never another's; only a pace at or over the gate narrows to one lane.
AgentsRunLaneCount(){ ## -- one line: how many runs may stand beside each other now, then why
	local laneMax="" laneFixed="" laneAt laneHeld laneMedian laneAge
	## The TTL is the writer's own window, or a fresh measure reads as none.
	local laneTtl="${MDAT_TOOL_PACE_CACHE_SECONDS:-300}" laneLimit="${MDAT_TOOL_PACE_MS:-4000}"
	{ IFS= read -r laneMax < "$runLaneDir/max" || : ; } 2> /dev/null || :
	case "$laneMax" in ''|*[!0123456789]*) laneMax="${MDAT_SUITE_LANES:-3}" ;; esac
	case "$laneMax" in ''|*[!0123456789]*) laneMax=3 ;; esac
	[ "$laneMax" -ge 1 ] || laneMax=1
	## A count set by hand is kept, and nothing of it waits on the pace.
	{ IFS= read -r laneFixed < "$runLaneDir/count" || : ; } 2> /dev/null || :
	case "$laneFixed" in
		''|*[!0123456789]*) ;;
		*) [ "$laneFixed" -ge 1 ] || laneFixed=1 ; [ "$laneFixed" -le "$laneMax" ] || laneFixed="$laneMax" ; printf '%s set by hand in %s/count\n' "$laneFixed" "$runLaneDir" ; return 0 ;;
	esac
	case "$laneTtl" in ''|*[!0123456789]*) laneTtl=300 ;; esac
	case "$laneLimit" in ''|*[!0123456789]*|0) laneLimit=4000 ;; esac
	## No measure, a stale one or too few calls keeps the machine's own count.
	laneAt="" laneHeld="" laneMedian=""
	{ read -r laneAt _ laneMedian laneHeld < "$MMDAPP/.local/agents/schedule/pace.measure" ; } 2> /dev/null || :
	case "$laneAt" in ''|*[!0123456789]*) laneAt="" ;; esac
	if [ -z "$laneAt" ] ; then
		printf '%s this rig records no pace measure, so the machine keeps its own count\n' "$laneMax" ; return 0
	fi
	laneAge=$(( $( date +%s ) - laneAt ))
	if [ "$laneAge" -lt 0 ] || [ "$laneAge" -ge "$laneTtl" ] ; then
		printf '%s the pace measure of this rig is %ss old, so the machine keeps its own count\n' "$laneMax" "$laneAge" ; return 0
	fi
	case "$laneHeld" in ''|*[!0123456789]*) laneHeld=0 ;; esac
	case "$laneMedian" in ''|*[!0123456789]*) laneMedian=0 ;; esac
	if [ "$laneHeld" -lt 3 ] ; then
		printf '%s pace of this rig, %ss old: %s calls in its window, too few to judge, so the machine keeps its own count\n' "$laneMax" "$laneAge" "$laneHeld" ; return 0
	fi
	if [ "$laneMedian" -lt "$laneLimit" ] ; then
		printf '%s pace of this rig, %ss old: median %s ms machinery a call over %s calls, under the %s ms gate\n' "$laneMax" "$laneAge" "$laneMedian" "$laneHeld" "$laneLimit"
	else
		printf '1 pace of this rig, %ss old: median %s ms machinery a call over %s calls, at or over the %s ms gate\n' "$laneAge" "$laneMedian" "$laneHeld" "$laneLimit"
	fi
}
AgentsRunLaneSession(){ ## lane number -- the session written in that lane, or nothing
	local sessionLine sessionRecord="$runLaneDir/lane.$1/pid"
	[ "$1" != 1 ] || sessionRecord="$runHandLock/holder.txt"
	[ ! -f "$sessionRecord" ] || while IFS= read -r sessionLine ; do
		case "$sessionLine" in session=*) printf '%s\n' "${sessionLine#session=}" ; break ;; esac
	done 2> /dev/null < "$sessionRecord"
	return 0
}
AgentsRunLaneHolder(){ ## lane number -- the pid written in that lane, or nothing: what a lane is judged alive by
	local heldLine heldRecord="$runLaneDir/lane.$1/pid" heldKey="pid="
	[ "$1" != 1 ] || { heldRecord="$runHandLock/holder.txt" ; heldKey="runner-pid: " ; }
	[ ! -f "$heldRecord" ] || while IFS= read -r heldLine ; do
		case "$heldLine" in "$heldKey"*) printf '%s\n' "${heldLine#"$heldKey"}" ; break ;; esac
	done 2> /dev/null < "$heldRecord"
	return 0
}
AgentsRunLaneGive(){ ## lane number -- gives one lane back, whatever state its holder left it in
	AgentsRunQueuePoke
	case "$1" in
		1) rm -f "$runHandLock/holder.txt" ; rmdir "$runHandLock" 2>/dev/null || : ;;
		*) rm -f "$runLaneDir/lane.$1/pid" ; rmdir "$runLaneDir/lane.$1" 2>/dev/null || : ;;
	esac
	return 0
}
## A dead or finished holder's lane is given back by whoever reads it; a hand-taken lock never is.
AgentsRunLaneFree(){ ## lane number -- rc 0 while that lane may be taken (its holder has ended, or its run is past its last check)
	local laneHeld laneDir laneChecks laneKey laneValue laneLine laneSession laneFile laneRecord
	local laneTicketSession laneTicketPid laneCount laneHave laneName laneRest
	case "$1" in
		1) [ -d "$runHandLock" ] || return 0 ; laneRecord="$runHandLock/holder.txt" ;;
		*) [ -d "$runLaneDir/lane.$1" ] || return 0 ; laneRecord="$runLaneDir/lane.$1/pid" ;;
	esac
	## Read by the shell alone, since every waiter reads it at every pass.
	laneHeld="" laneDir="" laneChecks=0
	while IFS= read -r laneLine ; do
		case "$laneLine" in
			'runner-pid: '*) [ -n "$laneHeld" ] || laneHeld="${laneLine#runner-pid: }" ;;
			'pid='*) [ -n "$laneHeld" ] || laneHeld="${laneLine#pid=}" ;;
			'rundir='*) [ -n "$laneDir" ] || laneDir="${laneLine#rundir=}" ;;
			'checks='*) case "${laneLine#checks=}" in ''|*[!0123456789]*) ;; *) laneChecks="${laneLine#checks=}" ;; esac ;;
		esac
	done 2> /dev/null < "$laneRecord"
	## a lock taken by hand, one with no runner-pid in it, is a live session's and is never given back here
	[ -n "$laneHeld" ] || return 1
	case "$laneHeld" in
		*[!0123456789]*) AgentsRunLaneGive "$1" ; return 0 ;;
	esac
	[ "$laneHeld" != "$$" ] || return 1
	## A run with a receipt for each of its checks is past its last check, whatever its process does.
	if [ -n "$laneDir" ] ; then
		if [ "$laneChecks" -le 0 ] && [ -r "$laneDir/tests.list" ] ; then
			while read -r laneName laneRest || [ -n "$laneName" ] ; do
				[ -n "$laneName" ] || continue
				laneChecks=$(( laneChecks + 1 ))
				laneName=""
			done < "$laneDir/tests.list"
		fi
		laneHave=0
		for laneName in "$laneDir"/*.receipt ; do [ ! -e "$laneName" ] || laneHave=$(( laneHave + 1 )) ; done
		if [ "$laneChecks" -gt 0 ] && [ "$laneHave" -ge "$laneChecks" ] ; then
			laneSession="$( AgentsRunLaneSession "$1" )"
			echo "# AgentsRunTests.sh: gave lane $1 back: the run that left the lock, session ${laneSession:-nobody}, is past its last check -- its run folder $laneDir holds a receipt for all $laneChecks of its checks" >&2
			AgentsRunLaneGive "$1"
			## Its ticket goes with its lane, or a waiter stands behind a turn that never comes.
			for laneFile in "$runQueueDir"/*.ticket ; do
				[ -f "$laneFile" ] || continue
				[ "${laneFile##*/}" != "$runTicket" ] || continue
				laneTicketSession="" laneTicketPid=""
				while IFS='=' read -r laneKey laneValue ; do
					case "$laneKey" in
						session) [ -n "$laneTicketSession" ] || laneTicketSession="$laneValue" ;;
						pid) [ -n "$laneTicketPid" ] || laneTicketPid="$laneValue" ;;
					esac
				done 2> /dev/null < "$laneFile"
				case "$laneSession" in
					''|none) case "$laneTicketPid" in "$laneHeld") rm -f "$laneFile" "$laneFile.beat" "$laneFile.yield" ;; esac ;;
					*) [ "$laneTicketSession" != "$laneSession" ] || rm -f "$laneFile" "$laneFile.beat" "$laneFile.yield" ;;
				esac
			done
			return 0
		fi
	fi
	AgentsRunRunnerAlive "$laneHeld" && return 1
	AgentsRunLaneGive "$1"
	return 0
}
AgentsRunLaneTake(){ ## lane number -- takes that lane whole or not at all; rc 1 where another has just taken it
	case "$1" in
		1)
			mkdir "$runHandLock" 2>/dev/null || return 1
			printf 'runner-pid: %s\nsession=%s\nagent: AgentsRunTests.sh, a run from %s\nlanes: yes\ntaken: %s\n' "$$" "${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-none}}" "$MDLT_ORIGIN" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" > "$runHandLock/holder.txt" 2>/dev/null
			## Checks and folder go on the lock, so a retake after a yield can still be judged.
			case "$runCount" in
				''|*[!0123456789]*) ;;
				*) printf 'checks=%s\n' "$runCount" >> "$runHandLock/holder.txt" 2>/dev/null ;;
			esac
			[ -z "$runDir" ] || printf 'rundir=%s\n' "$runDir" >> "$runHandLock/holder.txt" 2>/dev/null
		;;
		*)
			mkdir -p "$runLaneDir" 2>/dev/null || return 1
			mkdir "$runLaneDir/lane.$1" 2>/dev/null || return 1
			printf 'pid=%s\nrunner-pid: %s\nsession=%s\norigin=%s\ntaken: %s\n' "$$" "$$" "${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-none}}" "$MDLT_ORIGIN" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" > "$runLaneDir/lane.$1/pid" 2>/dev/null
			## A numbered lane names folder and count as lane 1 does.
			case "$runCount" in
				''|*[!0123456789]*) ;;
				*) printf 'checks=%s\n' "$runCount" >> "$runLaneDir/lane.$1/pid" 2>/dev/null ;;
			esac
			[ -z "$runDir" ] || printf 'rundir=%s\n' "$runDir" >> "$runLaneDir/lane.$1/pid" 2>/dev/null
		;;
	esac
	runLaneMine="$runLaneMine $1"
	return 0
}
## A header line `## lane: alone` asks for every lane while that test runs.
AgentsRunAloneWanted(){ ## test name... -- the tests asking for the machine to itself, each after a space; nothing where none does
	local aloneTest alonePath
	for aloneTest in "$@" ; do
		alonePath="$( AgentsRunTestPath "$aloneTest" )"
		[ -f "$alonePath" ] || continue
		! LC_ALL=C awk 'NR <= 40 && /^## lane: alone[[:space:]]*$/ { aloneFound = 1 ; } END { exit ! aloneFound ; }' "$alonePath" 2>/dev/null || printf ' %s' "$aloneTest"
	done
	return 0
}
## A run ticket holds a lane by its pid; a check's, or one naming none, by its session.
AgentsRunTicketHoldsLane(){ ## the ticket's pid (empty for a check's, or one that names none), its session, the lane holders on one line -- rc 0 where a lane is that run's
	if [ -n "$1" ] ; then
		case " $3 " in *" pid=$1 "*) return 0 ;; esac
		return 1
	fi
	case "$2" in ''|none) return 1 ;; esac
	case " $3 " in *" session=$2 "*) return 0 ;; esac
	return 1
}
## Every lane, not only those counted now: a lane taken under a higher count is still held.
AgentsRunLaneHolders(){ ## -- the runs holding a lane now, `pid=<pid> session=<session>` a lane, on one line, a dead one given back as it is read
	local holderLane holderLine=""
	for holderLane in 1 "$runLaneDir"/lane.* ; do
		holderLane="${holderLane##*/lane.}"
		case "$holderLane" in ''|*[!0123456789]*) continue ;; esac
		if ! AgentsRunLaneFree "$holderLane" ; then
			holderLine="$holderLine pid=$( AgentsRunLaneHolder "$holderLane" ) session=$( AgentsRunLaneSession "$holderLane" )"
		fi
	done
	printf '%s' "$holderLine"
}
AgentsRunLaneFreeOne(){ ## lanes to try -- the first free lane number, or nothing where every lane is held
	local freeLane=1
	while [ "$freeLane" -le "$1" ] ; do
		AgentsRunLaneFree "$freeLane" && { printf '%s\n' "$freeLane" ; return 0 ; }
		freeLane=$(( freeLane + 1 ))
	done
	return 1
}
## A hand-taken lock, or a runner's without `lanes: yes`, shuts every lane.
AgentsRunHandLockByHand(){ ## -- rc 0 where the hand lock stands and no run holding it reads the lanes
	[ -d "$runHandLock" ] || return 1
	LC_ALL=C grep -q '^runner-pid: ' "$runHandLock"/* 2>/dev/null || return 0
	LC_ALL=C grep -q '^lanes: yes' "$runHandLock"/* 2>/dev/null && return 1
	return 0
}
## A session's run keeps its folder in that session's output; stated here because a copied runner has no sh-lib.
AgentsRunFolderMake(){ ## -- makes this run's folder, runDir, points latest at it, and writes it on the ticket
	local folderRoot="$MMDAPP/.local/temp/mdat-tests"
	[ -z "${MDAT_SPAWN_SANDBOX_ROOT:-}" ] || folderRoot="$MDAT_SPAWN_SANDBOX_ROOT/output/mdat-tests"
	runDir="$folderRoot/$( date -u +%Y%m%dT%H%M%SZ )"
	## Two runs started in one second must not share a folder.
	mkdir -p "$folderRoot" 2>/dev/null || :
	mkdir "$runDir" 2>/dev/null || { runDir="$runDir-$$" ; mkdir -p "$runDir" ; } || { echo "⛔ ERROR: AgentsRunTests.sh: cannot create $runDir" >&2 ; exit 1 ; }
	ln -sfn "$runDir" "$folderRoot/latest" 2>/dev/null || :
	## the pid of the run that holds this folder: the prune at a run's end leaves a folder whose pid is alive
	printf '%s\n' "$$" > "$runDir/runner.pid" 2>/dev/null || :
	## the run folder on the ticket, so a waiter says how many of its checks are done
	[ -z "$runTicket" ] || printf 'rundir=%s\n' "$runDir" >> "$runQueueDir/$runTicket" 2>/dev/null || :
	## A retest drain's lock names the folder as soon as it exists.
	[ -z "${MDAT_RETEST_LOCK:-}" ] || printf '%s\n' "$runDir" > "$MDAT_RETEST_LOCK/folder" 2>/dev/null || :
}
AgentsRunQueueTurn(){ ## -- stands in the line, takes a lane at this run's turn, and returns; says whom it waits behind, each time that changes
	local turnStamp turnFile turnSession turnState turnWhom="" turnWho="" turnHeldWhom="" turnAhead=0 turnSaid="" turnBegan turnWaited runQueueClock="" turnSleep
	local turnHolders turnLane turnRound=0 turnRecount=0 turnChild turnTries turnAdopted="$runTicket" turnKey turnValue turnPid turnKind turnRunDir turnNapLine turnTierSession turnTierItem turnTierPrefix
	## A run waits at most MDAT_SUITE_QUEUE_LIMIT seconds, then says whom it waits behind and gives its place back.
	turnBegan="$( date +%s )"
	case "${MDAT_SUITE_QUEUE_LIMIT:-900}" in ''|*[!0123456789]*) turnWaited=900 ;; *) turnWaited="${MDAT_SUITE_QUEUE_LIMIT:-900}" ;; esac
	mkdir -p "$runQueueDir" 2>/dev/null || {
		echo "⛔ ERROR: AgentsRunTests.sh: cannot create the machine's line of test runs: $runQueueDir -- no run is started outside its turn" >&2 ; exit 1
	}
	if mkfifo "$runQueueNap" 2> /dev/null || [ -p "$runQueueNap" ] ; then
		{ exec 6<> "$runQueueNap" ; } 2> /dev/null && runQueueNapOpen=yes
	fi
	mkdir -p "$MMDAPP/.local/temp" 2>/dev/null || {
		echo "⛔ ERROR: AgentsRunTests.sh: cannot create $MMDAPP/.local/temp, the folder of the lock a run takes at its turn" >&2 ; exit 1
	}
	turnStamp="$( python3 -I -B -c 'import time; print("%017.6f" % time.time(), end="")' 2>/dev/null )" || :
	[ -n "$turnStamp" ] || turnStamp="$( date +%s ).000000"
	## A tier (MDAT_SUITE_TIER, else the context task's `mark:`) prefixes the ticket, so name order serves it first.
	if [ -z "${MDAT_SUITE_TIER:-}" ] ; then
		turnTierSession="${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-none}}"
		case "$turnTierSession" in
			''|none) ;;
			*)
				turnTierItem="$( LC_ALL=C grep -m1 -oE '(task|dispatch)-[0-9]{8}T[0-9]{4}Z-[A-Za-z0-9.-]+\.md' "$MMDAPP/.local/agents/spawned/$turnTierSession/$turnTierSession.spawn.md" 2> /dev/null )" || :
				if [ -n "$turnTierItem" ] && command -v DistroAgentsItems.fn.sh > /dev/null 2>&1 ; then
					MDAT_SUITE_TIER="$( DistroAgentsItems.fn.sh --get-board-item "$turnTierItem" 2> /dev/null | LC_ALL=C sed -n 's/^mark: *//p' | LC_ALL=C sed -n 1p )" || :
				fi
			;;
		esac
	fi
	case "${MDAT_SUITE_TIER:-}" in emergency) turnTierPrefix="0a-" ;; urgent) turnTierPrefix="0b-" ;; important) turnTierPrefix="0c-" ;; *) turnTierPrefix="" ;; esac
	runTicket="${turnAdopted:-$turnTierPrefix$turnStamp.$$.ticket}"
	trap AgentsRunQueueLeave EXIT
	trap 'exit 130' INT
	trap 'exit 143' TERM HUP
	if [ -n "$turnAdopted" ] ; then
		## A run that took its caller's ticket over counts its bound from the second that ticket joined the line.
		turnBegan="${runTicket#0[abc]-}" ; turnBegan="$(( 10#${turnBegan%%.*} ))"
	else
		## Written whole or not at all; pid and start let a waiter judge a dead run at once.
		printf 'session=%s\norigin=%s\nkind=run\nsince=%s\npid=%s\npstart=%s\n%s' "${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-none}}" "$MDLT_ORIGIN" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" "$$" "$( ps -o lstart= -p "$$" 2> /dev/null | LC_ALL=C awk '{ $1 = $1 ; print ; }' )" "${turnTierPrefix:+tier=$MDAT_SUITE_TIER
}" > "$runQueueDir/.$runTicket" \
			&& mv -f "$runQueueDir/.$runTicket" "$runQueueDir/$runTicket" || {
			echo "⛔ ERROR: AgentsRunTests.sh: cannot stand in the machine's line of test runs: $runQueueDir" >&2 ; exit 1
		}
	fi
	runLaneAlone="$( AgentsRunAloneWanted "$@" )"
	read -r runLaneCountNow runLaneWhy <<< "$( AgentsRunLaneCount )"
	while : ; do
		turnWhom="" ; turnAhead=0 ; turnHeldWhom=""
		## One clock per pass; this ticket's beat is that second.
		runQueueClock="$( date +%s )" || :
		printf '%s\n' "$runQueueClock" > "$runQueueDir/$runTicket.beat" 2>/dev/null || :
		## A beat whose ticket is gone is a leftover nothing else removes: a waiter pruned while it lived rewrites it once more.
		for turnFile in "$runQueueDir"/*.ticket.beat "$runQueueDir"/*.ticket.yield ; do [ ! -f "$turnFile" ] || [ -f "${turnFile%.*}" ] || rm -f "$turnFile" ; done
		## The lanes are read at every pass, so a lane whose run died is given back here rather than held for ever.
		turnHolders="$( AgentsRunLaneHolders )"
		for turnFile in "$runQueueDir"/*.ticket ; do
			[ -f "$turnFile" ] || continue
			## Only a name before this run's own is ahead of it; compared here, as a glob's order follows the locale.
			[ "${turnFile##*/}" \< "$runTicket" ] || continue
			## Read in the shell: every waiter reads every ticket ahead of it at every pass, so a process here is paid waiters times tickets.
			turnSession="" turnPid="" turnKind="" turnRunDir=""
			while IFS='=' read -r turnKey turnValue ; do
				case "$turnKey" in
					session) [ -n "$turnSession" ] || turnSession="$turnValue" ;;
					pid) [ -n "$turnPid" ] || turnPid="$turnValue" ;;
					kind) [ -n "$turnKind" ] || turnKind="$turnValue" ;;
					rundir) [ -n "$turnRunDir" ] || turnRunDir="$turnValue" ;;
				esac
			done 2> /dev/null < "$turnFile"
			[ "$turnKind" != check ] || turnPid=""
			## A ticket of this session is the turn this run is inside.
			turnState="$( AgentsRunTicketState "$turnFile" "$turnHolders" )"
			case "$turnState" in
				own) continue ;;
				alive) ;;
				*) ## `gone`, `ended`, `held` and `stalled`: a place given up, taken out of the line here and said
					[ "$turnState" = gone ] || echo "# AgentsRunTests.sh: a place given up in the line, so this run stands no longer behind it: $( AgentsRunDescribeTicket "$turnFile" )" >&2
					rm -f "$turnFile" "$turnFile.beat" "$turnFile.yield" ; continue
				;;
			esac
			## A run that gave its lanes up between two checks is passed by until it takes them again.
			[ ! -f "$turnFile.yield" ] || continue
			## A ticket ahead with no lane is the head of the line; one holding a lane is only named.
			if AgentsRunTicketHoldsLane "$turnPid" "$turnSession" "$turnHolders" ; then
				[ -n "$turnHeldWhom" ] || turnHeldWhom="$( AgentsRunDescribeTicket "$turnFile" )"
				continue
			fi
			## A folder with tests.list is a run at work, not the head of the line.
			[ -z "$turnRunDir" ] || [ ! -f "$turnRunDir/tests.list" ] || continue
			turnAhead=$(( turnAhead + 1 ))
			[ -n "$turnWhom" ] || turnWhom="$( AgentsRunDescribeTicket "$turnFile" )"
		done
		## A lock the caller took by hand is no turn: refused where anyone stands ahead.
		if [ -d "$runHandLock" ] && AgentsRunHandLockOwn ; then
			[ "$turnAhead" != 0 ] || {
				## The caller holds the lock itself: the run starts under it and leaves it for the caller, so it takes no lane of its own and gives none back.
				MDAT_SUITE_QUEUE_TURN="$runQueueDir/$runTicket" ; export MDAT_SUITE_QUEUE_TURN
				return 0
			}
			echo "⛔ ERROR: AgentsRunTests.sh: not started: this run's caller holds $runHandLock by hand, and its turn in the machine's line has not come: $turnAhead run(s) stand ahead of it, the first $turnWhom. A lock taken by hand is no turn. Remove it and run again: the run waits its turn by itself, and takes the lock itself when that comes." >&2
			exit 1
		fi
		## The hand lock of any other session, taken by hand, shuts every lane: no run starts beside a session on the hand rule.
		if AgentsRunHandLockByHand ; then
			## A hand lock and an older runner's lock are named apart.
			if LC_ALL=C grep -q '^runner-pid: ' "$runHandLock"/* 2>/dev/null ; then
				turnWhom="the lock $runHandLock, held by a runner from before the lanes: $( AgentsRunHandLockNote ) -- it runs alone on the whole machine, and this one waits for it"
			else
				turnWhom="the lock $runHandLock, taken by hand and held by: $( AgentsRunHandLockNote ) -- where that was done for this very run, remove it: the run takes the turn itself"
			fi
		elif [ -z "$turnWhom" ] ; then
			if [ -n "$runLaneAlone" ] ; then
				## An alone test takes every lane, or none: a partial take is given back.
				turnLane="" ; turnRound=1
				while [ "$turnRound" -le "$runLaneCountNow" ] ; do
					AgentsRunLaneFree "$turnRound" || { turnLane="" ; break ; }
					turnLane="$turnRound" ; turnRound=$(( turnRound + 1 ))
				done
				if [ -n "$turnLane" ] ; then
					turnRound=1
					while [ "$turnRound" -le "$runLaneCountNow" ] ; do
						AgentsRunLaneTake "$turnRound" || break
						turnRound=$(( turnRound + 1 ))
					done
					if [ "$turnRound" -gt "$runLaneCountNow" ] ; then
						MDAT_SUITE_QUEUE_TURN="$runQueueDir/$runTicket" ; export MDAT_SUITE_QUEUE_TURN
						return 0
					fi
					for turnLane in $runLaneMine ; do AgentsRunLaneGive "$turnLane" ; done
					runLaneMine=""
					turnWhom="a lane another run took as this one asked for every lane of the machine"
					turnLane=""
				fi
				[ -n "$turnWhom" ] || turnWhom="$turnHeldWhom"
				[ -n "$turnWhom" ] || turnWhom="another run holding one of $runLaneCountNow lane(s) of the machine"
				turnWhom="$turnWhom -- this run holds a test that measures its own timing, and such a test runs alone"
			else
				turnLane="$( AgentsRunLaneFreeOne "$runLaneCountNow" )" || :
				if [ -n "$turnLane" ] && AgentsRunLaneTake "$turnLane" ; then
					## The tests of this run are inside its turn and take no ticket (rigQueueTurn).
					MDAT_SUITE_QUEUE_TURN="$runQueueDir/$runTicket" ; export MDAT_SUITE_QUEUE_TURN
					return 0
				fi
				## With nobody waiting for a lane, the run holding one is named.
				[ -n "$turnWhom" ] || turnWhom="${turnHeldWhom:-another run holding one of $runLaneCountNow lane(s) of the machine}"
			fi
		elif [ -n "$turnHeldWhom" ] && [ -z "$( AgentsRunLaneFreeOne "$runLaneCountNow" )" ] ; then
			## A head of the line ahead of it, and every lane held: what it waits for is a lane, so the run holding one is the run named.
			turnWhom="$turnHeldWhom"
		fi
		## said once each time whom it waits behind changes: the age is left out of that comparison, since it moves every pass
		turnWho="${turnWhom%, in the line for *}"
		if [ "$turnWho" != "$turnSaid" ] ; then
			echo "# AgentsRunTests.sh: $runLaneCountNow lane(s) of test runs on this machine ($runLaneWhy) -- this one waits its turn behind $turnWhom" >&2
			turnSaid="$turnWho"
		fi
		## Without --wait a waiting run detaches, takes this ticket over, and this call returns.
		if [ -z "$runWait" ] ; then
			[ -n "$runDir" ] || AgentsRunFolderMake
			set -m
			MDAT_SUITE_QUEUE_ADOPT="$runTicket" MDAT_SUITE_TIER="${MDAT_SUITE_TIER:-}" MDAT_SUITE_QUEUE_LIMIT="${MDAT_SUITE_QUEUE_LIMIT:-3600}" nohup "$BASH" "$MDAT_SUITE_ENTRY" --wait ${runArgs[@]+"${runArgs[@]}"} > "$runDir/runner.log" 2>&1 < /dev/null &
			turnChild=$!
			set +m
			## Taken over while the run started lives, within a minute; its start-up before that is a bash start and one file write.
			turnTries=300
			while [ "$turnTries" -gt 0 ] && kill -0 "$turnChild" 2> /dev/null && ! LC_ALL=C grep -q -x "pid=$turnChild" "$runQueueDir/$runTicket" 2> /dev/null ; do sleep 0.2 ; turnTries=$(( turnTries - 1 )) ; done
			if LC_ALL=C grep -q -x "pid=$turnChild" "$runQueueDir/$runTicket" 2> /dev/null ; then
				printf '# AgentsRunTests.sh: queued and not waited on: this call returns now, and the run waits its turn detached, as pid %s, on ticket %s\n' "$turnChild" "$runQueueDir/$runTicket"
				printf '# AgentsRunTests.sh: read it later: %s/progress.txt as its checks end, %s/summary.txt once it has ended, %s/runner.log for its own lines\n' "$runDir" "$runDir" "$runDir"
				runTicket=""
				exit 75
			fi
			## Not taken over: end the started run, then wait here, unless it took the place with it.
			kill -TERM -- "-$turnChild" 2> /dev/null || kill -TERM "$turnChild" 2> /dev/null || :
			wait "$turnChild" 2> /dev/null || :
			if ! LC_ALL=C grep -q -x "pid=$$" "$runQueueDir/$runTicket" 2> /dev/null ; then
				runTicket=""
				echo "⛔ ERROR: AgentsRunTests.sh: not started: the run started to wait detached took this run's ticket and ended, so its place in the machine's line is gone and nothing was run. Its own lines are in $runDir/runner.log. Run it again." >&2
				exit 1
			fi
			echo "# AgentsRunTests.sh: the run started to wait detached did not take this run's ticket over, so this call waits its turn itself" >&2
			runWait=1
		fi
		## Past the bound the ticket is given back, so nothing waits on it.
		if [ "$(( $( date +%s ) - turnBegan ))" -ge "$turnWaited" ] ; then
			rm -f "$runQueueDir/$runTicket" "$runQueueDir/$runTicket.beat" 2> /dev/null ; runTicket=""
			echo "⛔ ERROR: AgentsRunTests.sh: not started: its turn in the machine's line had not come within ${turnWaited}s. It waited behind $turnWhom. Nothing was run, and no ticket is left in the line. Run it again, or set MDAT_SUITE_QUEUE_LIMIT higher where a longer wait is wanted." >&2
			exit 1
		fi
		## the lanes are read again now and then, so a machine that came to rest or grew busy widens or narrows them
		turnRecount=$(( turnRecount + 1 ))
		if [ "$turnRecount" -ge 15 ] ; then turnRecount=0 ; read -r runLaneCountNow runLaneWhy <<< "$( AgentsRunLaneCount )" ; fi
		## A longer line naps longer, always under the 120 s a beat stays fresh.
		turnSleep=$(( 15 + turnAhead * 5 ))
		[ "$turnSleep" -le 60 ] || turnSleep=60
		## the nap starts no process: the line's fifo wakes it, else the shell's own timed read; without a fifo, sleep
		if [ -n "${runQueueNapOpen:-}" ] ; then IFS= read -r -t "$turnSleep" -u 6 turnNapLine 2> /dev/null || : ; else sleep "$turnSleep" ; fi
	done
}
## No known failures are carried: a list of them beside the runner stops the run.
runKnownFile="$runTestDir/known-failures.txt"
if [ -f "$runKnownFile" ] ; then
	echo "⛔ ERROR: AgentsRunTests.sh: $runKnownFile is present: known failures are not accepted here, so nothing ran -- fix the checks, or correct the check that is wrong, and delete that file" >&2
	exit 1
fi

## Every run waits its turn, a run of named tests as the whole suite does.
AgentsRunQueueTurn $( AgentsRunNames "$@" )

## The run's folder, made at its turn, or already made where the run was queued and went on detached.
[ -n "$runDir" ] || AgentsRunFolderMake
## No test links a rig into source: each finds a guard `ln` first on its PATH. A runner copied alone into a rig cannot reach sh-lib and runs with none.
if [ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SandboxLinks.include" ] ; then
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SandboxLinks.include" && AgentsToolsLnGuardMake "$runDir/guard-bin" || {
		echo "⛔ ERROR: AgentsRunTests.sh: the guard against a test linking into source could not be made in $runDir/guard-bin, so no test is run without it" >&2 ; exit 1
	}
	PATH="$runDir/guard-bin:$PATH"
fi

runList="$runDir/tests.list"
AgentsRunNames "$@" | while IFS= read -r runName ; do
	printf '%s %s\n' "$runName" "$runTimeout"
done > "$runList"
runCount="$( grep -c . "$runList" || : )"
[ "$runCount" -gt 0 ] || { echo "⛔ ERROR: AgentsRunTests.sh: no test matches" >&2 ; exit 1 ; }
## Each held lane names the folder and count, so a finished run's lane can be given back.
for runLane in $runLaneMine ; do
	runLaneRecord="$runHandLock/holder.txt"
	case "$runLane" in 1) ;; *) runLaneRecord="$runLaneDir/lane.$runLane/pid" ;; esac
	! LC_ALL=C grep -q '^rundir=.' "$runLaneRecord" 2>/dev/null || continue
	printf 'checks=%s\nrundir=%s\n' "$runCount" "$runDir" >> "$runLaneRecord" 2>/dev/null || :
done

## Read as AgentsToolsRunProcessesBegan reads a start, since a runner copied alone into a rig has no sh-lib.
AgentsRunHolderLives(){ ## `<pid> <start>` -- rc 0 while that pid is still the process that began then
	[ "$( LC_ALL=C ps -o pid= -o stat= -o lstart= -p "${1%% *}" 2> /dev/null | LC_ALL=C awk 'NF > 2 && $2 !~ /^Z/ { beganPid = $1 ; $1 = "" ; $2 = "" ; sub( /^ +/, "" ) ; gsub( / +/, "_" ) ; print beganPid, $0 ; }' )" = "$1" ]
}

AgentsRunOneTest(){ ## test name, timeout seconds -- one task line of the run list
	local oneName="$1" oneTimeout="${2:-$runTimeout}" oneStart oneEnd oneRc=0 oneLast onePid oneEnded=""
	oneStart="$( date +%s )"
	## The test's process takes its slot, then becomes the test; fd 8 is the runner's output.
	(
		## Nothing of the starting session reaches a test, MDAT_TEAM_MEMBER included.
		unset ${!MDAT_SPAWN_@} ${!MDAT_SESSION_@} MDAT_CONVERSATION_THREADS harnessSessionId harnessAgent MDAT_TEAM_MEMBER
		export MDAT_SKILLSET_ROOT="$runMembers"
		export CLAUDE_CODE_SESSION_ID="rig-run-$oneName-test-only"
		export MDAT_WAIT_REMIND=off
		export MDAT_COMMS_READER=off
		export MDAT_COLLECT_THREAD=off
		export MDAT_TEAM_DATA_COMMIT_THREAD=off
		export MDAT_SCHEDULE_THREAD=off
		export MDAT_WORKSPACE_MODE=team-rig
		## The rigs this check makes through rigTempDir are listed here: the only trees of it this run removes.
		export MDAT_SUITE_RIG_LIST="$runDir/$oneName.rigs"
		cd "$runTestDir" || exit 1
		exec python3 -I -B "$runSlotKeeper" take "$runSlotDir" "$runSlotDefault" 8 "$runDir/slot-wait.said" "$runDir/$oneName.started" "$MMDAPP/.local/temp/one-test-run.lock" "$runOwnFolder" "$oneTimeout" "$BASH" "$( AgentsRunTestPath "$oneName" )"
	) 8>&2 > "$runDir/$oneName.log" 2>&1 3>&- 4>&- &
	onePid=$!
	## The mark that the check has begun.
	: > "$runDir/$oneName.begin" 2> /dev/null || :
	wait "$onePid" || oneRc=$?
	python3 -I -B "$runSlotKeeper" give "$runSlotDir" "$onePid" 2>/dev/null || :
	## its time is counted from when it got its slot, not from when it asked
	[ ! -s "$runDir/$oneName.started" ] || IFS= read -r oneStart < "$runDir/$oneName.started" || :
	rm -f "$runDir/$oneName.started"
	oneEnd="$( date +%s )"
	oneLast="$( LC_ALL=C awk '$0 != "" { lastLine = $0 ; } END { print lastLine ; }' "$runDir/$oneName.log" )"
	## A test ended at its time limit says so, since 128+ALRM reads as a bare number.
	[ ! -s "$runDir/$oneName.started.limit" ] || IFS= read -r oneEnded < "$runDir/$oneName.started.limit" || :
	rm -f "$runDir/$oneName.started.limit"
	printf 'rc=%s\nseconds=%s\nlast=%s\n' "$oneRc" "$(( oneEnd - oneStart ))" "$oneLast" > "$runDir/$oneName.receipt"
	[ -z "$oneEnded" ] || printf 'ended-by=time-limit\n' >> "$runDir/$oneName.receipt"
	## A check leaves no tooling thread in its rigs: a process a rig lock names as `<pid> <start>` is ended while it is still that process.
	if [ -s "$runDir/$oneName.rigs" ] ; then
		local oneRig oneLock oneHeld oneHolder oneKind oneKinds="" oneCount=0 oneTries
		while IFS= read -r oneRig ; do
			case "$oneRig" in "${MMDAPP%/}/.local/agents/scratch/sh-test/"?*) ;; *) continue ;; esac
			[ -d "$oneRig" ] || continue
			while IFS= read -r oneLock ; do
				oneHeld="" ; { IFS= read -r oneHeld < "$oneLock" || [ -n "$oneHeld" ] ; } 2> /dev/null || oneHeld=""
				oneHolder="${oneHeld%% *}"
				case "$oneHolder" in ''|*[!0123456789]*) continue ;; esac
				AgentsRunHolderLives "$oneHeld" || continue
				kill -TERM "$oneHolder" 2> /dev/null || continue
				oneTries=0
				while [ "$oneTries" -lt 20 ] && AgentsRunHolderLives "$oneHeld" ; do
					sleep 0.1 ; oneTries=$(( oneTries + 1 ))
				done
				[ "$oneTries" -lt 20 ] || kill -KILL "$oneHolder" 2> /dev/null || :
				oneCount=$(( oneCount + 1 ))
				case "$oneLock" in */.local/agents/comms/lock) oneKind=comms-reader ;; */control/lock) oneKind=session-control ;; *) oneKind="${oneLock%/*}" ; oneKind="${oneKind##*/}" ;; esac
				case ", $oneKinds, " in *", $oneKind, "*) ;; *) oneKinds="${oneKinds:+$oneKinds, }$oneKind" ;; esac
			done < <( find "$oneRig" \( -name lock -o -name thread.lock \) -type f 2> /dev/null )
		done < "$runDir/$oneName.rigs"
		[ "$oneCount" = 0 ] || echo "# AgentsRunTests.sh: ended $oneCount thread(s) the check left in its rigs: $oneKinds" >&2
	fi
	if [ "$oneRc" = 0 ] ; then
		## A passed check's listed rigs are removed unless a live process names one; a failed one keeps them.
		if [ -s "$runDir/$oneName.rigs" ] ; then
			local cleanProcs cleanEntry
			cleanProcs="$( ps -axo command= 2> /dev/null )"
			while IFS= read -r cleanEntry ; do
				case "$cleanEntry" in "${MMDAPP%/}/.local/agents/scratch/sh-test/"?*) ;; *) continue ;; esac
				case "$cleanProcs" in *"${cleanEntry##*/}"*) continue ;; esac
				rm -rf -- "$cleanEntry" 2> /dev/null || :
			done < "$runDir/$oneName.rigs"
			rm -f "$runDir/$oneName.rigs"
		fi
		printf 'PASS  %-48s %4ss  %s\n' "$oneName" "$(( oneEnd - oneStart ))" "$oneLast"
	else
		printf 'FAIL  %-48s %4ss  rc=%s  %s%s\n' "$oneName" "$(( oneEnd - oneStart ))" "$oneRc" "${oneEnded:+$oneEnded -- }" "$oneLast"
	fi
}

## Tickets behind this run waiting for its lanes, a line each.
AgentsRunYieldWaitersInto(){ ## variable
	local yieldFile yieldKey yieldValue yieldSession yieldPid yieldKind yieldWon yieldHolders="" yieldFree="" yieldTier yieldOwnTier="" yieldList=""
	printf -v "$1" '%s' ""
	[ -n "$runTicket" ] && [ -n "$runLaneMine" ] || return 0
	## A run yields at a boundary only to a ticket of its own tier: a ticket of a lower tier waits until the run has ended.
	case "$runTicket" in 0[abc]-*) yieldOwnTier="${runTicket%%-*}" ;; esac
	for yieldFile in "$runQueueDir"/*.ticket ; do
		[ -f "$yieldFile" ] || continue
		[ "${yieldFile##*/}" \> "$runTicket" ] || continue
		yieldTier="" ; case "${yieldFile##*/}" in 0[abc]-*) yieldTier="${yieldFile##*/}" ; yieldTier="${yieldTier%%-*}" ;; esac
		[ "$yieldTier" = "$yieldOwnTier" ] || continue
		[ ! -f "$yieldFile.yield" ] || continue
		yieldSession="" yieldPid="" yieldKind="" yieldWon=""
		while IFS='=' read -r yieldKey yieldValue ; do
			case "$yieldKey" in
				session) [ -n "$yieldSession" ] || yieldSession="$yieldValue" ;;
				pid) [ -n "$yieldPid" ] || yieldPid="$yieldValue" ;;
				kind) [ -n "$yieldKind" ] || yieldKind="$yieldValue" ;;
				turn-won) [ -n "$yieldWon" ] || yieldWon="$yieldValue" ;;
			esac
		done 2> /dev/null < "$yieldFile"
		## a check that has won its turn is at work, and waits for nothing
		[ -z "$yieldWon" ] || continue
		[ -n "$yieldHolders" ] || yieldHolders="$( AgentsRunLaneHolders ) "
		[ "$( AgentsRunTicketState "$yieldFile" "$yieldHolders" )" = alive ] || continue
		if [ "$yieldKind" != check ] ; then
			! AgentsRunTicketHoldsLane "$yieldPid" "$yieldSession" "$yieldHolders" || continue
			[ -n "$yieldFree" ] || yieldFree="$( AgentsRunLaneFreeOne "$runLaneCountNow" || printf 'none' )"
			[ "$yieldFree" = none ] || continue
		fi
		yieldList="$yieldList$yieldFile"$'\n'
	done
	printf -v "$1" '%s' "$yieldList"
	return 0
}
## Ends checks in flight, gives the lanes, waits for each waiter, retakes; every wait is bounded.
AgentsRunYieldGive(){ ## the waiting tickets, a line each
	local giveName giveRest giveBusy giveLane giveWaiter giveLanes="$runLaneMine" giveWant=0 giveHave=0 giveTry giveUntil giveHolders giveKey giveValue givePid giveSession giveKind giveWon
	giveUntil=$(( SECONDS + runYieldBound ))
	while [ "$SECONDS" -lt "$giveUntil" ] ; do
		giveBusy=""
		while read -r giveName giveRest ; do [ ! -f "$runDir/$giveName.log" ] || [ -f "$runDir/$giveName.receipt" ] || { giveBusy=1 ; break ; } ; done < "$runList"
		[ -n "$giveBusy" ] || break
		touch "$runList" 2> /dev/null || :
		sleep 1
	done
	for giveLane in $runLaneMine ; do [ "$( AgentsRunLaneHolder "$giveLane" )" != "$$" ] || AgentsRunLaneGive "$giveLane" ; done
	echo "# AgentsRunTests.sh: gave its lane(s)$runLaneMine back between two checks: $( printf '%s' "$1" | LC_ALL=C grep -c . ) ticket(s) behind it wait for them" >&2
	## A waiter that took a lane may yield in its turn: waiting for it to end would hold this run back for the whole chain while a lane stands free.
	giveUntil=$(( SECONDS + runYieldBound ))
	while IFS= read -r giveWaiter ; do
		[ -n "$giveWaiter" ] || continue
		while [ "$SECONDS" -lt "$giveUntil" ] && [ -f "$giveWaiter" ] ; do
			giveHolders="$( AgentsRunLaneHolders ) "
			[ "$( AgentsRunTicketState "$giveWaiter" "$giveHolders" )" = alive ] || break
			givePid="" giveSession="" giveKind="" giveWon=""
			while IFS='=' read -r giveKey giveValue ; do
				case "$giveKey" in
					session) [ -n "$giveSession" ] || giveSession="$giveValue" ;;
					pid) [ -n "$givePid" ] || givePid="$giveValue" ;;
					kind) [ -n "$giveKind" ] || giveKind="$giveValue" ;;
					turn-won) [ -n "$giveWon" ] || giveWon="$giveValue" ;;
				esac
			done 2> /dev/null < "$giveWaiter"
			[ -z "$giveWon" ] || break
			[ "$giveKind" != check ] || givePid=""
			! AgentsRunTicketHoldsLane "$givePid" "$giveSession" "$giveHolders" || break
			date +%s > "$runQueueDir/$runTicket.beat" 2> /dev/null || :
			touch "$runList" 2> /dev/null || :
			sleep 2
		done
	done <<< "$1"
	## As many lanes as it gave, whichever are free: a head that waits for its old lane while another stands free holds the whole line behind it.
	for giveLane in $giveLanes ; do giveWant=$(( giveWant + 1 )) ; done
	[ "$giveWant" -le "$runLaneCountNow" ] || giveWant="$runLaneCountNow"
	runLaneMine=""
	giveUntil=$(( SECONDS + runYieldBound ))
	while [ "$giveHave" -lt "$giveWant" ] && [ "$SECONDS" -lt "$giveUntil" ] ; do
		giveTry=1
		while [ "$giveTry" -le "$runLaneCountNow" ] && [ "$giveHave" -lt "$giveWant" ] ; do
			case " $runLaneMine " in *" $giveTry "*) ;; *) ! { AgentsRunLaneFree "$giveTry" && AgentsRunLaneTake "$giveTry" ; } || giveHave=$(( giveHave + 1 )) ;; esac
			giveTry=$(( giveTry + 1 ))
		done
		[ "$giveHave" -lt "$giveWant" ] || break
		date +%s > "$runQueueDir/$runTicket.beat" 2> /dev/null || :
		touch "$runList" 2> /dev/null || :
		sleep 2
	done
	## The mark comes off only now, with the lanes taken back: a worker waiting on it goes on with lanes the run holds.
	[ "$giveHave" -ge "$giveWant" ] || echo "# AgentsRunTests.sh: waited ${runYieldBound}s for its lane(s) to come free and goes on with $giveHave of $giveWant" >&2
	rm -f "$runQueueDir/$runTicket.yield"
	echo "# AgentsRunTests.sh: took its lane(s)$runLaneMine again and goes on with its checks" >&2
	return 0
}
## One worker yields for the run, the others wait for the mark to go; rc 0 where this one stopped.
AgentsRunYieldPoint(){
	local pointLane pointUntil pointWaiters=""
	AgentsRunYieldWaitersInto pointWaiters
	[ -n "$pointWaiters" ] || [ -f "$runQueueDir/$runTicket.yield" ] || return 1
	if [ -n "$pointWaiters" ] && ( set -C ; date +%s > "$runQueueDir/$runTicket.yield" ) 2> /dev/null ; then
		AgentsRunYieldGive "$pointWaiters"
		return 0
	fi
	## Lanes are re-read from the lane files, since the yield may retake other numbers; the wait is bounded.
	pointUntil=$(( SECONDS + runYieldBound ))
	while [ "$SECONDS" -lt "$pointUntil" ] ; do
		runLaneMine=""
		for pointLane in 1 "$runLaneDir"/lane.* ; do
			pointLane="${pointLane##*/lane.}"
			case "$pointLane" in ''|*[!0123456789]*) continue ;; esac
			[ "$( AgentsRunLaneHolder "$pointLane" )" != "$$" ] || runLaneMine="$runLaneMine $pointLane"
		done
		[ -f "$runQueueDir/$runTicket.yield" ] || [ -z "$runLaneMine" ] || break
		[ ! -f "$runDir/stalled.txt" ] && [ ! -f "$runDir/driver-ended.txt" ] || break
		sleep 1
	done
	return 0
}

## A retest run stops at a check boundary for a waiting request naming fewer tests than it has left.
AgentsRunNarrowWait(){ ## -- `<tests of the narrower request that waits> <tests left here>`; nothing where none waits
	local narrowFile narrowCount narrowLeft narrowDone
	[ -n "${MDAT_RETEST_YIELD_DIR:-}" ] || return 0
	narrowDone=( "$runDir"/*.receipt ) ; [ -e "${narrowDone[0]}" ] || narrowDone=()
	narrowLeft=$(( runCount - ${#narrowDone[@]} ))
	[ "$narrowLeft" -gt 0 ] || return 0
	for narrowFile in "$MDAT_RETEST_YIELD_DIR"/*.request ; do
		[ -f "$narrowFile" ] || continue
		narrowCount="$( LC_ALL=C grep -c '^test: ' "$narrowFile" 2> /dev/null || : )"
		case "$narrowCount" in ''|*[!0123456789]*|0) continue ;; esac
		[ "$narrowCount" -lt "$narrowLeft" ] || continue
		printf '%s %s\n' "$narrowCount" "$narrowLeft"
		return 0
	done
	return 0
}

AgentsRunWorker(){ ## worker number -- one task line of the driver: the tests of the run list one after another, each the first no worker has taken, until none is left
	local workerName workerTimeout workerRan="" workerNarrow
	while read -r workerName workerTimeout ; do
		[ -n "$workerName" ] || continue
		## while the run holds every lane for its alone checks, only those are handed out: the driver clears runLaneAlone before the rest
		[ -z "$runLaneAlone" ] || case "$runLaneAlone " in *" $workerName "*) ;; *) continue ;; esac
		## before a check is handed out: a worker that has run one since its last stop may give the run's lanes up, and every worker stops while one does
		if [ -n "$workerRan" ] || [ -f "$runQueueDir/$runTicket.yield" ] ; then
			! AgentsRunYieldPoint || workerRan=""
		fi
		## An ended run hands out no further check: nothing watches it.
		[ ! -f "$runDir/stalled.txt" ] && [ ! -f "$runDir/driver-ended.txt" ] || return 0
		## Stopped for a narrower request: the drain takes back what was not reached.
		[ ! -f "$runDir/retest-yield.txt" ] || return 0
		workerNarrow="$( AgentsRunNarrowWait )"
		if [ -n "$workerNarrow" ] ; then
			( set -C ; printf 'narrow-tests: %s\nleft-to-run: %s\nyielded: %s\n' "${workerNarrow% *}" "${workerNarrow#* }" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" > "$runDir/retest-yield.txt" ) 2> /dev/null || :
			return 0
		fi
		## taken by whoever makes its log: made by one worker or not at all, never by two
		( set -C ; printf '' > "$runDir/$workerName.log" ) 2>/dev/null || continue
		AgentsRunOneTest "$workerName" "$workerTimeout" < /dev/null || :
		workerRan=1
	done < "$runList"
	return 0
}

## The stall keeper prints the run folder's state on one line; tests.list is left out since a yield touches it.
AgentsRunStallEnd(){ ## seconds stood still, `finished` where every test has its receipt (with how many), or `gone` where no watch is left beside the run -- the note of it, and the driver ended with what is left under it
	local endSelf endSignal endPid
	## While ending the run the watch ignores TERM; a run with no watch goes on obeying it.
	[ "${2:-stalled}" = gone ] || trap '' TERM
	if [ "${2:-stalled}" = finished ] ; then
		## EVERY TEST HAS ITS RECEIPT: the run is over and only the driver stands, held by a check that left a process behind.
		printf 'driver-ended=%s\ntimeout=%s\nreceipts=%s\nended=%s\n' "$1" "$runTimeout" "$3" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" > "$runDir/driver-ended.txt" || :
	elif [ "${2:-stalled}" = gone ] ; then
		## NO WATCH IS LEFT BESIDE IT: nothing would end this run, so the note says which ending this was.
		printf 'watch-gone=yes\ntimeout=%s\nended=%s\n' "$runTimeout" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" > "$runDir/stalled.txt" || { rm -f "$runDir/stalled.txt" ; return 1 ; }
	else
		printf 'stood-still=%s\ntimeout=%s\nmargin=%s\nended=%s\n' "$1" "$runTimeout" "$runStallMargin" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" > "$runDir/stalled.txt" || { rm -f "$runDir/stalled.txt" ; return 1 ; }
	fi
	## Pids are read and signalled in one go, none kept: the driver gets TERM, all under it KILL.
	endSelf="$( exec sh -c 'echo "$PPID"' )"
	ps -A -o pid= -o ppid= -o comm= 2>/dev/null | LC_ALL=C awk -v rootPid="$$" -v selfPid="$endSelf" '
		{ parentOf[ $1 ] = $2 ; commandOf[ $1 ] = $3 ; }
		END {
			for ( processId in parentOf ) {
				if ( processId == selfPid || processId == rootPid ) continue ;
				topId = processId ; hopCount = 0 ;
				while ( ( topId in parentOf ) && parentOf[ topId ] != rootPid && topId != selfPid && hopCount++ < 64 ) topId = parentOf[ topId ] ;
				if ( ! ( topId in parentOf ) || parentOf[ topId ] != rootPid || topId == selfPid || commandOf[ topId ] ~ /(^|\/)tee$/ ) continue ;
				if ( topId == processId ) firstRows = firstRows "TERM " processId "\n" ; else restRows = restRows "KILL " processId "\n" ;
			}
			printf "%s%s", firstRows, restRows ;
		}' | while read -r endSignal endPid ; do kill "-$endSignal" "$endPid" 2>/dev/null || : ; done
	return 0
}
## THE WINDOW OUTWAITS THE WHOLE YIELD: its three runYieldBound phases leave the run folder unchanged, so the watch cannot tell them from a stall.
AgentsRunStallWatch(){ ## -- beside the run for as long as it lasts: once nothing in the run folder has changed for longer than a test may take and the margin, the run is ended as stalled. Its measure is real seconds, so a shortened `sleep` on PATH changes only how often it looks, never what it reads
	local watchLimit=$(( 10#$runTimeout + 10#$runStallMargin + 3 * 10#$runYieldBound )) watchEvery watchSleep="" watchSeen="" watchNow watchStill=0 watchChanged=$SECONDS watchReceipts watchDoneSeen=""
	watchEvery=$(( watchLimit / 10 )) ; [ "$watchEvery" -ge 1 ] || watchEvery=1 ; [ "$watchEvery" -le 20 ] || watchEvery=20
	trap '[ -z "$watchSleep" ] || kill "$watchSleep" 2>/dev/null || : ; exit 0' TERM
	while : ; do
		## its own sleep holds none of the runner's output, and goes with the watch
		sleep "$watchEvery" > /dev/null 2>&1 < /dev/null &
		watchSleep=$! ; wait "$watchSleep" ; watchSleep=""
		## a runner that is gone has nobody to tell
		kill -0 "$$" 2>/dev/null || return 0
		## Real seconds since the folder changed, never nap lengths: a rig may replace `sleep`.
		watchNow="$( python3 -I -B "$runKeeperDir/runner-stall-keeper.py" "$runDir" 2>/dev/null )" || :
		[ -n "$watchNow" ] || continue
		if [ "$watchNow" != "$watchSeen" ] ; then watchSeen="$watchNow" ; watchChanged=$SECONDS ; continue ; fi
		## Every receipt present on two passes: end a driver held open by a left process.
		watchReceipts=( "$runDir"/*.receipt ) ; [ -e "${watchReceipts[0]}" ] || watchReceipts=()
		if [ "${#watchReceipts[@]}" -ge "$runCount" ] && [ "$runCount" -gt 0 ] ; then
			[ "$watchDoneSeen" != "${#watchReceipts[@]}" ] || { AgentsRunStallEnd - finished "${#watchReceipts[@]}" || : ; return 0 ; }
			watchDoneSeen="${#watchReceipts[@]}"
			continue
		fi
		watchDoneSeen=""
		watchStill=$(( SECONDS - watchChanged ))
		[ "$watchStill" -gt "$watchLimit" ] || continue
		AgentsRunStallEnd "$watchStill" || :
		return 0
	done
}

. "${MYXROOT:-/usr/local/share/myx.common}/bin/lib/parallel.Common" || {
	echo "⛔ ERROR: AgentsRunTests.sh: myx.common lib/parallel is not available" >&2 ; exit 1
}
mkdir -p "$runSlotDir" 2>/dev/null && [ -w "$runSlotDir" ] || {
	echo "⛔ ERROR: AgentsRunTests.sh: cannot use the machine's budget of test workers: $runSlotDir -- no test is run outside it" >&2 ; exit 1
}

echo "# AgentsRunTests.sh: $runCount test(s), workers ${runWorkers:-1}, timeout ${runTimeout}s, run folder: $runDir" >&2
runLaneUsed=( $runLaneMine )
echo "# AgentsRunTests.sh: running in ${#runLaneUsed[@]} lane(s) of the $runLaneCountNow open at its turn, holding ${runLaneMine# }${runLaneAlone:+, the machine to itself for a test that measures its own timing} -- lanes of the machine: $runLaneWhy" >&2
runStart="$( date +%s )"
## as many workers as the driver would run at once, and a line of the driver for each, never more lines than tests
runWorkerCount="${runWorkers:-1}"
runWorkerLines="$runCount"
case "$runWorkerCount" in ''|*[!0123456789]*) ;; *) [ "$runWorkerCount" -ge "$runCount" ] || runWorkerLines="$runWorkerCount" ;; esac
runWorkerList=""
for (( runWorker = 1 ; runWorker <= runWorkerLines ; runWorker++ )) ; do runWorkerList="$runWorkerList${runWorkerList:+$'\n'}$runWorker" ; done
## no time limit for a test, no time to hold a run to; the watch says nothing itself, so it holds none of this runner's output
runStallPid=""
case "$runTimeout" in ''|*[!0123456789]*) ;; *) [ "$(( 10#$runTimeout ))" = 0 ] || { AgentsRunStallWatch > /dev/null 2>&1 & runStallPid=$! ; } ;; esac
## The state the run starts on, walked once for the run.
AgentsRunPassKey $( cut -d' ' -f1 "$runList" ) > "$runDir/pass-keys.start" 2> /dev/null || :
## THE ALONE CHECKS RUN FIRST, ON EVERY LANE, AND THE REST ON ONE: the driver keeps its first lane and gives the others back before the second round forks its workers.
{
	if [ -n "$runLaneAlone" ] ; then
		( Parallel --workers "$runWorkerCount" AgentsRunWorker <<< "$runWorkerList" )
		runLaneMine=""
		for runLane in 1 "$runLaneDir"/lane.* ; do
			runLane="${runLane##*/lane.}"
			case "$runLane" in ''|*[!0123456789]*) continue ;; esac
			[ "$( AgentsRunLaneHolder "$runLane" )" = "$$" ] || continue
			if [ -z "$runLaneMine" ] ; then runLaneMine=" $runLane" ; else AgentsRunLaneGive "$runLane" ; fi
		done
		runLaneAlone=""
		echo "# AgentsRunTests.sh: its alone check(s) ended, so it gave every other lane back and runs its other checks on the lane it holds:${runLaneMine:- none}" >&2
	fi
	Parallel --workers "$runWorkerCount" AgentsRunWorker <<< "$runWorkerList"
} | tee "$runDir/progress.txt" &
runDriverPid=$!
## Nothing watches the watch, so this shell ends the run once the watch is no longer its job.
while kill -0 "$runDriverPid" 2> /dev/null ; do
	## A watch that has already ended the run has written its own note: the run it ended is winding down, not unwatched.
	if [ -z "$runStallPid" ] || [ -f "$runDir/stalled.txt" ] || [ -f "$runDir/driver-ended.txt" ] ; then sleep 1 ; continue ; fi
	case " $( jobs -pr | LC_ALL=C tr '\n' ' ' )" in *" $runStallPid "*) sleep 1 ; continue ;; esac
	AgentsRunStallEnd 0 gone || :
	break
done
wait "$runDriverPid" 2> /dev/null || :
## The watch is signalled only while it is a job of this shell, never by a kept pid.
runStalled="" runNever="" runNeverCount=0 runOpen="" runOpenCount=0 runNoWatch=""
if [ -n "$runStallPid" ] ; then
	case " $( jobs -pr | LC_ALL=C tr '\n' ' ' )" in *" $runStallPid "*) kill "$runStallPid" 2>/dev/null || : ;; esac
	wait "$runStallPid" 2>/dev/null || :
fi
if [ -f "$runDir/stalled.txt" ] ; then
	runStalled="?"
	while IFS= read -r runStallLine ; do
		case "$runStallLine" in stood-still=*) runStalled="${runStallLine#stood-still=}" ;; watch-gone=*) runNoWatch="${runStallLine#watch-gone=}" ;; esac
	done < "$runDir/stalled.txt"
	[ -z "$runNoWatch" ] || runStalled=""
	for runName in $( cut -d' ' -f1 "$runList" ) ; do
		[ ! -f "$runDir/$runName.receipt" ] || continue
		if [ -f "$runDir/$runName.log" ] ; then runOpen="$runOpen $runName" ; runOpenCount=$(( runOpenCount + 1 ))
		else runNever="$runNever $runName" ; runNeverCount=$(( runNeverCount + 1 )) ; fi
	done
	printf 'never-ran=%s\nnever-ended=%s\n' "${runNever# }" "${runOpen# }" >> "$runDir/stalled.txt"
fi

## A pass is kept only where the state at start and end agree.
AgentsRunPassKey $( cut -d' ' -f1 "$runList" ) > "$runDir/pass-keys.end" 2> /dev/null || :
exec 8< "$runDir/pass-keys.start" 9< "$runDir/pass-keys.end"
while read -r passName passTimeout ; do
	[ -n "$passName" ] || continue
	runKeyStart="" runKeyEnd="" runKeyStartName="" runKeyEndName="" runKeyRc="" runKeySeconds=""
	IFS=' ' read -r runKeyStartName runKeyStart _ <&8 || :
	IFS=' ' read -r runKeyEndName runKeyEnd _ <&9 || :
	[ ! -f "$runDir/$passName.receipt" ] || while IFS= read -r runReceiptLine ; do
		case "$runReceiptLine" in
			rc=*) [ -n "$runKeyRc" ] || runKeyRc="${runReceiptLine#rc=}" ;;
			seconds=*) [ -n "$runKeySeconds" ] || runKeySeconds="${runReceiptLine#seconds=}" ;;
		esac
	done < "$runDir/$passName.receipt"
	[ "$runKeyRc" = 0 ] || continue
	[ "$runKeyStartName" = "$passName" ] && [ "$runKeyEndName" = "$passName" ] || {
		printf 'not-kept=no key could be made for the state it ran on\n' >> "$runDir/$passName.receipt"
		continue
	}
	case "$runKeyStart:$runKeyEnd" in
		:*|-:*|*:|*:-) printf 'not-kept=no key could be made for the state it ran on\n' >> "$runDir/$passName.receipt" ;;
		"$runKeyEnd:$runKeyEnd")
			if AgentsRunPassKeep "$passName" "$runKeyStart" "$runKeySeconds" ; then
				printf 'kept=%s\n' "$runKeyStart" >> "$runDir/$passName.receipt"
			else
				printf 'not-kept=the record could not be written in %s\n' "$runPassDir" >> "$runDir/$passName.receipt"
			fi
		;;
		*) printf 'not-kept=the state it ran on changed while it ran: from %s to %s\n' "$runKeyStart" "$runKeyEnd" >> "$runDir/$passName.receipt" ;;
	esac
done < "$runList"
exec 8<&- 9<&-

{
	runPass=0 runUnowned=0
	runAssert=0 runRefused=0 runTimedOut=0
	runRows="" runUnownedRows=""
	for runName in $( cut -d' ' -f1 "$runList" ) ; do
		runRc="" runEnded=""
		[ ! -f "$runDir/$runName.receipt" ] || while IFS= read -r runReceiptLine ; do
			case "$runReceiptLine" in
				rc=*) [ -n "$runRc" ] || runRc="${runReceiptLine#rc=}" ;;
				ended-by=*) [ -n "$runEnded" ] || runEnded="${runReceiptLine#ended-by=}" ;;
			esac
		done < "$runDir/$runName.receipt"
		if [ "${runRc:-x}" = 0 ] ; then
			runPass=$(( runPass + 1 ))
			runRows="$runRows""PASS $runName"$'\n' 
		else
			runUnowned=$(( runUnowned + 1 )) ; runUnownedRows="$runUnownedRows$runName"$'\n' 
			## A time limit, a refusal and a failed assertion are counted apart.
			runKind=""
			if [ -n "$runEnded" ] ; then
				runTimedOut=$(( runTimedOut + 1 ))
				runKind=" kind=TIMEOUT"
			elif LC_ALL=C grep -q -F 'refusing to report a result' "$runDir/$runName.log" 2>/dev/null ; then
				runRefused=$(( runRefused + 1 ))
				runKind=" kind=REFUSED"
			else
				runAssert=$(( runAssert + 1 ))
			fi
			runRows="$runRows""FAIL $runName rc=${runRc:-none}${runEnded:+ $runEnded}$runKind"$'\n'
		fi
	done
	printf '%s' "$runRows" | sort -k1,1 -k2,2
	## Every red is named, since a count alone sends nobody to the work.
	if [ "$runUnowned" -gt 0 ] ; then
		printf 'UNOWNED-TESTS %s\n' "$runUnowned"
		printf '%s' "$runUnownedRows" | LC_ALL=C sort | LC_ALL=C sed 's/^/  /'
	fi
	[ -z "$runStalled" ] || echo "STALLED  never ran $runNeverCount  never ended $runOpenCount"
	## The totals line keeps its shape, which checks read; FAIL is every check that did not pass.
	echo "KINDS  ASSERT $runAssert  REFUSED $runRefused  TIMEOUT $runTimedOut"
	echo "TOTAL $runCount  PASS $runPass  FAIL $(( runCount - runPass ))  WALL $(( $( date +%s ) - runStart ))s  OWNED 0  UNOWNED $runUnowned  FIXED 0"
} > "$runDir/summary.txt"
python3 -I -B "$runPassKeeper" prune "$runPassDir" "$runPassAge" 2>/dev/null || :
## Keeps the newest 40 run folders (AgentsToolsTestbedRuns reads 40), and any whose runner lives.
while IFS= read -r runFolderOld ; do
	runFolderOld="${runFolderOld%/}"
	[ "$runFolderOld" != "$runDir" ] || continue
	runFolderPid=""
	[ ! -r "$runFolderOld/runner.pid" ] || IFS= read -r runFolderPid < "$runFolderOld/runner.pid" || :
	case "$runFolderPid" in ''|*[!0123456789]*) ;; *) ! kill -0 "$runFolderPid" 2> /dev/null || continue ;; esac
	rm -rf -- "$runFolderOld"
done < <( printf '%s\n' "${runDir%/*}"/2*/ | LC_ALL=C sort -r | LC_ALL=C sed 1,40d )
## Every run sweeps the rigs nobody holds, by the rules of AgentsRunSweep.sh.
env -u MDAT_SUITE_QUEUE_ADOPT MDAT_SUITE_TESTDIR="$runTestDir" "$BASH" "$runTestDir/runner/AgentsRunSweep.sh" --sweep-rigs 24 2> /dev/null | LC_ALL=C grep -e '^sweep: removed ' >&2 || :

echo "---" >&2
grep '^FAIL' "$runDir/summary.txt" || :
## Unowned reds are named on the console too.
LC_ALL=C awk '/^UNOWNED-TESTS/ { print ; namedSection = 1 ; next ; } namedSection && /^  / { print ; next ; } namedSection { exit ; }' "$runDir/summary.txt" 2> /dev/null || :
tail -n 1 "$runDir/summary.txt"
if [ -n "$runNoWatch" ] ; then
	echo "⛔ ERROR: AgentsRunTests.sh: this run was ended because no stall watch was left beside it: nothing was watching it for a run that stood still, so it was ended with the checks it had. Never ran, $runNeverCount of $runCount test(s):${runNever:- none}. Started and never ended, $runOpenCount:${runOpen:- none}. What did end is in $runDir/summary.txt, and the note of this in $runDir/stalled.txt" >&2
	exit 124
fi
if [ -n "$runStalled" ] ; then
	echo "⛔ ERROR: AgentsRunTests.sh: this run stood still and was ended as stalled: nothing of it started, ended or wrote a line for ${runStalled}s, longer than a test may take (${runTimeout}s) and ${runStallMargin}s more, so no test of it was running and none waited for a worker slot. Never ran, $runNeverCount of $runCount test(s):${runNever:- none}. Started and never ended, $runOpenCount:${runOpen:- none}. What did end is in $runDir/summary.txt, and the note of this in $runDir/stalled.txt" >&2
	exit 124
fi
grep -q '^FAIL' "$runDir/summary.txt" && exit 1
exit 0
