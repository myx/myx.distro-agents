#!/usr/bin/env bash
## Behavioural check on the one-item CheckList change (sketch 3.4, epic S4): `item` names one item of the caller's own list, by its
## number in the list's order or by its text, and `status` sets it, so a call carries one item and never the whole list. Through the
## real CheckList and BatchTools tools (AgentsUniversalHarness.sh --intern-tool), in a rig workspace. Held:
##   1. by number: that one line changes, and every other line and the marks stay byte for byte
##   2. by the start of its text, to in progress with its activeForm, its due time kept
##   3. back to pending drops the in-progress form and keeps the due time
##   4. a whole text names its own item, even where it begins another item's text
##   5. a parent's item is closed by it, and keeps its mark
##   6. refused, the list and its marks unchanged: in progress with no activeForm, a number past the list or below 1, a text start of
##      several items or of none, item with todos, a status that is none of the three
##   7. several items in one BatchTools call, one CheckList entry each, all applied
##   8. the served declaration names item, says several items go in one BatchTools call, and declares skipped with its reason, undone, and quiet and urgent
##   9. `skipped` is a state with a reason: the item is written skipped, its reason kept, and the read counts it apart from open and closed
##  10. control: `skipped` with no reason is refused, and the list is unchanged
##  11. a read with undone answers every undone item of the list and of each frame below it (4)
##  12. every read ends with the one trailing line the stack computes (8)
## Red before the change: an `item` call is read as a read of the list, so 1 to 5 and 7 change nothing, 6 answers no ERROR, and 8 finds
## no item in the declaration.
## Offline: every tree is this rig's own; no network is reached.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigPkg="${rigHere%/sh-lib}"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigSeed="$rigHere/session/AgentsTools.CheckListSeed.decl.include"
rigWire="$rigHere/harness/AgentsHarnessTools.json"
rigMember="rig-runner"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigHarness" "$rigSeed" "$rigWire" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPkg/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessCheckListItemCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSp="$rigWs/.local/agents/spawned"
rigSkills="$rigTmp/skills"
mkdir -p "$rigWs/.local/.agents" "$rigSp/child-folder" "$rigSkills/$rigMember" "$rigTmp/home" "$rigTmp/bin" || exit 1
## A `timeout` of the rig's own, so every hook is bounded and the check leaves nothing running.
printf '#!/bin/sh\nshift\nexec "$@"\n' > "$rigTmp/bin/timeout"
chmod +x "$rigTmp/bin/timeout"
PATH="$rigTmp/bin:/usr/bin:/bin"
export PATH
printf 'rig member\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
printf -- '---\nspawn-id: rig-child\nsession-id: rig-child\nowner: %s\nparent-session-id: none\n---\n' "$rigMember" \
	> "$rigSp/child-folder/rig-child.spawn.md"
