#!/usr/bin/env bash
## Behavioural check: a run's end leaves no open item naming it as its holder.
## Ten items name one run in `condition:`, `status:` and `execution-receipt:`; its end is
## recorded by the tooling's own closer; every one of those clauses is read back, before and after.
## Red before the clearing step: every item still names the ended run in all three fields, so an approved
## item gated only by that name stays held behind a run that is gone.
## Controls, both directions: an item naming no run keeps its own `condition` across the close; an item
## naming another run keeps that name across it; the run's record reads its end. A fix that ignores every
## name, clears every field, or clears a live run's name fails here.
## Offline: the workspace, its board and its spawn store are this rig's own temp tree; curl is a stub.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPkg="${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}/myx/myx.distro-agents"
rigTest="$rigPkg/sh-test"
rigClose="$rigPkg/sh-lib/spawn/AgentsTools.SpawnProxyClose.include"
rigFixture="$rigTest/check-fixtures/rig-owner-writes.include.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigClose" ] || rigRefuse "the package is not at the origin this workspace resolves: $rigClose"
[ -f "$rigFixture" ] || rigRefuse "the store driver is missing from the package: $rigFixture"
mkdir -p "$MMDAPP/.local/temp" || exit 1
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/AgentsRunEndClearsNamersCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home" rigSkills="$rigTmp/skills"
mkdir -p "$rigWs/.local/agents/spawned" "$rigData/board/pending" "$rigHome" "$rigTmp/bin" "$rigWs/.local/.agents" || exit 1
for rigMember in rig-member magic-coordinator ; do
	mkdir -p "$rigSkills/$rigMember" || exit 1
	printf 'rig\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
	printf 'rig\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
done
cp "$rigTest/check-fixtures/work-duty.curl.stub.sh" "$rigTmp/bin/curl" || exit 1
chmod +x "$rigTmp/bin/curl" || exit 1
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
. "$rigFixture" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerSkills="$rigSkills" rigOwnerPath="$rigTmp/bin:/usr/bin:/bin"
rigOwnerBoardReady || rigRefuse "the board of the rig could not be made"

rigRun=54f917d7-613d-4962-aece-7d36d0b1bbb9
rigShort=54f917d7
rigOtherRun=1a2b3c4d-5e6f-4a70-8192-a3b4c5d6e7f8

## A keyword in a field that decides the reading, and the one place a naming item is told from any other.
rigFieldNames(){ ## item path, frontmatter key, run -- `names`, `other` or `none`
	LC_ALL=C awk -v key="$2: " -v run="$3" -v head="${3:0:8}" -v other="$4" '
		FNR == 1 { fence = 0 ; found = "none" }
		$0 == "---" { fence++ ; next }
		fence == 1 && index( $0, key ) == 1 {
			if ( index( $0, run ) || index( $0, head ) ) { found = "names" }
			else if ( other != "" && index( $0, other ) ) { found = "other" }
		}
		END { print found }
	' "$1" 2> /dev/null
}
rigCountOf(){ ## frontmatter key -- how many pending items name the run there
	local rigCount=0 rigFile
	for rigFile in "$rigData"/board/pending/task-rig-*.md ; do
		[ -f "$rigFile" ] || continue
		[ "$( rigFieldNames "$rigFile" "$1" "$rigRun" "$rigOtherRun" )" = names ] || continue
		rigCount=$(( rigCount + 1 ))
	done
	printf '%s' "$rigCount"
}
rigNamerItem(){ ## number -- one approved pending item naming the run in all three fields, the odd ones by its full id and the even ones by its first eight characters, which is the form the board writes
	local rigNamed="$rigRun"
	[ $(( $1 % 2 )) -eq 0 ] && rigNamed="$rigShort"
	{
		printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
		printf 'approved-by: magic-coordinator (rig, 2026-11-29T15:00:00Z)\n'
		printf 'condition: unmet: conflicts with task-rig, whose live run %s writes the tooling tree now\n' "$rigNamed"
		printf 'status: 2026-11-29 17:00 +0200. Run %s holds the tree this item writes.\n' "$rigNamed"
		printf 'execution-receipt: spawn:%s:2026-11-29T15:00:00Z\n' "$rigNamed"
		printf -- '---\n\nrig item %s\n' "$1"
	} | rigOwnerBoardPut pending "task-rig-namer-$1.md"
}
## The control that must not move: it names no run, and its own condition stays.
{
	printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
	printf 'approved-by: magic-coordinator (rig, 2026-11-29T15:00:00Z)\n'
	printf 'condition: unmet: the rig answer has not arrived\n'
	printf -- '---\n\nrig control item\n'
} | rigOwnerBoardPut pending task-rig-plain.md || rigRefuse "the plain control item could not be written"
## The control for the wrong run: a live run's name is another run's business, and stays.
{
	printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
	printf 'approved-by: magic-coordinator (rig, 2026-11-29T15:00:00Z)\n'
	printf 'condition: unmet: conflicts with task-rig, whose live run %s writes the tooling tree now\n' "$rigOtherRun"
	printf -- '---\n\nrig other-run item\n'
} | rigOwnerBoardPut pending task-rig-other.md || rigRefuse "the other-run control item could not be written"
for rigIdx in 1 2 3 4 5 6 7 8 9 10 ; do rigNamerItem "$rigIdx" || rigRefuse "namer item $rigIdx could not be written" ; done

