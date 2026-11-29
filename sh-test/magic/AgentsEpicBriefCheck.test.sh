#!/usr/bin/env bash
## Behavioural check on the build brief (AgentDispatcherTools.fn.sh --epic-build-brief), run rather than read, in a rig: an epic file in the
## rig's workspace and the real tooling. Held:
##   1. THE BRIEF CARRIES THE FEATURE ITSELF: its Goal: line, its first work item and its Handback: line, so a builder is not sent to find it.
##   2. AND THE TEMPLATE'S OWN WORDS, with the epic and the feature id filled, and no slot left unfilled.
##   3. control: the other feature of the epic is in no brief of the first, and a feature that is not there is refused.
## Red before the change: no operation printed a brief, so the coordinator composed each one by hand.
## Offline, rig tree only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentDispatcherTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsEpicBriefCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data" rigSkills="$rigTmp/skills"
mkdir -p "$rigWs/.local/temp" "$rigHome" "$rigSkills/magic-coordinator" "$rigWs/todo-sketchpad/backlog" "$rigWs/todo-sketchpad/empty"
rigEpic="$rigWs/todo-sketchpad/backlog/20990101-rig.epic.md"
rigAs="" rigRc=""
rigRun(){ ## result prefix, words... -- rc in rigRc
	local runOut="$1" ; shift
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" RIG_TMP="$rigTmp" ${rigAs:+MDAT_SPAWN_AGENT="$rigAs"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$@"' rig "$rigTool" "$@" ) > "$runOut.out" 2> "$runOut.err" < /dev/null
	rigRc=$?
}
rigHas(){ ## fixed text, file -- how many lines of the file hold it
	LC_ALL=C grep -c -F -- "$1" "$2" || :
}
printf '# Rig epic\n\n## S101 - Wave 1: The floor\n\nOwner: magic-developer. State: open.\n\nGoal:\nA wait holds the sources its routine declares.\n\nWork:\n1. Read the floor block whole.\n2. Write the tests first.\n\nHandback:\nThe diff, the red run and the green run.\n\nRank:\nEffect high, cost small.\n\n## S102 - Wave 1: Another\n\nGoal:\nRIG-OTHER the second feature holds.\n' > "$rigEpic"

echo "-- 1. the brief carries the feature itself --"
rigAs=magic-coordinator ; rigRun "$rigTmp/b1" --epic-build-brief "$rigEpic" --feature S101
rigAssert "the call succeeds" "$rigRc" 0
rigAssert "the Goal: line" "$( rigHas 'A wait holds the sources its routine declares.' "$rigTmp/b1.out" )" 1
rigAssert "the first work item" "$( rigHas '1. Read the floor block whole.' "$rigTmp/b1.out" )" 1
rigAssert "the Handback: line" "$( rigHas 'The diff, the red run and the green run.' "$rigTmp/b1.out" )" 1

echo "-- 2. the template's own words, every slot filled --"
rigAssert "the brief opens with the template's first line" "$( sed -n 1p "$rigTmp/b1.out" )" "You are dispatched to build one feature of an epic."
rigAssert "the epic and the feature id are named" "$( rigHas "Inputs: $rigEpic;" "$rigTmp/b1.out" ) $( rigHas 'the section of feature S101 with' "$rigTmp/b1.out" )" "1 1"
rigAssert "no slot is left unfilled" "$( rigHas '{{' "$rigTmp/b1.out" )" 0

echo "-- 3. control: the other feature is not in it, and a missing feature is refused --"
rigAssert "the second feature is not in the brief of the first" "$( rigHas 'RIG-OTHER' "$rigTmp/b1.out" )" 0
rigRun "$rigTmp/b2" --epic-build-brief "$rigEpic" --feature S999
rigAssert "a feature that is not there is an error, with no brief" "$rigRc $( LC_ALL=C grep -c . "$rigTmp/b2.out" )" "1 0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ EPIC BRIEF CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'EPIC_BRIEF: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
