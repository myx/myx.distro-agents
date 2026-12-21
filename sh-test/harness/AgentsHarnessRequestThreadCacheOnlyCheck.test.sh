#!/usr/bin/env bash
## Behavioural check on the request-thread read (AgentsHarnessRequestThreadTakes, sh-lib/harness/AgentsHarnessReports.decl.include): where a
## comms thread is live, the thread's author is read from the cache alone, so the harness never fetches from Slack (epic S1, item 14).
## Holds:
##   1. a comms thread is live: the cache read is cache-only.
##   2. control: no comms thread: the cache read is not cache-only, as before.
##   3. an empty identity cache: a thread the owner of the settings started is still the human-owner's; another account's is not.
## Offline: the liveness and the cache read are stand-ins; the cache read records the mode it was asked in.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigReports="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.decl.include"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigReports" ] || rigRefuse "the harness reports are not at the origin: $rigReports"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessRequestThreadCacheOnlyCheck )" || exit 1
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
rigTakes(){ ## live (yes or no) -- the cache-only mode each cache read was asked in, space-separated
	: > "$rigTmp/modes"
	env RIG_LIVE="$1" RIG_MODES="$rigTmp/modes" MMDAPP="$rigTmp" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
		. "$1" > /dev/null 2>&1 || exit 9
		AgentsToolsSessionCommsLive(){ [ "$RIG_LIVE" = yes ] ; }
		AgentsToolsCommsCache(){ : ; }
		AgentsToolsCommsCacheSlackThread(){ printf "%s " "${MDAT_COMMS_CACHE_ONLY:-unset}" >> "$RIG_MODES" ; return 1 ; }
		AgentsHarnessRequestThreadTakes CRIGREQ01:1700000000.000100 > /dev/null 2>&1 || :
	' rig-takes "$rigReports" 2> /dev/null
	cat "$rigTmp/modes"
}

echo "-- 1. a comms thread is live: the read is cache-only --"
rigAssert "each read of the request thread is cache-only" "$( rigTakes yes )" "true true "
echo "-- 2. control: no comms thread: the read is not cache-only --"
rigAssert "each read of the request thread fetches as before" "$( rigTakes no )" "false false "
rigAuthor(){ ## thread author -- the status and the author the read answers, the identity cache empty
	mkdir -p "$rigTmp/.local/.agents" || exit 1
	printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' > "$rigTmp/.local/.agents/magic-team.agent.env"
	env -i HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigTmp" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_AUTHOR="$1" bash -c '
		. "$1" > /dev/null 2>&1 || exit 9
		AgentsToolsSessionCommsLive(){ return 1 ; }
		AgentsToolsCommsCache(){ : ; }
		AgentsToolsCommsCacheSlackThread(){ printf "1700000000.000100 | %s | please look\n" "$RIG_AUTHOR" > "$3" ; }
		rigBy="" rigRc=0
		AgentsHarnessRequestThreadTakes CRIGREQ01:1700000000.000100 rigBy > /dev/null 2>&1 || rigRc=$?
		printf "%s %s" "$rigRc" "$rigBy"
	' rig-author "$rigReports" 2> /dev/null
}
echo "-- 3. an empty identity cache: the owner comes from the settings --"
rigAssert "the owner's thread is the human-owner's" "$( rigAuthor URIGOWNER )" "0 human-owner"
rigAssert "control: another account's thread is not" "$( rigAuthor URIGOTHER )" "1 "

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS REQUEST THREAD CACHE ONLY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_REQUEST_THREAD_CACHE_ONLY: OK (%d assertions, offline)\n' "$rigPassCount"
