#!/usr/bin/env bash
## Behavioural check on the open steps of the active epics, the section the coordinator's work-duty scan prints after the Decisions of the active
## epics (AgentsToolsEpicDecisionsStepsSection in AgentsTools.EpicDecisions.decl.include, the STEP records of AgentsEpicCheck.awk). Held, run and not read, in a rig of this check's own:
##   1. the line of a feature: `- S1 | <status> | <title> | owner: <names> | open: <ids>`, in file order, and one `done: <N>` line from the `## Done` lines.
##   2. the status: a feature's `Status:` line shows its text; a feature with none shows its `State:` text.
##   3. the same text twice, and unchanged by `--epic-update --add-settled` (a settled line is no step).
##   4. a closed item changes the section: `--epic-update ... --set-status S1.1 done <text>` takes the id out of `open:` and raises `done:`.
##   5. past the cap (MDAT_EPIC_STEPS_CAP_BYTES): the first features stay, a `cap: ` line counts those shown of all and names the read command; a setting that is no number is the default.
##   6. the control: a member that takes part in the epic reads its Decisions and has no open-steps section.
##   7. the status is one short clause: a `State:` of three sentences prints its first; a single clause of 300 bytes prints cut at 157 bytes with ` ...`.
##   8. an epic with no feature: one in no `## S<n> - <title>` form and no `## Done` line says so, naming how to read it; one with `## Done` lines and no feature says `(no feature stands)`.
## Offline: a Slack-shaped fake curl first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigSurface="$rigOrigin/myx/myx.distro-agents/sh-scripts/AgentDispatcherTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] && [ -f "$rigSurface" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWorkDutyEpicStepsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions/rig-session" "$rigTmp/skills/human-owner"
for rigMember in magic-coordinator keeper-rig ; do
	mkdir -p "$rigTmp/skills/$rigMember"
	printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md" ; printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.armed.md"
done
printf -- '---\nstatus: reference-only\n---\n# human-owner\n' > "$rigTmp/skills/human-owner/SKILL.md"
printf 'rig\n' > "$rigTmp/skills/human-owner/human-owner.basic.md"
cp "$rigTest/check-fixtures/work-duty.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills" rigOwnerOrigin="$rigOrigin"
rigOwnerBoardReady || rigRefuse "the rig board could not be made"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigRun(){ ## tool script, arguments... -- its stdout, run as the rig's own process; RIG_CAP sets the steps cap, RIG_AS the acting member
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_WAIT_REMIND=off MDAT_WAIT_POLL_SECONDS=1 ${RIG_CAP:+MDAT_EPIC_STEPS_CAP_BYTES=$RIG_CAP} ${RIG_AS:+MDAT_SPAWN_AGENT=$RIG_AS} \
		python3 -I -B "$rigTest/check-fixtures/rig-exec.py" --alarm 120 -- bash "$@" 2> /dev/null < /dev/null )
}
rigScan(){ ## member -- the work-duty scan of that member
	rigRun "$rigTool" --intern-op-work-duty-input-scan "$1" --session-id rig-session
}
rigSteps(){ ## text -- the open-steps section, from its heading to the next section, no blank line at either end
	printf '%s\n' "$1" | awk '
		$0 == "## Open steps of the active epics" { sectionOn = 1 ; }
		sectionOn && /^## / && $0 != "## Open steps of the active epics" { sectionOn = 0 ; }
		sectionOn { keptLine[++keptCount] = $0 ; }
		END { while ( keptCount > 0 && keptLine[keptCount] == "" ) { keptCount-- ; } for ( keptIdx = 1 ; keptIdx <= keptCount ; keptIdx++ ) { print keptLine[keptIdx] ; } ; }'
}
rigCount(){ ## text, fixed line -- how many lines are exactly it
	printf '%s\n' "$1" | grep -c -x -F -- "$2" || :
}
rigEpicA='epic-blueprint-20261118T0000Z-rig-a'
rigFeatures=$'## S1 - The first feature\n\nOwner: magic-developer. State: open.\n\n1. First outcome. Owner: magic-developer.\n\n3. Third outcome. Owner: magic-developer.\n\n## S2 - The second feature\n\nOwner: magic-tester. State: planned.\nStatus: running\n\n1. Only outcome. Owner: magic-tester.\n\n'
printf -- '---\ndocument-contract: vault-item.epic-blueprint\ntype: epic-blueprint\nfrom: magic-coordinator\ndate: 2026-11-18 00:00 +0200\n---\n# The rig epic\n\nSource: `rig.sketch.md`. The rig sprint.\n\nBuilders: magic-developer.\n\n## Decisions\n\n- One rule holds for the rig epic.\n\n---\n\n%s## Done\n\n- S1.2: The second outcome holds.\n' "$rigFeatures" | rigOwnerVaultPut "$rigEpicA.md" || rigRefuse "the vault epic $rigEpicA could not be written"
printf -- '---\ntype: task\nowner: magic-coordinator\nparticipants: keeper-rig\nreferences: %s\n---\n\n# rig\n' "$rigEpicA" | rigOwnerBoardPut running task-20261118T0001Z-rig-a.md || rigRefuse "the board item could not be written"

