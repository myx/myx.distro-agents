#!/usr/bin/env bash
## Behavioural check on the kept resolutions of the comms concern (AgentsToolsCommsResolveTargetAddress, AgentsTools.CommsResolveTarget.decl.include).
## An answer is kept a day and read on every send and read, so the file holds only the rows a read can still serve.
## Held:
##   1. a row kept within the day is served, and no fresh resolution runs
##   2. a row older than a day is not served: the address is resolved again
##   3. the write a miss makes keeps no row older than a day, so the file never holds more than a day of answers
##   4. control: the row of the day stays, and the new answer is kept once
## Offline: the fresh resolution is a stub, one mktemp tree, nothing of the team's read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsResolveTarget.decl.include"
[ -f "$rigInclude" ] || { echo "⛔ ERROR: the resolver is not at the origin this workspace resolves: $rigInclude" >&2 ; exit 1 ; }

rigPasses=0
rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCommsResolveKeptCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
MMDAPP="$rigTmp/ws"
mkdir -p "$MMDAPP/.local/cache/comms/slack" || exit 1
. "$rigInclude" || exit 1
## The fresh resolution is the network's, so it is a stub: it answers an address by its own channel, and counts its calls.
AgentsToolsCommsResolveTargetAddressFresh(){ printf '%s\n' "$1" >> "$rigTmp/fresh.calls" ; printf 'CHANNEL=%s\nTHREAD_TS=%s\n' "${1%%:*}" "${1#*:}" ; }
AgentsToolsCommsClientSide(){ return 1 ; }

rigNow="$( date +%s )"
rigFile="$MMDAPP/.local/cache/comms/slack/.resolve-rig-member.txt"
printf 'CRIGOLD01:1793000000.000100\t%s\tCHANNEL=CRIGOLD01\037THREAD_TS=1793000000.000100\n' "$(( rigNow - 172800 ))" > "$rigFile"
printf 'CRIGOLD02:1793000000.000200\t%s\tCHANNEL=CRIGOLD02\037THREAD_TS=1793000000.000200\n' "$(( rigNow - 90000 ))" >> "$rigFile"
printf 'CRIGDAY01:1793000000.000300\t%s\tCHANNEL=CRIGDAY01\037THREAD_TS=1793000000.000300\n' "$(( rigNow - 60 ))" >> "$rigFile"
rigOldRows(){ awk -F'\t' -v nowEpoch="$( date +%s )" 'nowEpoch - $2 >= 86400 { oldCount++ ; } END { print oldCount + 0 ; }' "$rigFile" ; }

echo "-- 1. a row kept within the day is served, and no fresh resolution runs --"
rigOut="$( AgentsToolsCommsResolveTargetAddress CRIGDAY01:1793000000.000300 rig-member | LC_ALL=C tr '\n' ' ' )"
rigAssert "the kept answer" "$rigOut" "CHANNEL=CRIGDAY01 THREAD_TS=1793000000.000300 "
rigAssert "and nothing resolved afresh" "$( [ -f "$rigTmp/fresh.calls" ] && LC_ALL=C grep -c . "$rigTmp/fresh.calls" || echo 0 )" 0

echo "-- 2. a row older than a day is not served: the address is resolved again --"
rigOut="$( AgentsToolsCommsResolveTargetAddress CRIGOLD01:1793000000.000100 rig-member | LC_ALL=C tr '\n' ' ' )"
rigAssert "the fresh answer" "$rigOut" "CHANNEL=CRIGOLD01 THREAD_TS=1793000000.000100 "
rigAssert "resolved afresh once" "$( grep -c -x -F CRIGOLD01:1793000000.000100 "$rigTmp/fresh.calls" )" 1

echo "-- 3. the write a miss makes keeps no row older than a day --"
rigAssert "no row older than a day is left" "$( rigOldRows )" 0
rigAssert "the other old address is gone with it" "$( grep -c '^CRIGOLD02:' "$rigFile" )" 0

echo "-- 4. control: the row of the day stays, and the new answer is kept once --"
rigAssert "the row of the day" "$( grep -c '^CRIGDAY01:' "$rigFile" )" 1
rigAssert "the new answer, once" "$( grep -c '^CRIGOLD01:' "$rigFile" )" 1
rigAssert "and the file holds those two rows alone" "$( LC_ALL=C grep -c . "$rigFile" )" 2

printf '\n%d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ] || { echo "⛔ COMMS RESOLVE KEPT CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" ; exit 1 ; }
echo "COMMS_RESOLVE_KEPT: OK ($rigPasses assertions, offline)"
