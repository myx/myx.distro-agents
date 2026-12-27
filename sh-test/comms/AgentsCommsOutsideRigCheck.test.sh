#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on where a read of a comms channel starts the reader that pulls what is read lately (AgentsToolsCommsCacheInterest). Slack is read
## in every workspace mode, and a read starts the reader on demand in each. Only a team rig sweeps the recent sources: a workspace outside one
## pulls only the watched channels. Held:
##   1. in a team rig a read starts the reader once and keeps the mark
##   2. in a workspace in `just-agents` mode a read starts the reader once, and keeps the mark
##   3. in a workspace in `rig-client` mode a read starts the reader once, and keeps the mark: it pulls only what the sessions of the workspace read, and sweeps no recent source
##   4. the puller's own pass is no reader: in no mode does it start one
##   5. the hand-over of a source's messages into a member's inbox is made by a team rig alone: the sweep, its one caller, runs it there and nowhere else
##   6. a channel is active for five minutes in a rig client and for an hour anywhere else: a read rewrites a mark that old, and the pull takes a
##      channel whose mark is that old
##   7. the pull sweeps the recent sources in a team rig alone: in a rig client only the channels that are actively read are pulled
## Offline: one mktemp tree, no network. The reader itself is a stand-in that counts its starts.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsCache.decl.include"
[ -f "$rigInclude" ] || { echo "⛔ ERROR: the comms cache is not at the origin this workspace resolves: $rigInclude" >&2 ; exit 1 ; }

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCommsOutsideRigCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