rigList="$rigSp/child-folder/$rigMember.checklist.md"
rigMarks="${rigList%.checklist.md}.checklist-sources.md"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One tool call as the run makes it: the JSON arguments on standard input, the tool's whole answer.
rigTool(){ ## the tool, the JSON arguments
	( cd "$rigWs" && printf '%s' "$2" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" HOME="$rigTmp/home" \
		MDAT_SPAWN_SESSION_ID=rig-child MDAT_SPAWN_AGENT="$rigMember" \
		bash "$rigHarness" --intern-tool "$1" 2> /dev/null )
}
rigCall(){ rigTool CheckList "$1" ; }
rigSeedList(){ ## the item text
	( cd "$rigWs" && printf '%s\n' "$1" | MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" HOME="$rigTmp/home" \
		bash -c '. "$1" || exit 1 ; AgentsToolsCheckListSeed rig-child "$2" ""' rig "$rigSeed" "$rigMember" > /dev/null 2>&1 )
}
## Line n of the list as stored.
rigLine(){ awk -v wantNumber="$1" '/^- \[[ x~-]\] / { if ( ++matchCount == wantNumber ) { print ; exit ; } ; }' "$rigList" 2> /dev/null ; }
## The list and its marks as they stand, for a comparison byte for byte.
rigSnap(){ cat "$rigList" 2> /dev/null ; printf '%s\n' '--marks--' ; cat "$rigMarks" 2> /dev/null ; }
## The list and its marks with line n of the list left out.
rigSnapBut(){ awk -v skipNumber="$1" '/^- \[[ x~]\] / { if ( ++matchCount == skipNumber ) next ; } { print ; }' "$rigList" 2> /dev/null ; printf '%s\n' '--marks--' ; cat "$rigMarks" 2> /dev/null ; }

rigSeedList RIG-PARENT-ITEM
rigCall '{"todos":[{"content":"RIG-ALPHA","status":"pending","activeForm":"Doing alpha","due":"2030-01-01 10:00 +0000"},{"content":"RIG-BETA","status":"pending","activeForm":"Doing beta"},{"content":"RIG-GAMMA","status":"in_progress","activeForm":"Doing gamma"},{"content":"RIG-GAMMA-TWO","status":"pending","activeForm":"Doing gamma two"}]}' > /dev/null
[ "$( rigLine 5 )" = "- [ ] RIG-PARENT-ITEM" ] || rigRefuse "the rig list is not as built: $( tr '\n' '|' < "$rigList" )"

echo "-- 1. by number: that one line changes, the rest stays byte for byte --"
rigBefore="$( rigSnapBut 2 )"
rigOut="$( rigCall '{"item":2,"status":"completed"}' )"
rigAssert "the result says which item, and how it now reads" "$( printf '%s\n' "$rigOut" | grep -c -F 'OK: item 2 of the checklist of rig-runner in session rig-child is now: - [x] RIG-BETA' )" 1
rigAssert "item 2 is closed"                                 "$( rigLine 2 )" "- [x] RIG-BETA"
rigAssert "every other line and the marks are as they were"  "$( [ "$( rigSnapBut 2 )" = "$rigBefore" ] && printf same || printf changed )" same

echo "-- 2. by the start of its text, to in progress, its due time kept --"
rigCall '{"item":"RIG-AL","status":"in_progress","activeForm":"Doing alpha now"}' > /dev/null
rigAssert "item 1 is in progress with its form and its due time" "$( rigLine 1 )" "- [~] RIG-ALPHA (due: 2030-01-01 10:00 +0000) (in progress: Doing alpha now)"

echo "-- 3. back to pending drops the form, keeps the due time --"
rigCall '{"item":1,"status":"pending"}' > /dev/null
rigAssert "item 1 is pending again, due as before"           "$( rigLine 1 )" "- [ ] RIG-ALPHA (due: 2030-01-01 10:00 +0000)"

echo "-- 4. a whole text names its own item --"
rigCall '{"item":"RIG-GAMMA","status":"completed"}' > /dev/null
rigAssert "RIG-GAMMA is closed"                              "$( rigLine 3 )" "- [x] RIG-GAMMA"
rigAssert "and RIG-GAMMA-TWO, whose text it begins, is not"  "$( rigLine 4 )" "- [ ] RIG-GAMMA-TWO"

echo "-- 5. a parent's item is closed by it, and keeps its mark --"
rigCall '{"item":"RIG-PARENT","status":"completed"}' > /dev/null
rigAssert "the parent's item is closed"                      "$( rigLine 5 )" "- [x] RIG-PARENT-ITEM"
rigAssert "its mark is still the parent's"                   "$( grep -c -x -F -- "parent	RIG-PARENT-ITEM" "$rigMarks" 2> /dev/null )" 1

echo "-- 6. refused, the list and its marks unchanged --"
for rigBad in '{"item":4,"status":"in_progress"}' '{"item":9,"status":"completed"}' '{"item":0,"status":"completed"}' \
	'{"item":"RIG-","status":"completed"}' '{"item":"NO-SUCH","status":"completed"}' \
	'{"item":1,"status":"completed","todos":[{"content":"X","status":"pending","activeForm":"X"}]}' '{"item":1,"status":"done"}' '{"item":1}' ; do
	rigBefore="$( rigSnap )"
	rigOut="$( rigCall "$rigBad" )"
	rigAssert "refused: $rigBad" "$( case "$rigOut" in (ERROR:*'Nothing was written.'*) printf refused ;; (*) printf '%s' "${rigOut%%$'\n'*}" ;; esac ):$( [ "$( rigSnap )" = "$rigBefore" ] && printf same || printf changed )" "refused:same"
done
rigOut="$( rigCall '{"item":"RIG-","status":"completed"}' )"
rigAssert "a text start of several items names their numbers" "$( printf '%s\n' "$rigOut" | grep -c -F 'items 1, 2, 3, 4, 5' )" 1

echo "-- 7. several items in one BatchTools call --"
rigOut="$( rigTool BatchTools '{"calls":[{"tool":"CheckList","arguments":{"item":"RIG-GAMMA-TWO","status":"completed"}},{"tool":"CheckList","arguments":{"item":1,"status":"completed"}}]}' )"
rigAssert "both entries are ok"                              "$( printf '%s\n' "$rigOut" | grep -c '^BATCH-ENTRY: [12] CheckList ok' )" 2
rigAssert "and both items are closed"                        "$( rigLine 4 ) / $( rigLine 1 )" "- [x] RIG-GAMMA-TWO / - [x] RIG-ALPHA"

echo "-- 8. the served declaration --"
rigDecl="$( LC_ALL=C grep -F '"name":"CheckList"' "$rigWire" )"
rigAssert "CheckList declares item"                          "$( printf '%s' "$rigDecl" | grep -c -F '"item":{' )" 1
rigAssert "and says several items go in one BatchTools call" "$( printf '%s' "$rigDecl" | grep -c -F 'one CheckList call each, in one BatchTools call' )" 1
rigAssert "and declares the skipped state"                    "$( printf '%s' "$rigDecl" | grep -c -F '"skipped"' )" 1
rigAssert "and declares the reason a skip needs"              "$( printf '%s' "$rigDecl" | grep -c -F '"reason":{' )" 1
rigAssert "and declares undone, the read of every depth"       "$( printf '%s' "$rigDecl" | grep -c -F '"undone":{' )" 1
rigAssert "and declares the parent's quiet and urgent add"     "$( printf '%s' "$rigDecl" | grep -o -e '"quiet":{' -e '"urgent":{' | grep -c . )" 2

echo "-- 9. skipped is a state, with its reason --"
printf -- '- [ ] RIG-TO-SKIP\n- [x] RIG-ALREADY-CLOSED\n' > "$rigList"
rigOut="$( rigCall '{"item":"RIG-TO-SKIP","status":"skipped","reason":"the parser is already replaced"}' )"
rigAssert "the item is skipped, and its reason is the line"     "$( rigLine 1 )" "- [-] RIG-TO-SKIP (skipped: the parser is already replaced)"
rigAssert "the result counts it apart from pending, in progress and completed" \
	"$( printf '%s\n' "$rigOut" | grep -c -F '0 pending, 0 in progress, 1 completed, 1 skipped' )" 1
rigAssert "and the read carries it, not as open work"           "$( rigCall '' | grep -c -F -- '- [-] RIG-TO-SKIP (skipped: the parser is already replaced)' )" 1

## Control: a skip with no reason is refused, since a skip a reader cannot account for is the silent skip the epic forbids.
echo "-- 10. control: a skip with no reason is refused --"
printf -- '- [ ] RIG-TO-SKIP\n' > "$rigList"
rigBefore="$( rigSnap )"
rigOut="$( rigCall '{"item":"RIG-TO-SKIP","status":"skipped"}' )"
rigAssert "refused, naming the reason it needs"                "$( case "$rigOut" in (ERROR:*'it needs reason.'*) printf refused ;; (*) printf '%s' "${rigOut%%$'\n'*}" ;; esac )" "refused"
rigAssert "and the list is as it was"                          "$( [ "$( rigSnap )" = "$rigBefore" ] && printf same || printf changed )" same

echo "-- 11. a read with undone answers every undone item of every depth --"
printf -- '---\nspawn-id: rig-child\nsession-id: rig-child\nowner: %s\nparent-session-id: none\nroutine-stack: rig-a.routine.md:open\nroutine-stack: rig-b.routine.md:current\n---\n' "$rigMember" \
	> "$rigSp/child-folder/rig-child.spawn.md"
printf -- '- [ ] TOP-ONE\n- [~] TOP-TWO (in progress: Doing it)\n- [x] TOP-CLOSED\n' > "$rigList"
printf -- '- [ ] BELOW-ONE\n- [x] BELOW-CLOSED\n' > "${rigList%.checklist.md}.checklist-frame1.md"
rigOut="$( rigCall '{"undone":true}' )"
rigAssert "the frame in force's undone items come first, under its routine" "$( printf '%s\n' "$rigOut" | grep -c -e 'rig-b.routine.md: - \[ \] TOP-ONE' -e 'rig-b.routine.md: - \[~\] TOP-TWO' )" 2
rigAssert "and the frame below it is read from its own saved copy"          "$( printf '%s\n' "$rigOut" | grep -c -F 'rig-a.routine.md: - [ ] BELOW-ONE' )" 1
rigAssert "a closed item of either depth is no undone item"                 "$( printf '%s\n' "$rigOut" | grep -c 'CLOSED' )" 0

echo "-- 12. a read ends with the one trailing line the stack computes --"
rigAssert "with a frame below the top open, it names the return"            "$( printf '%s\n' "$rigOut" | grep -c -x -F 'NEXT: return to rig-a.routine.md' )" 1
printf -- '---\nspawn-id: rig-child\nsession-id: rig-child\nowner: %s\nparent-session-id: none\nroutine-stack: rig-a.routine.md:done\nroutine-stack: rig-b.routine.md:current\n---\n' "$rigMember" \
	> "$rigSp/child-folder/rig-child.spawn.md"
rigOut="$( rigCall '' )"
rigAssert "with no frame below asking for work, it names the handback"      "$( printf '%s\n' "$rigOut" | tail -1 )" "NEXT: hand back"
rigAssert "and it is one line, carrying no item number"                     "$( printf '%s\n' "$rigOut" | grep -c -x -E 'NEXT: (return to|hand back)' )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS CHECKLIST ITEM CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_CHECKLIST_ITEM: OK (%d assertions, offline)\n' "$rigPassCount"
