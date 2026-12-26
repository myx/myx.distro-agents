#!/usr/bin/env bash
## RED SCENE for item 2 of the session-delivery epic: a duty's floor carries `dms:<member>` and `tagged:<member>`
## together (skillset/magic-team/magic-team/magic-team.work-duty.routine.md:9, and the coordinator's own line 9), and
## both probes read every direct conversation. The DM part of AgentsToolsMemberWaitMentionsProbeTagged
## (sh-lib/wait/AgentsTools.MemberWaitMentions.decl.include, the part beginning `Every DM: nobody mentions anyone in a
## direct conversation`) opens each roster conversation on the argument that nobody mentions anyone in a DM.
## AgentsToolsMemberWaitCoreCoveredSet (sh-lib/wait/AgentsTools.MemberWaitCoreCoveredSet.decl.include) answers for a `slack:`, a `slack:*:*:conversation`
## and an `ask:` source, and for a `dms:<member>` source it answers nothing, so nothing defers and the round reads
## every DM twice.
## Held, one probe round per case over a stand-in roster and a counting read, offline:
##   1. CONTROL: with `tagged:` alone the tagged probe reads the DM once.
##   2. CONTROL: with `dms:` alone the dms probe reads the DM once.
##   3. With both sources the tagged probe makes no DM read: the second read does not happen.
##   4. With both sources the round reads the DM once, the count the item's own done-when names.
##   5. CONTROL: with both sources the tagged probe still runs, and still reads the team channel.
##   6. CONTROL: with both sources the dms probe still returns the DM, so the deferral loses nothing.
## Red today: 3 and 4 of 6. Offline: the roster and the read are stand-ins of this rig, and no Slack call is made.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPkg/sh-lib/wait/AgentsTools.MemberWaitMentions.decl.include" ] || rigRefuse "the mentions probe is not at the origin"
[ -f "$rigPkg/sh-lib/wait/AgentsTools.MemberWaitDms.decl.include" ] || rigRefuse "the dms probe is not at the origin"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitDmSingleReadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents" "$rigTmp/home" "$rigTmp/render" || exit 1

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

## One probe round of a wait that carries the given sources: both probes run in one process, as one Wait round runs
## them, over the stand-in roster of one direct conversation. The read each probe makes is noted as `<probe> <target>`.
rigRound(){ ## the sources, in the wait's own words
	: > "$rigTmp/reads"
	rm -f "$rigTmp/render"/*
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		RIG_READS="$rigTmp/reads" RIG_RENDER="$rigTmp/render" RIG_SOURCES="$1" bash -c '
		## the shared helpers first, as a wait has them: loading them later would empty the sources set below
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitCore.decl.include" || exit 3
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitMentions.decl.include" || exit 3
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitDms.decl.include" || exit 3
		AgentsToolsCommsSlackConversationsRoster(){ printf "CONV|identity=user|auth=URIGUSER1|id=DRIGA0001|kind=im|counterparty=URIGPERSON|handle=p|counterparty-deleted=false|latest=-\n" ; }
		AgentsToolsMemberCommsSlack(){ printf "run %s\n" "$3" >> "$RIG_READS" ; }
		## the gates of those includes, so a probe loads nothing over the stand-ins here
		AgentsToolsCoordinatorCommsSlack(){ return 0 ; }
		AgentsToolsMemberWaitSlack(){ return 0 ; }
		AgentsToolsMemberWaitSlackReadRendered(){ printf "%s %s\n" "$rigTag" "$2" >> "$RIG_READS" ; : > "$5" ; return 0 ; }
		AgentsToolsMemberWaitSlackTaggedPart(){ return 0 ; }
		AgentsToolsMemberWaitDmsEnterChat(){ return 0 ; }
		AgentsToolsMemberWaitMentionsAddressedAsks(){ return 0 ; }
		## The team channel is resolved once per process; the stand-in skips the resolve a rig cannot make.
		agentsWaitTeamChannelFor=rig-member agentsWaitTeamChannel=CTEAMRIG
		agentsWaitCovered="?" ; agentsWaitCoverSources="$RIG_SOURCES"
		rigTag=tagged
		AgentsToolsMemberWaitMentionsProbeTagged rig-member rig-member "" "$RIG_RENDER/tagged" 2> "$RIG_RENDER/tagged.err" || :
		agentsWaitCovered="?" ; agentsWaitCoverSources="$RIG_SOURCES"
		rigTag=dms
		AgentsToolsMemberWaitDms rig-member rig-member "" "$RIG_RENDER/dms" 2> "$RIG_RENDER/dms.err" || :
	' < /dev/null > /dev/null 2> "$rigTmp/round.err"
}
rigReads(){ ## probe, target -- the number of that read in the last round
	awk -v wantText="$1 $2" '$0 == wantText { readCount++ ; } END { print readCount + 0 ; }' "$rigTmp/reads"
}
rigDmReads(){ ## -- the DM reads of the last round, both probes together
	awk '$0 == "tagged DRIGA0001" || $0 == "dms DRIGA0001" { readCount++ ; } END { print readCount + 0 ; }' "$rigTmp/reads"
}

echo "-- 1. control: with tagged: alone the tagged probe reads the DM --"
rigRound "tagged:rig-member"
rigAssert "the tagged probe reads the direct conversation once" "$( rigReads tagged DRIGA0001 )" "1"

echo "-- 2. control: with dms: alone the dms probe reads the DM --"
rigRound "dms:rig-member"
rigAssert "the dms probe reads the direct conversation once" "$( rigReads dms DRIGA0001 )" "1"

echo "-- 3. both sources: the tagged probe makes no second DM read --"
rigRound "dms:rig-member tagged:rig-member"
rigAssert "the tagged probe reads no direct conversation" "$( rigReads tagged DRIGA0001 )" "0"

echo "-- 4. both sources: the round reads the DM once --"
rigAssert "the round reads the direct conversation once" "$( rigDmReads )" "1"

echo "-- 5. control: with both sources the tagged probe still runs, and reads the team channel --"
rigAssert "the tagged probe still reads the team channel" "$( rigReads tagged magic-team )" "1"

echo "-- 6. control: with both sources the dms probe still returns the DM --"
rigAssert "the dms probe still reads the direct conversation" "$( rigReads dms DRIGA0001 )" "1"

if [ "$rigFails" -ne 0 ] ; then
	printf 'WAIT DM SINGLE READ: FAILED, %d of %d assertions red\n' "$rigFails" "$(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'WAIT DM SINGLE READ: OK (%d assertions, offline)\n' "$rigPasses"
