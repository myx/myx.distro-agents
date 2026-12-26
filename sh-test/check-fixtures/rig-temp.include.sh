#!/usr/bin/env bash
## The one way a check of sh-test makes the folder its rig lives in, and takes its turn in the machine's one line of test runs. Sourced by the check:
##   . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh"
## rigTempDir <name> waits its turn, then prints a new empty $MMDAPP/.local/agents/scratch/sh-test/<name>.XXXXXXXX made by mktemp -d; with no workspace, or one inside the team-data store, it makes nothing, says so on stderr and returns 1.

## The line of turns is one folder on the machine, shared by every runner and check from any tree: a ticket is a file named by its arrival time that holds the session of the run that took it, and whoever waits behind a ticket that gave up its place removes it.
## There is no switch to keep a check out of the line; the check of the line itself gets out of the way by giving its rig its own HOME.
rigQueueDir="${HOME:-}/.agents/magic-team/suite-queue"

## The session of this check's own run, as its ticket names it: the run a person or a suite started the check from.
rigQueueSession="${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-}}"

## Whether the records of this workspace say a run has ended: a spawn record settled, or a root session's end marker; no record at all is no evidence that it is gone.
rigQueueSessionEnded(){ ## session -- rc 0 when those records say that run has ended
	local endId="$1" endRoot endRecord endLine endFront endStatus endSeen="" endStarted="" endSettled=""
	case "$endId" in ''|.|..|*/*|*[!A-Za-z0-9._-]*) return 1 ;; esac
	endRoot="${MMDAPP:-/nonexistent}/.local/agents/spawned"
	for endRecord in "$endRoot"/*/"$endId.spawn.md" ; do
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
			spawn-succeeded|spawn-failed|spawn-ended-without-close) endSettled=1 ;;
		esac
	done
	[ -n "$endStarted" ] && return 1
	[ -n "$endSettled" ] && return 0
	[ -n "$endSeen" ] && return 1
	[ -e "${MMDAPP:-/nonexistent}/.local/agents/sessions/$endId/ended" ]
}

## Whom a ticket ahead is and how long it has held the line, said about the ticket and never a process, so a pid given to another process is never read as a live holder.
rigQueueTicketWhom(){ ## ticket file -- that phrase
	local whomSession="" whomOrigin="" whomKind="" whomSince="" whomRunDir="" whomKey whomValue whomStamp whomClock whomFrom whomAge whomLine whomAll=0 whomDone=0 whomDoing=""
	while IFS='=' read -r whomKey whomValue ; do
		case "$whomKey" in
			session) [ -n "$whomSession" ] || whomSession="$whomValue" ;;
			origin) [ -n "$whomOrigin" ] || whomOrigin="$whomValue" ;;
			kind) [ -n "$whomKind" ] || whomKind="$whomValue" ;;
			since) [ -n "$whomSince" ] || whomSince="$whomValue" ;;
			rundir) [ -n "$whomRunDir" ] || whomRunDir="$whomValue" ;;
		esac
	done 2> /dev/null < "$1"
	whomStamp="$( date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$whomSince" '+%s' 2> /dev/null || date -u -d "$whomSince" '+%s' 2> /dev/null )" || :
	case "$whomStamp" in ''|*[!0-9]*) whomStamp="" ;; esac
	whomFrom="" ; [ -z "$whomOrigin" ] || whomFrom=" from $whomOrigin"
	whomAge="in the line since its own second could not be read"
	if [ -n "$whomStamp" ] ; then
		whomClock="$( date +%s )" || whomClock=0
		whomAge="in the line for $(( whomClock - whomStamp ))s"
	fi
	## a run at work says how far it is, after its age, so the waiter's "whom changed" test passes over it as it does over the age
	if [ -n "$whomRunDir" ] && [ -f "$whomRunDir/tests.list" ] ; then
		while IFS= read -r whomLine ; do whomAll=$(( whomAll + 1 )) ; done < "$whomRunDir/tests.list"
		[ ! -f "$whomRunDir/progress.txt" ] || while IFS= read -r whomLine ; do case "$whomLine" in PASS*|FAIL*) whomDone=$(( whomDone + 1 )) ;; esac ; done < "$whomRunDir/progress.txt"
		whomDoing=", running: $whomDone of $whomAll checks done"
		[ ! -f "$1.yield" ] || whomDoing=", its lanes given up between two checks: $whomDone of $whomAll checks done"
	fi
	[ "$whomKind" = check ] || whomKind=run
	printf 'the %s of session %s%s, %s%s' \
		"$whomKind" "${whomSession:-nobody}" "$whomFrom" "$whomAge" "$whomDoing"
}

