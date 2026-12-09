#!/usr/bin/env bash
## Behavioural check on the undo protocol's beats: `--undo-record` keeps the inverse of one act, writes the hold and posts the prompt of the act to the human-owner; `--undo-plan` is the dry run and refuses an operand that moved; `--undo-run` takes the steps once and resumes after a stop; `--undo-purge` closes the record; `--undo-rework` keeps the human-owner's words and the hold.
## Run and purge carry the human-owner's answer alone, so a member's own word is refused, and so is a rework with no words. The three hold readers ask the marker what it names, and a marker naming no open record keeps the material and says which record it wanted.
## Also held: another act appended to the same change with --change is its part 2, under parts/<n>/, with one hold line for the change; a member's own --undo-settle is refused and the epic's own path lands the verdict; and every `--undo-*` operation the help include echoes stands in the manual.
## Offline: a Slack-shaped fake curl is first on PATH, and no tree but this check's own rig.
set -u
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigSweepLib="$rigPackage/sh-lib/spawn/AgentsTools.SpawnSandbox.include"
rigCurl="$rigPackage/sh-test/check-fixtures/change-approval.curl.stub.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigSweepLib" ] || rigRefuse "the sandbox include is missing from the package: $rigSweepLib"
[ -f "$rigCurl" ] || rigRefuse "the fake curl fixture is missing: $rigCurl"
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsUndoRecordCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home"
cp "$rigCurl" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
for rigReal in date uuidgen awk sed grep cmp diff mkdir mktemp rm wc cut tr sort cat cp mv od dirname basename hostname ; do
	[ ! -x "/usr/bin/$rigReal" ] || ln -sf "/usr/bin/$rigReal" "$rigTmp/bin/$rigReal" 2> /dev/null || :
	[ ! -x "/bin/$rigReal" ] || ln -sf "/bin/$rigReal" "$rigTmp/bin/$rigReal" 2> /dev/null || :
done

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHost="$( hostname -s 2>/dev/null || echo unknown )"
AgentsToolsUndoFieldRig(){ ## record id, key
	LC_ALL=C awk -v wantKey="$2" '$0 == "---" { exit ; } index( $0, wantKey ": " ) == 1 { print substr( $0, length( wantKey ) + 3 ) ; exit ; }' \
		"$rigWs/.local/agents/sessions/rigrun/undo/$1/record" 2> /dev/null
}