rigEpicB='epic-blueprint-20261118T0000Z-rig-b' rigEpicC='epic-blueprint-20261118T0000Z-rig-c' rigEpicD='epic-blueprint-20261118T0000Z-rig-d'
rigLong300="$( printf '%0300d' 0 | LC_ALL=C tr 0 x )"
rigLong157="$( printf '%0157d' 0 | LC_ALL=C tr 0 x )"
rigEpicPut(){ ## name, title, the sections between the Decisions and the Done, the Done lines
	printf -- '---\ndocument-contract: vault-item.epic-blueprint\ntype: epic-blueprint\nfrom: magic-coordinator\ndate: 2026-11-18 00:00 +0200\n---\n# %s\n\nSource: `rig.sketch.md`.\n\nBuilders: magic-developer.\n\n## Decisions\n\n- One rule holds.\n\n---\n\n%s## Done\n\n%s' "$2" "$3" "$4" | rigOwnerVaultPut "$1.md" || rigRefuse "the vault epic $1 could not be written"
	printf -- '---\ntype: task\nowner: magic-coordinator\nreferences: %s\n---\n\n# rig\n' "$1" | rigOwnerBoardPut running "task-20261118T0002Z-$1.md" || rigRefuse "the board item of $1 could not be written"
}
rigEpicPut "$rigEpicB" 'The rig clause epic' $'## S1 - Three sentences\n\nOwner: magic-developer. State: First clause here. Second sentence here. Third sentence here.\n\n1. One. Owner: magic-developer.\n\n## S2 - One long clause\n\nOwner: magic-developer. State: '"$rigLong300"$'.\n\n1. One. Owner: magic-developer.\n\n' ''
rigEpicPut "$rigEpicC" 'The rig plan epic' $'## 1. A first plan section\n\nWhat is planned.\n\n' ''
rigEpicPut "$rigEpicD" 'The rig settled epic' '' $'- S1: The first holds.\n- S2: The second holds.\n- S3: The third holds.\n'
rigLineS1='- S1 | open | The first feature | owner: magic-developer | open: S1.1, S1.3'
rigLineS2='- S2 | running | The second feature | owner: magic-tester | open: S2.1'
echo "-- 1 and 2. the line of a feature, its status, the done count --"
rigCoord="$( rigScan magic-coordinator )"
[ -n "$rigCoord" ] || rigRefuse "a scan of the rig printed nothing"
rigCoordSteps="$( rigSteps "$rigCoord" )"
rigAssert "the section holds the epic under the same heading as its Decisions" "$( rigCount "$rigCoordSteps" "### The rig epic ($rigEpicA)" ):$( printf '%s\n' "$rigCoord" | grep -c -x -F "### The rig epic ($rigEpicA)" || : )" "1:2"
rigAssert "the S1 line holds its owner, its State text as status and its open ids" "$( rigCount "$rigCoordSteps" "$rigLineS1" )" 1
rigAssert "the S2 line shows its Status line, not its State text" "$( rigCount "$rigCoordSteps" "$rigLineS2" )" 1
rigAssert "S1 stands before S2, the file order" "$( printf '%s\n' "$rigCoordSteps" | awk '$0 == "'"$rigLineS1"'" { firstRow = NR ; } $0 == "'"$rigLineS2"'" { secondRow = NR ; } END { print ( firstRow > 0 && secondRow > firstRow ) ? "ordered" : "unordered" ; }' )" ordered
rigAssert "the done line counts the one line of ## Done" "$( rigCount "$rigCoordSteps" 'done: 1' )" 1

