#!/usr/bin/env bash
## Behavioural check that a store lock naming a process that no longer exists is taken, and that the call taking it says so on
## stderr in the words of its cause. The subject is AgentsToolsTeamDataStoreLockTake (AgentsTools.TeamDataStoreLock.decl.include).
## Held: a lock naming a pid that is gone is taken, and stderr names that pid and says the lock is reclaimed; a lock holding no
## process id at all is taken the same way and said the same way; and a lock naming a live process is still waited out, with
## nothing said, because that holder has not gone.
## Red before the change: both reclaim arms take the lock and say nothing, so the two stderr assertions fail on a tree whose lock
## reclaims silently.
## Offline: a folder with a .git directory stands for the store. No git is run.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigInclude="$rigPackage/sh-lib/team-data/AgentsTools.TeamDataStoreLock.decl.include"
[ -f "$rigInclude" ] || rigRefuse "the store lock include is not at $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsStoreLockOrphanCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigProcSignal TERM ${rigLivePid:-} ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
	return 0
}

rigRoot="$rigTmp/store"
rigDir="$rigRoot/.git/team-data-commit"
mkdir -p "$rigDir" || exit 1
export MDAT_DATA_ROOT="$rigRoot"

## One take in a shell of its own, so its own process holds the lock: its status, and what the take said on stderr.
rigTake(){ ## tries, err file
	(
		bash -c '. "$1" ; AgentsToolsTeamDataStoreLockTake "$2" rig && AgentsToolsTeamDataStoreLockGive' rig "$rigInclude" "$1" > /dev/null 2> "$2"
		printf '%s' "$?" > "$2.rc"
	)
}
rigTakeStatus(){ cat "$1.rc" 2> /dev/null ; }

echo "-- 1. a lock naming a process that is gone is taken, and the take says why --"
sleep 0 &
rigDeadPid=$!
wait "$rigDeadPid" 2> /dev/null
printf '%s' "$rigDeadPid" > "$rigDir/store.lock"
rigTake 3 "$rigTmp/gone.err"
rigAssert "the lock is taken" "$( rigTakeStatus "$rigTmp/gone.err" )" "0"
rigAssert "stderr names the pid that is gone and says the lock is reclaimed" "$( grep -c "the store lock named $rigDeadPid, which is gone, so the lock is reclaimed" "$rigTmp/gone.err" )" "1"
rigAssert "the lock file is gone with the take's own give" "$( [ -e "$rigDir/store.lock" ] && printf left || printf gone )" "gone"

echo "-- 2. a lock holding no process id is taken, and the take says why --"
printf 'not-a-pid' > "$rigDir/store.lock"
rigTake 3 "$rigTmp/nopid.err"
rigAssert "the lock is taken" "$( rigTakeStatus "$rigTmp/nopid.err" )" "0"
rigAssert "stderr names what it read and says the lock is reclaimed" "$( grep -c "the store lock named 'not-a-pid', which is no process id this host can test, so the lock is reclaimed" "$rigTmp/nopid.err" )" "1"

echo "-- 3. control: a lock naming a live process is waited out, and nothing is said --"
sleep 30 &
rigLivePid=$!
rigProcNote "$rigLivePid"
printf '%s' "$rigLivePid" > "$rigDir/store.lock"
rigTake 2 "$rigTmp/live.err"
rigAssert "the lock is not taken" "$( rigTakeStatus "$rigTmp/live.err" )" "1"
rigAssert "and nothing of a reclaim is said" "$( grep -c 'so the lock is reclaimed' "$rigTmp/live.err" )" "0"
rigAssert "the live holder's lock is left as it was" "$( cat "$rigDir/store.lock" )" "$rigLivePid"
rigProcSignal TERM "$rigLivePid"

printf '%s: %s passed, %s failed\n' "${0##*/}" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
