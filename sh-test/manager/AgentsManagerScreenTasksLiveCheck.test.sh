#!/usr/bin/env bash
## Behavioural check on `Tasks and Lines` of `Workspace (System)`, run rather than read, through the real dispatcher and the real runner of tasks.
## Held: the operations give what the rig portal gives for the same tasks, in the agents console and in the source console, and refuse what is no task.
## The folder shows each line with its way and what runs and waits, a line its open tasks first, and a task its facts and the end of its output.
## `x` asks before it stops a task, and the record names the person. A task that has ended is not stopped, and says why.
## Offline: a rig workspace of this check’s own, with its own lines of tasks.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenTasksLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigPackage/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
rigRunner(){ ## the operation of the runner, its words
	MMDAPP="$rigWs" "$rigPython" -B "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" "$@" < /dev/null
}
rigEnd(){ ## no task of the rig outlives it
	touch "$rigTmp/go"
	[ -z "${rigRuns:-}" ] || rigRunner --task-stop "$rigRuns" > /dev/null 2>&1 || :
	rigLiveEnd ; rm -rf -- "$rigTmp"
}
trap rigEnd EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	[ $# = 3 ] || rigRefuse "an assertion of $# words: $1"
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHold(){ ## what is asserted, drive, the words the frame holds...
	local holdName="$1" holdDrive="$2" holdWord holdMissing=""
	shift 2
	for holdWord in "$@" ; do
		[ "$( rigLiveHolds "$holdDrive" "$holdWord" )" = yes ] || holdMissing+="[$holdWord]"
	done
	rigAssert "$holdName" "$holdMissing" ""
}
rigDrive(){ ## tag, the folder below the lines or nothing, the rest of the script as printf text
	rigLiveWhere "$1"
	printf '%b' "size 150 40\nturn\nwait list 20\nat @workspace tasks $2\nwait list 60\nturn\n$3" | rigLiveDrive
}
rigState(){ ## the task, the state it reaches
	local stateTurn
	for (( stateTurn = 0 ; stateTurn < 100 ; stateTurn++ )) ; do
		case "$( rigRunner --task-read "$1" )" in *'"state": "'"$2"'"'*) return 0 ;; esac
		sleep 0.1
	done
	rigRefuse "the task $1 did not become $2"
}
## the source console starts out of the packages installed in the workspace
. "$rigPackage/sh-test/check-fixtures/rig-copy.include.sh" || exit 1
for rigName in myx.distro-.local myx.distro-system myx.distro-source ; do
	mkdir -p "$rigWs/.local/myx" && rigCopyTree "$MDLT_ORIGIN/myx/$rigName" "$rigWs/.local/myx/$rigName" || rigRefuse "the package $rigName could not be copied"
