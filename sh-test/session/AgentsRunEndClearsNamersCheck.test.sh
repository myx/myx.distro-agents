#!/usr/bin/env bash
## Behavioural check: a run's end leaves no open item naming it as its holder.
## Ten items name one run in `condition:`, `status:` and `execution-receipt:`; its end is
## recorded by the tooling's own closer; every one of those clauses is read back, before and after.
## Red before the clearing step: every item still names the ended run in all three fields, so an approved
## item gated only by that name stays held behind a run that is gone.
## Controls, both directions: an item naming no run keeps its own `condition` across the close; an item
## naming another run keeps that name across it; the run's record reads its end. A fix that ignores every
## name, clears every field, or clears a live run's name fails here.
## Three further readings: a `met:` condition keeps what it says about the run, an item written after the
## record settled still stops naming it, and a record whose start never launched gets the same treatment.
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
mkdir -p "$rigWs/.local/agents/spawned" "$rigHome" "$rigTmp/bin" "$rigWs/.local/.agents" || exit 1
. "$rigFixture" || exit 1
rigBoardStates "$rigData" pending || exit 1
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
rigCountOf(){ ## frontmatter key -- how many of the ten namer items name the run there
	local rigCount=0 rigFile
	for rigFile in "$rigData"/board/pending/task-rig-namer-*.md ; do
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
## The control for a run the item reports about rather than waits on: the run has ended, and the sentence
## naming it is the item's own history. Nothing reads it as a hold, so nothing takes it away.
{
	printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
	printf 'condition: met: 2026-11-29 21:30 +0200. Created from the measurement read in session %s. Unapproved, in backlog.\n' "$rigRun"
	printf -- '---\n\nrig met control item\n'
} | rigOwnerBoardPut pending task-rig-met.md || rigRefuse "the met control item could not be written"
## The control for a second close on a record another close settled, which still ends the run: the item is
## written naming the run after its record settled, and the settled guard must not stop the clear.
{
	printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
	printf 'status: 2026-11-29 22:30 +0200. Run %s holds the tree this item writes.\n' "$rigRun"
	printf -- '---\n\nrig late item\n'
} | rigOwnerBoardPut pending task-rig-late.md || rigRefuse "the late control item could not be written"
## The start-failed control: a record whose start never launched. Its ten namers must stop waiting on it, and
## its own record must read an end rather than a live run.
rigFailedRun=8f3c2b1a-0000-4000-8000-000000000001
for rigIdx in 1 2 3 4 5 6 7 8 9 10 ; do
	{
		printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
		printf 'condition: unmet: 2026-11-29 17:00 +0200. Live run %s holds the tooling tree.\n' "$rigFailedRun"
		printf 'recheck-date: 2030-01-01 00:00 +0000\n'
		printf -- '---\n\nrig failed-start item %s\n' "$rigIdx"
	} | rigOwnerBoardPut pending "task-rig-failed-$rigIdx.md" || rigRefuse "failed-start item $rigIdx could not be written"
done
for rigIdx in 1 2 3 4 5 6 7 8 9 10 ; do rigNamerItem "$rigIdx" || rigRefuse "namer item $rigIdx could not be written" ; done

rigAssert "ten items name the run in condition" "$( rigCountOf condition )" 10
rigAssert "ten items name the run in status" "$( rigCountOf status )" 10
rigAssert "ten items name the run in execution-receipt" "$( rigCountOf execution-receipt )" 10
## Each of the ten, by name, in every field it names the run in: the reading above is a count, and this is
## the same reading stated one item at a time.
for rigIdx in 1 2 3 4 5 6 7 8 9 10 ; do
	for rigKey in condition status execution-receipt ; do
		rigAssert "before: namer $rigIdx names the run in $rigKey" \
			"$( rigFieldNames "$rigData/board/pending/task-rig-namer-$rigIdx.md" "$rigKey" "$rigRun" "$rigOtherRun" )" names
	done
done
rigAssert "the plain control names no run in condition" "$( rigFieldNames "$rigData/board/pending/task-rig-plain.md" condition "$rigRun" "$rigOtherRun" )" none
rigAssert "the other-run control names another run, not this one" "$( rigFieldNames "$rigData/board/pending/task-rig-other.md" condition "$rigRun" "$rigOtherRun" )" other
rigAssert "the met control names the run in its condition" "$( rigFieldNames "$rigData/board/pending/task-rig-met.md" condition "$rigRun" "$rigOtherRun" )" names
rigAssert "the late control names the run in its status" "$( rigFieldNames "$rigData/board/pending/task-rig-late.md" status "$rigRun" "$rigOtherRun" )" names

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
for rigIdx in 1 2 3 4 5 6 7 8 9 10 ; do
	for rigKey in condition status execution-receipt ; do
		rigAssert "after: namer $rigIdx no longer names the run in $rigKey" \
			"$( rigFieldNames "$rigData/board/pending/task-rig-namer-$rigIdx.md" "$rigKey" "$rigRun" "$rigOtherRun" )" none
	done
done
rigAssert "the plain control keeps its own condition" "$( rigFieldNames "$rigData/board/pending/task-rig-plain.md" condition "$rigRun" "$rigOtherRun" )" none
rigAssert "the plain control still holds its own clause" \
	"$( LC_ALL=C awk '$0 == "---" { fence++ ; next } fence == 1 && index( $0, "condition: " ) == 1 { print $2 ; exit }' "$rigData/board/pending/task-rig-plain.md" )" "unmet:"
rigAssert "the other-run control still names its own run" "$( rigFieldNames "$rigData/board/pending/task-rig-other.md" condition "$rigRun" "$rigOtherRun" )" other
## A sentence the item reports about the run in is its own history, and a clear that takes it away loses what
## the item says. The condition reads `met:`, so it holds nothing, and the sentence stays word for word.
rigAssert "the met control keeps its condition" \
	"$( rigFieldNames "$rigData/board/pending/task-rig-met.md" condition "$rigRun" "$rigOtherRun" )" names
rigAssert "the met control's condition is untouched" \
	"$( LC_ALL=C awk '$0 == "---" { fence++ ; next } fence == 1 && index( $0, "condition: " ) == 1 { print substr( $0, 12 ) ; exit }' "$rigData/board/pending/task-rig-met.md" )" \
	"met: 2026-11-29 21:30 +0200. Created from the measurement read in session $rigRun. Unapproved, in backlog."
rigAssert "the late control's status no longer names the run" "$( rigFieldNames "$rigData/board/pending/task-rig-late.md" status "$rigRun" "$rigOtherRun" )" none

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

## The second close: a record this run already ended settles once. An item written after that end must
## still stop naming the run, which is the clear standing above the settled guard.
{
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-member\nstatus: spawn-started\ntracking: task-rig\n---\n' "$rigRun" "$rigRun"
} | rigOwnerSpawnPut "$rigRun" || rigRefuse "the run's record could not be written again"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
	MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDAT_SCHEDULE_THREAD=off \
	bash -c '. "$1" || exit 90
		type AgentsToolsSpawnProxyCloseSandbox > /dev/null 2>&1 || { echo NO-CLOSER >&2 ; exit 91 ; }
		AgentsToolsSpawnProxyCloseSandbox "$2" succeeded 0 > /dev/null' rig "$rigClose" "$rigRecord" 2>&1 || rigRefuse "the second close ended with a failure"
## The item written after that end, naming the run in its status.
{
	printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
	printf 'status: 2026-11-29 22:31 +0200. Run %s holds the tree this item writes.\n' "$rigRun"
	printf -- '---\n\nrig late item\n'
} | rigOwnerBoardPut pending task-rig-late.md || rigRefuse "the late control could not be written naming the run"
rigAssert "the late control names the run before the third close" "$( rigFieldNames "$rigData/board/pending/task-rig-late.md" status "$rigRun" "$rigOtherRun" )" names
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
	MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDAT_SCHEDULE_THREAD=off \
	bash -c '. "$1" || exit 90
		type AgentsToolsSpawnProxyCloseSandbox > /dev/null 2>&1 || { echo NO-CLOSER >&2 ; exit 91 ; }
		AgentsToolsSpawnProxyCloseSandbox "$2" succeeded 0 > /dev/null' rig "$rigClose" "$rigRecord" 2>&1 || rigRefuse "the close over a settled record ended with a failure"
rigAssert "a settled record still clears an item written after its end" "$( rigFieldNames "$rigData/board/pending/task-rig-late.md" status "$rigRun" "$rigOtherRun" )" none

## THE STARTABLE ITEM: an approved pending item whose only gate was the run's name. The start pass reads
## board-pending alone, and its one test of a hold is the item's own `condition` beside its `recheck-date`.
## So the startability is that test's answer, read before and after the end.
{
	printf -- '---\ntype: task\nowner: rig-member\ndate: 2026-11-29 17:00 +0200\ndocument-contract: board-item.task\n'
	printf 'approved-by: magic-coordinator (rig, 2026-11-29T15:00:00Z)\n'
	printf 'condition: unmet: 2026-11-29 17:00 +0200. Live run %s holds the tooling tree this item writes.\n' "$rigRun"
	printf 'recheck-date: 2030-01-01 00:00 +0000\n'
	printf -- '---\n\nrig startable item\n'
} | rigOwnerBoardPut pending task-rig-startable.md || rigRefuse "the startable control item could not be written"
rigDue(){ ## item path -- `due` where the start pass would take it, else the reason it holds
	local dueOut=""
	dueOut="$( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDLT_ORIGIN="$MDLT_ORIGIN" "MDLT_OPTION=--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
		bash -c '. "$1" || exit 90
			type AgentsToolsBoardItemDue > /dev/null 2>&1 || { echo NO-DUE >&2 ; exit 91 ; }
			AgentsToolsBoardItemDue "$2"' rig "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardStates.include" "$1" 2> /dev/null )"
	printf '%s' "$dueOut" | LC_ALL=C awk -F '\034' 'NF >= 3 { print $3 ; exit }'
}
rigAssert "the startable item is held before the run's end" "$( rigDue "$rigData/board/pending/task-rig-startable.md" )" recheck-date-ahead
{
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-member\nstatus: spawn-started\ntracking: task-rig\n---\n' "$rigRun" "$rigRun"
} | rigOwnerSpawnPut "$rigRun" || rigRefuse "the run's record could not be written for the startable reading"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
	MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDAT_SCHEDULE_THREAD=off \
	bash -c '. "$1" || exit 90
		type AgentsToolsSpawnProxyCloseSandbox > /dev/null 2>&1 || { echo NO-CLOSER >&2 ; exit 91 ; }
		AgentsToolsSpawnProxyCloseSandbox "$2" succeeded 0 > /dev/null' rig "$rigClose" "$rigRecord" 2>&1 || rigRefuse "the startable item's close ended with a failure"
rigAssert "the startable item is due once the run has ended" "$( rigDue "$rigData/board/pending/task-rig-startable.md" )" due

## THE RUN THAT FAILED TO START, through the one entry its two live sites call: the record must read an end,
## its ten namers must stop waiting, and their own condition must be gone so each is startable.
{
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-member\nstatus: spawn-started\ntracking: task-rig\n---\n' "$rigFailedRun" "$rigFailedRun"
} | rigOwnerSpawnPut "$rigFailedRun" || rigRefuse "the failed run's record could not be written"
rigFailedRecord="$( ls -d "$rigWs"/.local/agents/spawned/*/"$rigFailedRun".spawn.md 2> /dev/null | head -1 )"
[ -n "$rigFailedRecord" ] || rigRefuse "the failed run's record was not written where the store keeps it"
for rigIdx in 1 2 3 4 5 6 7 8 9 10 ; do
	rigAssert "before: failed-start item $rigIdx names the run in condition" \
		"$( rigFieldNames "$rigData/board/pending/task-rig-failed-$rigIdx.md" condition "$rigFailedRun" "$rigOtherRun" )" names
	rigAssert "before: failed-start item $rigIdx is held" "$( rigDue "$rigData/board/pending/task-rig-failed-$rigIdx.md" )" recheck-date-ahead
done
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
	MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDAT_SCHEDULE_THREAD=off \
	bash -c '. "$1" || exit 90
		type AgentsToolsSpawnProxyCloseSandbox > /dev/null 2>&1 || { echo NO-CLOSER >&2 ; exit 91 ; }
		AgentsToolsSpawnProxyCloseSandbox "$2" failed 1 "no agent CLI was launched" > /dev/null' rig "$rigClose" "$rigFailedRecord" 2>&1 || rigRefuse "the failed start's close ended with a failure"
rigAssert "the record of the run that failed to start reads its end" \
	"$( LC_ALL=C awk '$0 == "---" { fence++ ; next } fence == 1 && index( $0, "status: " ) == 1 { print $2 ; exit }' "$rigFailedRecord" )" "spawn-failed"
for rigIdx in 1 2 3 4 5 6 7 8 9 10 ; do
	rigAssert "after: failed-start item $rigIdx no longer names the run in condition" \
		"$( rigFieldNames "$rigData/board/pending/task-rig-failed-$rigIdx.md" condition "$rigFailedRun" "$rigOtherRun" )" none
	rigAssert "after: failed-start item $rigIdx is due" "$( rigDue "$rigData/board/pending/task-rig-failed-$rigIdx.md" )" due
done

printf 'rig: %s passed, %s failed\n' "$rigPass" "$rigFail"
[ "$rigFail" -eq 0 ] || exit 1
