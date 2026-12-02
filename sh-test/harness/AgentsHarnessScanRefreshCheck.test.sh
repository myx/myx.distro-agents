#!/usr/bin/env bash
## Behavioural check on the scan file of a work duty at each return of its conversation to its checkpoint (AgentsHarnessScanFill, sh-lib/harness/AgentsHarnessCheckpoint.include,
## called by AgentsHarnessRewindTo and AgentsHarnessCodeRestart). The wait writes the run's input-scan.md only where the scan's report changed, so after a return on a message
## the file could be hours old. A return now takes the scan the routine declares again, through the scan's own operation, keeps it as the wait does, and gives the whole of it (up to 300000 bytes)
## as the end of the return's own input, so the cycle opens on a short new input after the cached prefix. Held, with the real work-duty scan, the real wait, and the return made
## through AgentsHarnessIdleWait over a Wait that answers what the row says:
##   1. a return on an arrival that is no scan report (a message of the floor): the run's scan file is newer than the arrival, holds what the board holds now, and its heading holds the
##      present minute and not the start's. The text names the file and says it was taken for this cycle
##      The text ends with a heading that gives the time of the scan and the scan, whole, which is the file's own text
##   2. the session's pointer and kept view are that fresh report's, so the next wait on the scan does not return on it as news. A second return holds the newer report
##   3. a return that carries a scan report taken in the same wait takes no second scan and gives none a second time: the file is as it was, and the text says the arrival holds it
##   4. a keepalive return, nothing arrived, takes no scan and carries none, whatever the age of the file, and says the file is unchanged. An arrival with an old file takes the scan and carries it
##   5. a scan that fails: the return is made, the old file stays, nothing is carried, and the text says so in one line
##   6. a scan of more than 200 lines and more than the 4096 bytes of the reply layer's cut: the input carries all of it, and says all of it is shown
## Offline: a Slack-shaped fake curl logs and answers any call; every tree is this rig's own; the collect window of the scan is one second.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigHere/harness/AgentsHarnessCheckpoint.include" ] || rigRefuse "the checkpoint include is not in the package: $rigHere/harness/AgentsHarnessCheckpoint.include"
## A scan may start the control thread of a session of its rig that is not finished: the rig ends it.
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's fixture that writes the stores through their owners is missing from the package: sh-test/check-fixtures/rig-owner-writes.include.sh"
rigTmp="$( rigTempDir AgentsHarnessScanRefreshCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; chmod -R u+rwx -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigW="$rigTmp/ws" rigD="$rigTmp/data" rigH="$rigTmp/home"
rigOwnerWs="$rigW" rigOwnerData="$rigD" rigOwnerHome="$rigH"
mkdir -p "$rigW/.local/.agents" "$rigW/.local/agents/spawned/rig" "$rigW/.local/agents/members/magic-coordinator" "$rigH" "$rigTmp/scratch" "$rigTmp/store" "$rigTmp/out"
## The rig's own workspace has a source folder: the context of the tool is detected from it.
rigCopyTree "${rigHere%/myx/myx.distro-agents/sh-lib}" "$rigW/source" || rigRefuse "the rig's source copy could not be made"
printf '# magic-coordinator\n' > "$rigW/.local/agents/members/magic-coordinator/SKILL.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigW/.local/.agents/magic-team.agent.env"
rigItemWrite(){ ## the word the running item's title ends with
	printf -- '---\ntype: dispatch\nowner: magic-coordinator\nstatus: dispatch-started\ntokens: in=1 cache-read=2 cache-write=3 out=4\n---\n\n# Rig running item %s\n' "$1" | rigOwnerBoardPut running task-rig-running.md || rigRefuse "the running item of the rig could not be written"
}
rigItemWrite RIGSETTLE
rigRun="rig-scan-refresh-run"
rigSkills="$rigW/source/myx/myx.distro-agents/skillset/magic-team"
## The spawn record names the duty routine, so the harness knows the run for a duty and finds the scan its routine declares.
printf -- '---\nspawn-id: %s\nsession-id: %s\nroutine: magic-team.work-duty.routine.md\nstatus: spawn-started\n---\n\n# Spawn session: %s\n' "$rigRun" "$rigRun" "$rigRun" > "$rigW/.local/agents/spawned/rig/$rigRun.spawn.md"
rigSandbox="$rigTmp/sandbox"
rigFile="$rigSandbox/input/$rigRun/input-scan.md"
rigOldHead='# Work duty input scan: magic-coordinator, taken 2020-01-01 00:00 +0000'
## The sandbox as the spawner leaves it: the scan of the start in the run's own folder of input/, the file and that folder with no write bit.
mkdir -p "$rigSandbox/input/$rigRun"
printf '%s\n\nRIG-OLD-SCAN the scan of the start\n' "$rigOldHead" > "$rigFile"
chmod -R a-w "$rigSandbox/input/$rigRun"