## A ticket ahead is given up when it names no session, its session's records say it ended, its waiting holder stopped beating past MDAT_SUITE_QUEUE_STALL_SECONDS, or it held the line past MDAT_SUITE_QUEUE_HOLD_SECONDS; rigQueueTurn deletes every state but own and alive, so a new state word needs that loop.
rigQueueTicketState(){ ## ticket file -- `alive`, `own`, `gone`, `ended`, `stalled` or `held`
	local ticketSession="" ticketSince="" ticketStamp ticketClock ticketAge ticketBeat="" ticketPid="" ticketPstart="" ticketWon="" ticketKey ticketValue ticketLine ticketLane
	local ticketHold=${MDAT_SUITE_QUEUE_HOLD_SECONDS:-21600} ticketStall=${MDAT_SUITE_QUEUE_STALL_SECONDS:-3600}
	case "$ticketHold" in ''|*[!0-9]*) ticketHold=21600 ;; esac
	case "$ticketStall" in ''|*[!0-9]*) ticketStall=3600 ;; esac
	## Every waiter judges every ticket ahead at every pass, so a judgement is shell reads and at most the ps of a named pid, never a process per field.
	while IFS='=' read -r ticketKey ticketValue ; do
		case "$ticketKey" in
			session) [ -n "$ticketSession" ] || ticketSession="$ticketValue" ;;
			since) [ -n "$ticketSince" ] || ticketSince="$ticketValue" ;;
			pid) [ -n "$ticketPid" ] || ticketPid="$ticketValue" ;;
			pstart) [ -n "$ticketPstart" ] || ticketPstart="$ticketValue" ;;
			turn-won) [ -n "$ticketWon" ] || ticketWon="$ticketValue" ;;
		esac
	done 2> /dev/null < "$1"
	## A ticket with no session line was never written whole, and holds nobody's place.
	[ -n "$ticketSession" ] || { printf 'gone' ; return 0 ; }
	case "$ticketSession" in *[!A-Za-z0-9._-]*) printf 'gone' ; return 0 ;; esac
	## One of this session whose process is gone is a run of it that died, given up like any other, or this session's line keeps it for good.
	if [ -n "$rigQueueSession" ] && [ "$ticketSession" = "$rigQueueSession" ] ; then
		if [ -n "$ticketPid" ] && [ -n "$ticketPstart" ] && [ "$( ps -o lstart= -p "$ticketPid" 2> /dev/null | LC_ALL=C tr -s ' ' | sed 's/^ //;s/ $//' )" != "$ticketPstart" ] ; then printf 'gone' ; else printf 'own' ; fi
		return 0
	fi
	## The round's clock, set once per pass by the waiter; a reader called alone takes its own.
	ticketClock="${rigQueueClock:-}"
	case "$ticketClock" in ''|*[!0-9]*) ticketClock="$( date +%s )" || { printf 'alive' ; return 0 ; } ;; esac
	## A ticket naming a run is given up when this workspace's records say that run has ended; one naming none is judged by its own age and beat.
	if [ "$ticketSession" != none ] ; then
		rigQueueSessionEnded "$ticketSession" && { printf 'ended' ; return 0 ; }
	fi
	## The hold limit first, from the second the ticket joined the line: the first field of its name (zero-padded, so read in base ten), else its since date; a place held past the limit is given up, beating or not.
	ticketStamp="${1##*/}" ; ticketStamp="${ticketStamp%%.*}"
	case "$ticketStamp" in ''|*[!0-9]*) ticketStamp="" ;; *) ticketStamp="$(( 10#$ticketStamp ))" ;; esac
	[ -n "$ticketStamp" ] || [ -z "$ticketSince" ] || ticketStamp="$( date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$ticketSince" '+%s' 2> /dev/null || date -u -d "$ticketSince" '+%s' 2> /dev/null )" || :
	case "$ticketStamp" in
		''|*[!0-9]*) ticketStamp="" ;;
		*) ticketAge=$(( ticketClock - ticketStamp )) ; [ "$ticketAge" -le "$ticketHold" ] || { printf 'held' ; return 0 ; } ;;
	esac
	## The beat is the second of the last pass of a waiter's loop; one within the last two minutes is a waiter alive at its loop, and nothing else is read for it.
	[ ! -f "$1.beat" ] || while read -r ticketLine ; do ticketBeat="$ticketLine" ; done 2> /dev/null < "$1.beat"
	case "$ticketBeat" in ''|*[!0-9]*) ticketBeat="" ;; *) [ "$(( ticketClock - ticketBeat ))" -gt 120 ] || { printf 'alive' ; return 0 ; } ;; esac
	## A ticket that names its process is given up where that process is gone or the number belongs to a process that started at another moment.
	if [ -n "$ticketPid" ] && [ -n "$ticketPstart" ] ; then
		[ "$( ps -o lstart= -p "$ticketPid" 2> /dev/null | LC_ALL=C tr -s ' ' | sed 's/^ //;s/ $//' )" = "$ticketPstart" ] || { printf 'gone' ; return 0 ; }
	fi
	## A holder that has won its turn writes turn-won=<epoch> and beats no more, so a stale beat is no evidence it stopped; only the hold limit, counted from that turn, ends its place.
	case "$ticketWon" in
		''|*[!0-9]*) ;;
		*) [ "$(( ticketClock - ticketWon ))" -le "$ticketHold" ] && printf 'alive' || printf 'held' ; return 0 ;;
	esac
	## A run holding one of the machine's lanes is at work and not waiting, so its stale beat is no evidence that it stopped; lane 1 is the hand rule's lock in the workspace, the others are the machine's.
	for ticketLane in "${rigQueueDir%/suite-queue}"/suite-lanes/lane.*/pid "${MMDAPP:-}/.local/temp/suite-run.lock/holder.txt" ; do
		[ -f "$ticketLane" ] || continue
		while IFS='=' read -r ticketKey ticketValue ; do
			[ "$ticketKey" != session ] || [ "$ticketValue" != "$ticketSession" ] || { printf 'alive' ; return 0 ; }
		done 2> /dev/null < "$ticketLane"
	done
	## A ticket with no beat carries no evidence that its holder stopped, so the hold limit alone judges it; a run that stopped waiting gives up its place.
	[ -n "$ticketBeat" ] || { printf 'alive' ; return 0 ; }
	[ "$(( ticketClock - ticketBeat ))" -le "$ticketStall" ] && printf 'alive' || printf 'stalled'
}