echo "-- the section as the rig printed it --"
printf '%s\n' "$rigCoordSteps"
echo "-- 3. the same text twice, and after --add-settled --"
rigAssert "a second scan prints the same section" "$( [ -n "$rigCoordSteps" ] && [ "$( rigSteps "$( rigScan magic-coordinator )" )" = "$rigCoordSteps" ] && echo same || echo differs )" same
RIG_AS=magic-coordinator rigRun "$rigSurface" --epic-update "$rigEpicA" --add-settled S1 'A settled rule holds for the first feature.' > /dev/null
rigAssert "control: the settled line landed in the epic" "$( RIG_AS=magic-coordinator rigRun "$rigSurface" --epic-read "$rigEpicA" --feature S1 | grep -c -F 'A settled rule holds for the first feature.' || : )" 1
rigAssert "after --add-settled the section is unchanged" "$( [ "$( rigSteps "$( rigScan magic-coordinator )" )" = "$rigCoordSteps" ] && echo same || echo differs )" same

echo "-- 4. a closed item changes the section --"
RIG_AS=magic-coordinator rigRun "$rigSurface" --epic-update "$rigEpicA" --set-status S1.1 done 'The first outcome holds.' > /dev/null
rigAfter="$( rigSteps "$( rigScan magic-coordinator )" )"
rigLineS1After='- S1 | open | The first feature | owner: magic-developer | open: S1.3'
rigAssert "the closed id leaves open:, and the S2 line stands" "$( rigCount "$rigAfter" "$rigLineS1After" ):$( rigCount "$rigAfter" "$rigLineS1" ):$( rigCount "$rigAfter" "$rigLineS2" )" "1:0:1"
rigAssert "the done count rises to 2" "$( rigCount "$rigAfter" 'done: 2' )" 1

echo "-- 5. past the cap --"
rigCapped="$( RIG_CAP=$(( ${#rigLineS1After} + 1 )) rigScan magic-coordinator )"
rigCappedSteps="$( rigSteps "$rigCapped" )"
rigAssert "the first feature stays, the second is left out, and done: stays" "$( rigCount "$rigCappedSteps" "$rigLineS1After" ):$( rigCount "$rigCappedSteps" "$rigLineS2" ):$( rigCount "$rigCappedSteps" 'done: 2' )" "1:0:1"
rigAssert "the cap line counts the features shown of all and names the read command" "$( printf '%s\n' "$rigCappedSteps" | grep -c -x -F "cap: 1 of 2 features shown; the rest is read with AgentDispatcherTools.fn.sh --epic-read $rigEpicA --feature <id>" || : )" 1
rigAssert "the cap line is the last line of the epic's lines" "$( printf '%s\n' "$rigCappedSteps" | awk -v wantText="### The rig epic ($rigEpicA)" '$0 == wantText { sectionOn = 1 ; next ; } sectionOn && /^### / { sectionOn = 0 ; } sectionOn && NF { lastLine = $0 ; } END { print ( index( lastLine, "cap: " ) == 1 ) ? "last" : "not-last" ; }' )" last
rigAssert "a cap setting that is no number is the default: nothing is left out" "$( RIG_CAP=many rigScan magic-coordinator | LC_ALL=C grep -c -e '^cap: [0-9]* of [0-9]* features shown' -e '^- S2 | running' )" 1

echo "-- 7. the status is one short clause --"
rigAssert "a State of three sentences prints its first sentence only" "$( rigCount "$rigCoordSteps" '- S1 | First clause here | Three sentences | owner: magic-developer | open: S1.1' )" 1
rigAssert "a single clause of 300 bytes is cut at 157 bytes and ends in ' ...'" "$( rigCount "$rigCoordSteps" "- S2 | $rigLong157 ... | One long clause | owner: magic-developer | open: S2.1" )" 1

echo "-- 8. an epic with no feature --"
rigAssert "a plan epic in no feature form, no Done line: it says so, and that no run reads it whole" "$( rigCount "$rigCoordSteps" "(no feature in the \`## S<n> - <title>\` form: no run reads it whole, and grooming writes its tasks)" )" 1
rigAssert "an epic with Done lines and no feature says no feature stands, once, and counts its done lines" "$( rigCount "$rigCoordSteps" '(no feature stands)' ):$( rigCount "$rigCoordSteps" 'done: 3' )" "1:1"

echo "-- 6. the control: a member that takes part reads no open steps --"
rigKeeper="$( rigScan keeper-rig )"
rigAssert "keeper-rig reads the Decisions of the epic and has no open-steps section" "$( printf '%s\n' "$rigKeeper" | grep -c -x -F '## Decisions of the active epics' || : ):$( printf '%s\n' "$rigKeeper" | grep -c -F 'Open steps of the active epics' || : )" "1:0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WORK DUTY EPIC STEPS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WORK_DUTY_EPIC_STEPS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
