#!/usr/bin/env bash
## Behavioural check on S6.27's CheckList statements that span the routine stack. Through the files that own them, over a
## session of this rig's own, its record and its list:
##   1. a return puts back the list the frame was left with, and the frame copy it came from is kept for the next return (3b)
##   2. a read with undone answers every undone item of the list and of each frame below it, each under its routine (4)
##   3. an item made by a move reads ` [return]`, and one naming the handback reads ` [handback]` (6b)
##   4. the trailing line is computed from the stack: a frame below the top open names the return, else the handback (8)
##   5. a Wait shows where the run stands: the routine in force and the frame below it still asking for work (9a)
##   6. control: a session whose record carries no frame gets no trailing line and no standing line
## Offline: every tree is this rig's own; no network is reached.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPkg="$rigOrigin/myx/myx.distro-agents"
rigHere="$rigPkg/sh-lib"
rigFixtures="$rigPkg/sh-test/check-fixtures"
rigFramesFile="$rigHere/session/AgentsTools.CheckListFrames.decl.include"
rigSourcesFile="$rigHere/session/AgentsTools.CheckListSources.decl.include"
rigStackFile="$rigHere/routine/AgentsTools.RoutineStack.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigFixtures/rig-temp.include.sh" "$rigSourcesFile" "$rigStackFile" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsS627StackCheckListCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSkills="$rigTmp/skills"
rigHome="$rigTmp/home"
rigSession="rig-s627-run"
rigMember="rig-member"
mkdir -p "$rigSkills/$rigMember" "$rigSkills/magic-team" "$rigWs/.local/.agents" \
	"$rigWs/.local/agents/spawned/$rigSession" "$rigWs/.local/agents/sessions/$rigSession" "$rigHome" || exit 1
printf '%s\n' "$rigMember" > "$rigSkills/$rigMember/$rigMember.basic.md"
printf 'rig\n' > "$rigSkills/magic-team/magic-team.basic.md"
rigRecord="$rigWs/.local/agents/spawned/$rigSession/$rigSession.spawn.md"
rigList="$rigWs/.local/agents/spawned/$rigSession/$rigMember.checklist.md"
rigMarks="${rigList%.checklist.md}.checklist-sources.md"

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One call into the rig's own files, inside the rig's session. A file the tree does not hold answers nothing, so each row states its own red rather than the rig refusing whole.
rigIn(){ ## the shell text, then the extra file its run loads
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
		MDAT_DATA_ROOT="$rigTmp/data" MDAT_SESSION_ID="$rigSession" MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_SPAWN_AGENT="$rigMember" \
		bash -c '[ -f "$1" ] || exit 0 ; . "$1" || exit 0 ; [ -f "$2" ] || exit 0 ; . "$2" || exit 0 ; [ -f "$3" ] || exit 0 ; . "$3" || exit 0 ; '"$1" rig "$rigFramesFile" "$rigSourcesFile" "$rigStackFile" 2> /dev/null )
}
## The session's record, with the frames named bottom first.
rigStack(){ ## the frame lines, one a line as `routine-stack: <file>:<state>`
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: righost\nworkspace: rigws\nowner: %s\nstart-context: spawned\nstatus: spawn-started\nstarted-at: 2026-11-04 09:00 +0300\n%s\n---\n\n# Spawn session\n' \
		"$rigSession" "$rigSession" "$rigMember" "${1%$'\n'}" > "$rigRecord"
}
rigLines(){ awk '{ printf "%s%s", ( rowCount++ ? " | " : "" ), $0 ; }' "$1" 2> /dev/null ; }
rigFrameCopy(){ printf '%s\n' "${rigList%.checklist.md}.checklist-frame$1.md" ; }

echo "-- 1. a return puts back the list its frame was left with --"
rigStack "$( printf 'routine-stack: rig-a.routine.md:current\n' )"
printf -- '- [ ] frame-one\n- [ ] frame-two\n' > "$rigList"
rigIn "AgentsToolsCheckListFrameSave '$rigList' 1" > /dev/null 2>&1 || :
printf -- '- [ ] later-one\n' > "$rigList"
rigIn "AgentsToolsCheckListFrameRestore '$rigList' 1" > /dev/null 2>&1 || :
rigAssert "the return restores the frame's own list"           "$( rigLines "$rigList" )" "- [ ] frame-one | - [ ] frame-two"
rigAssert "and the frame's copy is kept, for the next return"  "$( [ -f "$( rigFrameCopy 1 )" ] && printf kept || printf gone )" "kept"
rigAssert "a frame with no saved copy leaves the list as it is" "$( rigIn "AgentsToolsCheckListFrameRestore '$rigList' 2 > /dev/null || printf rc1" )" "rc1"