## The wall-clock limit of a check (MDAT_SUITE_CHECK_LIMIT_SECONDS) counts from the turn, which writes its instant on its own ticket; rigQueueTurn starts the watch, and a check inside a run takes none.
rigCheckLimitSeconds="${MDAT_SUITE_CHECK_LIMIT_SECONDS:-900}"
case "$rigCheckLimitSeconds" in ''|*[!0-9]*) rigCheckLimitSeconds=900 ;; esac
## The watch of this check, kept so the check ends it: a watch outliving its check is a process left behind in a run.
rigCheckWatchPid=""
rigCheckSecondsLeft(){ ## -- the seconds this check has left before its limit, or 0 where none is set or it has passed
	local leftTicket leftWon="" leftSeconds
	if [ -z "${MDAT_SUITE_QUEUE_TURN:-}" ] ; then
		for leftTicket in "$rigQueueDir"/*".$$.ticket" ; do
			[ -f "$leftTicket" ] || continue
			leftWon="$( sed -n 's/^turn-won=//p' "$leftTicket" 2> /dev/null | sed -n 1p )"
			case "$leftWon" in ''|*[!0-9]*) leftWon="" ;; esac
		done
	fi
	case "$leftWon" in ''|*[!0-9]*) printf '0\n' ; return 0 ;; esac
	leftSeconds=$(( leftWon + rigCheckLimitSeconds - $( date +%s ) ))
	[ "$leftSeconds" -ge 0 ] || leftSeconds=0
	printf '%s\n' "$leftSeconds"
}

## The watch is a function so the helper's path is read while this file is running, and it is disowned so the check's own bare wait never waits for it; its pid is kept for rigCheckWatchEnd.
rigCheckWatch(){ ## pid -- the check whose turn was just won
	local watchPid="$1" watchHelper watchLeft watchChunk
	watchHelper="$( dirname "${BASH_SOURCE[0]}" )/rig-processes.include.sh"
	( trap '' TERM
	  type rigProcNote > /dev/null 2>&1 || . "$watchHelper" || exit 1
	  rigProcNote "$watchPid"
	  watchLeft="$rigCheckLimitSeconds"
	  while [ "$watchLeft" -gt 0 ] ; do
			watchChunk=30 ; [ "$watchLeft" -ge "$watchChunk" ] || watchChunk="$watchLeft"
			sleep "$watchChunk"
			watchLeft=$(( watchLeft - watchChunk ))
			[ -n "$( rigProcStill "$watchPid" )" ] || exit 0
	  done
	  printf '⛔ ERROR: %s: overran its wall-clock limit of %ss (MDAT_SUITE_CHECK_LIMIT_SECONDS) and is ended here\n' "$0" "$rigCheckLimitSeconds" >&2
	  ## the check, then what it started: this watch runs under the check, so a signal reaching it comes after the check's own
	  rigProcSignalWithChildren TERM "$watchPid"
	  sleep 5
	  rigProcSignalWithChildren KILL "$watchPid"
	) > /dev/null < /dev/null &
	rigCheckWatchPid=$!
	rigProcNote "$rigCheckWatchPid" 2> /dev/null || :
	disown "$rigCheckWatchPid" 2> /dev/null || :
}

rigCheckWatchEnd(){ ## -- ends this check's watch, where one is running: a watch left behind would be a process a run reports as leaked
	local endHelper
	[ -n "$rigCheckWatchPid" ] || return 0
	if ! type rigProcSignal > /dev/null 2>&1 ; then
		endHelper="$( dirname "${BASH_SOURCE[0]}" )/rig-processes.include.sh"
		. "$endHelper" 2> /dev/null || return 0
	fi
	rigProcSignal TERM "$rigCheckWatchPid" 2> /dev/null || :
	rigCheckWatchPid=""
}

rigQueueTurn(){ ## -- waits its turn in the machine's line; says once in one line whom it waits behind
	local turnStamp turnTicket turnFile turnAhead turnWhom turnState turnSaid="" turnSleep rigQueueClock="" turnPid="$$" turnAround=0
	## A test the runner started is inside the run's own turn, and so is a check a test starts: taking a ticket there would wait behind a run that waits for this test, a deadlock of the line.
	[ -z "${MDAT_SUITE_QUEUE_TURN:-}" ] || return 0
	while [ -n "$turnPid" ] && [ "$turnAround" -lt 64 ] ; do
		case "$( ps -p "$turnPid" -ww -o args= 2> /dev/null )" in
			*AgentsRunTests.sh*) return 0 ;;
		esac
		turnPid="$( ps -o ppid= -p "$turnPid" 2> /dev/null | LC_ALL=C tr -d ' ' )"
		turnAround=$(( turnAround + 1 ))
	done
	mkdir -p "$rigQueueDir" 2> /dev/null || {
		echo "⛔ ERROR: $0: cannot create the machine's line of test runs: $rigQueueDir -- no check is started outside its turn" >&2
		return 1
	}
	turnStamp="$( python3 -I -B -c 'import time; print("%017.6f" % time.time(), end="")' 2> /dev/null )" || :
	[ -n "$turnStamp" ] || turnStamp="$( date +%s ).000000"
	turnTicket="$turnStamp.$$.ticket"
	## The ticket names the check's process by its pid and start, so a ticket whose check died is given up at once and a reused pid is never read as the holder.
	printf 'session=%s\norigin=%s\nkind=check\nsince=%s\npid=%s\npstart=%s\n' "${rigQueueSession:-none}" "${MDLT_ORIGIN:-}" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" "$$" "$( ps -o lstart= -p "$$" 2> /dev/null | LC_ALL=C tr -s ' ' | sed 's/^ //;s/ $//' )" > "$rigQueueDir/.$turnTicket" 2> /dev/null \
		&& mv -f "$rigQueueDir/.$turnTicket" "$rigQueueDir/$turnTicket" 2> /dev/null || {
		echo "⛔ ERROR: $0: cannot stand in the machine's line of test runs: $rigQueueDir" >&2
		return 1
	}
	while : ; do
		turnAhead=0 ; turnWhom=""
		## One clock per pass, read by every judgement of it; the beat is that second, written over at every pass, so the beat file stays one line.
		rigQueueClock="$( date +%s )" || :
		printf '%s\n' "$rigQueueClock" > "$rigQueueDir/$turnTicket.beat" 2> /dev/null || :
		## A beat whose ticket is gone is a leftover, since a waiter pruned while it lived rewrites its beat once more; nothing else would remove it.
		for turnFile in "$rigQueueDir"/*.ticket.beat "$rigQueueDir"/*.ticket.yield ; do [ ! -f "$turnFile" ] || [ -f "${turnFile%.*}" ] || rm -f "$turnFile" ; done
		for turnFile in "$rigQueueDir"/*.ticket ; do
			[ -f "$turnFile" ] || continue
			[ "${turnFile##*/}" \< "$turnTicket" ] || continue
			turnState="$( rigQueueTicketState "$turnFile" )"
			case "$turnState" in
				own) continue ;;
				alive) ;;
				*) ## `gone`, `ended`, `held` and `stalled`: a place given up, taken back here, and said of the ones a reader must know
					[ "$turnState" = gone ] || echo "# $0: a place given up in the line, so this one stands no longer behind it: $( rigQueueTicketWhom "$turnFile" )" >&2
					rm -f "$turnFile" "$turnFile.beat" "$turnFile.yield" ; continue
				;;
			esac
			## A run that gave its lanes up between two checks is passed by until it takes them again (AgentsRunTests.sh).
			[ ! -f "$turnFile.yield" ] || continue
			turnAhead=$(( turnAhead + 1 ))
			[ -n "$turnWhom" ] || turnWhom="$( rigQueueTicketWhom "$turnFile" )"
		done
		## The turn won: the holder beats no more, so its beat file goes and the ticket stays until a later waiter judges it gone; the limit is enforced from here.
		[ "$turnAhead" -gt 0 ] || {
			printf 'turn-won=%s\n' "${rigQueueClock:-$( date +%s )}" >> "$rigQueueDir/$turnTicket" 2> /dev/null || :
			rm -f "$rigQueueDir/$turnTicket.beat" 2> /dev/null
			rigCheckWatch "$$"
			break
		}
		## said once each time whom it waits behind changes: the age is left out of that comparison, since it moves every pass
		if [ "${turnWhom%, in the line for *}" != "$turnSaid" ] ; then
			echo "# $0: one check runs on this machine at a time -- this one waits its turn behind $turnWhom" >&2
			turnSaid="${turnWhom%, in the line for *}"
		fi
		## The pass is slower the longer the line: a waiter far back has nothing to gain from a quick look, and a quick look by every waiter is load on the machine the line protects.
		turnSleep=$(( 5 + turnAhead * 3 )) ; [ "$turnSleep" -le 30 ] || turnSleep=30
		sleep "$turnSleep"
	done
	return 0
}

