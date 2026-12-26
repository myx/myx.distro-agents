#!/usr/bin/env bash
## Behavioural check on the DM probe's cost (sh-lib/wait/AgentsTools.MemberWaitDms.decl.include, AgentsToolsMemberWaitDms): under a cache-only
## read, a direct conversation whose cached newest is at or before the probe's pointer is not read at all, because the cache's newest
## is all such a read would return. The roster names no latest of its own (`latest=-`), so without this every DM of the roster was read
## by a process of its own on every round.
## Holds:
##   1. cache-only: of three DMs, two cached at or before the pointer and one after it, only the one after it is read.
##   2. a DM the cache holds nothing of is read, as before.
##   3. control: with no cache-only read, every DM is read, as before.
## Offline: the roster and the reads are stand-ins that log each call; the cache states are files of this rig.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigDms="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitDms.decl.include"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigDms" ] || rigRefuse "the DM probe is not at the origin: $rigDms"
rigTmp="$( mkdir -p "$MMDAPP/.local/temp" && mktemp -d "$MMDAPP/.local/temp/AgentsWaitDmsCacheSkipCheck-XXXXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSlack="$rigWs/.local/cache/comms/slack"
mkdir -p "$rigSlack" "$rigTmp/probe"
printf '1795900000 URIGUSER1\n' > "$rigSlack/.user-id-rig-member.txt"
rigState(){ ## conversation, newest -- the cache state of that DM under the member's own account
	mkdir -p "$rigSlack/slack-URIGUSER1-$1"
	printf '1795900000 1700000000.000000 %s\nhead\nrecipe\n' "$2" > "$rigSlack/slack-URIGUSER1-$1/.state.txt"
}
rigState DRIG00001 1700000100.000001
rigState DRIG00002 1700000200.000000
rigState DRIG00003 1700000300.000000

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
## One probe call with the given roster on stdin, the cache-only switch given; prints the conversations rendered, in order.
rigProbe(){ ## cache-only (true or empty), conversation ids of the roster...
	local rigCacheOnly="$1"
	shift
	: > "$rigTmp/reads"
	rm -f "$rigTmp/probe/out"*
	( cd "$rigWs" && env -i HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_READS="$rigTmp/reads" RIG_ROSTER="$*" \
		${rigCacheOnly:+MDAT_COMMS_CACHE_ONLY=true} bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitDms.decl.include" || exit 3
		AgentsToolsCommsSlackConversationsRoster(){ local rosterConv ; for rosterConv in $RIG_ROSTER ; do printf "CONV|identity=user|auth=URIGUSER1|id=%s|kind=im|counterparty=URIGPERSON|handle=p|counterparty-deleted=false|latest=-\n" "$rosterConv" ; done ; }
		AgentsToolsMemberCommsSlack(){ printf "read %s\n" "$3" >> "$RIG_READS" ; }
		## the gates of those includes, so the probe loads nothing over the stand-ins here
		AgentsToolsCoordinatorCommsSlack(){ return 0 ; }
		AgentsToolsMemberWaitSlack(){ return 0 ; }
		AgentsToolsMemberWaitSlackReadRendered(){ printf "render %s\n" "$2" >> "$RIG_READS" ; : > "$5" ; return 0 ; }
		AgentsToolsMemberWaitSlackTaggedPart(){ return 0 ; }
		AgentsToolsMemberWaitDmsEnterChat(){ return 0 ; }
		AgentsToolsMemberWaitDms rig-member rig-member 1700000200.000000 "'"$rigTmp"'/probe/out" "" false "'"$rigTmp"'/probe/base"
	' ) > /dev/null 2> "$rigTmp/err" < /dev/null
	awk '$1 == "render" { printf "%s ", $2 ; }' "$rigTmp/reads"
}

echo "-- 1. cache-only: a DM that did not move past the pointer is not read --"
rigAssert "only the DM cached after the pointer is read" "$( rigProbe true DRIG00001 DRIG00002 DRIG00003 )" "DRIG00003 "
echo "-- 2. a DM the cache holds nothing of is read --"
rigAssert "the DM with no cache state is read beside the one that moved" "$( rigProbe true DRIG00001 DRIG00004 DRIG00003 )" "DRIG00004 DRIG00003 "
echo "-- 3. control: without a cache-only read every DM is read --"
rigAssert "every DM is read" "$( rigProbe "" DRIG00001 DRIG00002 DRIG00003 )" "DRIG00001 DRIG00002 DRIG00003 "

printf '\n%d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
