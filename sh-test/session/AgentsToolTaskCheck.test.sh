#!/usr/bin/env bash
## Behavioural check on a tool call that never blocks beyond the caller's control (sh-lib/session/AgentsTools.ToolTask.include).
## Every call runs as a task underneath. Held:
##   1. a call that ends in time returns its own stdout and exit code, replays its stderr, and leaves nothing in the session's processes folder
##      and starts no date, awk or mkdir of its own once its session's folder stands, since every tool call takes this path
##   2. `background` returns within a second with TASK-ID=process-N and the hint; the task goes on, writes through the handle's files, and records its status
##   2a. a `background` call that ends at once, as a correction returned to the caller does, answers in the same result and is no task
##   3. the window (MDAT_TOOL_TASK_SECONDS, which replaces every row of the table) returns the task early, naming the window
##   4. the caller's own timeout returns it early (the default action), naming the timeout
##   5. timeout_action kill ends the task at the timeout and returns what it wrote, the process gone
##   6. a message addressed to the member in the session chat returns it early, and the message is still there afterwards (nothing consumed);
##      a call that is itself a read of what reaches the member (MDAT_TOOL_TASK_NO_MESSAGE=yes, a Wait's probe) runs to its end with it pending
##   7. a returned task is ended after the ceiling (MDAT_TOOL_TASK_CEILING)
##   8. a call from inside a task, or from no session, runs plain
##   9. the early return names the task's output so far in the reply layer's form: its file, its size in bytes and lines, a preview, and how to read the rest
##   10. a call whose waiting shell is ended from outside ends with it: its body, what the body started, and its run folder
## Offline: a rig workspace and a rig session, every call through `env -i`.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/session/AgentsTools.ToolTask.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the tool task include is not in the package: $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package"
rigTmp="$( rigTempDir AgentsToolTaskCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws" rigSession="rig-task-session" rigProc="$rigTmp/ws/.local/agents/sessions/rig-task-session/processes"
mkdir -p "$rigWs/.local/agents" "$rigTmp/home"
## Whatever a returned task left running is ended on the way out: every pid its handles name, and its group.
rigReap(){
	local reapFile reapPid
	for reapFile in "$rigProc"/*.pid ; do
		[ -f "$reapFile" ] || continue
		reapPid="$( head -1 "$reapFile" )"
		[ -z "$reapPid" ] || kill -TERM -- "-$reapPid" 2> /dev/null || kill -TERM "$reapPid" 2> /dev/null || :
	done
	sleep 0.3
}
trap 'rigReap ; rm -rf -- "$rigTmp"' EXIT
rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One call of AgentsToolsTaskCall in a clean shell: the result, as `detached|rc|handle` then the text, and the stderr on a file.
rigCall(){ ## env words (NAME=value)..., then label, background, timeout, action, body (a shell command line the task runs)
	local rigEnvWords=() rigWord
	while [ $# -gt 5 ] ; do rigEnvWords+=( "$1" ) ; shift ; done
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_TOOL_TASK_CEILING=60 "${rigEnvWords[@]+"${rigEnvWords[@]}"}" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ToolTask.include" ; rigBody(){ eval "$1" ; } ; AgentsToolsTaskCall "$1" "$2" "$3" "$4" rigBody "$5" ; printf "%s|%s|%s\n%s\n" "$agentsTaskDetached" "$agentsTaskRc" "$agentsTaskHandle" "$agentsTaskOut"' rig "$@" 2> "$rigTmp/err"
}
rigHead(){ printf '%s\n' "$1" | sed -n 1p ; }
rigText(){ printf '%s\n' "$1" | sed '1d' ; }
rigLeft(){ ( cd "$rigProc" 2> /dev/null && find . -mindepth 1 -maxdepth 1 | LC_ALL=C grep -c . || : ) ; }

echo "-- 1. a call that ends in time --"
rigOut="$( rigCall "rig fast" "" "" "" 'echo hello; echo noise >&2; exit 3' )"
rigAssert "stdout and exit code come back, the call is not detached" "$( rigHead "$rigOut" ):$( rigText "$rigOut" )" "no|3|:hello"
rigAssert "its stderr is replayed" "$( cat "$rigTmp/err" )" "noise"
rigAssert "nothing is left in the processes folder" "$( rigLeft )" "0"
## Shims before date, awk, mkdir, sh and cat on PATH note each start: a call that ends in time, its session's folder standing, starts none of them.
mkdir -p "$rigTmp/shim" || rigRefuse "the shim folder could not be made"
for rigShimmed in date awk mkdir sh cat ; do
	rigShimReal="$( PATH="/usr/bin:/bin:/usr/sbin:/sbin" command -v "$rigShimmed" )" || rigRefuse "no $rigShimmed on the rig PATH"
	printf '#!/bin/sh\nprintf "%%s\\n" %s >> "%s"\nexec "%s" "$@"\n' "$rigShimmed" "$rigTmp/starts.log" "$rigShimReal" > "$rigTmp/shim/$rigShimmed" && chmod +x "$rigTmp/shim/$rigShimmed" || rigRefuse "the $rigShimmed shim could not be written"
done
: > "$rigTmp/starts.log"
rigOut="$( rigCall PATH="$rigTmp/shim:/usr/bin:/bin:/usr/sbin:/sbin" "rig fast" "" "" "" 'echo hello' )"
rigAssert "control: the shimmed call still returns its own result" "$( rigHead "$rigOut" ):$( rigText "$rigOut" )" "no|0|:hello"
rigAssert "it starts no date, awk, mkdir, sh or cat of its own" "$( LC_ALL=C sort "$rigTmp/starts.log" | LC_ALL=C uniq -c | LC_ALL=C awk '{ printf "%s%s=%s", sep, $2, $1 ; sep = " " ; }' )" ""

echo "-- 2. background --"
rigOut="$( rigCall "rig slow" true "" "" 'echo first; sleep 3; echo second' )"
rigAssert "it returns at once, detached, with a handle" "$( rigHead "$rigOut" )" "yes|0|process-1"
rigAssert "the text names the id and the five ways on" "$( rigText "$rigOut" | LC_ALL=C grep -c -e '^TASK-ID=process-1$' -e 'Wait sources=process:process-1' -e 'TaskOutput handle=process-1' -e 'TaskStop handle=process-1' -e 'timeout_action=kill' )" "5"
rigAssert "the handle's files exist: out, err, cmd, pid, began" "$( for rigSuffix in out err cmd pid began ; do [ -e "$rigProc/process-1.$rigSuffix" ] && printf y || printf n ; done )" "yyyyy"
rigPid="$( head -1 "$rigProc/process-1.pid" )"
rigAssert "the task is running and has no status yet" "$( kill -0 "$rigPid" 2> /dev/null && printf running ):$( [ -f "$rigProc/process-1.status" ] && printf status )" "running:"
for rigWait in $(seq 1 60) ; do [ -f "$rigProc/process-1.status" ] && break ; sleep 0.25 ; done
rigAssert "it goes on, ends, and records its status and output through the handle" "$( cat "$rigProc/process-1.status" 2> /dev/null ):$( LC_ALL=C tr '\n' ' ' < "$rigProc/process-1.out" )" "0:first second "

echo "-- 2a. a background call that ends at once answers in the same result --"
## The body takes a fifth of a second, as a check of a message does: long enough that a call returned at once is a task, short of the grace.
rigOut="$( rigCall "rig correction" true "" "" 'sleep 0.2 ; echo "CORRECTION: the message was NOT sent" ; exit 0' )"
rigAssert "it is not detached, and its own text comes back" "$( rigHead "$rigOut" ):$( rigText "$rigOut" )" "no|0|:CORRECTION: the message was NOT sent"
rigAssert "and it leaves no task behind" "$( [ -e "$rigProc/process-2.pid" ] && printf task || printf none )" "none"

echo "-- 3. the window --"
rigOut="$( rigCall MDAT_TOOL_TASK_SECONDS=1 "rig slow" "" "" "" 'sleep 20' )"
rigAssert "the window returns it early, and says so" "$( rigHead "$rigOut" ):$( rigText "$rigOut" | LC_ALL=C grep -c 'the window of 1s passed' )" "yes|0|process-2:1"

echo "-- 4. the caller's timeout --"
rigOut="$( rigCall "rig slow" "" 1 return 'sleep 20' )"
rigAssert "its timeout returns it early, and says so" "$( rigHead "$rigOut" ):$( rigText "$rigOut" | LC_ALL=C grep -c 'your timeout of 1s passed' )" "yes|0|process-3:1"
rigOut="$( rigCall "rig slow" "" 1 "" 'sleep 20' )"
rigAssert "with no action given it returns, never kills" "$( rigHead "$rigOut" )" "yes|0|process-4"

echo "-- 5. timeout_action kill --"
rigOut="$( rigCall "rig slow" "" 1 kill 'echo partial; sleep 21' )"
rigAssert "it ends the task at the timeout and returns what it wrote" "$( rigHead "$rigOut" ):$( rigText "$rigOut" | LC_ALL=C grep -c -e 'was ended at your timeout of 1s' -e '^partial$' )" "no|124|:2"
rigAssert "the sleeping process is gone" "$( ps -ax -o command | LC_ALL=C grep -c '[s]leep 21' || : )" "0"
rigAssert "and no handle was made for it" "$( [ -e "$rigProc/process-5.out" ] && printf made || printf none )" "none"

echo "-- 6. a message addressed to the member --"
rigChat="$rigWs/.local/agents/sessions/$rigSession"
mkdir -p "$rigWs/.local/temp"
printf 'CRIGSES01:1000.000001\n' > "$rigChat/session.thread"
rigChatRun(){ ## code -- in a clean shell with the chat include
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SESSION_ID="$rigSession" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include" ; '"$1"
}
rigChatRun "AgentsToolsSessionChatReaderInit $rigSession keeper-rig" > /dev/null 2>&1
( sleep 2 ; rigChatRun "printf '%s\n' 'hello @keeper-rig' | AgentsToolsSessionChatAppend $rigSession magic-coordinator keeper-rig 1001.000002 CRIGSES01:1000.000001 slack" > /dev/null 2>&1 ) &
rigOut="$( rigCall MDAT_TOOL_TASK_POLL=1 harnessAgent=keeper-rig "rig slow" "" "" "" 'sleep 22' )"
wait
rigAssert "the message returns the call early, and the text says why" "$( rigHead "$rigOut" | cut -d'|' -f1 ):$( rigText "$rigOut" | LC_ALL=C grep -c 'a message for you arrived in the session chat' )" "yes:1"
rigAssert "the message was not consumed: the member's floor still holds it" "$( rigChatRun "AgentsToolsSessionChatFloor $rigSession keeper-rig | grep -c 'hello @keeper-rig'" 2> /dev/null )" "1"
rigOut="$( rigCall harnessAgent=keeper-rig "rig quiet" "" "" "" 'echo done' )"
rigAssert "a call that ends in time is not held back by a message waiting" "$( rigHead "$rigOut" ):$( rigText "$rigOut" )" "no|0|:done"
## The message still waits, so a watcher polling each second would return this call early, as it did the first one above.
rigOut="$( rigCall MDAT_TOOL_TASK_POLL=1 MDAT_TOOL_TASK_NO_MESSAGE=yes harnessAgent=keeper-rig "rig probe" "" "" "" 'sleep 3 ; echo read' )"
rigAssert "a call that reads what reaches the member is not returned early by the message: it runs to its end" "$( rigHead "$rigOut" ):$( rigText "$rigOut" )" "no|0|:read"

echo "-- 7. the ceiling --"
rigOut="$( rigCall MDAT_TOOL_TASK_CEILING=2 "rig slow" true "" "" 'sleep 25' )"
rigHandle="$( rigHead "$rigOut" | cut -d'|' -f3 )"
rigPid="$( head -1 "$rigProc/$rigHandle.pid" )"
for rigWait in $(seq 1 40) ; do [ -f "$rigProc/$rigHandle.status" ] && break ; sleep 0.25 ; done
rigAssert "a returned task is ended at the ceiling and records 137" "$( cat "$rigProc/$rigHandle.status" 2> /dev/null ):$( kill -0 "$rigPid" 2> /dev/null && printf alive || printf gone )" "137:gone"

echo "-- 8. plain runs --"
rigOut="$( rigCall MDAT_TOOL_TASK_INNER=1 "rig inner" true "" "" 'echo plain' )"
rigAssert "inside a task the function runs as a capture" "$( rigHead "$rigOut" ):$( rigText "$rigOut" )" "no|0|:plain"
rigOut="$( env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ToolTask.include" ; rigBody(){ echo plain; } ; AgentsToolsTaskCall x true "" "" rigBody ; printf "%s|%s\n" "$agentsTaskDetached" "$agentsTaskOut"' )"
rigAssert "with no session the function runs as a capture" "$rigOut" "no|plain"

echo "-- 9. the output so far, in a file, in the reply layer's form --"
rigOut="$( rigCall MDAT_TOOL_TASK_SECONDS=1 "rig slow" "" "" "" 'echo alpha; echo beta; echo gamma; sleep 25' )"
rigHandle="$( rigHead "$rigOut" | cut -d'|' -f3 )"
rigAssert "the early return names the file its output so far is in" "$( rigText "$rigOut" | LC_ALL=C grep -c -F -- "$rigProc/$rigHandle.out" )" "1"
rigAssert "and its size, in bytes and in lines" "$( rigText "$rigOut" | LC_ALL=C grep -c -E "KEPT: the whole result, 17 bytes in 3 lines, is in " )" "1"
rigAssert "and shows what the task had written, as the preview" "$( rigText "$rigOut" | LC_ALL=C grep -c -E '^alpha$|^gamma$' )" "2"
rigAssert "and the file itself holds that output, whole" "$( LC_ALL=C tr '\n' ' ' < "$rigProc/$rigHandle.out" )" "alpha beta gamma "

echo "-- 10. a call whose shell is ended from outside --"
## The body names its waiting shell by $$, which a subshell keeps; that shell, sent TERM mid-sleep, takes the body, the sleep and its folder.
rigEndedMark="$rigTmp/ended.mark" rigEndedShell="$rigTmp/ended.shell"
## The run folders the earlier sections left published stand beside it, so only a new one counts.
rigEndedRuns="$( find "$rigProc" -mindepth 1 -maxdepth 1 -name '.run.*' 2> /dev/null | LC_ALL=C grep -c . )"
( rigCall RIG_MARK="$rigEndedMark" RIG_SHELL="$rigEndedShell" "rig ended" "" "" "" 'echo $$ > "$RIG_SHELL" ; sleep 4.31 ; : > "$RIG_MARK"' > /dev/null 2>&1 ) &
rigEndedCall=$!
rigWaited=0
while [ ! -s "$rigEndedShell" ] && [ "$rigWaited" -lt 100 ] ; do sleep 0.1 ; rigWaited=$(( rigWaited + 1 )) ; done
rigEndedPid="$( head -1 "$rigEndedShell" 2> /dev/null )"
rigEndedNamed=named
case "$rigEndedPid" in ''|*[!0123456789]*) rigEndedNamed=none ;; esac
rigAssert "control: the body named the shell that waits on it" "$rigEndedNamed" named
rigProcNote "$rigEndedPid"
rigProcSignal TERM "$rigEndedPid" || :
sleep 2
rigAssert "its sleep is ended with it, before the sleep would end" "$( ps -ax -o command | LC_ALL=C awk '/sleep 4[.]31/ { sleepCount++ ; } END { print sleepCount + 0 ; }' )" "0"
rigAssert "and its run folder is gone" "$( find "$rigProc" -mindepth 1 -maxdepth 1 -name '.run.*' 2> /dev/null | LC_ALL=C grep -c . )" "$rigEndedRuns"
sleep 3
rigAssert "the body never wrote after its sleep" "$( [ -e "$rigEndedMark" ] && printf written || printf none )" none
wait "$rigEndedCall" 2> /dev/null || :

echo "-- 11. a call made inside a subshell of its shell --"
## There $$ names the outer shell, so the pid is read from a child, and the window's signal reaches the shell that waits, never the outer one.
: > "$rigTmp/starts.log"
rigOut="$( env -i HOME="$rigTmp/home" PATH="$rigTmp/shim:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_TOOL_TASK_CEILING=60 MDAT_TOOL_TASK_SECONDS=1 \
	bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ToolTask.include" ; rigBody(){ eval "$1" ; } ; ( AgentsToolsTaskCall "rig nested" "" "" "" rigBody "sleep 20" ; printf "%s|%s\n%s\n" "$agentsTaskDetached" "$agentsTaskRc" "$agentsTaskOut" ) ; printf "outer:%s\n" alive' 2> "$rigTmp/err" )"
rigAssert "its window returns it early, and the outer shell lives on" "$( rigHead "$rigOut" ):$( rigText "$rigOut" | LC_ALL=C grep -c -e 'the window of 1s passed' -e '^outer:alive$' )" "yes|0:2"
rigAssert "its pid is read from one child" "$( LC_ALL=C awk '$0 == "sh" { shCount++ ; } END { print shCount + 0 ; }' "$rigTmp/starts.log" )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ TOOL TASK CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'TOOL_TASK: OK (%d assertions, offline)\n' "$rigPassCount"