## A rig's comms service thread: a check whose Wait reads a fake Slack starts it first, with the rig's own environment as NAME=value words, so the thread pulls through that Slack and the Wait's probes are served within their bound; rigCommsThreadEnd ends it, from the trap.
rigCommsThreadPids=""
rigCommsThreadStart(){ ## env words, NAME=value, the rig's own
	local threadPid threadMmdapp="" threadWord threadLeft=40
	type rigProcNote > /dev/null 2>&1 || . "$( dirname "${BASH_SOURCE[0]}" )/rig-processes.include.sh" || return 1
	env -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_CONVERSATION_THREADS -u CLAUDE_CODE_SESSION_ID "$@" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-session-comms --run >> "$rigTmp/rig-comms-thread.log" 2>&1 < /dev/null &
	threadPid=$!
	rigCommsThreadPids="$rigCommsThreadPids $threadPid"
	rigProcNote "$threadPid"
	## The thread is up once it holds its lock and has written its first pass, so a want that follows wakes it and is no second start racing it for the lock.
	for threadWord in "$@" ; do case "$threadWord" in MMDAPP=*) threadMmdapp="${threadWord#MMDAPP=}" ;; esac ; done
	while [ "$threadLeft" -gt 0 ] ; do
		[ -n "$threadMmdapp" ] && [ -e "$threadMmdapp/.local/agents/comms/lock" ] && grep -q 'runs as pid' "$threadMmdapp/.local/agents/comms/log" 2> /dev/null && break
		sleep 0.2 ; threadLeft=$(( threadLeft - 1 ))
	done
	sleep 1
}
## Each thread is told to end, then waited for, so a thread still finishing its pass at the check's end is not left behind for the run to report.
rigCommsThreadEnd(){
	local threadPid threadLeft
	for threadPid in $rigCommsThreadPids ; do
		if type rigProcSignalWithChildren > /dev/null 2>&1 ; then rigProcSignalWithChildren TERM "$threadPid" || kill -TERM "$threadPid" 2> /dev/null ; else kill -TERM "$threadPid" 2> /dev/null ; fi
	done
	for threadPid in $rigCommsThreadPids ; do
		## A TERM is noticed only after its current pass, which may be a Slack call of its own: it is
		## allowed to finish that pass. A caller must not open the next scene's log before this is gone.
		threadLeft=300
		while [ "$threadLeft" -gt 0 ] && kill -0 "$threadPid" 2> /dev/null ; do sleep 0.1 ; threadLeft=$(( threadLeft - 1 )) ; done
	done
	rigCommsThreadPids=""
}

