#!/usr/bin/env bash
## Behavioural check on the start's routine lock taking no gate (board item
## task-20261204T1652Z-routine-lock-gate-deadlocks-the-start-that-needs-it; `AgentsToolsRoutineLockAcquire` in
## AgentsTools.RoutineLock.decl.include). The start takes the routine's own lock, and no workspace-wide gate around it.
##
## THE FAULT IT GUARDS: a gate file, locks/routine-lock-acquire, named `$$`. A subshell of one bash shares its parent's
## `$$` (measured, bash 3.2.57), so a gate taken inside a subshell of the schedule thread named the thread itself.
## The thread was alive and blocked on that subshell, so the gate's break rule, which breaks only a holder whose pid is
## gone, could never fire. Every start then waited its whole bound and failed. Held, run rather than read:
##   1. AN ACQUIRE DOES NOT WAIT BEHIND A GATE A LIVE PROCESS HOLDS. A gate naming a live pid is planted, and the acquire
##      must take the routine's lock and return within a few seconds, not wait out its bound.
##   2. IT TOOK NO GATE, AND GAVE BACK NOTHING THAT WAS NOT ITS OWN: the planted gate is left exactly as it was found.
##   3. AN ACQUIRE MAKES NO GATE FILE where none was there.
## RED RECIPE: run this check with RIG_PACKAGE pointing at the tree at HEAD, where its subject is absent. rows 1 and 2 fail, the acquire
## standing still behind the planted gate until the bounded wait ends it.
## Offline: the include this check loads, and a rig of its own; no spawner, git or network is reached.
## Guards: sh-lib/routine/AgentsTools.RoutineLock.decl.include, no gate around the acquire.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/routine/AgentsTools.RoutineLock.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the routine-lock include is not at $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRoutineLockGatelessCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws"
rigGate="$rigWs/.local/agents/locks/routine-lock-acquire"
mkdir -p "$rigWs/.local/agents" "$rigTmp/log" || exit 1
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
## THE ACQUIRE RUNS IN A SHELL OF ITS OWN, and the inner step is a stand-in that logs that it began and ends at once:
## this is the gate's own question, and AgentsRoutineLockCheck holds what the inner step does with a document.
## THE RIG'S OWN STORE, AND NO TEAM-DATA THREAD: the acquire now spans the store's lock too, and an inherited
## `MDAT_DATA_ROOT` would point that at the live store of whoever runs this check. A data root that is no git
## makes the store lock free at once (AgentsToolsTeamDataStoreLock answers no git), so the row measures the gate
## and nothing else.
rigAcquire(){ ## the tag this call is logged under
	local acqTag="$1"
	MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigTmp/store" MDAT_TEAM_DATA_COMMIT_THREAD=off bash -c '
		rigTag="$1" ; rigLog="$2"
		. "$3"
		AgentsToolsRoutineLockAcquireOne(){
			printf "begin %s\n" "$rigTag" >> "$rigLog"
			printf -v "$4" no
			return 0
		}
		AgentsToolsRoutineLockAcquire rigTaken rigSaid "inbox:rig-keeper:note-20261020T000000Z-rig-state-and-lock.md" "rig-session-$rigTag" rig-routine
	' rig-acquire "$acqTag" "$rigTmp/log/calls" "$rigInclude"
}
## An acquire that a gate holds stands still for its whole bound, so every call here is watched for a bounded time and
## said to be standing still instead of standing still with it.
rigWaitEach(){ ## the seconds allowed, then the pids
	local waitLeft="$1" waitPid waitOne
	shift
	while [ "$waitLeft" -gt 0 ] ; do
		waitOne="no"
		for waitPid in "$@" ; do ! kill -0 "$waitPid" 2> /dev/null || waitOne="yes" ; done
		[ "$waitOne" = "no" ] && return 0
		sleep 1 ; waitLeft=$(( waitLeft - 1 ))
	done
	for waitPid in "$@" ; do rigProcSignal TERM "$waitPid" || : ; done
	return 1
}