## One read of a channel in a workspace of its own, in the mode given and with the puller's flag as given: how many times it started the reader, and whether it kept the channel's mark.
rigRead(){ ## mode, puller flag (true or empty)
	local readWs="$rigTmp/ws-$1-${2:-reader}"
	mkdir -p "$readWs/.local/cache/comms/slack/slack-CRIGOUT-1793000000.000001" || exit 1
	: > "$readWs/starts"
	( MMDAPP="$readWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_COMMS_CACHE_PULLER="$2" MDAT_WORKSPACE_MODE="$1" bash -c '
		AgentsToolsSessionComms(){ :; }
		AgentsToolsSessionCommsStart(){ echo started >> "$MMDAPP/starts"; }
		. "$1" ; AgentsToolsCommsCacheInterest "$2" "$3" 15' \
		_ "$rigInclude" "$readWs/.local/cache/comms/slack/slack-CRIGOUT-1793000000.000001" 1793003600 ) > /dev/null 2>&1 || :
	printf '%s:%s' "$( grep -c -x started "$readWs/starts" || : )" "$( [ -f "$readWs/.local/cache/comms/.interest/slack-CRIGOUT-1793000000.000001" ] && echo marked || echo unmarked )"
}

echo "-- 1. a team rig --"
rigAssert "a read starts the reader once and keeps the mark" "$( rigRead team-rig "" )" "1:marked"
echo "-- 2. a just-agents workspace --"
rigAssert "a read starts the reader once and keeps the mark" "$( rigRead just-agents "" )" "1:marked"
echo "-- 3. a rig-client workspace --"
rigAssert "a read starts the reader once and keeps the mark" "$( rigRead rig-client "" )" "1:marked"
echo "-- 4. the puller's own pass --"
rigAssert "it starts no reader and keeps no mark, in a team rig and in a workspace that is none" "$( rigRead team-rig true ) $( rigRead just-agents true )" "0:unmarked 0:unmarked"

## One sweep in a workspace of its own in the mode given, its ingest and its commit stood in for, and a list that names one reader: how many hand-overs it made.
rigHandOver(){ ## mode
	local handWs="$rigTmp/hand-$1"
	mkdir -p "$handWs/.local/cache/comms/.transfer" "$handWs/.local/cache/comms/slack" || exit 1
	printf 'rig-member\t%s\n' "$handWs/.local/cache/comms/slack/slack-CRIGHAND-1793000000.000001" > "$handWs/.local/cache/comms/.transfer/sources.txt"
	: > "$handWs/hands"
	( MMDAPP="$handWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE="$1" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsIngestPass.decl.include" || exit 90
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsTransfer.decl.include" || exit 90
		AgentsToolsCommsIngestPass(){ return 0 ; }
		AgentsToolsCommsTransfer(){ return 0 ; }
		AgentsToolsCommsTransferSlack(){ echo "$1" >> "$MMDAPP/hands" ; return 0 ; }
		AgentsToolsCollect(){ :; }
		AgentsToolsCollectCommit(){ return 0 ; }
		AgentsToolsCommsIngestPassSweepPass 1' ) > /dev/null 2>&1 || :
	grep -c -x rig-member "$handWs/hands" || :
}
echo "-- 5. the hand-over into a member's inbox --"
rigAssert "a team rig hands the reader's messages over once (the control: the sweep runs it)" "$( rigHandOver team-rig )" "1"
rigAssert "a just-agents workspace and a rig-client workspace hand nothing over" "$( rigHandOver just-agents ) $( rigHandOver rig-client )" "0 0"

## One read at the moment 1793003600 of a channel whose mark is the age given, in a workspace of its own in the mode given: the epoch the mark holds afterwards.
rigMarkAfterRead(){ ## mode, age of the mark in seconds
	local markWs="$rigTmp/mark-$1-$2" markFile
	markFile="$markWs/.local/cache/comms/.interest/slack-CRIGMARK-1793000000.000001"
	mkdir -p "${markFile%/*}" "$markWs/.local/cache/comms/slack/slack-CRIGMARK-1793000000.000001" || exit 1
	printf '%s 15\n' "$(( 1793003600 - $2 ))" > "$markFile"
	( MMDAPP="$markWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE="$1" bash -c '
		AgentsToolsSessionComms(){ :; }
		AgentsToolsSessionCommsStart(){ :; }
		. "$1" ; AgentsToolsCommsCacheInterest "$2" 1793003600 15' _ "$rigInclude" "$markWs/.local/cache/comms/slack/slack-CRIGMARK-1793000000.000001" ) > /dev/null 2>&1 || :
	awk '{ print $1 ; }' "$markFile"
}
## One pull at the moment 1793003600 with a channel whose mark is the age given and whose reader waits on it (`.want`), its sweep and its read stood in for: the sweeps and the reads it made.
rigPullWatched(){ ## mode, age of the mark in seconds
	local pullWs="$rigTmp/pull-$1-$2" pullDir
	pullDir="$pullWs/.local/cache/comms/slack/slack-CRIGPULL-1793000000.000001"
	mkdir -p "$pullWs/.local/cache/comms/.interest" "$pullDir" || exit 1
	printf '%s 15\n' "$(( 1793003600 - $2 ))" > "$pullWs/.local/cache/comms/.interest/slack-CRIGPULL-1793000000.000001"
	printf 'slack-thread CRIG:1793000000.000001 rig-member false\n' > "$pullDir/.want"
	: > "$pullWs/calls"
	( MMDAPP="$pullWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE="$1" bash -c '
		. "$1" ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsIngestPass.decl.include"
		AgentsToolsCommsIngestPassSweepPass(){ echo sweep >> "$MMDAPP/calls" ; }
		AgentsToolsCommsCacheSlackThread(){ echo read >> "$MMDAPP/calls" ; }
		AgentsToolsCommsCachePullWatched 1793003600' _ "$rigInclude" ) > /dev/null 2>&1 || :
	printf '%s,%s' "$( grep -c -x sweep "$pullWs/calls" || : )" "$( grep -c -x read "$pullWs/calls" || : )"
}
echo "-- 6. how long a channel is active --"
rigAssert "a read rewrites a mark of 400 seconds in a rig client, and leaves it in a just-agents workspace and in a team rig" "$( rigMarkAfterRead rig-client 400 ) $( rigMarkAfterRead just-agents 400 ) $( rigMarkAfterRead team-rig 400 )" "1793003600 1793003200 1793003200"
rigAssert "and neither rewrites a mark of 100 seconds" "$( rigMarkAfterRead rig-client 100 ) $( rigMarkAfterRead team-rig 100 )" "1793003500 1793003500"
rigAssert "the pull takes a channel read 400 seconds ago in a team rig, and not in a rig client; one read 100 seconds ago it takes in both" "$( rigPullWatched team-rig 400 ) $( rigPullWatched rig-client 400 ) $( rigPullWatched team-rig 100 ) $( rigPullWatched rig-client 100 )" "1,1 0,0 1,1 0,1"
echo "-- 7. what the pull sweeps --"
rigAssert "the recent sources are swept in a team rig (the first number is the sweeps: 1) and not in a rig client or a just-agents workspace (0)" "$( rigPullWatched team-rig 100 | cut -d, -f1 ) $( rigPullWatched rig-client 100 | cut -d, -f1 ) $( rigPullWatched just-agents 100 | cut -d, -f1 )" "1 0 0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ COMMS OUTSIDE RIG CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'COMMS_OUTSIDE_RIG: OK (%d assertions, offline)\n' "$rigPassCount"