rigTempDir(){
	if [ -z "${MMDAPP:-}" ] || [ ! -d "$MMDAPP" ] ; then
		echo "⛔ ERROR: MMDAPP names no workspace, so this rig has no place to live -- the system temp folder is never used; refusing to report a result" >&2
		return 1
	fi
	if [ -n "${MDAT_DATA_ROOT:-}" ] ; then
		case "$( cd "$MMDAPP" && pwd -P )/" in
			"$( cd "$MDAT_DATA_ROOT" 2> /dev/null && pwd -P )/"*)
				echo "⛔ ERROR: MMDAPP is the team-data store, or inside it, so a rig placed there would be committed into the shared store; refusing to report a result" >&2
				return 1
			;;
		esac
	fi
	rigQueueTurn || return 1
	mkdir -p "$MMDAPP/.local/agents/scratch/sh-test" || return 1
	local tempDir
	tempDir="$( mktemp -d "$MMDAPP/.local/agents/scratch/sh-test/$1.XXXXXXXX" )" || return 1
	## The runner removes, after a passed check, the rigs that check listed here, and no other tree (AgentsRunExecute.sh).
	[ -z "${MDAT_SUITE_RIG_LIST:-}" ] || printf '%s\n' "$tempDir" >> "$MDAT_SUITE_RIG_LIST" || :
	printf '%s\n' "$tempDir"
}