rigSandboxOn=""
rigEnv(){ ## the environment of a spawned duty's harness, and of the wait it makes; the sandbox is in it once rigSandboxOn is set
	env -i HOME="$rigH" PATH="$PATH" MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source" MDLT_OPTION="--run-from-path $rigW/source" MDAT_DATA_ROOT="$rigD" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDAT_SPAWN_SESSION_ID="$rigRun" MDAT_SPAWN_AGENT=magic-coordinator ${rigSandboxOn:+MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox"} MDAT_WAIT_REMIND=off RIG_SCRATCH="$rigTmp/scratch" RIG_STORE="$rigTmp/store" RIG_OUT="$rigTmp/out" "$@"
}
rigWait(){ ## result name, the mode words (optional) -- one read of the scan as a source of the Wait, as the duty's idle wait makes it
	local waitRc=0
	## A wait for a session keeps when it last looked at a source and leaves the scan alone inside its TTL: these waits come one after another, so each looks afresh.
	[ -z "${2:-}" ] || rm -f "$rigW/.local/agents/sessions/$rigRun/wait/probed" 2> /dev/null
	( cd "$rigW" && rigEnv python3 -I -B "$rigTest/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigW/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member magic-coordinator --wait-source scan:work-duty ${2:+$2} --wait-timeout 0 ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null 4> /dev/null || waitRc=$?
	printf '%s' "$waitRc" > "$rigTmp/$1.rc"
}
rigResult(){ ## result name -- the outcome word of its WAIT-RESULT line, or none
	local resultWord
	resultWord="$( LC_ALL=C sed -n 's/^WAIT-RESULT: \([A-Z]*\).*/\1/p' "$rigTmp/$1.out" | head -1 )"
	printf '%s' "${resultWord:-none}"
}
## What the return runs: the checkpoint include with the harness's own words stubbed, over this rig's store and scratch folder. Its calls come in RIG_CALLS.
cat > "$rigTmp/return.sh" << 'RIG_RETURN'
harnessWarn="" harnessOff="" harnessDim="" harnessValue="" harnessSelfName=rig harnessMcpToolsJson="" harnessSystemText="s" harnessAgent=magic-coordinator harnessSessionId="" harnessScratch="$RIG_SCRATCH"
harnessMessages=( "first" ) harnessPrompt=T harnessCheckpointTask=T
AgentsHarnessBareName(){ case "$1" in ""|*[!A-Za-z0-9._-]*) return 1 ;; esac ; return 0 ; }
AgentsHarnessContextBegin(){ :; } ; AgentsTranscriptHarnessRewind(){ :; } ; AgentsWireUserRecord(){ printf '%s' "$1" ; } ; AgentsWireInitMessages(){ harnessMessages=( "init" ) ; }
AgentsHarnessActivityWrite(){ :; } ; AgentsHarnessReply(){ harnessReply="$2" ; } ; AgentsHarnessSessionKey(){ printf k ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessCheckpoint.include"
harnessCheckpointDir="$RIG_STORE"
eval "$RIG_CALLS"
RIG_RETURN
rigQuietResult='WAIT-RESULT: TIMEOUT (270s) NEXT: run --idle-wait, if you are waiting for new work or a dismissal'
rigReturn(){ ## result name, the Wait's answer (| for a newline), the arguments of the idle wait -- the idle wait of a duty over a Wait that answers so, the text it gave the model in out/<name>.text
	local returnRc=0 returnCalls
	returnCalls='AgentsHarnessToolWait(){ printf "%s\n" "'"$2"'" | tr "|" "\n" ; } ; AgentsHarnessSnapshotTake armed count ; harnessMessages+=( "work" ) ; AgentsHarnessIdleWait '"$3"' ; printf "%s" "${harnessMessages[1]}" > "$RIG_OUT/'"$1"'.text" ; printf "%s" "${#harnessMessages[@]}" > "$RIG_OUT/'"$1"'.count"'
	rm -f "$rigTmp/store"/snapshots
	( cd "$rigW" && rigEnv RIG_CALLS="$returnCalls" python3 -I -B "$rigTest/check-fixtures/rig-exec.py" --alarm 240 -- bash -e "$rigTmp/return.sh" ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null 4> /dev/null || returnRc=$?
	printf '%s' "$returnRc" > "$rigTmp/$1.rc"
}
rigText(){ ## result name -- what the model was given
	cat "$rigTmp/out/$1.text" 2> /dev/null || :
}
rigIn(){ ## text, needle -- yes where the text holds the needle
	case "$1" in
		*"$2"*) printf 'yes' ;;
		*) printf 'no' ;;
	esac
}
rigSum(){ ## file -- the checksum of its bytes
	cksum < "$1" | cut -d ' ' -f 1,2
}
rigHead(){ ## file -- its first line
	head -n 1 "$1"
}
rigPointer(){ ## -- the pointer of the scan the run's session keeps
	( export MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source"
		. "$rigW/source/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include"
		AgentsToolsSessionChatPointer "$rigRun" scan:work-duty:magic-coordinator ) 2> /dev/null
}
rigSumOf(){ ## file -- the sum the wait keeps of a report
	( export MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source"
		. "$rigW/source/myx/myx.distro-agents/sh-lib/session/AgentsTools.InputScanDef.include"
		AgentsToolsInputScanReportSum "$1" "$rigRun" ) 2> /dev/null
}
rigKept="$rigW/.local/agents/sessions/$rigRun/scan-view.work-duty.magic-coordinator"
rigKeptIs(){ ## report file -- same where the kept view is the view of the report, else differs or none
	[ -f "$rigKept" ] || { printf none ; return 0 ; }
	( export MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source"
		. "$rigW/source/myx/myx.distro-agents/sh-lib/session/AgentsTools.InputScanDef.include"
		AgentsToolsInputScanReportView "$1" "$rigRun" ) > "$rigTmp/view.txt" 2> /dev/null
	cmp -s "$rigTmp/view.txt" "$rigKept" && printf same || printf differs
}
rigMinute(){ ## -- the present minute, as the heading of a scan writes it
	date '+%Y-%m-%d %H:%M %z'
}
rigHeadIsNow(){ ## file, the minute before the call, the minute after it -- yes where the heading holds one of them
	case "$( rigHead "$1" )" in
		"# Work duty input scan: magic-coordinator, taken $2"|"# Work duty input scan: magic-coordinator, taken $3") printf yes ;;
		*) printf no ;;
	esac
}
rigFileHolds(){ ## text -- how many lines of the run's input-scan.md hold the text
	LC_ALL=C grep -c -F -e "$1" "$rigFile" 2> /dev/null || :
}