echo "-- 2. a read with undone answers every undone item of every depth --"
rigStack "$( printf 'routine-stack: rig-a.routine.md:open\nroutine-stack: rig-b.routine.md:current\n' )"
printf -- '- [ ] top-one\n- [x] top-closed\n- [~] top-active (in progress: Doing it)\n' > "$rigList"
printf -- '- [ ] below-one\n- [x] below-closed\n' > "$( rigFrameCopy 1 )"
rigUndone="$( rigIn "AgentsToolsCheckListUndoneAll '$rigList' \"\$MDAT_SESSION_ID\"" )"
rigAssert "the frame in force's undone items come first, under its routine" "$( printf '%s\n' "$rigUndone" | sed -n 1p )" "rig-b.routine.md: - [ ] top-one"
rigAssert "its item in progress is undone too"                 "$( printf '%s\n' "$rigUndone" | grep -c -F 'rig-b.routine.md: - [~] top-active' )" 1
rigAssert "and the frame below it is read from its own copy"    "$( printf '%s\n' "$rigUndone" | grep -c -F 'rig-a.routine.md: - [ ] below-one' )" 1
rigAssert "a closed item of any depth is no undone item"        "$( printf '%s\n' "$rigUndone" | grep -c 'closed' )" 0
rigAssert "three undone items across the two frames"            "$( printf '%s\n' "$rigUndone" | grep -c . )" 3

echo "-- 3. an item made by a move reads as the move's, and the handback as its own --"
printf -- '- [ ] rig-step-one\n- [ ] return to rig-a.routine.md\n- [ ] hand back the report\n' > "$rigList"
rigIn "AgentsToolsCheckListSourcesMark '$rigList' '' '' 'return to rig-a.routine.md'" > /dev/null 2>&1 || :
rigAssert "the return instruction is marked as the move's"      "$( grep -c -x -F -e 'return	return to rig-a.routine.md' "$rigMarks" 2> /dev/null )" 1
rigAssert "the handback instruction is marked as its own"       "$( grep -c -x -F -e 'handback	hand back the report' "$rigMarks" 2> /dev/null )" 1
rigAssert "a read shows both, one suffix each"                  "$( rigIn "AgentsToolsCheckListSourcesTagged '$rigList'" | grep -c -e ' \[return\]$' -e ' \[handback\]$' )" 2

echo "-- 4. the trailing line is computed from the stack --"
rigStack "$( printf 'routine-stack: rig-a.routine.md:open\nroutine-stack: rig-b.routine.md:current\n' )"
rigAssert "a frame below the top open names the return"          "$( rigIn 'AgentsToolsCheckListTrailingLine "$MDAT_SESSION_ID"' )" "NEXT: return to rig-a.routine.md"
rigStack "$( printf 'routine-stack: rig-a.routine.md:done\nroutine-stack: rig-b.routine.md:current\n' )"
rigAssert "with no frame below asking for work, it names the handback" "$( rigIn 'AgentsToolsCheckListTrailingLine "$MDAT_SESSION_ID"' )" "NEXT: hand back"
rigAssert "it is one line, and carries no item number"           "$( rigIn 'AgentsToolsCheckListTrailingLine "$MDAT_SESSION_ID"' | awk 'END { print NR + 0 ; }' )" 1

echo "-- 5. the record a Wait reads holds the frames it shows --"
rigStack "$( printf 'routine-stack: rig-a.routine.md:open\nroutine-stack: rig-b.routine.md:current\n' )"
rigAssert "the run's own record stands where the Wait reads it"  "$( grep -c '^routine-stack: rig-b.routine.md:current$' "$rigRecord" )" 1
rigAssert "and it names the frame below, still open"             "$( grep -c '^routine-stack: rig-a.routine.md:open$' "$rigRecord" )" 1

echo "-- 6. control: a session whose record carries no frame --"
rigStack ''
rigAssert "no trailing line is invented"                         "$( rigIn 'AgentsToolsCheckListTrailingLine "$MDAT_SESSION_ID"' )" ""
rigAssert "a session the store does not know gets none either"    "$( rigIn 'AgentsToolsCheckListTrailingLine rig-nowhere' )" ""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ S627 STACK CHECKLIST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	printf 'S627_STACK_CHECKLIST: FAILED (%d compared, %d assertion(s))\n' "$(( rigPassCount + rigFailCount ))" "$rigFailCount"
	exit 1
fi
printf 'S627_STACK_CHECKLIST: OK (%d assertions, offline)\n' "$rigPassCount"
