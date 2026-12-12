#!/usr/bin/env bash
## Behavioural check on the pid a local lock names (board item
## task-20261204T1652Z-routine-lock-gate-deadlocks-the-start-that-needs-it; `AgentsToolsLocalLockTakeInto` and
## `AgentsToolsLocalLockGive` in AgentsTools.LocalLock.decl.include).
##
## THE FAULT IT GUARDS: a lock was written with `$$`, and every subshell of one bash shares `$$` (measured on
## bash 3.2.57, where `BASHPID` is unset). A lock taken inside `( )` therefore named its parent. When the taker
## ended and the parent lived on -- which it does whenever the parent started the taker and waits for it -- the
## break rule, which breaks only a dead holder's lock, could never fire, and every other caller waited its bound
## out and failed. Held, run rather than read:
##   1. A LOCK TAKEN IN A SUBSHELL NAMES THE SUBSHELL, not the shell that started it.
##   2. THAT LOCK'S BREAK RULE FIRES ONCE THE SUBSHELL IS GONE: the next taker breaks it and takes the lock, rather
##      than waiting its bound out.
##   3. A LOCK TAKEN AT THE SHELL'S OWN LEVEL STILL NAMES THAT SHELL, and its give gives it back.
## `sh -c 'echo $PPID'` is the one way this check reads a pid: it forks a shell whose parent is the shell that ran
## it, so it answers for the caller. `exec` in front of it replaces that caller, which is why this check writes none.
## RED RECIPE: run this check with RIG_PACKAGE pointing at the tree at HEAD, where its subject is absent. rows 1 and 2 fail, the lock
## naming the parent shell and the next taker refused.
## Offline: the include this check loads, and a rig of its own; no spawner, git or network is reached.
## Guards: sh-lib/common/AgentsTools.LocalLock.decl.include, the pid a take writes and a give matches.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/common/AgentsTools.LocalLock.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the local-lock include is not at $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsLocalLockSelfCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents/locks" || exit 1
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
## Waits for a file to hold something, up to a bound of its own, so a row never stands still on a subject that never wrote.
rigAwaitFile(){ ## path, tenths of a second
	local waitLeft="$2"
	while [ "$waitLeft" -gt 0 ] ; do
		[ ! -s "$1" ] || return 0
		sleep 0.1 ; waitLeft=$(( waitLeft - 1 ))
	done
	return 1
}

echo "-- 1. a lock taken in a subshell names the subshell --"
## BOTH VALUES ARE WRITTEN FROM INSIDE THE SUBSHELL THAT TOOK THE LOCK: the pid it answers for, and the lock's own
## text. Neither is this check's, so nothing here can pass by agreeing with itself.
( MMDAPP="$rigWs" bash -c '
	. "$1"
	(
		AgentsToolsLocalLockTakeInto rigHeld rigkey 2 "the rig lock" || exit 3
		sh -c "echo \$PPID" > "$2/sub.pid"
		cat "$rigHeld" > "$2/sub.lock" 2> /dev/null
		sleep 300
	) &
	wait
' rig-sub "$rigInclude" "$rigTmp" ) &
rigSubJob="$!"
rigProcNote "$rigSubJob" || :
rigAwaitFile "$rigTmp/sub.pid" 100 || rigRefuse "the subshell never took the lock, so this row would assert on nothing"
rigSubPid="$( cat "$rigTmp/sub.pid" )"
rigLockText="$( cat "$rigTmp/sub.lock" 2> /dev/null )"
## THE TAKER ITSELF IS NOTED, not only the shell around it: the rig's signalling helpers reach a process they noted
## and its descendants, so a pid never noted is one they refuse to signal, silently.
rigProcNote "$rigSubPid" || :
rigAssert "the subshell reported a pid of its own" "$( [ -n "$rigSubPid" ] && printf yes || printf no )" yes
rigAssert "the lock names the subshell that took it" \
	"$( [ "$rigLockText" = "$rigSubPid" ] && printf subshell || printf "$rigLockText" )" subshell
rigAssert "and the shell that started it is not the holder" \
	"$( [ "$rigLockText" = "$rigSubJob" ] && printf parent || printf not-parent )" not-parent

echo "-- 2. that lock's break rule fires once the subshell is gone --"
rigProcSignalWithChildren KILL "$rigSubPid" 2> /dev/null || :
rigLeft=100
while [ "$rigLeft" -gt 0 ] && kill -0 "$rigSubPid" 2> /dev/null ; do sleep 0.1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the taker the lock names is gone" "$( kill -0 "$rigSubPid" 2> /dev/null && printf alive || printf gone )" gone
rm -f "$rigTmp/taker.rc"
( MMDAPP="$rigWs" bash -c '
	. "$1"
	AgentsToolsLocalLockTakeInto rigHeld rigkey 5 "the rig lock"
	printf "%s" "$?" > "$2/taker.rc"
' rig-taker "$rigInclude" "$rigTmp" ) &
rigTakerJob="$!"
rigProcNote "$rigTakerJob" || :
rigAwaitFile "$rigTmp/taker.rc" 200 || rigRefuse "the second taker never answered within 20 s"
rigAssert "the next taker breaks the dead subshell's lock rather than waiting its bound out" \
	"$( cat "$rigTmp/taker.rc" )" 0

echo "-- 3. a lock at the shell's own level still names that shell --"
( MMDAPP="$rigWs" bash -c '
	. "$1"
	AgentsToolsLocalLockTakeInto rigHeld ownkey 2 "the rig own lock" || exit 3
	cat "$rigHeld" > "$2/own.lock" 2> /dev/null
	AgentsToolsLocalLockGive "$rigHeld"
	printf "%s" "$( [ -e "$rigHeld" ] && printf left || printf gone )" > "$2/own.gave"
' rig-own "$rigInclude" "$rigTmp" ) &
rigOwnJob="$!"
rigProcNote "$rigOwnJob" || :
rigAwaitFile "$rigTmp/own.gave" 100 || rigRefuse "the own-level taker never finished, so this row would assert on nothing"
rigAssert "the lock named the shell that took it" \
	"$( [ "$( cat "$rigTmp/own.lock" 2> /dev/null )" = "$rigOwnJob" ] && printf self || printf other )" self
rigAssert "and its give gave it back" "$( cat "$rigTmp/own.gave" 2> /dev/null )" gone

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ LOCAL LOCK SELF CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'LOCAL_LOCK_SELF: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
