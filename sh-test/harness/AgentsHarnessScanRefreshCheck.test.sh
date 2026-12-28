#!/usr/bin/env bash
## Check on the scan file of a work duty at each return of its conversation to its checkpoint (AgentsHarnessCheckpointScanFill, called by AgentsHarnessCheckpointRewindTo and AgentsHarnessCheckpointCodeRestart): a return takes the scan its routine declares again, keeps it as the wait does, and gives the whole of it as the end of the return's own input.
## Held with the real work-duty scan, the real wait and the return made through AgentsHarnessCheckpointIdleWait over a Wait that answers what the row says: an arrival that is no scan report, the pointer and kept view, a carried report, a keepalive, a failing scan, a long scan.
## Offline: a Slack-shaped fake curl logs and answers any call; every tree is this rig's own; the collect window of the scan is one second.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: the tool is not at the origin this workspace resolves: $MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessCheckpoint.decl.include ] || { echo "⛔ ERROR: the checkpoint include is not in the package: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/*/AgentsHarnessCheckpoint.decl.include -- refusing to report a result" >&2 ; exit 1 ; }
## A scan may start the control thread of a session of its rig that is not finished: the rig ends it.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || { echo "⛔ ERROR: the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || { echo "⛔ ERROR: the rig's fixture that writes the stores through their owners is missing from the package: sh-test/check-fixtures/rig-owner-writes.include.sh -- refusing to report a result" >&2 ; exit 1 ; }
rigTmp="$( rigTempDir AgentsHarnessScanRefreshCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; chmod -R u+rwx -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/work-duty.curl.stub.sh" "$rigTmp/bin/curl" || { echo "⛔ ERROR: the fake curl fixture is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
chmod +x "$rigTmp/bin/curl"
export PATH="$rigTmp/bin:$PATH"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigWorkspace="$rigTmp/ws" rigDataDir="$rigTmp/data" rigHomeDir="$rigTmp/home"
rigOwnerWs="$rigWorkspace" rigOwnerData="$rigDataDir" rigOwnerHome="$rigHomeDir"
mkdir -p "$rigWorkspace/.local/.agents" "$rigWorkspace/.local/agents/members/magic-coordinator" "$rigHomeDir" "$rigTmp/scratch" "$rigTmp/store" "$rigTmp/out"
## The rig's own workspace has a source folder: the context of the tool is detected from it.
rigCopyTree "$MDLT_ORIGIN" "$rigWorkspace/source" || { echo "⛔ ERROR: the rig's source copy could not be made -- refusing to report a result" >&2 ; exit 1 ; }
printf '# magic-coordinator\n' > "$rigWorkspace/.local/agents/members/magic-coordinator/SKILL.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigWorkspace/.local/.agents/magic-team.agent.env"
rigItemWrite(){ ## the word the running item's title ends with
	printf -- '---\ntype: dispatch\nowner: magic-coordinator\nstatus: dispatch-started\ntokens: in=1 cache-read=2 cache-write=3 out=4\n---\n\n# Rig running item %s\n' "$1" | rigOwnerBoardPut running task-rig-running.md || { echo "⛔ ERROR: the running item of the rig could not be written -- refusing to report a result" >&2 ; exit 1 ; }
}
rigItemWrite RIGSETTLE
rigRun="rig-scan-refresh-run"
## The spawn record names the duty routine, so the harness knows the run for a duty and finds the scan its routine declares.
printf -- '---\nspawn-id: %s\nsession-id: %s\nroutine: magic-team.work-duty.routine.md\nstatus: spawn-started\n---\n\n# Spawn session: %s\n' "$rigRun" "$rigRun" "$rigRun" | rigOwnerSpawnPut "$rigRun" || { echo "⛔ ERROR: the spawn record of the rig could not be written -- refusing to report a result" >&2 ; exit 1 ; }
rigFile="$rigTmp/sandbox/input/$rigRun/input-scan.md"
rigOldHead='# Work duty input scan: magic-coordinator, taken 2020-01-01 00:00 +0000'
## The sandbox as the spawner leaves it: the scan of the start in the run's own folder of input/, the file and that folder with no write bit.
mkdir -p "$rigTmp/sandbox/input/$rigRun"
printf '%s\n\nRIG-OLD-SCAN the scan of the start\n' "$rigOldHead" > "$rigFile"
chmod -R a-w "$rigTmp/sandbox/input/$rigRun"

rigSandboxOn=""
rigEnv(){ ## the environment of a spawned duty's harness, and of the wait it makes; the sandbox is in it once rigSandboxOn is set
	env -i HOME="$rigHomeDir" PATH="$PATH" MMDAPP="$rigWorkspace" MDLT_ORIGIN="$rigWorkspace/source" MDLT_OPTION="--run-from-path $rigWorkspace/source" MDAT_DATA_ROOT="$rigDataDir" MDAT_SKILLSET_ROOT="$rigWorkspace/source/myx/myx.distro-agents/skillset/magic-team" \
		MDAT_SPAWN_SESSION_ID="$rigRun" MDAT_SPAWN_AGENT=magic-coordinator ${rigSandboxOn:+MDAT_SPAWN_SANDBOX_ROOT="$rigTmp/sandbox"} MDAT_WAIT_REMIND=off RIG_SCENARIO="$rigTmp" RIG_SCRATCH="$rigTmp/scratch" RIG_STORE="$rigTmp/store" RIG_OUT="$rigTmp/out" "$@"
}
rigWait(){ ## result name, the mode words (optional) -- one read of the scan as a source of the Wait, as the duty's idle wait makes it
	## A wait keeps when it last looked at a source and leaves the scan alone inside its TTL: these waits follow one another, so each looks afresh.
	[ -z "${2:-}" ] || rm -f "$rigWorkspace/.local/agents/sessions/$rigRun/wait/probed" 2> /dev/null
	( cd "$rigWorkspace" && rigEnv python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigWorkspace/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member magic-coordinator --wait-source scan:work-duty ${2:+$2} --wait-timeout 0 ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null 4> /dev/null
}
## What the return runs: the checkpoint include with the harness's own words stubbed, over this rig's store and scratch folder. Its calls come in RIG_CALLS.
cat > "$rigTmp/return.sh" << 'RIG_RETURN'
harnessWarn="" harnessOff="" harnessDim="" harnessValue="" HARNESS_SELF_NAME=rig harnessMcpToolsJson="" harnessSystemText="s" harnessAgent=magic-coordinator harnessSessionId="" harnessScratch="$RIG_SCRATCH"
harnessMessages=( "first" ) harnessPrompt=T harnessCheckpointTask=T
AgentsHarnessSpawn(){ case "$1" in ""|*[!A-Za-z0-9._-]*) return 1 ;; esac ; return 0 ; }
## The run of this rig is a work duty: the stand-in above keeps the file of AgentsHarnessWorkDuty from loading, so it is given here.
AgentsHarnessWorkDuty(){ return 0 ; }
## The gate of the file this stand-in replaces: defined, so the guarded load leaves the stand-in as it is.
AgentsHarnessContext(){ : ; }
AgentsToolsSessionTranscriptLoop(){ : ; }
AgentsHarnessContextBegin(){ : ; } ; AgentsToolsSessionTranscriptLoopHarnessRewind(){ : ; } ; AgentsWireUserRecord(){ printf '%s' "$1" ; } ; AgentsWireInitMessages(){ harnessMessages=( "init" ) ; }
## The gate of the file this stand-in replaces: defined, so the guarded load leaves the stand-in as it is.
AgentsHarnessWait(){ : ; }
## The gate of the file this stand-in replaces: defined, so the guarded load leaves the stand-in as it is.
AgentsHarnessRun(){ : ; }
AgentsHarnessAccess(){ : ; }
AgentsHarnessActivityWrite(){ : ; } ; AgentsHarnessReply(){ harnessReply="$2" ; } ; AgentsHarnessSessionKey(){ printf k ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessCheckpoint.decl.include
harnessCheckpointDir="$RIG_STORE"
eval "$RIG_CALLS"
RIG_RETURN
rigQuietResult='WAIT-RESULT: TIMEOUT (270s) NEXT: run --idle-wait, if you are waiting for new work or a dismissal'
rigReturn(){ ## result name, the Wait's answer (| for a newline), the arguments of the idle wait -- the idle wait of a duty over a Wait that answers so; the text it gave the model is in out/<name>.text; its status is returned
	rm -f "$rigTmp/store"/snapshots
	( cd "$rigWorkspace" && rigEnv RIG_CALLS='AgentsHarnessToolWait(){ printf "%s\n" "'"$2"'" | LC_ALL=C tr "|" "\n" ; } ; AgentsHarnessCheckpointSnapshotTake armed count ; harnessMessages+=( "work" ) ; AgentsHarnessCheckpointIdleWait '"$3"' ; printf "%s" "${harnessMessages[1]}" > "$RIG_OUT/'"$1"'.text" ; printf "%s" "${#harnessMessages[@]}" > "$RIG_OUT/'"$1"'.count"' python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 240 -- bash -e "$rigTmp/return.sh" ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null 4> /dev/null
}

## A scan keeps state on its first runs, so its report differs between them: the rig waits, with no sandbox, until a wait finds nothing new.
rigSettled=no
for rigSettleNo in 1 2 3 4 5 6 ; do
	rigWait settle$rigSettleNo ""
	[ "$( LC_ALL=C sed -n '/^WAIT-RESULT: /{s/^WAIT-RESULT: \([A-Z]*\).*/\1/p;q;}' "$rigTmp/settle$rigSettleNo.out" )" != TIMEOUT ] || { rigSettled=yes ; break ; }
done
[ "$rigSettled" = yes ] || { echo "⛔ ERROR: the scan of the rig did not settle in six waits -- refusing to report a result" >&2 ; exit 1 ; }
rigWaitMode="--wait-default --wait-session-id $rigRun"
## The session has a stored wait that has read the scan, as a duty's has before it returns.
rigWait prime "$rigWaitMode"
rigSandboxOn=yes
rigAssert "control: the file holds the scan of the start before any return"  "$( grep -c -F -e 'RIG-OLD-SCAN' "$rigFile" 2> /dev/null || : ):$( head -n 1 "$rigFile" )" "1:$rigOldHead"

echo "-- a return on a message of the floor takes the scan again --"
## The board changes after the file was written, as it does during a duty's cycle: the new line is in no file and no pointer yet.
rigItemWrite RIGNEWONE
touch "$rigTmp/arrival.mark"
rigMinuteBefore="$( date '+%Y-%m-%d %H:%M %z' )"
rigReturn floor "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-MESSAGE a message of the session floor|NEXT: go on" "- scan:work-duty" ; rigFloorRc=$?
rigMinuteAfter="$( date '+%Y-%m-%d %H:%M %z' )"
{ IFS= read -r rigFloorCount ; } 2> /dev/null < "$rigTmp/out/floor.count" || :
rigAssert "the return was made: the conversation is cut back to the checkpoint and holds the arrival once"  "$rigFloorRc:$rigFloorCount:$( [[ "$( cat "$rigTmp/out/floor.text" 2> /dev/null )" == *'RIG-FLOOR-MESSAGE'* ]] && printf yes || printf no )" "0:2:yes"
rigAssert "the run's scan file is newer than the arrival"                                  "$( [ "$rigFile" -nt "$rigTmp/arrival.mark" ] && printf newer || printf older )" newer
rigAssert "it holds what the board holds now, and no longer the scan of the start"         "$( grep -c -F -e 'Rig running item RIGNEWONE' "$rigFile" 2> /dev/null || : ):$( grep -c -F -e 'RIG-OLD-SCAN' "$rigFile" 2> /dev/null || : )" "1:0"
rigAssert "its heading holds the present minute, and not the start's"                      "$( case "$( head -n 1 "$rigFile" )" in ("# Work duty input scan: magic-coordinator, taken $rigMinuteBefore"|"# Work duty input scan: magic-coordinator, taken $rigMinuteAfter") printf yes ;; (*) printf no ;; esac )" yes
rigAssert "the text names the file, says it was taken for this cycle, and that it is the current picture, not the start task"  "$( [[ "$( cat "$rigTmp/out/floor.text" 2> /dev/null )" == *"Your scan file, $rigFile, was taken just now for this cycle"* ]] && printf yes || printf no ):$( [[ "$( cat "$rigTmp/out/floor.text" 2> /dev/null )" == *'It, not your start task, is your current picture.'* ]] && printf yes || printf no )" yes:yes
rigAssert "the text says what the arrival is, and the arrival comes after it"               "$( [[ "$( cat "$rigTmp/out/floor.text" 2> /dev/null )" == *'then act on what arrived. What arrived:'* ]] && printf yes || printf no ):$( awk '/What arrived:$/ { arrivedSeen = 1 ; next ; } arrivedSeen && /RIG-FLOOR-MESSAGE/ { messageFound = 1 ; } END { print messageFound + 0 ; }' "$rigTmp/out/floor.text" 2> /dev/null )" yes:1
rigAssert "no token of the text is left in it"                                              "$( [[ "$( cat "$rigTmp/out/floor.text" 2> /dev/null )" == *'{{scan-state}}'* ]] && printf yes || printf no )" no
rigTail(){ ## result name -- the scan block the text ends with, after its heading line and the blank line below it
	awk '/^## Your scan file/ { blockFound = 1 ; getline ; next ; } blockFound { print ; }' "$rigTmp/out/$1.text" 2> /dev/null
}
rigAssert "the text ends with one heading that gives the time of the scan, and no heading stands before it"                  "$( LC_ALL=C grep -c '^## Your scan file, taken [0-9-]* [0-9:]* [+-][0-9]*$' "$rigTmp/out/floor.text" 2> /dev/null || : ):$( awk '/^## Your scan file/ { headingSeen = 1 ; } headingSeen { next ; } /^## / { headingCount++ ; } END { print headingCount + 0 ; }' "$rigTmp/out/floor.text" 2> /dev/null )" "1:0"
rigAssert "under it is the file, whole, and the line that says all of it is shown"              "$( rigTail floor | LC_ALL=C sed -n "1,$(( $( wc -l < "$rigFile" ) ))p" | cksum ):$( rigTail floor | grep -c -F -- 'is in '"$rigFile"' -- all of it is shown above ...' || : )" "$( cksum < "$rigFile" ):1"
rigAssert "the board's line is in the lines given"                                          "$( rigTail floor | grep -c 'Rig running item RIGNEWONE' || : )" 1
printf '  measured: the report is %s bytes in %s lines, and the input of this return is %s bytes\n' "$(( $( wc -c < "$rigFile" ) ))" "$(( $( wc -l < "$rigFile" ) ))" "$(( $( wc -c 2> /dev/null < "$rigTmp/out/floor.text" ) ))"
printf '  measured: the scan of the return took %ss\n' "$( LC_ALL=C sed -n '/scan work-duty taken for this return in [0-9]* s/{s/.*scan work-duty taken for this return in \([0-9]*\) s.*/\1/p;q;}' "$rigTmp/floor.err" )"
echo "-- the pointer and the kept view are the fresh report's --"
rigPointerNow="$( export MMDAPP="$rigWorkspace" MDLT_ORIGIN="$rigWorkspace/source" ; . "$rigWorkspace/source/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionChat.decl.include || exit 99 ; AgentsToolsSessionChatPointer "$rigRun" scan:work-duty:magic-coordinator 2> /dev/null )"
rigAssert "the pointer of the scan is the sum of the report the file holds"                 "$( [ -n "$rigPointerNow" ] && [ "$rigPointerNow" = "$( export MMDAPP="$rigWorkspace" MDLT_ORIGIN="$rigWorkspace/source" ; . "$rigWorkspace/source/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InputScanDef.decl.include || exit 99 ; AgentsToolsInputScanReportSum "$rigFile" "$rigRun" 2> /dev/null )" ] && printf same || printf differs )" same
rigKept="$rigWorkspace/.local/agents/sessions/$rigRun/scan-view.work-duty.magic-coordinator"
( export MMDAPP="$rigWorkspace" MDLT_ORIGIN="$rigWorkspace/source"
	. "$rigWorkspace/source/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InputScanDef.decl.include || exit 99
	AgentsToolsInputScanReportView "$rigFile" "$rigRun" 2> /dev/null ) > "$rigTmp/view.txt"
rigAssert "the kept view is the view of the report the file holds"                          "$( [ -f "$rigKept" ] || { printf none ; exit 0 ; } ; cmp -s "$rigTmp/view.txt" "$rigKept" && printf same || printf differs )" same
rigWait next "$rigWaitMode"
rigAssert "the idle wait that follows does not return on the scan: TIMEOUT"                 "$( LC_ALL=C sed -n '/^WAIT-RESULT: /{s/^WAIT-RESULT: \([A-Z]*\).*/\1/p;q;}' "$rigTmp/next.out" )" TIMEOUT
rigItemWrite RIGNEWFOUR
rigReturn second "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-SECOND a later message|NEXT: go on" "- scan:work-duty"
rigAssert "a second return holds the newer report, and not the first's board line"           "$( rigTail second | grep -c 'Rig running item RIGNEWFOUR' || : ):$( rigTail second | grep -c 'Rig running item RIGNEWONE' || : ):$( grep -c '^## Your scan file' "$rigTmp/out/second.text" 2> /dev/null || : )" "1:0:1"

echo "-- a return that carries a scan report from the same wait takes no second scan --"
rigItemWrite RIGNEWTWO
rigSumCarried="$( cksum < "$rigFile" )"
rigReturn carried "WAIT-RESULT: RECEIVED|# arrived on: scan:work-duty|# --- what that source holds now follows ---|# Work duty input scan: magic-coordinator, taken 2026-01-01 00:00 +0000|RIG-CARRIED-REPORT line|# --- end ---|NEXT: go on" "- scan:work-duty" ; rigCarriedRc=$?
rigAssert "the return was made with the arrival"                                             "$rigCarriedRc:$( [[ "$( cat "$rigTmp/out/carried.text" 2> /dev/null )" == *'RIG-CARRIED-REPORT'* ]] && printf yes || printf no )" "0:yes"
rigAssert "the file holds the same bytes: no second scan, the board's new line is not in it"         "$( [ "$( cksum < "$rigFile" )" = "$rigSumCarried" ] && printf same || printf differs ):$( grep -c -F -e 'Rig running item RIGNEWTWO' "$rigFile" 2> /dev/null || : )" "same:0"
rigAssert "the text says the file holds the scan that came with the arrival, and names it"   "$( [[ "$( cat "$rigTmp/out/carried.text" 2> /dev/null )" == *"Your scan file, $rigFile, holds the scan that came with this arrival, taken in the same wait."* ]] && printf yes || printf no )" yes
rigAssert "and it carries the scan no second time: no heading of the scan block"             "$( grep -c '^## Your scan file' "$rigTmp/out/carried.text" 2> /dev/null || : )" 0

echo "-- a keepalive takes no scan whatever the age of the file, and an arrival with an old file takes one --"
touch "$rigFile"
rigSumQuiet="$( cksum < "$rigFile" )"
rigReturn quiet "$rigQuietResult" "- scan:work-duty" ; rigQuietRc=$?
rigAssert "the keepalive return was made, and the file was not written"                       "$rigQuietRc:$( [[ "$( cat "$rigTmp/out/quiet.text" 2> /dev/null )" == *'made its keepalive round'* ]] && printf yes || printf no ):$( [ "$( cksum < "$rigFile" )" = "$rigSumQuiet" ] && printf same || printf differs )" "0:yes:same"
rigAssert "the text names the file, says it is unchanged since the time in its first line, and carries no scan"  "$( [[ "$( cat "$rigTmp/out/quiet.text" 2> /dev/null )" == *"Your scan file, $rigFile, is unchanged since the time in its first line, so no new scan was taken."* ]] && printf yes || printf no ):$( grep -c '^## Your scan file' "$rigTmp/out/quiet.text" 2> /dev/null || : )" yes:0
rigAssert "it keeps the keepalive's own words: nothing to redo, call the idle wait again"       "$( [[ "$( cat "$rigTmp/out/quiet.text" 2> /dev/null )" == *'Do not redo that work. Call --idle-wait again to keep waiting.'* ]] && printf yes || printf no )" yes
touch -t 202001010000 "$rigFile"
touch "$rigTmp/arrival.mark"
rigSumQuietold="$( cksum < "$rigFile" )"
rigReturn quietold "$rigQuietResult" "- scan:work-duty" ; rigQuietoldRc=$?
rigAssert "a file written long before: the keepalive still takes no scan, and the file holds the same bytes"  "$rigQuietoldRc:$( [ "$( cksum < "$rigFile" )" = "$rigSumQuietold" ] && printf same || printf differs ):$( [ "$rigFile" -nt "$rigTmp/arrival.mark" ] && printf newer || printf older )" "0:same:older"
rigAssert "and its text says the file is unchanged, carries no scan, and keeps its own words"    "$( [[ "$( cat "$rigTmp/out/quietold.text" 2> /dev/null )" == *"Your scan file, $rigFile, is unchanged since the time in its first line, so no new scan was taken."* ]] && printf yes || printf no ):$( grep -c '^## Your scan file' "$rigTmp/out/quietold.text" 2> /dev/null || : ):$( [[ "$( cat "$rigTmp/out/quietold.text" 2> /dev/null )" == *'Do not redo that work. Call --idle-wait again to keep waiting.'* ]] && printf yes || printf no )" yes:0:yes
rigReturn oldarrival "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-OLD an arrival after a long quiet|NEXT: go on" "- scan:work-duty" ; rigOldarrivalRc=$?
rigAssert "an arrival with the same old file takes the scan, and the file holds the board's new line"  "$rigOldarrivalRc:$( grep -c -F -e 'Rig running item RIGNEWTWO' "$rigFile" 2> /dev/null || : ):$( [ "$rigFile" -nt "$rigTmp/arrival.mark" ] && printf newer || printf older )" "0:1:newer"
rigAssert "and its text says it was taken just now, and carries the scan"                  "$( [[ "$( cat "$rigTmp/out/oldarrival.text" 2> /dev/null )" == *"was taken just now for this cycle"* ]] && printf yes || printf no ):$( rigTail oldarrival | grep -c 'Rig running item RIGNEWTWO' || : )" yes:1

echo "-- a scan that fails leaves the old file, and the return is made --"
rigItemWrite RIGNEWTHREE
touch -t 202001010000 "$rigFile"
rigSumFailed="$( cksum < "$rigFile" )"
## A board state that cannot be read is an error in the scan's result, and the scan exits non-zero.
chmod 000 "$rigDataDir/board/running"
rigReturn failed "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-AGAIN a second message|NEXT: go on" "- scan:work-duty" ; rigFailedRc=$?
chmod 755 "$rigDataDir/board/running"
{ IFS= read -r rigFailedCount ; } 2> /dev/null < "$rigTmp/out/failed.count" || :
rigAssert "the return was made, with the arrival"                                              "$rigFailedRc:$rigFailedCount:$( [[ "$( cat "$rigTmp/out/failed.text" 2> /dev/null )" == *'RIG-FLOOR-AGAIN'* ]] && printf yes || printf no )" "0:2:yes"
rigAssert "the old file stays, byte for byte"                                                  "$( [ "$( cksum < "$rigFile" )" = "$rigSumFailed" ] && printf same || printf differs )" same
rigAssert "the text says in one line that the scan could not be taken and the file is the old one" "$( grep -c -F "The scan could not be taken, so your scan file, $rigFile, is the old one: its first line gives when it was taken." "$rigTmp/out/failed.text" 2> /dev/null || : )" 1
rigAssert "and does not say it was taken just now, and carries no scan"                         "$( [[ "$( cat "$rigTmp/out/failed.text" 2> /dev/null )" == *'was taken just now'* ]] && printf yes || printf no ):$( grep -c '^## Your scan file' "$rigTmp/out/failed.text" 2> /dev/null || : )" no:0

echo "-- a long scan is carried whole --"
## Many running items make the report longer than the cut of a long tool result, which is no part of a return's input.
rigBulk=1
while [ "$rigBulk" -le 100 ] ; do
	printf -- '---\ntype: dispatch\nowner: magic-coordinator\nstatus: dispatch-started\ntokens: in=1 cache-read=2 cache-write=3 out=4\n---\n\n# Rig bulk item %s with a title that fills a line of the board section so the report grows by bytes as well as by lines\n' "$rigBulk" | rigOwnerBoardPut running "task-rig-bulk-$rigBulk.md" || { echo "⛔ ERROR: a bulk item of the rig could not be written -- refusing to report a result" >&2 ; exit 1 ; }
	rigBulk=$(( rigBulk + 1 ))
done
rigReturn bulk "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-BULK a bulk message|NEXT: go on" "- scan:work-duty"
rigBulkLines="$(( $( wc -l < "$rigFile" ) ))"
rigAssert "the file holds more than 200 lines, and more bytes than the reply layer's cut"       "$( [ "$rigBulkLines" -gt 200 ] && [ "$(( $( wc -c < "$rigFile" ) ))" -gt 4096 ] && printf yes || printf "no:$rigBulkLines" )" yes
rigAssert "the input carries all of it, whole, and says so"                                      "$( rigTail bulk | LC_ALL=C sed -n "1,${rigBulkLines}p" | cksum ):$( rigTail bulk | grep -c -x -F -- '... KEPT: the whole scan, '"$(( $( wc -c < "$rigFile" ) ))"' bytes in '"$rigBulkLines"' lines, is in '"$rigFile"' -- all of it is shown above ...' || : )" "$( cksum < "$rigFile" ):1"
printf '  measured: the report is %s bytes in %s lines, the input of the return is %s bytes, about %s tokens at four bytes to a token\n' "$(( $( wc -c < "$rigFile" ) ))" "$rigBulkLines" "$(( $( wc -c 2> /dev/null < "$rigTmp/out/bulk.text" ) ))" "$(( $( wc -c 2> /dev/null < "$rigTmp/out/bulk.text" ) / 4 ))"
rm -f "$rigDataDir"/board/running/task-rig-bulk-*.md

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS SCAN REFRESH CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_SCAN_REFRESH: OK (%d assertions, offline)\n' "$rigPassCount"
