#!/usr/bin/env bash
## Behavioural check on the Wait's thread read under a cache-only read (AgentsToolsMemberWaitSlackReadRendered, sh-lib/wait/AgentsTools.MemberWaitSlack.decl.include):
## a thread the cache did not serve is unread, and the Wait never calls the service itself.
## Holds:
##   1. cache-only: a thread the cache did not serve is left as it was (rc 0, unchanged) for the comms thread to bring, with no read of the service.
##   2. control: with no cache-only read, the same thread is read from the service, and its failure passes the error on without the Slack client's per-call lines.
## Offline: the cache read and the service read are stand-ins; the service read logs each call.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
rigWaitSlack="$( grep -l '^AgentsToolsMemberWaitSlackReadRendered()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigWaitSlack" ] || rigRefuse "no include of the package defines AgentsToolsMemberWaitSlackReadRendered"
MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" > /dev/null || exit 9' rig "$rigWaitSlack" || rigRefuse "the Wait's Slack reader did not load: $rigWaitSlack"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitThreadCacheOnlyCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRead(){ ## cache-only (true or empty) -- the read's rc, then the number of service reads
	: > "$rigTmp/service.calls"
	env ${1:+MDAT_COMMS_CACHE_ONLY=true} RIG_CALLS="$rigTmp/service.calls" MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
		. "$1" > /dev/null || exit 9
		AgentsToolsMemberWaitSlackThreadCached(){ return 1 ; }
		AgentsToolsMemberCommsSlack(){ printf "read\n" >> "$RIG_CALLS" ; printf "X-Request-Detail: rig\nACTING_IDENTITY=user\nRESPONSE_BODY_STATE=on-stdout\nERROR: rig read failed\n" >&2 ; return 1 ; }
		readRc=0
		AgentsToolsMemberWaitSlackReadRendered rig-member CRIGTHR01:1700000000.000100 thread "" "$2/render" || readRc=$?
		printf "%s" "$readRc"
	' rig-read "$rigWaitSlack" "$rigTmp" 2> "$rigTmp/read.err"
	printf ':%s' "$( awk 'END { print NR ; }' "$rigTmp/service.calls" )"
}

echo "-- 1. cache-only: a thread the cache did not serve is left as it was, and the service is not read --"
rigAssert "the read leaves the thread as it was, and makes no read of the service" "$( rigRead true )" "0:0"
echo "-- 2. control: with no cache-only read, the service is read --"
rigAssert "the same thread is read from the service" "$( rigRead "" | LC_ALL=C cut -d: -f2 )" "1"
rigAssert "and its failure passes the error on, and none of the Slack client's per-call lines" "$( awk '/^ERROR: rig read failed/ { errorCount++ ; } /^(X-Request-Detail|ACTING_IDENTITY|RESPONSE_BODY_STATE)/ { protocolCount++ ; } END { print ( errorCount + 0 ) ":" ( protocolCount + 0 ) ; }' "$rigTmp/read.err" )" "1:0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT THREAD CACHE ONLY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_THREAD_CACHE_ONLY: OK (%d assertions, offline)\n' "$rigPassCount"