## A scan stores what it keeps on its first runs in a workspace, so the report differs between them: the rig waits, with no sandbox, until a wait finds nothing new.
rigSettled=no
for rigN in 1 2 3 4 5 6 ; do
	rigWait settle$rigN ""
	[ "$( rigResult settle$rigN )" != TIMEOUT ] || { rigSettled=yes ; break ; }
done
[ "$rigSettled" = yes ] || rigRefuse "the scan of the rig did not settle in six waits"
rigWaitMode="--wait-default --wait-session-id $rigRun"
## The session has a stored wait that has read the scan, as a duty's has before it returns.
rigWait prime "$rigWaitMode"
rigSandboxOn=yes
rigAssert "control: the file holds the scan of the start before any return"  "$( rigFileHolds 'RIG-OLD-SCAN' ):$( rigHead "$rigFile" )" "1:$rigOldHead"

echo "-- 1. a return on a message of the floor takes the scan again --"
## The board changes after the file was written, as it does during a duty's cycle: the new line is in no file and no pointer yet.
rigItemWrite RIGNEWONE
touch "$rigTmp/arrival.mark"
rigMinuteBefore="$( rigMinute )"
rigReturn floor "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-MESSAGE a message of the session floor|NEXT: go on" "- scan:work-duty"
rigMinuteAfter="$( rigMinute )"
rigAssert "the return was made: the conversation is cut back to the checkpoint and holds the arrival once"  "$( cat "$rigTmp/floor.rc" ):$( cat "$rigTmp/out/floor.count" 2> /dev/null ):$( rigIn "$( rigText floor )" 'RIG-FLOOR-MESSAGE' )" "0:2:yes"
rigAssert "the run's scan file is newer than the arrival"                                  "$( [ "$rigFile" -nt "$rigTmp/arrival.mark" ] && printf newer || printf older )" newer
rigAssert "it holds what the board holds now, and no longer the scan of the start"         "$( rigFileHolds 'Rig running item RIGNEWONE' ):$( rigFileHolds 'RIG-OLD-SCAN' )" "1:0"
rigAssert "its heading holds the present minute, and not the start's"                      "$( rigHeadIsNow "$rigFile" "$rigMinuteBefore" "$rigMinuteAfter" )" yes
rigAssert "the text names the file, says it was taken for this cycle, and that it is the current picture, not the start task"  "$( rigIn "$( rigText floor )" "Your scan file, $rigFile, was taken just now for this cycle" ):$( rigIn "$( rigText floor )" 'It, not your start task, is your current picture.' )" yes:yes
rigAssert "the text says what the arrival is, and the arrival comes after it"               "$( rigIn "$( rigText floor )" 'then act on what arrived. What arrived:' ):$( rigText floor | LC_ALL=C awk '/What arrived:$/ { seen = 1 ; next ; } seen && /RIG-FLOOR-MESSAGE/ { found = 1 ; } END { print found + 0 ; }' )" yes:1
rigAssert "no token of the text is left in it"                                              "$( rigIn "$( rigText floor )" '{{scan-state}}' )" no
rigTail(){ ## result name -- the scan block the text ends with, after its heading line and the blank line below it
	rigText "$1" | LC_ALL=C awk '/^## Your scan file/ { found = 1 ; getline ; next ; } found { print ; }'
}
rigAssert "the text ends with one heading that gives the time of the scan, and no heading stands before it"                  "$( rigText floor | LC_ALL=C grep -c '^## Your scan file, taken [0-9-]* [0-9:]* [+-][0-9]*$' || : ):$( rigText floor | LC_ALL=C awk '/^## Your scan file/ { exit ; } /^## / { before++ ; } END { print before + 0 ; }' )" "1:0"
rigAssert "under it is the file, whole, and the line that says all of it is shown"              "$( rigTail floor | head -n "$( wc -l < "$rigFile" | tr -d ' ' )" | cksum ):$( rigTail floor | LC_ALL=C grep -c -F -- 'is in '"$rigFile"' -- all of it is shown above ...' || : )" "$( cksum < "$rigFile" ):1"
rigAssert "the board's line is in the lines given"                                          "$( rigTail floor | LC_ALL=C grep -c 'Rig running item RIGNEWONE' || : )" 1
printf '  measured: the report is %s bytes in %s lines, and the input of this return is %s bytes\n' "$( wc -c < "$rigFile" | tr -d ' ' )" "$( wc -l < "$rigFile" | tr -d ' ' )" "$( rigText floor | wc -c | tr -d ' ' )"
printf '  measured: the scan of the return took %ss\n' "$( LC_ALL=C sed -n 's/.*scan work-duty taken for this return in \([0-9]*\) s.*/\1/p' "$rigTmp/floor.err" | head -1 )"
echo "-- 2. the pointer and the kept view are the fresh report's --"
rigAssert "the pointer of the scan is the sum of the report the file holds"                 "$( [ -n "$( rigPointer )" ] && [ "$( rigPointer )" = "$( rigSumOf "$rigFile" )" ] && printf same || printf differs )" same
rigAssert "the kept view is the view of the report the file holds"                          "$( rigKeptIs "$rigFile" )" same
rigWait next "$rigWaitMode"
rigAssert "the idle wait that follows does not return on the scan: TIMEOUT"                 "$( rigResult next )" TIMEOUT
rigItemWrite RIGNEWFOUR
rigReturn second "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-SECOND a later message|NEXT: go on" "- scan:work-duty"
rigAssert "a second return holds the newer report, and not the first's board line"           "$( rigTail second | LC_ALL=C grep -c 'Rig running item RIGNEWFOUR' || : ):$( rigTail second | LC_ALL=C grep -c 'Rig running item RIGNEWONE' || : ):$( rigText second | LC_ALL=C grep -c '^## Your scan file' || : )" "1:0:1"

