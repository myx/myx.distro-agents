#!/usr/bin/env bash
## Behavioural check on `scan:work-duty` as a Wait source and the run's own input/input-scan.md (AgentsWaitProbeScan, AgentsWaitScanInputKeep,
## sh-lib/wait/AgentsTools.MemberWaitChat.include). The dispatch of a duty names input/input-scan.md as the file that always holds the current
## scan, so a Wait that takes a report differing from the last one the session was given writes that report over the file. Held:
##   1. the first wait takes the report: RECEIVED, and the file holds it and no longer what it held
##   2. read again with nothing changed: TIMEOUT, and the file is not written
##   3. only the token counters changed: TIMEOUT, and the file is not written
##   4. a line that changed: RECEIVED, and the file holds the new line
##   5. the file and its folder keep the read-only mode the spawner gave them, and no temporary file is left beside the file
##   6. a run with no input folder in its sandbox gets none made, and a wait with no sandbox writes nothing
##   7. a routine that declares more than one scan has one file for all of them: it is not written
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
## A scan may start the control thread of a session of its rig that is not finished: the rig ends it.
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitScanInputFileCheck )" || exit 1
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
mkdir -p "$rigW/.local/.agents" "$rigW/.local/agents/spawned" "$rigW/.local/agents/members/magic-coordinator" "$rigH"
## The rig's own workspace has a source folder: the context of the tool is detected from it.
rigCopyTree "${rigHere%/myx/myx.distro-agents/sh-lib}" "$rigW/source" || rigRefuse "the rig's source copy could not be made"
printf '# magic-coordinator\n' > "$rigW/.local/agents/members/magic-coordinator/SKILL.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigW/.local/.agents/magic-team.agent.env"
mkdir -p "$rigD/board/running"
rigItem="$rigD/board/running/dispatch-rig-running.md"
rigItemWrite(){ ## the word the running item's title ends with, the tokens line it holds
	printf -- '---\ntype: dispatch\nowner: magic-coordinator\nstatus: dispatch-started\n%s\n---\n\n# Rig running item %s\n' "$2" "$1" > "$rigItem"
}
rigItemWrite RIGSETTLE "tokens: in=1 cache-read=2 cache-write=3 out=4"
rigSession="rig-scan-file-session" rigRun="rig-scan-file-run"
rigSandbox="$rigTmp/sandbox"
## The sandbox as the spawner leaves it: the scan of the start in input/, the file and the folder with no write bit.
mkdir -p "$rigSandbox/input"
printf 'RIG-OLD-SCAN the scan of the start\n' > "$rigSandbox/input/input-scan.md"
chmod -R a-w "$rigSandbox/input"
rigWait(){ ## result name, sandbox root ('' for none), skillset root (optional)
	local waitRc=0
	( cd "$rigW" && env -u MDAT_SKILLSET_ROOT -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SANDBOX_ROOT HOME="$rigH" MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source" MDAT_DATA_ROOT="$rigD" RIG_SCENARIO="$rigTmp" \
		MDAT_SESSION_ID="$rigSession" MDAT_SPAWN_SESSION_ID="$rigRun" MDAT_SPAWN_AGENT=magic-coordinator MDAT_WAIT_REMIND=off ${2:+MDAT_SPAWN_SANDBOX_ROOT="$2"} ${3:+MDAT_SKILLSET_ROOT="$3"} \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigW/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member magic-coordinator --wait-source scan:work-duty --wait-timeout 0 ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null 4> /dev/null || waitRc=$?
	printf '%s' "$waitRc" > "$rigTmp/$1.rc"
}
rigResult(){ ## result name -- the outcome word of its WAIT-RESULT line, or none
	local resultWord
	resultWord="$( LC_ALL=C sed -n 's/^WAIT-RESULT: \([A-Z]*\).*/\1/p' "$rigTmp/$1.out" | head -1 )"
	printf '%s' "${resultWord:-none}"
}
rigFile="$rigSandbox/input/input-scan.md"
rigFileHolds(){ ## text -- how many lines of the run's input-scan.md hold the text
	LC_ALL=C grep -c -F -e "$1" "$rigFile" 2> /dev/null || :
}
rigMode(){ ## path -- yes where nobody may write it
	[ -e "$1" ] && [ ! -w "$1" ] && printf yes || printf no
}
## A scan stores what it keeps on its first runs in a workspace, so the report differs between them: the rig waits, with no sandbox, until a wait finds nothing new.
rigSettled=no
for rigN in 1 2 3 4 5 6 ; do
	rigWait settle$rigN ""
	[ "$( rigResult settle$rigN )" != TIMEOUT ] || { rigSettled=yes ; break ; }
done
[ "$rigSettled" = yes ] || rigRefuse "the scan of the rig did not settle in six waits"
rigAssert "control: the file holds the scan of the start before any wait of the sandbox"  "$( rigFileHolds 'RIG-OLD-SCAN' )" 1

echo "-- 1. the first wait takes the report, and the file holds it --"
## The heading of the report names the minute it was taken, so the waits of steps 1 to 3, which hold nothing else changed, run inside one minute.
rigSecond="$( date +%S )"
[ "$(( 10#$rigSecond ))" -lt 8 ] || sleep "$(( 61 - 10#$rigSecond ))"
rigItemWrite RIGFIRST "tokens: in=1 cache-read=2 cache-write=3 out=4"
rigWait w1 "$rigSandbox"
rigAssert "RECEIVED, with the item in the report"                                  "$( rigResult w1 ):$( LC_ALL=C grep -c -F 'Rig running item RIGFIRST' "$rigTmp/w1.out" || : )" "RECEIVED:1"
rigAssert "the file holds the item, and no longer the scan of the start"           "$( rigFileHolds 'Rig running item RIGFIRST' ):$( rigFileHolds 'RIG-OLD-SCAN' )" "1:0"
rigAssert "every line of the file is a line of the report the wait returned"       "$( LC_ALL=C grep -c -v -x -F -f "$rigTmp/w1.out" "$rigFile" || : ):$( [ "$( wc -l < "$rigFile" | tr -d ' ' )" -gt 20 ] && printf long )" "0:long"
echo "-- 2. nothing changed: the file is not written --"
rigSum1="$( cksum < "$rigFile" )"
rigWait w2 "$rigSandbox"
rigAssert "TIMEOUT, and the file is as it was"                                     "$( rigResult w2 ):$( [ "$( cksum < "$rigFile" )" = "$rigSum1" ] && printf same || printf differs )" "TIMEOUT:same"
echo "-- 3. only the token counters changed: the file is not written --"
rigItemWrite RIGFIRST "tokens: in=5 cache-read=60 cache-write=700 out=8000"
rigWait w3 "$rigSandbox"
rigAssert "TIMEOUT, and the file still holds the first counters"                   "$( rigResult w3 ):$( rigFileHolds 'in=1 cache-read=2 cache-write=3 out=4' )" "TIMEOUT:1"
echo "-- 4. a line that changed: the file holds it --"
rigItemWrite RIGSECOND "tokens: in=5 cache-read=60 cache-write=700 out=8000"
rigWait w4 "$rigSandbox"
rigAssert "RECEIVED, and the file holds the new line and not the old one"          "$( rigResult w4 ):$( rigFileHolds 'Rig running item RIGSECOND' ):$( rigFileHolds 'Rig running item RIGFIRST' )" "RECEIVED:1:0"
echo "-- 5. the modes, and no temporary file --"
rigAssert "the file and its folder have no write bit, as the spawner left them"    "$( rigMode "$rigFile" ):$( rigMode "$rigSandbox/input" )" "yes:yes"
rigAssert "the folder holds the file alone"                                        "$( ls -A "$rigSandbox/input" | tr '\n' ' ' )" "input-scan.md "
echo "-- 6. no input folder, no sandbox --"
rigItemWrite RIGTHIRD "tokens: in=5 cache-read=60 cache-write=700 out=8000"
mkdir -p "$rigTmp/sandbox-bare"
rigWait w5 "$rigTmp/sandbox-bare"
rigAssert "a sandbox with no input folder: RECEIVED, and no folder or file is made"  "$( rigResult w5 ):$( ls -A "$rigTmp/sandbox-bare" | tr '\n' ' ' )" "RECEIVED:"
rigItemWrite RIGFOURTH "tokens: in=5 cache-read=60 cache-write=700 out=8000"
rigSum2="$( cksum < "$rigFile" )"
rigWait w6 ""
rigAssert "no sandbox in the environment: RECEIVED, and the run's file is not touched" "$( rigResult w6 ):$( [ "$( cksum < "$rigFile" )" = "$rigSum2" ] && printf same || printf differs )" "RECEIVED:same"
echo "-- 7. a routine of several scans has one file for all of them --"
mkdir -p "$rigW/.local/agents/spawned/rig"
printf -- '---\nspawn-id: %s\nsession-id: %s\nroutine: magic-coordinator.daily.routine.md\nstatus: spawn-started\n---\n\n# Spawn session: %s\n' "$rigRun" "$rigRun" "$rigRun" > "$rigW/.local/agents/spawned/rig/$rigRun.spawn.md"
rigItemWrite RIGFIFTH "tokens: in=5 cache-read=60 cache-write=700 out=8000"
rigSum3="$( cksum < "$rigFile" )"
## The routine of the run is found in the members' folders, which the rig names by the skillset of its copy of the package.
rigWait w7 "$rigSandbox" "$rigW/source/myx/myx.distro-agents/skillset/magic-team"
rigAssert "the routine declares two scans: RECEIVED, and the file is not written"      "$( rigResult w7 ):$( [ "$( cksum < "$rigFile" )" = "$rigSum3" ] && printf same || printf differs )" "RECEIVED:same"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT SCAN INPUT FILE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_SCAN_INPUT_FILE: OK (%d assertions, offline)\n' "$rigPassCount"