## A fresh rig: a workspace, its data root, and one sandbox of this rig's own, which is the
## acting run's sandbox -- the folder the record's hold is written in.
rigNew(){ ## name
	rigWs="$rigTmp/$1/ws" ; rigData="$rigTmp/$1/data" ; rigRun="$rigWs/.local/agents/spawned/rigrun" ; rigDir="$rigTmp/$1"
	mkdir -p "$rigDir" ; : > "$rigDir/curl.log"
	mkdir -p "$rigWs/.local/agents/members/magic-coordinator" "$rigWs/.local/temp" "$rigRun/input" "$rigRun/output"
	rigBoardStates "$rigData" processed
	rigInboxReady "$rigData" magic-coordinator
	mkdir -p "$rigWs/.local/agents/members/rig-member" "$rigWs/.local/agents/members/human-owner" "$rigWs/.local/.agents"
	printf '# human-owner\n' > "$rigWs/.local/agents/members/human-owner/SKILL.md"
	printf 'SLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' > "$rigWs/.local/.agents/magic-team.agent.env"
	printf -- '---\nname: rig-member\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/rig-member/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/rig-member/rig-member.basic.md"
	printf '# magic-coordinator\n' > "$rigWs/.local/agents/members/magic-coordinator/SKILL.md"
	printf 'rig\n' > "$rigRun/input/brief.md"
	printf -- '---\nsession-id: rigrun\nspawn-id: rigrun\nhost: %s\nstatus: spawn-succeeded\n---\n' "$rigHost" | rigOwnerSpawnPut rigrun
	touch -t 202001010000 "$rigRun/rigrun.spawn.md"
}
rigToolCall(){ ## arguments... -- the tool against this rig, rc in rigRc
	( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigDir" RIG_CURL_LOG="$rigDir/curl.log" \
		MDAT_DATA_ROOT="$rigData" MDAT_SPAWN_SANDBOX_ROOT="$rigRun" MDAT_SPAWN_SESSION_ID=rigrun MDAT_SPAWN_AGENT=rig-member \
		bash "$rigTool" "$@" ) > "$rigTmp/call.out" 2>&1
	rigRc=$?
}
rigToolCallAs(){ ## acting member, arguments... -- the tool as that member, rc in rigRc
	( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigDir" RIG_CURL_LOG="$rigDir/curl.log" \
		MDAT_DATA_ROOT="$rigData" MDAT_SPAWN_SANDBOX_ROOT="$rigRun" MDAT_SPAWN_SESSION_ID=rigrun MDAT_SPAWN_AGENT="$1" \
		bash "$rigTool" "${@:2}" ) > "$rigTmp/call.out" 2>&1
	rigRc=$?
}
rigSweep(){ ## result file -- the sweep against this rig, as a rig
	env -i MDAT_WORKSPACE_MODE=team-rig PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_LIB="$rigSweepLib" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			MDSC_CMD=rig ; . "$RIG_LIB" ; AgentsToolsSpawnSandboxSweep rig-sweep
		' > "$1" 2>&1
}
rigPurge(){ ## result file, rc in rigRc
	mkdir -p "$rigWs/.local/.cleanup" && printf 'junk\n' > "$rigWs/.local/.cleanup/junk.txt"
	( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT HOME="$rigTmp/home" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" \
		bash "$rigTool" --owner-cleanup-purge ) > "$1" 2>&1
	rigRc=$?
}
## The human-owner's answer, written where the tool reads it: the record's own ask, closed with the verdict he gave, in the one store both the live and the closed records are found in.
rigAnswer(){ ## record id, verdict (accept|reject|rework), his words (may be empty), answered by (default: his account)
	local answerAsk="rigask-$1" answerRecord="$rigWs/.local/agents/sessions/rigrun/undo/$1/record"
	mkdir -p "$rigWs/.local/agents/pending"
	printf -- '---\nstatus: reply-received\nowner: rig-member\nkind: undo\nverdict: %s%s\nanswered-by: %s\n---\n\n# Question asked\n\nthe prompt\n' \
		"$2" "${3:+ -- $3}" "${4:-URIGOWNER}" > "$rigWs/.local/agents/pending/$answerAsk.md"
	LC_ALL=C awk -v askLine="ask: $answerAsk" 'BEGIN { lineDone = 0 ; } index( $0, "ask: " ) == 1 { if ( ! lineDone ) { print askLine ; lineDone = 1 ; } ; next ; } { print ; } END { if ( ! lineDone ) { print askLine ; } ; }' \
		"$answerRecord" > "$answerRecord.new" && mv -f "$answerRecord.new" "$answerRecord"
}
rigRecord(){ ## the file as it stood, the file as the act left it, the live file -- record id in rigId
	printf '%s\n' "$1" > "$rigTmp/base.txt"
	printf '%s\n' "$2" > "$rigTmp/result.txt"
	printf '%s\n' "$2" > "$rigRun/output/live.txt"
	rigToolCall --undo-record file-write "$rigRun/output/live.txt" --base "$rigTmp/base.txt" --result "$rigTmp/result.txt" --session-id rigrun
	rigId="$( LC_ALL=C awk '/^RECORDED /{ print $2 ; exit ; }' "$rigTmp/call.out" )" || :
}

echo "-- 1. a record, and the hold it writes --"
rigNew record
rigRecord one two
rigAssert "a file act is recorded, and its state is open" \
	"$( LC_ALL=C awk '/^RECORDED /{ print ( $3 == "open" ? "open" : $3 ) ; exit ; }' "$rigTmp/call.out" )" "open"
rigAssert "the hold in the acting run's sandbox names that record" \
	"$( LC_ALL=C grep -c "^rigrun/$rigId\$" "$rigRun/undo.hold" 2>/dev/null || : )" 1
rigAssert "the record keeps the base the inverse puts back" \
	"$( [ -f "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/base" ] && printf '%s' "$(< "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/base")" || printf 'absent' )" "one"
rigAssert "the prompt it posted shows the act's change, and keeps the whole diff beside the record" \
	"$( LC_ALL=C grep -c -F 'What it changed' "$rigDir/post.1" 2> /dev/null ):$( LC_ALL=C grep -c -F -e '-one' "$rigDir/post.1" 2> /dev/null ):$( LC_ALL=C grep -c -F -e '+two' "$rigDir/post.1" 2> /dev/null ):$( [ -f "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/change.diff" ] && printf kept || printf absent )" "1:1:1:kept"
rigAssert "and a change short enough to show whole is not cut" \
	"$( LC_ALL=C grep -c -F 'The diff is cut here' "$rigDir/post.1" 2> /dev/null )" 0
rigNew samefile
rigRecord one one
rigAssert "an act whose result is its base shows no change, and still promises the undo -- the unchanged control" \
	"$( LC_ALL=C grep -c -F 'What it changed' "$rigDir/post.1" 2> /dev/null ):$( LC_ALL=C grep -c -F 'To undo it' "$rigDir/post.1" 2> /dev/null )" "0:1"

echo "-- 2. a kind outside the closed list --"
rigToolCall --undo-record not-a-kind anything --session-id rigrun
rigAssert "a kind that is no inverse is refused, and the kinds are named" \
	"$( LC_ALL=C grep -c 'is no inverse of this lane' "$rigTmp/call.out" ):$( LC_ALL=C grep -c 'file-write' "$rigTmp/call.out" )" "1:1"
rigAssert "and nothing is recorded" "$rigRc" 1

echo "-- 3. a kind the tree cannot run is recorded refused, and holds nothing --"
rigNew refuse
rigToolCall --undo-record item-trash dispatch-rig.md --session-id rigrun
rigAssert "the record says refused, and says why" \
	"$( LC_ALL=C awk '/^RECORDED /{ print $3 ; exit ; }' "$rigTmp/call.out" ):$( LC_ALL=C grep -c 'refused:' "$rigTmp/call.out" )" "refused:1"
rigAssert "a refused record writes no hold" "$( [ -f "$rigRun/undo.hold" ] && printf held || printf none )" "none"

echo "-- 4. the dry run --"
rigNew plan
rigRecord one two
rigToolCall --undo-plan "$rigId" --session-id rigrun
rigAssert "an unchanged file is ready, and its step is named" \
	"$( LC_ALL=C grep -c '^ready ' "$rigTmp/call.out" ):$( LC_ALL=C grep -c 'step AgentsUniversalHarness --intern-tool' "$rigTmp/call.out" )" "1:1"
printf 'three\n' > "$rigRun/output/live.txt"
rigToolCall --undo-plan "$rigId" --session-id rigrun
rigAssert "a file that moved is not ready, and the reason names it" \
	"$( LC_ALL=C grep -c '^not ready: the file has changed since the act' "$rigTmp/call.out" )" 1

echo "-- 5. the run --"
printf 'two\n' > "$rigRun/output/live.txt"
rigToolCall --undo-run "$rigId" --session-id rigrun
rigAssert "a run nobody answered is refused, and the file stays as the act left it" \
	"$rigRc:$( LC_ALL=C grep -c 'has no answer yet' "$rigTmp/call.out" ):$(< "$rigRun/output/live.txt")" "1:1:two"
printf 'two\n' > "$rigRun/output/live.txt"
rigAnswer "$rigId" reject
rigToolCall --undo-run "$rigId" --session-id rigrun
rigAssert "the base is put back" "$(< "$rigRun/output/live.txt")" "one"
rigAssert "the record closes as done, and the hold it made is released" \
	"$( AgentsToolsUndoFieldRig "$rigId" state ):$( [ -f "$rigRun/undo.hold" ] && printf held || printf released )" "done:released"
rigToolCall --undo-run "$rigId" --session-id rigrun
rigAssert "a second run takes no step twice" \
	"$( LC_ALL=C grep -c '^made' "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/steps" ):$( LC_ALL=C grep -c 'nothing to do' "$rigTmp/call.out" )" "1:1"

echo "-- 6. the purge --"
rigNew purge
rigRecord one two
rigToolCall --undo-purge "$rigId" --session-id rigrun
rigAssert "a purge with no answer is refused, and the record and its hold stand" \
	"$rigRc:$( AgentsToolsUndoFieldRig "$rigId" state ):$( [ -f "$rigRun/undo.hold" ] && printf held || printf released )" "1:open:held"
rigAnswer "$rigId" accept "" rig-member
rigToolCall --undo-purge "$rigId" --session-id rigrun
rigAssert "an answer that is not his is refused, and nothing is released" \
	"$rigRc:$( LC_ALL=C grep -c 'only the answer of the human-owner' "$rigTmp/call.out" )" "1:1"
rigAnswer "$rigId" reject
rigToolCall --undo-purge "$rigId" --session-id rigrun
rigAssert "his reject does not carry a purge" "$rigRc" 1
rigAnswer "$rigId" accept
rigToolCall --undo-purge "$rigId" --session-id rigrun
rigAssert "an accept closes the record, and the hold it made is released" \
	"$( AgentsToolsUndoFieldRig "$rigId" state ):$( [ -f "$rigRun/undo.hold" ] && printf held || printf released )" "accepted:released"

echo "-- 7. the rework --"
rigNew rework
rigRecord one two
rigAnswer "$rigId" rework "" 
rigToolCall --undo-rework "$rigId" --session-id rigrun
rigAssert "a rework with no words is no verdict, and nothing moves" \
	"$rigRc:$( AgentsToolsUndoFieldRig "$rigId" state )" "1:open"
rigAnswer "$rigId" rework "do it as a copy first, and tell me"
rigToolCall --undo-rework "$rigId" --session-id rigrun
rigAssert "his words are kept as he wrote them, and the record moves to rework-asked" \
	"$( AgentsToolsUndoFieldRig "$rigId" state ):$( AgentsToolsUndoFieldRig "$rigId" rework-text )" "rework-asked:do it as a copy first, and tell me"
rigAssert "and the hold stands, because the promise does" \
	"$( [ -f "$rigRun/undo.hold" ] && printf held || printf released )" "held"

echo "-- 8. a change too long to show whole says so, and names the whole one --"
rigNew cut
rigCutLineNo=1
: > "$rigTmp/base-long.txt" ; : > "$rigTmp/result-long.txt"
while [ "$rigCutLineNo" -le 200 ] ; do
	printf 'line %s\n' "$rigCutLineNo" >> "$rigTmp/base-long.txt"
	printf 'changed %s\n' "$rigCutLineNo" >> "$rigTmp/result-long.txt"
	rigCutLineNo=$(( rigCutLineNo + 1 ))
done
cp "$rigTmp/result-long.txt" "$rigRun/output/live.txt"
rigToolCall --undo-record file-write "$rigRun/output/live.txt" --base "$rigTmp/base-long.txt" --result "$rigTmp/result-long.txt" --session-id rigrun
rigId="$( LC_ALL=C awk '/^RECORDED /{ print $2 ; exit ; }' "$rigTmp/call.out" )" || :
rigCutLine="$( LC_ALL=C grep -m1 'The diff is cut here:' "$rigDir/post.1" 2> /dev/null )"
rigKeptTotal="$( LC_ALL=C wc -l < "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/change.diff" | LC_ALL=C tr -d ' ' )"
rigAssert "a change too long to show whole says how many of its lines are not shown, of how many, and where the whole one is kept" \
	"$( printf '%s' "$rigCutLine" | LC_ALL=C grep -c 'The diff is cut here:' ):$( printf '%s' "$rigCutLine" | LC_ALL=C grep -c 'change.diff' )" "1:1"
rigAssert "the count it names is the kept diff's own, and the post shows fewer than it holds" \
	"$( printf '%s' "$rigCutLine" | LC_ALL=C sed -n 's/.*of its \([0-9][0-9]*\) lines are not shown.*/\1/p' ):$([ "$( LC_ALL=C sed -n '/What it changed/,/^✂️/p' "$rigDir/post.1" 2> /dev/null | LC_ALL=C grep -c -e '^-' -e '^+' )" -lt "${rigKeptTotal:-0}" ] && printf fewer || printf not-fewer):$([ "${rigKeptTotal:-0}" -gt 60 ] && printf long || printf short)" "$rigKeptTotal:fewer:long"

echo "-- 9. the readers ask what the marker names --"
rigNew readers
printf 'rigrun/undo-record-that-is-not-there\n' > "$rigRun/undo.hold"
rigSweep "$rigTmp/sweep.out"
rigAssert "a hold naming no open record keeps the sandbox, and says which record it wanted" \
	"$( [ -f "$rigRun/input/brief.md" ] && printf kept || printf gone ):$( LC_ALL=C grep -c 'undo-record-that-is-not-there' "$rigTmp/sweep.out" )" "kept:1"
rigPurge "$rigTmp/purge.out"
rigAssert "the purge refuses, and names the record it cannot find" \
	"$rigRc:$( LC_ALL=C grep -c 'undo-record-that-is-not-there' "$rigTmp/purge.out" )" "1:1"
rm -f "$rigRun/undo.hold"
rigSweep "$rigTmp/sweep2.out"
rigAssert "a sandbox with no marker is still emptied" \
	"$( [ -f "$rigRun/input/brief.md" ] && printf present || printf gone )" "gone"

echo "-- 10. parts: one change, one record, one hold --"
rigNew parts
rigRecord one two
printf 'two\n' > "$rigRun/output/part-two.txt" ; printf 'two\n' > "$rigTmp/result-two.txt" ; printf 'one\n' > "$rigTmp/base-two.txt"
rigToolCall --undo-record file-write "$rigRun/output/part-two.txt" --base "$rigTmp/base-two.txt" --result "$rigTmp/result-two.txt" --session-id rigrun --change "$rigId"
rigAssert "a second act appended to the same change is its part 2" \
	"$rigRc:$( LC_ALL=C ls "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/parts" 2> /dev/null | LC_ALL=C tr '\n' ' ' )" "0:1 2 "
rigAssert "the change keeps one hold line, and its second part is one prompt in the same thread" \
	"$( LC_ALL=C grep -c . "$rigRun/undo.hold" 2> /dev/null ):$( LC_ALL=C grep -c '^chat.postMessage' "$rigDir/curl.log" 2> /dev/null )" "1:2"
rigAssert "each part keeps its own base and result" \
	"$(< "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/parts/2/base"):$(< "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/parts/2/result")" "one:two"
printf 'three\n' > "$rigRun/output/solo.txt" ; printf 'three\n' > "$rigTmp/result-solo.txt"
rigToolCall --undo-record file-write "$rigRun/output/solo.txt" --base "$rigTmp/base-two.txt" --result "$rigTmp/result-solo.txt" --session-id rigrun
rigSoloId="$( LC_ALL=C awk '/^RECORDED /{ print $2 ; exit ; }' "$rigTmp/call.out" )" || :
rigAssert "a record with no parts folder reads as one part, its own folder -- the fallback" \
	"$( ( MDSC_CMD=rig MDLT_ORIGIN="$MDLT_ORIGIN" MMDAPP="$rigWs" ; . "$rigPackage/sh-lib/undo/AgentsTools.UndoRecord.include" rig ; AgentsToolsUndoPartDirs "$rigWs/.local/agents/sessions/rigrun/undo/$rigSoloId" ) 2>&1 | LC_ALL=C tr '\t' ':' )" \
	"1:$rigWs/.local/agents/sessions/rigrun/undo/$rigSoloId"
rigToolCall --undo-plan "$rigId" --session-id rigrun
rigAssert "the plan names one step per part, each carrying its own part's key" \
	"$( LC_ALL=C grep -o -E '\[part [0-9]+[.][0-9]+\]' "$rigTmp/call.out" | LC_ALL=C tr '\n' ' ' )" "[part 1.1] [part 2.1] "
printf 'three\n' > "$rigRun/output/part-two.txt"
rigToolCall --undo-plan "$rigId" --session-id rigrun
rigAssert "a part whose own operands moved is named, and the change is still ready for its siblings" \
	"$( LC_ALL=C grep -c '^ready ' "$rigTmp/call.out" ):$( LC_ALL=C grep -c 'not ready: part 2: the file has changed since the act' "$rigTmp/call.out" )" "1:1"
printf 'two\n' > "$rigRun/output/part-two.txt"
rigAnswer "$rigId" reject
rigToolCall --undo-run "$rigId" --session-id rigrun
rigAssert "the run puts each part back, and records each step once under its part's key" \
	"$(< "$rigRun/output/live.txt"):$(< "$rigRun/output/part-two.txt"):$( LC_ALL=C awk -F'\t' '$1 == "made" { printf "%s ", $2 ; }' "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/steps" )" "one:one:1.1 2.1 "

echo "-- 11. the settle arm, its gate, and the epic's own path --"
rigNew settle
rigRecord one two
rigToolCall --undo-settle "$rigId" --by magic-coordinator --text "judged"
rigAssert "a member's own settle is refused, and no verdict is written" \
	"$rigRc:$( LC_ALL=C grep -c "an epic's judgement is magic-coordinator's alone" "$rigTmp/call.out" ):$( [ -f "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/verdict" ] && printf present || printf none )" "1:1:none"
rigToolCallNoMember(){ ## arguments... -- the tool under no member's session, rc in rigRc
	( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT -u MDAT_SPAWN_AGENT HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigDir" RIG_CURL_LOG="$rigDir/curl.log" \
		MDAT_DATA_ROOT="$rigData" MDAT_SPAWN_SANDBOX_ROOT="$rigRun" MDAT_SPAWN_SESSION_ID=rigrun \
		bash "$rigTool" "$@" ) > "$rigTmp/call.out" 2>&1
	rigRc=$?
}
rigToolCallNoMember --undo-settle "$rigId" --by magic-coordinator --text "judged"
rigAssert "a settle from no member's session is refused, so silence never settles" \
	"$rigRc:$( [ -f "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/verdict" ] && printf present || printf none )" "1:none"
rigToolCallAs magic-coordinator --undo-settle "$rigId" --by magic-coordinator --text "judged"
rigAssert "a change naming no epic item and feature id is refused" \
	"$rigRc:$( LC_ALL=C grep -c 'names no epic item and feature id' "$rigTmp/call.out" )" "1:1"
printf '# Rig epic\n\n## S13.19 The undo protocol\n\nStatus: running\n' > "$rigWs/epic-rig.md"
rigEpicSettle(){ ## record id, feature id, words
	( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigDir" RIG_CURL_LOG="$rigDir/curl.log" \
		MDAT_DATA_ROOT="$rigData" MDAT_SPAWN_SANDBOX_ROOT="$rigRun" MDAT_SPAWN_SESSION_ID=rigrun MDAT_SPAWN_AGENT=magic-coordinator \
		MDSC_CMD=rig RIG_EPIC="$rigWs/epic-rig.md" RIG_RECORD="$1" RIG_FEATURE="$2" RIG_WORDS="$3" bash -c '
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicEpic.include" rig
			AgentsToolsMagicEpicSettleChange "$RIG_EPIC" "$RIG_FEATURE" "$RIG_RECORD" "" "$RIG_WORDS"
		' ) > "$rigTmp/call.out" 2>&1
	rigRc=$?
}
rigEpicSettle "$rigId" S13.19 "judged by the epic"
rigAssert "the epic's own path keeps the pair on the change and lands the verdict" \
	"$rigRc:$( AgentsToolsUndoFieldRig "$rigId" epic ):$( AgentsToolsUndoFieldRig "$rigId" feature ):$( LC_ALL=C awk -F'\t' '{ printf "%s|%s|%s", $1, $2, $4 ; }' "$rigWs/.local/agents/sessions/rigrun/undo/$rigId/verdict" 2> /dev/null )" \
	"0:epic-rig.md:S13.19:settled|magic-coordinator|judged by the epic"
rigAssert "a change every part of which is settled closes settled, and its hold goes" \
	"$( AgentsToolsUndoFieldRig "$rigId" state ):$( [ -f "$rigRun/undo.hold" ] && printf held || printf released )" "settled:released"
rigEpicSettle "$rigId" S13.19 "judged again"
rigAssert "a second settle on a closed change does nothing, and says so" \
	"$rigRc:$( LC_ALL=C grep -c 'the change is settled already' "$rigTmp/call.out" )" "0:1"

echo "-- 12. every undo operation the help echoes stands in the manual --"
rigHelpInc="$rigPackage/sh-lib/help/Help.DistroAgentsTools.include"
## The manual is what `--help-syntax` reads and what each run's tool declaration is built from, so an operation absent from it cannot be found by either.
rigUndoOps="$( LC_ALL=C sed -n 's/^echo "📘 syntax: DistroAgentsTools\.fn\.sh \(--undo-[a-z-]*\).*/\1/p' "$rigHelpInc" | LC_ALL=C sort -u )"
[ -n "$rigUndoOps" ] || rigRefuse "no --undo-* syntax line was read from $rigHelpInc, so case 12 would pass on nothing"
rigAssert "the include's undo operations were read, one a line" "$( printf '%s\n' "$rigUndoOps" | LC_ALL=C tr '\n' ' ' )" "--undo-plan --undo-purge --undo-record --undo-rework --undo-run --undo-settle "
rigUndoMissing=""
for rigUndoOp in $rigUndoOps ; do
	LC_ALL=C grep -q -E "^📘 syntax: DistroAgentsTools\.fn\.sh ${rigUndoOp}( |$)" "$rigPackage/sh-lib/help/Help.DistroAgentsTools.help.md" || rigUndoMissing="$rigUndoMissing$rigUndoOp "
done
rigAssert "every one of them stands in the manual's roster" "$rigUndoMissing" ""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ UNDO RECORD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'UNDO_RECORD: OK (%d assertions, offline)\n' "$rigPassCount"