done
rigSource(){ ## the operation, its words -- the source console, as its operator calls it
	( cd "$rigWs" && exec env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts/DistroSourceTools.fn.sh" "$@" ) 2> /dev/null
}

echo "-- 1. with no line --"
rigDrive none "" 'show PAGE\n'
rigHold "the folder says that there is no line, and how one is made" none "No line of tasks is set up here." "DistroSourceRunner.fn.sh --line-set"

printf '#!/bin/sh\necho begins here\nwhile [ ! -f "%s/go" ] ; do sleep 0.2 ; done\n' "$rigTmp" > "$rigTmp/runs.sh"
printf '#!/bin/sh\nawk '\''BEGIN { for ( lineNumber = 1 ; lineNumber <= 9000 ; lineNumber++ ) print "line " lineNumber ; }'\''\nprintf "\\033[31mthe last words\\033[0m\\n"\nexit 3\n' > "$rigTmp/fails.sh"
chmod +x "$rigTmp/runs.sh" "$rigTmp/fails.sh"
rigRunner --line-set build queue || rigRefuse "the line could not be made"
rigRunner --line-set look parallel 4 || rigRefuse "the second line could not be made"
rigFails="$( rigRunner --task-put look --fact name="Look at it" --fact project=acme/lamps --fact by=Ada -- "$rigTmp/fails.sh" )"
rigRuns="$( rigRunner --task-put build --fact name="Build all" -- "$rigTmp/runs.sh" )"
rigWaits="$( rigRunner --task-put build --fact name="Build again" -- "$rigTmp/runs.sh" )"
rigState "$rigFails" failed ; rigState "$rigRuns" running

echo "-- 2. the operations --"
rigPortal="$( cd "$rigWs" && env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" \
	bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" tasks-read <<< '{"person":{},"role":"","arguments":{}}' )"
case "$rigPortal" in *"$rigFails"*) ;; *) rigRefuse "the rig portal gave no tasks: $rigPortal" ;; esac
rigAssert "the list gives what the rig portal gives" "$( rigLiveOp --manager-task-list )" "$( printf '%s' "$rigPortal" | sed 's/^{"command":"task-items","arguments":// ; s/}$//' )"
rigAssert "in the source console too" "$( rigSource --manager-task-list )" "$( rigLiveOp --manager-task-list )"
rigAssert "a task gives its record, and the end of its output" "$( rigLiveOp --manager-task-read "$rigFails" | "$rigPython" -c 'import json, sys ; read = json.load(sys.stdin) ; print(read["task"]["state"], read["task"]["status"], read["output"]["position"] > 0, read["output"]["text"].endswith("the last words\x1b[0m\n"))' )" "failed 3 True True"
rigRefused(){ ## what is asserted, the reason, the words
	local refusedName="$1" refusedReason="$2" refusedSaid refusedStatus=0
	shift 2
	refusedSaid="$( rigLiveOp "$@" )" || refusedStatus=$?
	rigAssert "$refusedName" "$refusedStatus:$( grep -c -F -e "$refusedReason" <<< "$refusedSaid" )" "1:1"
}
rigRefused "what is no task is not read" "no such task" --manager-task-read action-none
rigRefused "nor stopped" "no such task" --manager-task-stop action-none
rigRefused "nor is one that has ended" "the task has ended: it is failed" --manager-task-stop "$rigFails"
rigRefused "a task is named" "syntax" --manager-task-read
rigRefused "a list takes no word" "syntax" --manager-task-list more

echo "-- 3. the folder --"
rigDrive lines "" 'rowids IDS\nshow PAGE\n'
rigAssert "a row for each line" "$( sed -n 's/^IDS=//p' "$rigOut" )" ".. build look"
rigHold "the table says the way, what runs and what waits" lines "one after another" "all at once" "LINE" "RUNS" "WAIT"
rigDrive line build 'rowids IDS\nshow PAGE\n'
rigAssert "a line has its open tasks, the running one first" "$( sed -n 's/^IDS=//p' "$rigOut" )" ".. $rigRuns $rigWaits"
rigHold "with their names and states" line "Build all" "Build again" "running" "waiting"
rigDrive ended look 'keys DOWN\nturn\nwait view 60\nturn\nshow LAST\nkeys x\nturn\nget SAID\nkeys TAB HOME\nturn\nshow PAGE\n'
rigHold "a task that ended shows its facts" ended "Look at it" "failed" "acme/lamps" "Ada" "exit status"
rigHold "and that older output is not shown" ended "Older output is not shown here."
rigAssert "the output begins with a whole line" "$( grep -c '^PAGE|║[0-9][0-9]*     ' "$rigOut" )" 0
rigAssert "it stands at its last words, and how it ended" "$( grep '^LAST' "$rigOut" | grep -c -e 'the last words' -e 'failed, exit status 3' )" 2
rigAssert "it is not stopped" "$( rigLiveVal SAID dialog ):$( rigLiveVal SAID notice | grep -c 'it has ended' )" ":1"
rigDrive runs build 'keys DOWN\nturn\nwait view 60\nturn\nshow PAGE\n'
rigHold "a task at work shows what it wrote" runs "begins here"

echo "-- 4. the stop --"
rigDrive leave build 'keys DOWN\nturn\nkeys x\nturn\nbox ASKED\nkeys ESC\nturn\n'
rigHold "x asks first, and says what is ended" leave "Stop the task" "everything it started"
rigAssert "and nothing is stopped without a yes" "$( rigLiveCalls '^--manager-task-stop' leave )" 0
rigDrive waits build 'keys DOWN DOWN\nturn\nkeys x\nturn\nbox ASKED\nkeys ENTER\nturn\nwait action 60\nturn\nwait list 60\nturn\nshow PAGE\n'
rigHold "one that waits never starts" waits "It never starts."
rigAssert "it is stopped under the name of the person" "$( rigRunner --task-read "$rigWaits" | grep -c -F "\"state\": \"stopped\"" ):$( rigRunner --task-read "$rigWaits" | grep -c -F "stopped by $( id -un )" )" "1:1"
rigHold "and the list says so" waits "stopped"

echo
echo "AgentsManagerScreenTasksLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