echo "-- 1. an acquire does not wait behind a gate a live process holds --"
( sleep 60 ) & rigBlockerPid="$!" ; rigProcNote "$rigBlockerPid" || :
mkdir -p "${rigGate%/*}" || exit 1
printf '%s' "$rigBlockerPid" > "$rigGate" || exit 1
: > "$rigTmp/log/calls"
rigAcquire first > /dev/null 2>&1 & rigAcqPid="$!" ; rigProcNote "$rigAcqPid" || :
if rigWaitEach 15 "$rigAcqPid" ; then rigAcqResult="ended" ; else rigAcqResult="still-running" ; fi
rigAssert "an acquire behind a gate a live process holds ends rather than waiting its bound out" "$rigAcqResult" ended
rigAssert "and it took the routine's own lock" "$( grep -c '^begin first' "$rigTmp/log/calls" || : )" 1

echo "-- 2. it took no gate, and left the planted one as it was found --"
rigAssert "the gate another process holds is left alone" "$( cat "$rigGate" 2> /dev/null )" "$rigBlockerPid"
rigProcSignal TERM "$rigBlockerPid" || : ; wait "$rigBlockerPid" 2> /dev/null || :

echo "-- 3. an acquire makes no gate file where none was there --"
rm -f "$rigGate"
: > "$rigTmp/log/calls"
rigAcquire second > /dev/null 2>&1 & rigAcqPid="$!" ; rigProcNote "$rigAcqPid" || :
if rigWaitEach 15 "$rigAcqPid" ; then rigAcqResult="ended" ; else rigAcqResult="still-running" ; fi
rigAssert "an acquire with no gate there ends" "$rigAcqResult" ended
rigAssert "and it took the routine's own lock" "$( grep -c '^begin second' "$rigTmp/log/calls" || : )" 1
rigAssert "no gate file is made" "$( [ -e "$rigGate" ] && printf made || printf absent )" absent

echo "-- 4. two acquires on one store never stand inside it together --"
## THE PROPERTY THE GATE USED TO HOLD, now held by the store's own lock: the sequence a start runs -- read, create,
## write, publish -- is one span, so a second acquire on the same store waits for the first. The stand-in holds its
## span open for a second, and the log says how many stood inside it at once.
rigStore="$rigTmp/store-git"
mkdir -p "$rigStore/.git" || exit 1
: > "$rigTmp/log/span"
rigAcquireSpan(){ ## the tag this call is logged under
	local acqTag="$1"
	MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigStore" MDAT_TEAM_DATA_COMMIT_THREAD=off bash -c '
		rigTag="$1" ; rigLog="$2" ; rigSpan="$3"
		. "$4"
		AgentsToolsRoutineLockAcquireOne(){
			printf "begin %s\n" "$rigTag" >> "$rigLog"
			printf "in %s\n" "$rigTag" >> "$rigSpan"
			sleep 1
			printf "out %s\n" "$rigTag" >> "$rigSpan"
			printf -v "$4" no
			return 0
		}
		AgentsToolsRoutineLockAcquire rigTaken rigSaid "inbox:rig-keeper:note-20261020T000000Z-rig-state-and-lock.md" "rig-session-$rigTag" rig-routine
	' rig-acquire "$acqTag" "$rigTmp/log/calls" "$rigTmp/log/span" "$rigInclude"
}
rigAcquireSpan first > /dev/null 2>&1 & rigSpanA="$!" ; rigProcNote "$rigSpanA" || :
rigAcquireSpan second > /dev/null 2>&1 & rigSpanB="$!" ; rigProcNote "$rigSpanB" || :
if rigWaitEach 30 "$rigSpanA" "$rigSpanB" ; then rigSpanDone="ended" ; else rigSpanDone="still-running" ; fi
rigAssert "both acquires ended" "$rigSpanDone" ended
rigAssert "and never stood inside one store's git at once" \
	"$( awk '$1 == "in" { spanDepth++ ; if ( spanDepth > spanPeak ) spanPeak = spanDepth ; next ; } $1 == "out" { spanDepth-- ; next ; } END { print spanPeak + 0 ; }' "$rigTmp/log/span" 2> /dev/null )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ROUTINE LOCK GATELESS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'ROUTINE_LOCK_GATELESS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