echo "-- 3. a return that carries a scan report from the same wait takes no second scan --"
rigItemWrite RIGNEWTWO
rigSum3="$( rigSum "$rigFile" )"
rigReturn carried "WAIT-RESULT: RECEIVED|# arrived on: scan:work-duty|# --- what that source holds now follows ---|# Work duty input scan: magic-coordinator, taken 2026-01-01 00:00 +0000|RIG-CARRIED-REPORT line|# --- end ---|NEXT: go on" "- scan:work-duty"
rigAssert "the return was made with the arrival"                                             "$( cat "$rigTmp/carried.rc" ):$( rigIn "$( rigText carried )" 'RIG-CARRIED-REPORT' )" "0:yes"
rigAssert "the file is as it was: no second scan, the board's new line is not in it"         "$( [ "$( rigSum "$rigFile" )" = "$rigSum3" ] && printf same || printf differs ):$( rigFileHolds 'Rig running item RIGNEWTWO' )" "same:0"
rigAssert "the text says the file holds the scan that came with the arrival, and names it"   "$( rigIn "$( rigText carried )" "Your scan file, $rigFile, holds the scan that came with this arrival, taken in the same wait." )" yes
rigAssert "and it carries the scan no second time: no heading of the scan block"             "$( rigText carried | LC_ALL=C grep -c '^## Your scan file' || : )" 0

