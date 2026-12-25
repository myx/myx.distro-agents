#!/usr/bin/env bash
## Behavioural check on the planning read (sh-lib/magic/AgentsTools.MagicPlanning.exec.include): AgentDispatcherTools.fn.sh --planning-read,
## run on a planning file of two waves and three tasks under `## The order`. Held:
##   1. a WAVE row per wave and one TAB row per task, its ten columns, `-` where a field is absent (thinking on a session task)
##   2. --wave lists that wave's tasks alone
##   3. --task prints that task's block whole, its dispatch included, and nothing of another task
##   4. a task whose route is none of the three, or that names no owner, is a FAULT row, and the read ends 1
##   5. refused: a path outside a todo-sketchpad folder, and a task that is not there
##   6. a record with no wave and no task under `## The order` is printed whole, never left empty
##   7. refused, not silent: an item no vault holds, and a wave that is not there
##   8. an item another workspace's vault holds is refused with that place named
##   9. a planning folder lists its backlog and sketch files only, in the vault list's row shape
## Red before the change: the operation does not exist.
## Offline: a rig workspace; no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentDispatcherTools.fn.sh"
rigOwnerTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the dispatcher is not at the origin this workspace resolves: $rigTool"
[ -f "$rigOwnerTool" ] || rigRefuse "the tools entry point is not at the origin this workspace resolves: $rigOwnerTool"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPlanningReadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigSkills="$rigTmp/skills" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/temp" "$rigHome" "$rigSkills/magic-coordinator" "$rigWs/todo-sketchpad/backlog" "$rigData" "$rigWs/elsewhere" || rigRefuse "could not make the rig"
printf 'rig\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 )) ; fi
}
rigRc=0
rigRun(){ ## result prefix, words... -- rc in rigRc
	local runOut="$1" ; shift
	rigRunOf "$rigTool" "$runOut" "$@"
}
rigRunOf(){ ## tool, result prefix, words... -- rc in rigRc
	local runTool="$1" runOut="$2" ; shift 2
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$@"' rig "$runTool" "$@" ) > "$runOut.out" 2> "$runOut.err" < /dev/null
	rigRc=$?
}
rigPlan="$rigWs/todo-sketchpad/backlog/20990101-rig.sprint.md"
printf '%s\n' '---' 'type: planning' '---' '' '# Rig sprint' '' '## The aim' '' 'Rig text.' '' '## The order' '' '### Wave 1: The floor' '' \
	'#### T101 - Build the floor' '' '- route: session' '- cli-preset: default' '- effort: normal' '- model-tier: normal' '- owner: magic-developer' '- review-by: magic-tester' '- epic: rig-epic, feature S101' '- blocked-by: nothing' '' 'RIG-DISPATCH-ONE builds the floor.' '' \
	'#### T102 - Batch the inputs' '' '- route: plain-agent' '- cli-preset: rig-preset' '- effort: low' '- model-tier: low' '- thinking: off' '- owner: magic-developer' '- review-by: magic-tester' '- blocked-by: T101' '' 'RIG-DISPATCH-TWO {{input}}' '' \
	'### Wave 2: The read' '' '#### T201 - A bad task' '' '- route: queue' '- effort: high' '' 'RIG-DISPATCH-THREE' '' '## After' '' 'Not a task.' > "$rigPlan"
