#!/usr/bin/env bash
## Behavioural check on `p` and `r` of a session (S7.40), run rather than read, through the real dispatcher.
## Held: the list of the active sessions names a session with a pause on it; `p` again and `r` with no pause say why they do nothing, and call nothing.
## Offline: a rig workspace and team-data store of this check’s own, with one stand-in session.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenPauseLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC
. "$rigPackage/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigPauseRows(){ ## the rows of the list that tell of a pause, their fields between bars
	MDAT_SCHEDULE_THREAD=off rigLiveOp --manager-session-active-list | awk -F'\t' '$1 == "pause" { print $1 "|" $2 "|" NF ; }'
}

rigLiveSession s-pause-one
rigAssert "the list names no session before a pause is asked" "$( rigPauseRows )" ""

rigLiveWhere drive
rigLiveDrive <<'RIGSCRIPT'
root active-sessions
keys ENTER
wait sessions 60
select s-pause-one
keys r
get none
keys p
wait action 60
wait sessions 60
select s-pause-one
keys p
get again
keys r
wait action 60
wait sessions 60
get resumed
RIGSCRIPT
rigAssert "r on a session with no pause says why it does nothing" "$( rigLiveVal none notice )" "Resume: this session is not paused"
rigAssert "p again says why it does nothing" "$( rigLiveVal again notice )" "Pause: this session is paused already"
rigAssert "one pause and one resume were called" "$( rigLiveCalls '^--manager-session-pause ' ) $( rigLiveCalls '^--manager-session-resume ' )" "1 1"
rigAssert "the list names no session after the resume" "$( rigPauseRows )" ""

rigLiveOp --manager-session-pause --session-id s-pause-one > /dev/null
rigAssert "the list names the session with a pause on it, once" "$( rigPauseRows )" "pause|s-pause-one|2"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PAUSE LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	[ -z "${RIG_SHOW:-}" ] || cat "$rigTmp/screen-drive.out" >&2
	exit 1
fi
echo "MANAGER_SCREEN_PAUSE_LIVE: OK ($rigPassCount assertions, offline)"