echo "-- 4. a keepalive takes no scan whatever the age of the file, and an arrival with an old file takes one --"
touch "$rigFile"
rigSum4="$( rigSum "$rigFile" )"
rigReturn quiet "$rigQuietResult" "- scan:work-duty"
rigAssert "the keepalive return was made, and the file was not written"                       "$( cat "$rigTmp/quiet.rc" ):$( rigIn "$( rigText quiet )" 'made its keepalive round' ):$( [ "$( rigSum "$rigFile" )" = "$rigSum4" ] && printf same || printf differs )" "0:yes:same"
rigAssert "the text names the file, says it is unchanged since the time in its first line, and carries no scan"  "$( rigIn "$( rigText quiet )" "Your scan file, $rigFile, is unchanged since the time in its first line, so no new scan was taken." ):$( rigText quiet | LC_ALL=C grep -c '^## Your scan file' || : )" yes:0
rigAssert "it keeps the keepalive's own words: nothing to redo, call the idle wait again"       "$( rigIn "$( rigText quiet )" 'Do not redo that work. Call --idle-wait again to keep waiting.' )" yes
touch -t 202001010000 "$rigFile"
touch "$rigTmp/arrival.mark"
rigSum4b="$( rigSum "$rigFile" )"
rigReturn quietold "$rigQuietResult" "- scan:work-duty"
rigAssert "a file written long before: the keepalive still takes no scan, and the file is as it was"  "$( cat "$rigTmp/quietold.rc" ):$( [ "$( rigSum "$rigFile" )" = "$rigSum4b" ] && printf same || printf differs ):$( [ "$rigFile" -nt "$rigTmp/arrival.mark" ] && printf newer || printf older )" "0:same:older"
rigAssert "and its text says the file is unchanged, carries no scan, and keeps its own words"    "$( rigIn "$( rigText quietold )" "Your scan file, $rigFile, is unchanged since the time in its first line, so no new scan was taken." ):$( rigText quietold | LC_ALL=C grep -c '^## Your scan file' || : ):$( rigIn "$( rigText quietold )" 'Do not redo that work. Call --idle-wait again to keep waiting.' )" yes:0:yes
rigReturn oldarrival "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-OLD an arrival after a long quiet|NEXT: go on" "- scan:work-duty"
rigAssert "an arrival with the same old file takes the scan, and the file holds the board's new line"  "$( cat "$rigTmp/oldarrival.rc" ):$( rigFileHolds 'Rig running item RIGNEWTWO' ):$( [ "$rigFile" -nt "$rigTmp/arrival.mark" ] && printf newer || printf older )" "0:1:newer"
rigAssert "and its text says it was taken just now, and carries the scan"                  "$( rigIn "$( rigText oldarrival )" "was taken just now for this cycle" ):$( rigTail oldarrival | LC_ALL=C grep -c 'Rig running item RIGNEWTWO' || : )" yes:1

