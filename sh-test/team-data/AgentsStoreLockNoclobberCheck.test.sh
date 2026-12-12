#!/usr/bin/env bash
## Behavioural check that the store lock's take gives the caller its own noclobber setting back, on every path it can
## return by. The subject is AgentsToolsTeamDataStoreLockTake (AgentsTools.TeamDataStoreLock.decl.include).
## Held: a free lock taken by a caller with no -C leaves -C off; a free lock taken by a caller that set -C leaves it on;
## a lock that already names the caller's own process leaves -C off for a caller with no -C, and leaves that caller's
## lock in place; and the same re-entrant take by a caller that set -C leaves it on.
## Red before the change: the path that finds the lock already naming its own process returns without putting -C back,
## so that caller is left in noclobber and every plain redirect after the take is refused.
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
rigTmp="$( rigTempDir AgentsStoreLockNoclobberCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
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
rigLock="$rigRoot/.git/team-data-commit/store.lock"
mkdir -p "${rigLock%/*}" "$rigTmp/ws" || exit 1

## One take in a shell of its own, and the whole of it there: this shell sets -C where asked, writes the lock naming its
## own process where asked, takes the lock, and reports the take's status, the caller's own -C after it, and the lock's
## own text after it.
rigTakeOnce(){ ## caller sets -C yes|no, lock already names this process yes|no
	env -u MDAT_DATA_ROOT MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigRoot" \
		bash -c '
			. "$1"
			case "$2" in yes) set -C ;; esac
			case "$3" in yes) printf "%s" "$$" > "$4" ;; esac
			AgentsToolsTeamDataStoreLockTake 1 rig > /dev/null 2>&1 ; rigTakeRc=$?
			case "$-" in *C*) printf "C" ;; *) printf "-" ;; esac
			printf " rc=%s lock=%s" "$rigTakeRc" "$( cat "$4" 2> /dev/null || printf absent )"
		' rig "$rigInclude" "$1" "$2" "$rigLock" 2> /dev/null
}

echo "-- 1. control: a free lock, taken by a caller with no -C --"
rm -f "$rigLock"
rigAssert "the take returns 0, -C is off, and the lock is the caller's" \
	"$( rigTakeOnce no no | sed -e 's/ lock=[0-9][0-9]*$/ lock=mine/' )" "- rc=0 lock=mine"

echo "-- 2. a free lock, taken by a caller that set -C --"
rm -f "$rigLock"
rigAssert "the take returns 0, -C is left on, and the lock is the caller's" \
	"$( rigTakeOnce yes no | sed -e 's/ lock=[0-9][0-9]*$/ lock=mine/' )" "C rc=0 lock=mine"

echo "-- 3. a lock that already names the caller's own process, caller with no -C --"
rm -f "$rigLock"
rigAssert "the take returns 0, -C is off, and the lock is still the caller's" \
	"$( rigTakeOnce no yes | sed -e 's/ lock=[0-9][0-9]*$/ lock=mine/' )" "- rc=0 lock=mine"

echo "-- 4. the same re-entrant take, by a caller that set -C --"
rm -f "$rigLock"
rigAssert "the take returns 0, -C is left on, and the lock is still the caller's" \
	"$( rigTakeOnce yes yes | sed -e 's/ lock=[0-9][0-9]*$/ lock=mine/' )" "C rc=0 lock=mine"

printf '%s: %s passed, %s failed\n' "${0##*/}" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