echo "-- 1. every wave and every task --"
rigRun "$rigTmp/r1" --planning-read "$rigPlan"
rigAssert "the read ends 1, since a task carries faults" "$rigRc" 1
rigAssert "a WAVE row per wave" "$( grep -c '^WAVE	' "$rigTmp/r1.out" )" 2
rigAssert "the session task's row, thinking absent" "$( LC_ALL=C grep '^T101	' "$rigTmp/r1.out" )" "$( printf 'T101\tBuild the floor\tsession\tdefault\tnormal\tnormal\t-\tmagic-developer\tmagic-tester\tnothing' )"
rigAssert "the plain-agent task's row" "$( LC_ALL=C grep '^T102	' "$rigTmp/r1.out" )" "$( printf 'T102\tBatch the inputs\tplain-agent\trig-preset\tlow\tlow\toff\tmagic-developer\tmagic-tester\tT101' )"
rigAssert "three task rows, nothing past the order" "$( LC_ALL=C grep -c '^T[0-9]' "$rigTmp/r1.out" )" 3
echo "-- 4. a bad route and a missing owner are faults --"
rigAssert "the bad route, with the task and the value" "$( grep -c '^FAULT	T201	route	queue$' "$rigTmp/r1.err" )" 1
rigAssert "the missing owner" "$( grep -c '^FAULT	T201	owner	-$' "$rigTmp/r1.err" )" 1
rigAssert "control: a good task is no fault" "$( grep -c '^FAULT	T10' "$rigTmp/r1.err" )" 0
echo "-- 2. one wave --"
rigRun "$rigTmp/r2" --planning-read "$rigPlan" --wave 1
rigAssert "wave 1 alone: its two tasks, and its rows end 0" "$rigRc $( LC_ALL=C grep -c '^T[0-9]' "$rigTmp/r2.out" ) $( grep -c '^T201' "$rigTmp/r2.out" )" "0 2 0"
echo "-- 3. one task --"
rigRun "$rigTmp/r3" --planning-read "$rigPlan" --task T102
rigAssert "its block, the dispatch included, nothing of another task" "$rigRc $( grep -c 'RIG-DISPATCH-TWO' "$rigTmp/r3.out" ) $( LC_ALL=C grep -c -e RIG-DISPATCH-ONE -e RIG-DISPATCH-THREE "$rigTmp/r3.out" ) $( head -1 "$rigTmp/r3.out" )" "0 1 0 #### T102 - Batch the inputs"
echo "-- 5. refused --"
printf 'x\n' > "$rigWs/elsewhere/plan.md"
rigRun "$rigTmp/r5" --planning-read "$rigWs/elsewhere/plan.md"
rigAssert "a path outside a todo-sketchpad folder" "$rigRc $( grep -c 'is not under a todo-sketchpad folder' "$rigTmp/r5.err" )" "1 1"
rigRun "$rigTmp/r6" --planning-read "$rigPlan" --task T999
rigAssert "a task that is not there" "$rigRc $( grep -c 'no task T999 under ## The order' "$rigTmp/r6.err" )" "1 1"
rigRun "$rigTmp/r7" --planning-read "$rigPlan" --wave 9
rigAssert "a wave that is not there" "$rigRc $( grep -c 'no wave 9 under ## The order' "$rigTmp/r7.err" )" "1 1"
echo "-- 6. a record holding no wave and no task --"
rigPlain="$rigWs/todo-sketchpad/backlog/20990102-plain.sprint.md"
printf '%s\n' '---' 'type: planning' '---' '' '# Rig plain sprint' '' '## The order' '' '1. First, the floor.' '2. Then the read.' '' '## After' '' 'Not a task.' > "$rigPlain"
rigRun "$rigTmp/r8" --planning-read "$rigPlain"
rigAssert "its text is printed, with the reason said once" "$rigRc $( grep -c 'First, the floor.' "$rigTmp/r8.out" ) $( grep -c 'holds no wave and no task' "$rigTmp/r8.err" )" "0 1 1"
rigBare="$rigWs/todo-sketchpad/backlog/20990103-bare.sprint.md"
printf '%s\n' '---' 'type: planning' '---' '' '# Rig bare sprint' '' '## The aim' '' 'Rig text.' > "$rigBare"
rigRun "$rigTmp/r9" --planning-read "$rigBare"
rigAssert "a record with no order section is refused, never printed empty" "$rigRc $( grep -c 'has no ## The order section' "$rigTmp/r9.err" )" "1 1"
echo "-- 7. an item read by its name --"
mkdir -p "$rigData/vault" || rigRefuse "could not make this workspace's vault"
cp "$rigPlan" "$rigData/vault/planning-20261201T0000Z-rig.md" || rigRefuse "could not copy the rig plan into the vault"
rigRun "$rigTmp/r10" --planning-read planning-20261201T0000Z-rig
rigAssert "an item this vault holds: the same rows as its file" "$rigRc $( grep -c '^WAVE	' "$rigTmp/r10.out" )" "1 2"
echo "-- 8. an item another workspace's vault holds --"
rigWsTwo="$rigTmp/ws-two" rigDataTwo="$rigTmp/ws-two/.local/agents/team-data-root"
mkdir -p "$rigDataTwo/vault" || rigRefuse "could not make the other workspace's vault"
printf '%s\n' '---' 'type: planning' '---' '' '# Rig far sprint' '' '## The order' '' '### Wave 1: The far floor' '' '#### T901 - A far task' '' '- route: session' '- owner: magic-developer' '' 'RIG-DISPATCH-FAR' > "$rigDataTwo/vault/planning-20261202T0000Z-far.md"
rigRunOf "$rigOwnerTool" "$rigTmp/r11" --owner-workspace-upsert "$rigWsTwo" --kind workspace --ceiling read-write
rigAssert "control: the other workspace is a registered place" "$rigRc $( grep -c 'ws-two' "$rigWs/.local/agents/directories.registry" )" "0 1"
rigRun "$rigTmp/r12" --planning-read planning-20261202T0000Z-far
rigAssert "its text is read from the vault holding it" "$rigRc $( grep -c '^T901	' "$rigTmp/r12.out" )" "0 1"
rigRun "$rigTmp/r13" --planning-read planning-20990104T0000Z-nowhere
rigAssert "a name no vault holds is refused, the search named" "$rigRc $( grep -c 'vault on this machine holds one of that name' "$rigTmp/r13.err" )" "1 1"
printf '%s\n' '---' 'type: backlog' '---' '' '# Rig backlog' > "$rigWs/todo-sketchpad/backlog/20990104-rig.backlog.md"
printf '%s\n' '---' 'type: backlog' 'status: closed' '---' '' '# Rig closed backlog' > "$rigWs/todo-sketchpad/backlog/20990104-rig-closed.backlog.md"
printf '%s\n' '---' 'type: sketch' '---' '' '# Rig sketch' > "$rigWs/todo-sketchpad/backlog/20990104-rig.sketch.md"
echo "-- 9. a planning folder --"
rigRun "$rigTmp/r14" --planning-read "$rigWs/todo-sketchpad/backlog"
rigAssert "the folder lists its two backlog files and one sketch file, and no sprint" "$rigRc $( grep -c '^20990104-rig' "$rigTmp/r14.out" )" "0 3"
rigAssert "an unmarked backlog row has unknown status and no measure" \
	"$( LC_ALL=C grep '^20990104-rig\.backlog\.md	' "$rigTmp/r14.out" )" "$( printf '20990104-rig.backlog.md\tbacklog\tunknown\t-\t-\t0' )"
rigAssert "a closed backlog row states its status" \
	"$( LC_ALL=C grep '^20990104-rig-closed\.backlog\.md	' "$rigTmp/r14.out" )" "$( printf '20990104-rig-closed.backlog.md\tbacklog\tclosed\t-\t-\t0' )"
rigAssert "the sketch file is typed by its suffix" \
	"$( LC_ALL=C grep '^20990104-rig\.sketch\.md	' "$rigTmp/r14.out" )" "$( printf '20990104-rig.sketch.md\tsketch\tunknown\t-\t-\t0' )"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PLANNING READ CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PLANNING_READ: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