## A rig is removed once nothing writes into it: the removal is tried again, a fifth of a second apart, until the folder is gone; a rig still written into after that is left, and said, for the sweep.
rigTempRemove(){ ## folder
	local removeTries=0
	case "${1:-}" in ''|/) return 0 ;; esac
	[ -e "$1" ] || return 0
	## Each try is read a moment after it, so a writer that makes the folder again is seen before the folder is called gone.
	while [ "$removeTries" -lt 10 ] ; do
		chmod -R u+w "$1" 2> /dev/null ; rm -rf -- "$1" 2> /dev/null || :
		removeTries=$(( removeTries + 1 ))
		sleep 0.2
		[ -e "$1" ] || return 0
	done
	echo "🙋 WARNING: rigTempRemove: $1 is still written into after two seconds -- it is left for the sweep" >&2
	return 0
}

## The resident link holders and flow loops of the workspaces under a rig folder, ended and waited for: a check calls it where it ends, so the runner finds no process of its own left.
rigHoldersEnd(){ ## rig folder
	local endFile endPid endWait
	for endFile in "$1"/*/ws/.local/agents/rig-client/flow/run.pid "$1"/*/ws/.local/agents/rig-client/link/holder.pid ; do
		[ -f "$endFile" ] || continue
		IFS= read -r endPid < "$endFile" || continue
		kill "$endPid" 2> /dev/null || continue
		endWait=0
		while kill -0 "$endPid" 2> /dev/null && [ "$endWait" -lt 50 ] ; do sleep 0.1 ; endWait=$(( endWait + 1 )) ; done
	done
	sleep 0.3
}

## rig-copy.include.sh holds rigCopyTree, the one way a check puts a tree in the rig folder: a real copy, never a link into the origin.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-copy.include.sh" || return 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || return 1
