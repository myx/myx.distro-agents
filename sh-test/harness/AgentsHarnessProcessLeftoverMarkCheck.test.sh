#!/usr/bin/env bash
## Behavioural check on the leftover-process ender (sh-lib/harness/AgentsHarnessToolsBash.decl.include, AgentsHarnessProcessLeftoversEnd):
## a leftover record whose process is gone is marked closed, so the pass that ends leftovers reads it once and never again. Held, run
## rather than read:
##   1. A DEAD PID'S RECORD IS MARKED CLOSED, with its out and err sizes.
##   2. A SECOND LOOK DOES NOTHING: the file is not rewritten and no line is printed.
##   3. THE CONTROL: a record without its begun stamp is left alone, so the marking is about a gone process only.
##   4. THE ENDER REACHES A CHILD IN A GROUP OF ITS OWN, as a `timeout` leaves one.
##   5. SO DOES A STOP BY HANDLE.
##   6. A READ OF A CLOSED HANDLE SAYS WHO CLOSED IT, and names nobody for a process that was never signalled.
##   7. NEITHER THE ENDER NOR A STOP LEAVES A CHILD THAT IGNORES TERM in a group of its own.
##   8. NOR DOES A TOOL TASK (sh-lib/session/AgentsTools.ToolTask.decl.include): ended at the ceiling, ended for want of a handle, or
##      ended at the caller's timeout, its child in a group of its own goes, whether it takes TERM or ignores it.
##   9. NOR DOES A TASK SHELL THAT IS ENDED, THE BASH TOOL'S WATCHDOG, OR THE WorkspaceContextExecute WATCHDOG.
## The suite's own leftover store was 2,308 records re-read at every schedule pass (76 s of it) before this mark.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/harness/AgentsHarnessToolsBash.decl.include"
[ -f "$rigInclude" ] || { echo "⛔ ERROR: no $rigInclude" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessProcessLeftoverMarkCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigStarted=""
trap 'rigProcSignal KILL $rigStarted ; chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigDir="$rigWs/.local/agents/sessions/rig-session/processes"
mkdir -p "$rigDir" || exit 1
mkdir -p "$rigWs/.local/agents/sessions/rig-session" || exit 1
printf 'out\n' > "$rigDir/left-dead.out" || exit 1
printf 'err\n' > "$rigDir/left-dead.err" || exit 1
sleep 0.1 & rigDeadPid=$!
wait "$rigDeadPid" 2> /dev/null || :
printf '%s\n' "$rigDeadPid" > "$rigDir/left-dead.pid" || exit 1
printf '1\n' > "$rigDir/left-dead.began" || exit 1
printf '7\n' > "$rigDir/left-nostamp.pid" || exit 1
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
rigEndLeftovers(){ ## -- one call of the ender against the rig
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
		. "$1" || exit 1
		AgentsHarnessProcessLeftoversEnd rig-session
	' rig-leftovers "$rigInclude" 2> /dev/null
}
echo "-- 1. a dead pid's record is marked closed --"
rigAssert "the ender answers no line for a process that is gone" "$( rigEndLeftovers | awk 'END { print NR + 0 ; }' )" "0"
rigAssert "and the record carries its closed mark" "$( [ -f "$rigDir/left-dead.closed" ] && printf closed || printf open )" "closed"
rigAssert "the mark carries the sizes the record already had" "$( LC_ALL=C tr '\n' ' ' < "$rigDir/left-dead.closed" 2> /dev/null )" "out 4 err 4 "

echo "-- 2. a second look does nothing --"
type AgentsToolsFileMtime > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.FileMtime.decl.include"
AgentsToolsFileMtime rigMarkAt "$rigDir/left-dead.closed" || { echo "⛔ ERROR: the time of $rigDir/left-dead.closed could not be read -- refusing to report a result" >&2 ; exit 1 ; }
sleep 1
rigAssert "the second look answers no line either" "$( rigEndLeftovers | awk 'END { print NR + 0 ; }' )" "0"
AgentsToolsFileMtime rigMarkNow "$rigDir/left-dead.closed" || { echo "⛔ ERROR: the time of $rigDir/left-dead.closed could not be read -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "and does not rewrite the mark" "$rigMarkNow" "$rigMarkAt"

echo "-- 3. the control: no begun stamp, no mark --"
rigEndLeftovers > /dev/null
rigAssert "a record without its begun stamp is left alone" "$( [ -f "$rigDir/left-nostamp.closed" ] && printf closed || printf open )" "open"

## A task wrapper leading its group, with its child in a group of its own, kept under a handle as a detached start keeps it.
## The child writes its own pid, after its trap where it ignores TERM, so a reader of the file never meets it unready.
rigKidScript="$rigTmp/own-kid.sh" rigWrapScript="$rigTmp/own-wrap.sh"
printf '%s\n' '[ -z "$2" ] || trap "" TERM' 'printf "%s\n" "$$" > "$1"' 'exec sleep 300' > "$rigKidScript" || exit 1
printf '%s\n' 'set -m' 'bash "$1" "$2" "$3" &' 'wait' > "$rigWrapScript" || exit 1
rigOwnGroup(){ ## handle, deaf word -- sets rigWrap and rigKid
	local ownTurns=0
	set -m
	bash "$rigWrapScript" "$rigKidScript" "$rigTmp/$1.kid" "${2:-}" < /dev/null > /dev/null 2>&1 &
	rigWrap=$!
	set +m
	disown "$rigWrap"
	while [ ! -s "$rigTmp/$1.kid" ] && [ "$ownTurns" -lt 100 ] ; do sleep 0.1 ; ownTurns=$(( ownTurns + 1 )) ; done
	IFS= read -r rigKid < "$rigTmp/$1.kid" || { echo "⛔ ERROR: the stand-in never started its child -- refusing to report a result" >&2 ; exit 1 ; }
	rigProcNote "$rigWrap" "$rigKid"
	rigStarted="$rigStarted $rigWrap $rigKid"
	: > "$rigDir/$1.out" ; : > "$rigDir/$1.err"
	printf '%s\n' "$rigWrap" > "$rigDir/$1.pid"
	rigProcBegan "$rigWrap" > "$rigDir/$1.began"
}
rigLives(){ ## pid -- alive or gone, given two seconds to go
	local livesTurns=0
	while kill -0 "$1" 2> /dev/null && [ "$livesTurns" -lt 20 ] ; do sleep 0.1 ; livesTurns=$(( livesTurns + 1 )) ; done
	kill -0 "$1" 2> /dev/null && printf alive || printf gone
}
rigTool(){ ## handle, stop -- the Bash tool by handle, as a run of the rig session
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" harnessSessionId=rig-session harnessAgent=rig-agent harnessReadCap=4000 harnessScratch="$rigTmp" bash -c '
		. "$1" || exit 1
		AgentsHarnessToolBashRun "" "" "" "" "$2" "$3" "" "" "" ""
	' rig-tool "$rigInclude" "$1" "$2" 2>&1
}
rigSays(){ ## text, output -- how many lines hold it
	printf '%s\n' "$2" | grep -c -F -- "$1" || :
}

echo "-- 4. the ender reaches a child in a group of its own --"
sleep 0.1 & rigGonePid=$!
wait "$rigGonePid" 2> /dev/null || :
: > "$rigDir/process-6.out" ; : > "$rigDir/process-6.err"
printf '%s\n' "$rigGonePid" > "$rigDir/process-6.pid" ; printf '1\n' > "$rigDir/process-6.began"
rigOwnGroup process-4
rigAssert "control: the child stands in a group of its own" "$( ps -o pgid= -p "$rigKid" | tr -d ' ' )" "$rigKid"
rigEndLeftovers > /dev/null
rigAssert "the wrapper is ended" "$( rigLives "$rigWrap" )" gone
rigAssert "and so is the child in its own group" "$( rigLives "$rigKid" )" gone

echo "-- 5. a stop by handle reaches it too --"
rigOwnGroup process-5
rigStopSaid="$( rigTool process-5 true )"
rigAssert "the stop closes the handle" "$( rigSays 'PROCESS-RESULT: CLOSED' "$rigStopSaid" )" 1
rigAssert "the wrapper is ended" "$( rigLives "$rigWrap" )" gone
rigAssert "and so is the child in its own group" "$( rigLives "$rigKid" )" gone

echo "-- 6. a read of a closed handle says who closed it --"
rigSaid5="$( rigTool process-5 "" )"
rigAssert "a stopped process names the run that stopped it" "$( rigSays 'stopped by a stop call of rig-agent' "$rigSaid5" )" 1
rigSaid4="$( rigTool process-4 "" )"
rigAssert "a process the ender signalled names the housekeeping pass" "$( rigSays 'ended by board housekeeping' "$rigSaid4" )" 1
rigAssert "and not a stop" "$( rigSays 'stopped by' "$rigSaid4" )" 0
rigSaid6="$( rigTool process-6 "" )"
rigAssert "a process that was gone before the ender looked names nobody" "$( rigSays ' by ' "$( printf '%s\n' "$rigSaid6" | grep '^This process' )" )" 0
rigAssert "and is said to be closed" "$( rigSays 'PROCESS-RESULT: CLOSED' "$rigSaid6" )" 1

echo "-- 7. a child that ignores TERM in a group of its own --"
rigOwnGroup process-7 deaf
rigAssert "control: it stands in a group of its own" "$( ps -o pgid= -p "$rigKid" | tr -d ' ' )" "$rigKid"
rigEndLeftovers > /dev/null
rigAssert "the ender leaves none of it" "$( rigLives "$rigWrap" ) $( rigLives "$rigKid" )" "gone gone"
rigOwnGroup process-8 deaf
rigTool process-8 true > /dev/null
rigAssert "a stop by handle leaves none of it" "$( rigLives "$rigWrap" ) $( rigLives "$rigKid" )" "gone gone"

## One call of AgentsToolsToolTaskCall in a shell of its own, its body keeping a child in a group of its own.
rigTask(){ ## name, deaf word, background, timeout, action, shell text run after the includes -- sets rigKid and rigKidGroup
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" harnessSessionId="rig-task-$1" MDAT_TOOL_TASK_OFF=no MDAT_TOOL_TASK_NO_MESSAGE=yes \
	MDAT_TOOL_TASK_SECONDS=60 MDAT_TOOL_TASK_CEILING=3 bash -c '
		. "$1/sh-lib/harness/AgentsHarnessToolsBash.decl.include" || exit 1
		. "$1/sh-lib/session/AgentsTools.ToolTask.decl.include" || exit 1
		eval "$2"
		rigBody(){ bash "$@" ; }
		AgentsToolsToolTaskCall rig-call "$3" "$4" "$5" rigBody "$6" "$7" "$8" "$9"
		printf "%s\n" "$agentsTaskOut"
	' rig-task "$rigPackage" "$6" "$3" "$4" "$5" "$rigWrapScript" "$rigKidScript" "$rigTmp/$1.kid" "$2" > "$rigTmp/$1.said" 2>&1
	IFS= read -r rigKid < "$rigTmp/$1.kid" || { echo "⛔ ERROR: the task of $1 never started its child -- refusing to report a result" >&2 ; exit 1 ; }
	rigProcNote "$rigKid"
	rigStarted="$rigStarted $rigKid"
	rigKidGroup="$( ps -o pgid= -p "$rigKid" | tr -d ' ' )"
}
rigCeilingStatus(){ ## name -- the status the ceiling wrote on the handle, waited for
	local statusTurns=0 statusFile="$rigWs/.local/agents/sessions/rig-task-$1/processes/process-1.status"
	while [ ! -s "$statusFile" ] && [ "$statusTurns" -lt 150 ] ; do sleep 0.1 ; statusTurns=$(( statusTurns + 1 )) ; done
	cat "$statusFile" 2> /dev/null || :
}
rigNoHandle='AgentsHarnessProcessTaskPublish(){ return 1 ; }'

echo "-- 8. a tool task ended at the ceiling, or for want of a handle --"
for rigDeaf in "" deaf ; do
	rigWord="${rigDeaf:-taking}"
	rigTask "ceiling-$rigWord" "$rigDeaf" true "" "" ""
	rigAssert "control, $rigWord: the task's child stands in a group of its own" "$rigKidGroup" "$rigKid"
	rigAssert "$rigWord: the ceiling records its own status" "$( rigCeilingStatus "ceiling-$rigWord" )" 137
	rigAssert "$rigWord: and the ceiling leaves no child" "$( rigLives "$rigKid" )" gone
	rigTask "nohandle-$rigWord" "$rigDeaf" true "" "" "$rigNoHandle"
	rigAssert "$rigWord: a task with no handle is said to be ended" "$( rigSays 'no handle could be claimed' "$( < "$rigTmp/nohandle-$rigWord.said" )" )" 1
	rigAssert "$rigWord: and leaves no child" "$( rigLives "$rigKid" )" gone
done

echo "-- 9. a tool task ended at the caller's timeout --"
rigTask timeout-deaf deaf "" 2 kill ""
rigAssert "the call is said to be ended at the timeout" "$( rigSays 'was ended at your timeout' "$( < "$rigTmp/timeout-deaf.said" )" )" 1
rigAssert "and leaves no child" "$( rigLives "$rigKid" )" gone

## A body whose child stays in the task's own group and loses its parent: no walk of the tree finds it.
rigOrphanScript="$rigTmp/orphan.sh"
printf '%s\n' '( bash "$1" "$2" "$3" & )' 'sleep 300' > "$rigOrphanScript" || exit 1
rigKidNoted(){ ## name -- sets rigKid from the file the child of that name wrote, and notes it
	local notedTurns=0
	while [ ! -s "$rigTmp/$1.kid" ] && [ "$notedTurns" -lt 100 ] ; do sleep 0.1 ; notedTurns=$(( notedTurns + 1 )) ; done
	IFS= read -r rigKid < "$rigTmp/$1.kid" || { echo "⛔ ERROR: the run of $1 never started its child -- refusing to report a result" >&2 ; exit 1 ; }
	rigProcNote "$rigKid"
	rigStarted="$rigStarted $rigKid"
}

rigAbandon(){ ## name, body script -- a tool task in a shell of its own, ended by TERM while it waits; sets rigKid, rigShellRc
	local abandonShell
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" harnessSessionId="rig-task-$1" MDAT_TOOL_TASK_OFF=no MDAT_TOOL_TASK_NO_MESSAGE=yes \
	MDAT_TOOL_TASK_SECONDS=60 bash -c '
		. "$1/sh-lib/harness/AgentsHarnessToolsBash.decl.include" || exit 1
		. "$1/sh-lib/session/AgentsTools.ToolTask.decl.include" || exit 1
		rigBody(){ bash "$@" ; }
		AgentsToolsToolTaskCall rig-call "" "" "" rigBody "$2" "$3" "$4" deaf
	' rig-abandon "$rigPackage" "$2" "$rigKidScript" "$rigTmp/$1.kid" > "$rigTmp/$1.said" 2>&1 &
	abandonShell=$!
	rigProcNote "$abandonShell"
	rigStarted="$rigStarted $abandonShell"
	rigKidNoted "$1"
	sleep 0.3
	rigShellRc=0
	rigProcSignal TERM "$abandonShell" || :
	wait "$abandonShell" 2> /dev/null || rigShellRc=$?
}
echo "-- 10. a tool task whose own shell is ended --"
rigAbandon abandon-group "$rigWrapScript"
rigAssert "a child that ignores TERM in a group of its own: the shell ends by the signal, and leaves no child" "$rigShellRc $( rigLives "$rigKid" )" "143 gone"
rigAbandon abandon-orphan "$rigOrphanScript"
rigAssert "one that lost its parent in the task's group: none left either" "$rigShellRc $( rigLives "$rigKid" )" "143 gone"

rigBashWatch(){ ## name -- one Bash call of 2 seconds on a host with no `timeout` command; sets rigKid
	mkdir -p "$rigTmp/$1.scratch" || exit 1
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
		. "$1" || exit 1
		harnessScratch="$2" harnessRunTimeout=0 harnessTimeoutCmd=""
		AgentsHarnessAccess(){ : ; }
		AgentsHarnessCwdAllowed(){ harnessResolvedPath="$1" ; }
		AgentsHarnessPathAllowed(){ harnessResolvedPath="$1" ; }
		AgentsHarnessContext(){ : ; }
		AgentsHarnessContextToolRunMsKeep(){ : ; }
		AgentsHarnessBashKillByPattern(){ return 1 ; }
		AgentsHarnessBashKillForeign(){ return 1 ; }
		AgentsHarnessToolBashRun "$3" "$4" 2 "" "" "" "" "" "" ""
	' rig-watch "$rigInclude" "$rigTmp/$1.scratch" "$rigTmp" "$( printf 'bash %q %q %q deaf' "$rigWrapScript" "$rigKidScript" "$rigTmp/$1.kid" )" > "$rigTmp/$1.said" 2>&1
	rigKidNoted "$1"
}
echo "-- 11. the Bash tool's watchdog, where the host has no timeout command --"
rigBashWatch watch-deaf
rigAssert "the call is said to have timed out" "$( rigSays 'TIMED OUT after 2 seconds' "$( < "$rigTmp/watch-deaf.said" )" )" 1
rigAssert "and leaves no child that ignores TERM" "$( rigLives "$rigKid" )" gone

## A stand-in for the tooling entry point, which runs the script it is given.
rigExecOrigin="$rigTmp/origin"
mkdir -p "$rigExecOrigin/myx/myx.distro-agents/sh-scripts" || exit 1
printf '%s\n' '#!/usr/bin/env bash' 'eval "$( cat )"' > "$rigExecOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" || exit 1
chmod +x "$rigExecOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" || exit 1
rigExecWatch(){ ## name, body script, deaf word -- one WorkspaceContextExecute call of 2 seconds; sets rigKid
	mkdir -p "$rigTmp/$1.scratch" || exit 1
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
		. "$1/sh-lib/harness/AgentsHarnessToolsBash.decl.include" || exit 1
		. "$1/sh-lib/run/AgentsTools.RunProcessesBegan.decl.include" || exit 1
		MDLT_ORIGIN="$2" harnessScratch="$3" harnessRunTimeout=0
		AgentsHarnessContext(){ : ; }
		AgentsHarnessContextToolRunMsKeep(){ : ; }
		AgentsHarnessToolWorkspaceContextExecuteRun "$4" "" 2
	' rig-exec "$rigPackage" "$rigExecOrigin" "$rigTmp/$1.scratch" "$( printf 'bash %q %q %q %q' "$2" "$rigKidScript" "$rigTmp/$1.kid" "$3" )" > "$rigTmp/$1.said" 2>&1
	rigKidNoted "$1"
}
echo "-- 12. the WorkspaceContextExecute watchdog --"
for rigCase in "exec-taking $rigWrapScript" "exec-deaf $rigWrapScript deaf" "exec-orphan $rigOrphanScript deaf" ; do
	read -r rigName rigBodyScript rigDeaf <<< "$rigCase"
	rigExecWatch "$rigName" "$rigBodyScript" "$rigDeaf"
	rigAssert "$rigName: the call is said to have timed out" "$( rigSays 'TIMED OUT after 2 seconds' "$( < "$rigTmp/$rigName.said" )" )" 1
	rigAssert "$rigName: and leaves no child" "$( rigLives "$rigKid" )" gone
done

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS PROCESS LEFTOVER MARK CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'HARNESS_PROCESS_LEFTOVER_MARK: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