rigAssert "ten items name the run in condition" "$( rigCountOf condition )" 10
rigAssert "ten items name the run in status" "$( rigCountOf status )" 10
rigAssert "ten items name the run in execution-receipt" "$( rigCountOf execution-receipt )" 10
rigAssert "the plain control names no run in condition" "$( rigFieldNames "$rigData/board/pending/task-rig-plain.md" condition "$rigRun" "$rigOtherRun" )" none
rigAssert "the other-run control names another run, not this one" "$( rigFieldNames "$rigData/board/pending/task-rig-other.md" condition "$rigRun" "$rigOtherRun" )" other

## The run starts, and its end is recorded by the tooling's own closer, as every close path calls it.
{
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-member\nstatus: spawn-started\ntracking: task-rig\n---\n' "$rigRun" "$rigRun"
} | rigOwnerSpawnPut "$rigRun" || rigRefuse "the run's record could not be written"
rigRecord="$( ls -d "$rigWs"/.local/agents/spawned/*/"$rigRun".spawn.md 2> /dev/null | head -1 )"
[ -n "$rigRecord" ] || rigRefuse "the spawn record was not written where the store keeps it"

env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
	MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDAT_SCHEDULE_THREAD=off \
	bash -c '. "$1" || exit 90
		type AgentsToolsSpawnProxyCloseSandbox > /dev/null 2>&1 || { echo NO-CLOSER >&2 ; exit 91 ; }
		AgentsToolsSpawnProxyCloseSandbox "$2" succeeded 0 > /dev/null' rig "$rigClose" "$rigRecord" 2>&1 || rigRefuse "the closer ended the run with a failure, so the reading below is of no close"

rigAssert "the run's record now reads its end" \
	"$( LC_ALL=C awk '$0 == "---" { fence++ ; next } fence == 1 && index( $0, "status: " ) == 1 { print $2 ; exit }' "$rigRecord" )" "spawn-succeeded"
rigAssert "no item still names the ended run in condition" "$( rigCountOf condition )" 0
rigAssert "no item still names the ended run in status" "$( rigCountOf status )" 0
rigAssert "no item still names the ended run in execution-receipt" "$( rigCountOf execution-receipt )" 0
rigAssert "the plain control keeps its own condition" "$( rigFieldNames "$rigData/board/pending/task-rig-plain.md" condition "$rigRun" "$rigOtherRun" )" none
rigAssert "the plain control still holds its own clause" \
	"$( LC_ALL=C awk '$0 == "---" { fence++ ; next } fence == 1 && index( $0, "condition: " ) == 1 { print $2 ; exit }' "$rigData/board/pending/task-rig-plain.md" )" "unmet:"
rigAssert "the other-run control still names its own run" "$( rigFieldNames "$rigData/board/pending/task-rig-other.md" condition "$rigRun" "$rigOtherRun" )" other

## The instrument's own control, independent of the close: an item outside the ten names the run, and the
## board writer's own removal is what takes the name away. The reading must fall to `none` there, or the
## zero above is an instrument that cannot say anything but zero.
{
	printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
	printf 'condition: unmet: conflicts with task-rig, whose live run %s writes the tooling tree now\n' "$rigRun"
	printf -- '---\n\nrig instrument item\n'
} | rigOwnerBoardPut pending task-rigx-instrument.md || rigRefuse "the instrument control item could not be written"
rigAssert "the reading names the run on the instrument control" "$( rigFieldNames "$rigData/board/pending/task-rigx-instrument.md" condition "$rigRun" "$rigOtherRun" )" names
rigOwnerBoardMove pending pending task-rigx-instrument.md remove:condition > /dev/null \
	|| rigRefuse "the board writer could not clear the instrument control"
rigAssert "the reading reaches none once the board writer clears the name" "$( rigFieldNames "$rigData/board/pending/task-rigx-instrument.md" condition "$rigRun" "$rigOtherRun" )" none

printf 'rig: %s passed, %s failed\n' "$rigPass" "$rigFail"
[ "$rigFail" -eq 0 ] || exit 1