echo "-- 5. a scan that fails leaves the old file, and the return is made --"
rigItemWrite RIGNEWTHREE
touch -t 202001010000 "$rigFile"
rigSum5="$( rigSum "$rigFile" )"
## A board state that cannot be read is an error in the scan's result, and the scan exits non-zero.
chmod 000 "$rigD/board/running"
rigReturn failed "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-AGAIN a second message|NEXT: go on" "- scan:work-duty"
chmod 755 "$rigD/board/running"
rigAssert "the return was made, with the arrival"                                              "$( cat "$rigTmp/failed.rc" ):$( cat "$rigTmp/out/failed.count" 2> /dev/null ):$( rigIn "$( rigText failed )" 'RIG-FLOOR-AGAIN' )" "0:2:yes"
rigAssert "the old file stays, byte for byte"                                                  "$( [ "$( rigSum "$rigFile" )" = "$rigSum5" ] && printf same || printf differs )" same
rigAssert "the text says in one line that the scan could not be taken and the file is the old one" "$( rigText failed | LC_ALL=C grep -c -F "The scan could not be taken, so your scan file, $rigFile, is the old one: its first line gives when it was taken." || : )" 1
rigAssert "and does not say it was taken just now, and carries no scan"                         "$( rigIn "$( rigText failed )" 'was taken just now' ):$( rigText failed | LC_ALL=C grep -c '^## Your scan file' || : )" no:0

echo "-- 6. a long scan is carried whole --"
## Many running items make the report long. Each item the board holds is some lines of the report, and the cut of a long tool result, 4096 bytes, is no part of a return's input.
rigBulk=1
while [ "$rigBulk" -le 100 ] ; do
	printf -- '---\ntype: dispatch\nowner: magic-coordinator\nstatus: dispatch-started\ntokens: in=1 cache-read=2 cache-write=3 out=4\n---\n\n# Rig bulk item %s with a title that fills a line of the board section so the report grows by bytes as well as by lines\n' "$rigBulk" | rigOwnerBoardPut running "task-rig-bulk-$rigBulk.md" || rigRefuse "a bulk item of the rig could not be written"
	rigBulk=$(( rigBulk + 1 ))
done
rigReturn bulk "WAIT-RESULT: RECEIVED|# arrived on: chat:$rigRun|RIG-FLOOR-BULK a bulk message|NEXT: go on" "- scan:work-duty"
rigBulkLines="$( wc -l < "$rigFile" | tr -d ' ' )"
rigAssert "the file holds more than 200 lines, and more bytes than the reply layer's cut"       "$( [ "$rigBulkLines" -gt 200 ] && [ "$( wc -c < "$rigFile" | tr -d ' ' )" -gt 4096 ] && printf yes || printf "no:$rigBulkLines" )" yes
rigAssert "the input carries all of it, whole, and says so"                                      "$( rigTail bulk | head -n "$rigBulkLines" | cksum ):$( rigTail bulk | LC_ALL=C grep -c -x -F -- '... KEPT: the whole scan, '"$( wc -c < "$rigFile" | tr -d ' ' )"' bytes in '"$rigBulkLines"' lines, is in '"$rigFile"' -- all of it is shown above ...' || : )" "$( cksum < "$rigFile" ):1"
printf '  measured: the report is %s bytes in %s lines, the input of the return is %s bytes, about %s tokens at four bytes to a token\n' "$( wc -c < "$rigFile" | tr -d ' ' )" "$rigBulkLines" "$( rigText bulk | wc -c | tr -d ' ' )" "$(( $( rigText bulk | wc -c | tr -d ' ' ) / 4 ))"
rm -f "$rigD"/board/running/task-rig-bulk-*.md

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS SCAN REFRESH CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_SCAN_REFRESH: OK (%d assertions, offline)\n' "$rigPassCount"
