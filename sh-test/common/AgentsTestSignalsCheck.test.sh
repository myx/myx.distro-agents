#!/usr/bin/env bash
## Behavioural check on the one way a check of sh-test signals a process it kept for later
## (sh-test/check-fixtures/rig-processes.include.sh), and the guard over every other signal of sh-test and
## over every signal of the tooling itself (sh-lib, sh-scripts, builders).
## A process id is a number the system gives again, on a busy host within about a minute: a check that keeps the
## pid of a stand-in and signals it minutes later, in a cleanup or in a trap, signals whoever has that number then.
## Held here:
##   1. THE HELPER, run on stand-in processes of this check's own. A process it noted and that is still itself is
##      signalled. A pid it never noted is not. A NOTED PID WHOSE PROCESS IS GONE AND WHOSE NUMBER ANOTHER PROCESS
##      HAS TAKEN IS NOT SIGNALLED: the note says when its process began, the process that has the number now began
##      at another time, and it lives on, by a plain signal, with its children, from a note kept in a file, and as
##      a group, and with what that started too, not only its direct child. A process group is signalled only while a process
##      this check noted is still itself and a member of it: by its leader, by a member noted earlier once the
##      leader is gone, never where none of its members was noted, never the group this check itself runs in. A
##      stand-in notes itself into a file, and a watchdog in a subshell has the notes of the shell that started it.
##      When a process began is read by the tooling's own reading and by no second one.
##   2. THE GUARD. Every signal a file of sh-test sends outside the helper is on the one list below, each with the
##      reason it is left as it is. A new one that is not on the list fails this check, and so does a line of the
##      list that no longer stands in the code as often as it says. A signal to a kept pid goes through the helper;
##      one is added to the list only with the reason its target cannot be gone and its number given again before
##      the signal. Not read as a signal: a probe (`kill -0`, python `os.kill(pid, 0)`), which sends nothing; a
##      comment line; the word inside other text (the manager's kill key and operation, a row it prints).
##   3. THE SAME GUARD OVER THE TOOLING. Every signal a file of sh-lib, sh-scripts or builders sends is on a list of
##      its own, each with where its target comes from and why that is the process meant, or, where it is not
##      shown to be, that it is LEFT so and why: a pid kept in a variable or a file and signalled later by the
##      number alone is NOT SAFE, and the list says so of each that stands. A new signal in the tooling fails this
##      check until it is listed; one sent after a wait keeps its process by when it began
##      (AgentsToolsRunProcessesBegan), as the watchdogs do (AgentsHarnessHookWatchdogCheck,
##      AgentsToolingWatchdogsCheck, AgentsMcpCallWatchdogCheck), and one read from a file is kept there with when
##      it began (AgentsConsoleSessionSignalsCheck). The help texts (*.md) send nothing and are not read.
## Red: without the start time in the note (a helper that signals any pid it once noted), section 1 fails on the
## number another process has taken; a `kill "$somePid"` added to any file of sh-test fails section 2, and one
## added to any file of sh-lib fails section 3.
## Offline: stand-ins of this check alone (sleep, a shell that waits), all ended at its end; nothing is requested.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTest="$rigPackage/sh-test"
rigHelper="$rigTest/check-fixtures/rig-processes.include.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHelper" ] || rigRefuse "the rig's process helper is not at the origin this workspace resolves: $rigHelper"
. "$rigHelper" || rigRefuse "the rig's process helper could not be read: $rigHelper"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTestSignalsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## Every stand-in of this check, each with when it began, whatever a scenario does to the helper's own notes:
## at the end each is ended, with what it started, only while it is still itself.
rigStandIns="" rigCleanNoted=""
trap 'rigProcNoted="$rigCleanNoted" ; rigProcSignalWithChildren KILL $rigStandIns || : ; rm -rf -- "$rigTmp"' EXIT

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigKeep(){ ## pid... -- a stand-in of this check, for its end
	rigStandIns="$rigStandIns $*"
	rigCleanNoted="$rigCleanNoted
$( rigProcBegan "$@" )"
}
rigStand(){ ## -- a stand-in process that only waits; sets rigStandPid. The helper is not told of it: a scenario notes it or does not
	sleep 300 > /dev/null 2>&1 < /dev/null &
	rigStandPid=$!
	disown "$rigStandPid" 2> /dev/null || :
	rigKeep "$rigStandPid"
}
rigAlive(){ ## pid... -- how many of them are processes now
	local aliveCount=0 alivePid
	for alivePid in "$@" ; do ! kill -0 "$alivePid" 2> /dev/null || aliveCount=$(( aliveCount + 1 )) ; done
	printf '%s' "$aliveCount"
}
rigLeftAfter(){ ## pid... -- how many of them are still processes once they had five seconds to end
	local leftTurns=25
	while [ "$( rigAlive "$@" )" != 0 ] && [ "$leftTurns" -gt 0 ] ; do sleep 0.2 ; leftTurns=$(( leftTurns - 1 )) ; done
	rigAlive "$@"
}
rigWaitFile(){ ## file -- waits, ten seconds at most, for it to hold something
	local fileTurns=50
	while [ ! -s "$1" ] && [ "$fileTurns" -gt 0 ] ; do sleep 0.2 ; fileTurns=$(( fileTurns - 1 )) ; done
	[ -s "$1" ]
}
rigGroupOf(){ ## group id -- its members now, a space between them
	ps -A -o pid=,pgid= 2> /dev/null | LC_ALL=C awk -v wantGroup="$1" '$2 == wantGroup { printf "%s ", $1 ; }'
}
## A start that no process of this host has: the note of a process that had a number before the one that has it now.
rigOtherStart="Mon_Jan__1_00:00:00_2001"

echo "-- 1a. a process that was noted and is still itself is signalled; one never noted is not --"
rigStand ; rigOwn="$rigStandPid"
rigProcNote "$rigOwn"
## The pattern is a variable, not inline text: a brace count written straight into this word, command
## substitution and all, is a word bash's own brace expansion scans whole -- `{1,2}` split this single
## word into two before the substitution ever ran, and "1" at the line's own end became a stray word of
## its own. A variable's own content is never rescanned that way.
rigNoteShape="^$rigOwn [A-Z][a-z]{2}_[A-Z][a-z]{2}_[0-9]{1,2}_[0-9:]{8}_[0-9]{4}\$"
rigAssert "control: the note is the pid and when it began, as the tooling keeps a process" "$( printf '%s\n' "$rigProcNoted" | LC_ALL=C grep -c -E "$rigNoteShape" )" 1
rigRc=0 ; rigProcSignal TERM "$rigOwn" || rigRc=$?
rigAssert "a noted process that is still itself is signalled: rc 0, and it is gone" "$rigRc $( rigLeftAfter "$rigOwn" )" "0 0"
rigRc=0 ; rigProcSignal KILL "$rigOwn" || rigRc=$?
rigAssert "once it is gone and nobody has its number, there is nothing to signal: rc 1" "$rigRc" 1
rigStand ; rigNever="$rigStandPid"
rigRc=0 ; rigProcSignal KILL "$rigNever" || rigRc=$?
rigRcWith=0 ; rigProcSignalWithChildren KILL "$rigNever" || rigRcWith=$?
rigAssert "a pid that was never noted is not signalled, alone or with its children: rc 1, and it lives on" "$rigRc $rigRcWith $( rigAlive "$rigNever" )" "1 1 1"

echo "-- 1b. a noted pid whose process is gone and whose number another process has taken is not signalled --"
## The state a kept pid is in once its number came round: the note is of the process that had the number, with when
## that one began; the process that has the number now began at another time. It is a stand-in of this check, so
## that a helper that did signal it would end nothing of anyone else's.
rigStand ; rigTaken="$rigStandPid"
rigTakenChild="$rigTmp/taken.child"
bash -c 'sleep 300 > /dev/null 2>&1 < /dev/null & echo "$!" > "$1" ; wait' rig-taken "$rigTakenChild" > /dev/null 2>&1 < /dev/null &
rigTakenParent=$! ; disown "$rigTakenParent" 2> /dev/null || :
rigWaitFile "$rigTakenChild" || rigRefuse "the stand-in with a child did not start, so nothing below would be measured"
rigKeep "$rigTakenParent" "$( cat "$rigTakenChild" )"
rigNotedBefore="$rigProcNoted"
rigProcNoted="$rigTaken $rigOtherStart
$rigTakenParent $rigOtherStart"
rigRc=0 ; rigProcSignal KILL "$rigTaken" || rigRc=$?
rigAssert "its number taken by another process, a noted pid is not signalled: rc 1, and that process lives on" "$rigRc $( rigAlive "$rigTaken" )" "1 1"
rigRc=0 ; rigProcSignalWithChildren KILL "$rigTakenParent" || rigRc=$?
rigAssert "nor is what that other process started: rc 1, and it and its child live on" "$rigRc $( rigAlive "$rigTakenParent" "$( cat "$rigTakenChild" )" )" "1 2"
printf '%s %s\n' "$rigTaken" "$rigOtherStart" > "$rigTmp/taken.kept"
rigProcNoted=""
rigRc=0 ; rigProcSignalKept KILL "$rigTmp/taken.kept" || rigRc=$?
rigAssert "nor from a note kept in a file: rc 1, and it lives on" "$rigRc $( rigAlive "$rigTaken" )" "1 1"
rigProcNoted="$rigNotedBefore"
rigProcNote "$rigTaken"
rigRc=0 ; rigProcSignal TERM "$rigTaken" || rigRc=$?
rigAssert "control: the same process, noted as itself, is signalled: rc 0, and it is gone" "$rigRc $( rigLeftAfter "$rigTaken" )" "0 0"

echo "-- 1c. a process is signalled with what it started --"
rigProcNote "$rigTakenParent"
rigRc=0 ; rigProcSignalWithChildren TERM "$rigTakenParent" || rigRc=$?
rigAssert "a noted process and the child it started are both ended, though only the process was noted" "$rigRc $( rigLeftAfter "$rigTakenParent" "$( cat "$rigTakenChild" )" )" "0 0"

echo "-- 1d. a process group is signalled only while a process this check noted is still itself and a member of it --"
## A job of this check under job control leads a group of its own. It starts a member, says which, and stays until
## the rig lets it go.
rigJob(){ ## name -- sets rigJobPid, the leader and the group id; the member's pid is in <name>.member
	rm -f "$rigTmp/$1.member" "$rigTmp/$1.go"
	set -m
	( sleep 300 > /dev/null 2>&1 < /dev/null & echo "$!" > "$rigTmp/$1.member" ; while [ ! -e "$rigTmp/$1.go" ] ; do sleep 0.2 ; done ) > /dev/null 2>&1 < /dev/null &
	rigJobPid=$!
	set +m
	disown "$rigJobPid" 2> /dev/null || :
	rigWaitFile "$rigTmp/$1.member" || rigRefuse "the job $1 did not start its member, so nothing of its group would be measured"
	rigKeep "$rigJobPid" "$( cat "$rigTmp/$1.member" )"
}
rigMember(){ cat "$rigTmp/$1.member" ; } ## name
rigJob led ; rigLed="$rigJobPid"
rigAssert "control: the job leads a group of its own, with its member in it, and that is not this check's group" \
	"$( rigGroupOf "$rigLed" | LC_ALL=C grep -c -w -e "$rigLed" ) $( rigGroupOf "$rigLed" | LC_ALL=C grep -c -w -e "$( rigMember led )" ) $( rigGroupOf "$rigLed" | LC_ALL=C grep -c -w -e "$$" )" "1 1 0"
rigRc=0 ; rigProcGroupSignal TERM "$rigLed" || rigRc=$?
rigAssert "a group none of whose members was noted is not signalled: rc 1, the leader and its member live on" "$rigRc $( rigAlive "$rigLed" "$( rigMember led )" )" "1 2"
rigNotedBefore="$rigProcNoted"
rigProcNoted="$rigLed $rigOtherStart"
rigRc=0 ; rigProcGroupSignal KILL "$rigLed" || rigRc=$?
rigAssert "nor a group whose leader's number is noted for a process begun at another time: rc 1, and they live on" "$rigRc $( rigAlive "$rigLed" "$( rigMember led )" )" "1 2"
rigProcNoted="$rigNotedBefore"
rigProcNote "$rigLed"
rigRc=0 ; rigProcGroupSignal TERM "$rigLed" || rigRc=$?
rigAssert "its leader noted and still itself, the group is signalled: rc 0, the leader and its member are gone" "$rigRc $( rigLeftAfter "$rigLed" "$( rigMember led )" )" "0 0"
## The leader gone, a member left: the group is its own still by that member, noted while the leader stood.
rigJob left ; rigLeft="$rigJobPid"
rigProcNote "$rigLeft"
rigRc=0 ; rigProcGroupSignal 0 "$rigLeft" || rigRc=$?
rigAssert "signal 0 sends nothing and notes the members: rc 0, both live on, and the member is noted" "$rigRc $( rigAlive "$rigLeft" "$( rigMember left )" ) $( printf '%s\n' "$rigProcNoted" | LC_ALL=C grep -c "^$( rigMember left ) " )" "0 2 1"
: > "$rigTmp/left.go"
rigAssert "control: the leader ends by itself, and its member stays in the group it led" "$( rigLeftAfter "$rigLeft" ) $( rigGroupOf "$rigLeft" | LC_ALL=C grep -c -w -e "$( rigMember left )" )" "0 1"
rigRc=0 ; rigProcGroupSignal TERM "$rigLeft" || rigRc=$?
rigAssert "the leader gone, the group is signalled by the member noted while it stood: rc 0, and the member is gone" "$rigRc $( rigLeftAfter "$( rigMember left )" )" "0 0"
## The same, with no member noted while the leader stood: nothing shows the group to be this check's own.
rigJob lost ; rigLost="$rigJobPid"
rigProcNote "$rigLost"
: > "$rigTmp/lost.go"
rigAssert "control: the leader, the one process of that group that was noted, is gone, and its member stays" "$( rigLeftAfter "$rigLost" ) $( rigAlive "$( rigMember lost )" )" "0 1"
rigRc=0 ; rigProcGroupSignal KILL "$rigLost" || rigRc=$?
rigAssert "the leader gone and no member noted, the group is not signalled: rc 1, and the member lives on" "$rigRc $( rigAlive "$( rigMember lost )" )" "1 1"
rigOwnGroup="$( ps -o pgid= -p $$ 2> /dev/null | LC_ALL=C tr -d ' ' )"
rigProcNote $$
rigRc=0 ; rigProcGroupSignal 0 "$rigOwnGroup" || rigRc=$?
rigAssert "the group this check itself runs in is never signalled, though the check is noted: rc 1" "${rigOwnGroup:+known} $rigRc" "known 1"

echo "-- 1e. a stand-in notes itself into a file, and a subshell has the notes of the shell that started it --"
bash -c '. "$1" ; rigProcNoteFile "$2" $$ ; exec sleep 300' rig-self "$rigHelper" "$rigTmp/self.began" > /dev/null 2>&1 < /dev/null &
rigSelf=$! ; disown "$rigSelf" 2> /dev/null || :
rigWaitFile "$rigTmp/self.began" || rigRefuse "the stand-in that notes itself did not start, so nothing of its note would be measured"
rigKeep "$rigSelf"
rigAssert "the note a stand-in keeps of itself is its own pid and when it began, one line" "$( LC_ALL=C awk -v wantPid="$rigSelf" '$1 == wantPid && NF == 2 { hit++ ; } END { print NR + 0, hit + 0 ; }' "$rigTmp/self.began" )" "1 1"
rigAssert "control: this shell had no note of it" "$( printf '%s\n' "$rigProcNoted" | LC_ALL=C grep -c "^$rigSelf " )" 0
rigRc=0 ; rigProcSignalKept KILL "$rigTmp/self.began" || rigRc=$?
rigAssert "it is signalled from the note it kept: rc 0, and it is gone" "$rigRc $( rigLeftAfter "$rigSelf" )" "0 0"
rigStand ; rigGuarded="$rigStandPid"
rigProcNote "$rigGuarded"
( sleep 1 ; rigProcSignal TERM "$rigGuarded" ) > /dev/null 2>&1 &
wait $!
rigAssert "a watchdog in a subshell signals what was noted before it was started: gone" "$( rigLeftAfter "$rigGuarded" )" 0

echo "-- 1f. when a process began is read by the tooling's own reading, and by no second one --"
rigCode(){ LC_ALL=C grep -v '^[[:space:]]*#' "$1" ; } ## file -- its lines that are no comment
rigAssert "the helper reads it through AgentsToolsRunProcessesBegan of the tooling, and names no start column of ps itself" \
	"$( rigCode "$rigHelper" | LC_ALL=C grep -c -F 'AgentsToolsRunProcessesBegan' ) $( rigCode "$rigHelper" | LC_ALL=C grep -c -e 'lstart' -e 'etime' -e 'start_time' )" "2 0"
rigAssert "that reading stands in the tooling" "$( LC_ALL=C grep -c '^AgentsToolsRunProcessesBegan(){' "$rigPackage/sh-lib/run/AgentsTools.RunProcessesBegan.include" )" 1
rigAssert "and nothing of the tooling is defined in the check that sourced the helper" "$( type AgentsToolsRunProcessesBegan > /dev/null 2>&1 && echo defined || echo not-defined )" "not-defined"

echo "-- 1g. a process is signalled with what its own child started too, not only its direct child --"
rigDeepChildScript="$rigTmp/deep-child.sh" rigDeepParentScript="$rigTmp/deep-parent.sh"
printf '%s\n' '#!/usr/bin/env bash' 'sleep 300 > /dev/null 2>&1 < /dev/null &' 'echo "$!" > "$1"' 'wait' > "$rigDeepChildScript"
printf '%s\n' '#!/usr/bin/env bash' 'bash "$1" "$2" &' 'echo "$!" > "$3"' 'wait' > "$rigDeepParentScript"
rigDeepGrand="$rigTmp/deep.grandchild" rigDeepChild="$rigTmp/deep.child"
bash "$rigDeepParentScript" "$rigDeepChildScript" "$rigDeepGrand" "$rigDeepChild" > /dev/null 2>&1 < /dev/null &
rigDeepParent=$! ; disown "$rigDeepParent" 2> /dev/null || :
rigWaitFile "$rigDeepChild" || rigRefuse "the deep stand-in's child never started, so nothing below would be measured"
rigWaitFile "$rigDeepGrand" || rigRefuse "the deep stand-in never reached its grandchild, so nothing below would be measured"
rigKeep "$rigDeepParent" "$( cat "$rigDeepChild" )" "$( cat "$rigDeepGrand" )"
rigProcNote "$rigDeepParent"
rigRc=0 ; rigProcSignalWithChildren TERM "$rigDeepParent" || rigRc=$?
rigAssert "a noted process ends what its own child started too, though only the process itself was noted" \
	"$rigRc $( rigLeftAfter "$rigDeepParent" "$( cat "$rigDeepChild" )" "$( cat "$rigDeepGrand" )" )" "0 0"

echo "-- 2. the guard: every signal of sh-test outside the helper is on the list, with its reason --"
## THE REASONS a signal is left outside the helper, each by its name.
rigReasons(){
	printf '%s\n' \
		'@at-once|sent in the statement after its target was started, or was read from the process list or from the live state of a run the rig holds open: no time for the number to come round' \
		'@probed|a job of this shell, in a group it made itself (set -m) where a group is signalled: a probe in the statement before, and at each turn of its wait since it was started, found it running; where a second signal follows it comes a few seconds later, to what the first left' \
		'@still-itself|after a wait, and only while its pid is still the process that began when its watchdog started, by the one reading a process is kept by (AgentsToolsRunProcessesBegan): the line of the list holds that comparison with the signal, so the signal without it is not on the list' \
		'@file-start|a pid kept in a file with when its process began, the two written together by one rename as it was started, and signalled only while that pid is still the process that began then (AgentsToolsRunProcessesBegan): the line of the list holds that comparison with the signal, so the signal without it is not on the list, and a file that holds no start is not signalled by the number alone' \
		'@own-group|a process group by its number, only where its leader is shown to be still the process that was kept as it was started (AgentsToolsRunGroupBegan, AgentsToolsRunProcessesBegan): the line of the list holds that showing with the signal, so the signal without it is not on the list' \
		'@walk-now|to what the walk of a run gave at that moment (AgentsToolsRunProcesses), at once; the second signal only to what is still the process it was (AgentsToolsRunLeft)' \
		'@waited-on|in a trap, to the one process this shell started and waits on then: the variable is empty before that process is started, and is emptied, or the trap taken off, once it has been waited for' \
		'@live-sleep|the one sleep this shell waits on at that very moment' \
		'@running-job|only while the shell lists it among its running jobs (jobs -pr), which no process of another has ever been, with what is under it read at that moment' \
		'@kept-start|kept with when it began and signalled only while its pid is still that process: the keep this check made for itself before the shared helper' \
		'@own-watch|the watch of this very call: it lives until the call returns and a second at most beyond, and is signalled in the statement after the call returned' \
		'@self|to the process itself, which sends it to see that it handles it' \
		'@uncollected|its own child, which it has not collected yet: the number of such a child is never given again' \
		'@own-path|a sweep by pattern that only the processes of this rig can match: the pattern is the path of a file in the temp folder this run made for itself, by mktemp, which only the wait this rig started, and the reader of this very sweep, carry on their command lines; reached only when that wait did not come back' \
		'@handed-on|no signal of the check: a stand-in for the `kill -0` of the tooling under test, which hands every other call of the tooling on as it came' \
		'@text|no signal: the word is text, a row the kill operation of the manager prints, the form of such a row, or a pattern the check reads the code of the tooling with' \
		'@kept-copy|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the kept copy of the previous hooks file, which its diff check holds as it was; its watchdog signals the pid of a hook sixty seconds later by the number alone, which the present sh-lib/harness/AgentsHarnessHooks.sh no longer does (AgentsHarnessHookWatchdogCheck)'
}
## THE LIST. One line a signal: file, under sh-test|how many times it stands there|the text of the signal|its reason,
## by name (@...) or written out. The longest text of a file is taken first.
rigList(){
	printf '%s\n' \
		'session/AgentsAdvanceInputScanStatesCheck.test.sh|1|kill -TERM "$( cat "$rigTmp/b10/console.pid" )"|read from the pid file its stand-in console wrote seconds before, in the statement after the tooling'"'"'s own reading found that pid and its start to be the process the record names; the signal is what the check asserts on' \
		'session/AgentsAdvanceInputScanStatesCheck.test.sh|1|kill "$rigMcpPid"|@probed' \
		'session/AgentsConsoleSessionSignalsCheck.test.sh|1|= "$signalLine" ] && kill "-$1" "$signalPid"|@text' \
		'manager/AgentsConsoleHelpViewerFindCheck.test.sh|1|os.kill(pid, 9)|@uncollected' \
		'manager/AgentsManagerScreenRestartCheck.test.sh|1|stop or kill it first|@text' \
		'manager/AgentsManagerSessionRestartCheck.test.sh|1|stop or kill it first|@text' \
		'manager/AgentsManagerScreenKillLiveCheck.test.sh|1|--plan$'"'"' kill )|@text' \
		'manager/AgentsConsoleStreamTrapCheck.test.sh|1|kill(){|no signal of the check: the stand-in of the rig for the `kill` of the console under test, which keeps what is asked of it, hands a probe on as it came, and a signal only while the stub CLI of the rig has not ended' \
		'manager/AgentsConsoleStreamTrapCheck.test.sh|2|builtin kill "$@"|no signal of the check: the stand-in of the rig for the `kill` of the console under test, which keeps what is asked of it, hands a probe on as it came, and a signal only while the stub CLI of the rig has not ended' \
		'manager/AgentsConsoleStreamTrapCheck.test.sh|1|builtin kill -TERM "$$"|@self' \
		'session/AgentsSignalResetCheck.test.sh|1|kill -s "$0" $$|@self' \
		'manager/AgentsConsoleStreamTrapCheck.test.sh|1|kill -TERM \"\$claudePid\"|@text' \
		'questions/AgentsEscalationVerdictFirstLineCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'questions/AgentsEscalationVerdictFirstLineCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskCheck.test.sh|1|kill -TERM -- "-$askPid"|@probed' \
		'harness/AgentsHarnessAskCheck.test.sh|1|kill -KILL -- "-$askPid"|@probed' \
		'harness/AgentsHarnessAskForgedMarkCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'comms/AgentsSlackJsonReadTimeCheck.test.sh|1|kill -9 "$timedPid" 2> /dev/null|@probed' \
		'comms/AgentsSlackJsonReadTimeCheck.test.sh|2|pkill -f "$rigSleep" 2> /dev/null|@own-path' \
		'harness/AgentsHarnessAskForgedMarkCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskFormsCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskFormsCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskMemberSenderCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskMemberSenderCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskNumberedReplyCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskNumberedReplyCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskOptionsSelectCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskOptionsSelectCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskOwnerBotCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskOwnerBotCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskPlaceCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskPlaceCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskRewaitCheck.test.sh|1|kill -TERM -- "-$askPid"|@probed' \
		'harness/AgentsHarnessAskRewaitCheck.test.sh|1|kill -KILL -- "-$askPid"|@probed' \
		'harness/AgentsHarnessAskSessionWaitCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessAskSessionWaitCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'questions/AgentsHarnessAskThreadCheck.test.sh|1|kill -TERM -- "-$askPid"|@probed' \
		'questions/AgentsHarnessAskThreadCheck.test.sh|1|kill -KILL -- "-$askPid"|@probed' \
		'questions/AgentsHarnessAskVerdictWordsCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'questions/AgentsHarnessAskVerdictWordsCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessEscalationEdgeCheck.test.sh|2|kill "$rigGonePid"|@at-once' \
		'harness/AgentsHarnessHookWatchdogCheck.test.sh|1|kill -TERM "$hookRunPid"|@text' \
		'harness/AgentsHarnessPermissionCheck.test.sh|1|kill -TERM -- "-$rigAskPid"|@probed' \
		'harness/AgentsHarnessPermissionCheck.test.sh|1|kill -KILL -- "-$rigAskPid"|@probed' \
		'harness/AgentsHarnessPermissionFolderCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionFolderCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionContactCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionContactCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionJoinCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionJoinCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionProjectCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionProjectCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionSetAskCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessPermissionSetAskCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessProposeApproveCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'harness/AgentsHarnessProposeApproveCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsHarnessWaitCheck.test.sh|2|kill -TERM "$opPid"|@probed' \
		'harness/AgentsHarnessWaitCheck.test.sh|2|kill -KILL "$opPid"|@probed' \
		'harness/AgentsHarnessWaitCheck.test.sh|2|kill -TERM "$opWatchPid"|@own-watch' \
		'manager/AgentsManagerSessionKillCheck.test.sh|1|kill -KILL "$cleanPid"|@kept-start' \
		'manager/AgentsManagerSessionKillCheck.test.sh|1|kill -TERM "$( rigPid run-hard )"|a stand-in started seconds before, which has just said it is ready and stays five minutes; the TERM it ignores is the control of the scenario' \
		'manager/AgentsManagerSessionKillCheck.test.sh|1|kill sess-one run-a keeper-rig ended spawn-started|@text' \
		'manager/AgentsManagerSessionKillCheck.test.sh|1|kill <.*>|@text' \
		'manager/AgentsManagerSessionKillCheck.test.sh|1|kill <session-id> <spawn-id> <member> <outcome> <status> <pids> <item>|@text' \
		'manager/AgentsManagerSessionKillCheck.test.sh|1|kill +(-[A-Za-z0-9]+ +)?(-- +)?|@text' \
		'comms/AgentsNeedsReplyMarkerCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'comms/AgentsNeedsReplyMarkerCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'questions/AgentsPendingReplyOwnWordsCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'questions/AgentsPendingReplyOwnWordsCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'questions/AgentsPendingReplyRemindCheck.test.sh|1|kill -TERM -- "-$rigAskPid"|a job of this shell in a group the rig made itself (set -m), which waits for an answer that never comes: a probe each second until two seconds before found it running' \
		'questions/AgentsPendingReplyRemindCheck.test.sh|1|kill -KILL -- "-$rigAskPid"|a job of this shell in a group the rig made itself (set -m), which waits for an answer that never comes: a probe each second until two seconds before found it running' \
		'grants/AgentsPermissionPostLeadCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'grants/AgentsPermissionPostLeadCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'harness/AgentsRefusedTargetDecodeCheck.test.sh|1|kill -TERM -- "-$askPid"|@probed' \
		'harness/AgentsRefusedTargetDecodeCheck.test.sh|1|kill -KILL -- "-$askPid"|@probed' \
		'board/AgentsReviewFlowCheck.test.sh|1|kill "$pipedPid"|@probed' \
		'mcp/AgentsRootSessionEndCheck.test.sh|1|kill -INT -"$rigRootPid"|to the group its own stand-in for a terminal made (setpgrp), a second after a probe found its leader waiting; the interrupt is what the check asserts on' \
		'mcp/AgentsRootSessionEndCheck.test.sh|1|kill -KILL -"$rigRootPid"|@probed' \
		'runner/AgentsRunExecute.sh|1|kill "-$endSignal" "$endPid"|@at-once' \
		'runner/AgentsRunExecute.sh|1|kill "$watchSleep"|the one sleep this watch waits on at that very moment: the variable is emptied as soon as that wait returns' \
		'runner/AgentsRunExecute.sh|1|kill "$runStallPid"|@running-job' \
		'common/AgentsRunTestsQueueCheck.test.sh|1|kill -TERM "$rigPidB"|@at-once' \
		'common/AgentsRunTestsQueueCheck.test.sh|1|kill -KILL "$rigSlotGiver" "$rigPidA"|@at-once' \
		'check-fixtures/runner-slot-keeper.py|1|os.killpg(child, group_signal)|the process group the keeper made for its own child, signalled only while that child is alive or ended and not yet reaped (it is waited for with WNOWAIT), so the group id is still that test and no other' \
		'common/AgentsRunTestsStallCheck.test.sh|1|kill -KILL "$1" $( rigUnder "$1" )|@running-job' \
		'common/AgentsRunTestsStallCheck.test.sh|1|kill -STOP "$rigWorkerPid"|@at-once' \
		'comms/AgentsSessionAddressCheck.test.sh|1|kill -TERM -- "-$askPid"|@probed' \
		'comms/AgentsSessionAddressCheck.test.sh|1|kill -KILL -- "-$askPid"|@probed' \
		'comms/AgentsSlackSendLogAppendCheck.test.sh|1|os.kill(os.getpid(), signal.SIGTERM)|@self' \
		'session/AgentsSpawnConsoleRunCheck.test.sh|1|kill(){|@handed-on' \
		'session/AgentsSpawnConsoleRunCheck.test.sh|1|builtin kill "$@"|@handed-on' \
		'session/AgentsSpawnDetachCheck.test.sh|1|kill "$!"|@at-once' \
		'session/AgentsSpawnProxyCloseCommitCheck.test.sh|1|kill -TERM -- "-$rigProxyPid"|four seconds after the rig started it as its own job, in a group of its own (set -m); the interrupt is what the check asserts on' \
		'session/AgentsSpawnProxyCloseCommitCheck.test.sh|1|kill -KILL -- "-$rigProxyPid"|@probed' \
		'member/AgentsWaitRoundCheck.test.sh|1|kill -TERM -- "-$callPid"|@probed' \
		'member/AgentsWaitRoundCheck.test.sh|1|kill -KILL -- "-$callPid"|@probed' \
		'member/AgentsWaitRoundCheck.test.sh|1|pkill -TERM -P "$rigOpPid"|@probed' \
		'member/AgentsWaitRoundCheck.test.sh|1|kill -TERM "$rigOpPid"|@probed' \
		'member/AgentsWaitRoundCheck.test.sh|1|kill -TERM "$rigOpLeft"|@own-path' \
		'check-fixtures/AgentsHarnessHooks.legacy.sh|1|kill -TERM "$hookRunPid"|@kept-copy' \
		'check-fixtures/AgentsHarnessHooks.legacy.sh|1|kill -TERM "$hookWatchPid"|@kept-copy' \
		'check-fixtures/runner-slot-keeper.py|1|os.kill(int(tree_pid), group_signal)|to what the walk of the test tree gave at that moment (ps -A read fresh, every pid whose ancestor is the keepers own child), at once: no pid is kept across a gap' \
		'harness/AgentsToolTaskHarnessCheck.test.sh|1|kill -TERM -- "-$reapPid"|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort reap at the checks own exit, from a pid file with no start kept beside it; the checks own result never depends on it, only a stray process on a busy host might' \
		'harness/AgentsToolTaskHarnessCheck.test.sh|1|kill -TERM "$reapPid" 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the fallback plain-pid form of the same reap, for a run with no real process group; the same gap as the group kill just before it' \
		'harness/AgentsToolTaskHarnessCheck.test.sh|1|pkill -TERM -f "$rigTmp"|@own-path' \
		'mcp/AgentsMcpServerEndsHandlersCheck.test.sh|1|pkill -f "sleep 612" 2>/dev/null ; pkill -f "sleep 673" 2>/dev/null ; rm -rf -- "$rigTmp"|a sweep by command line on two sleep durations chosen for this check alone and matched nowhere else on the host: no pid is kept, and whatever else carried either on its command line would be reached too' \
		'mcp/AgentsMcpServerEndsHandlersCheck.test.sh|1|kill -TERM "$runPid" 2> /dev/null|NOT SAFE, LEFT: the server started a few lines and one sleep before, read into runPid by $!, with no start kept beside it to recheck' \
		'mcp/AgentsMcpServerEndsHandlersCheck.test.sh|1|pkill -f "sleep 673" 2> /dev/null|a sweep by command line on a sleep duration chosen for this check alone and matched nowhere else on the host: no pid is kept, and whatever else carried it on its command line would be reached too' \
		'mcp/AgentsMcpToolListFixedCheck.test.sh|1|kill "$rigPid" 2> /dev/null|the server this check started, read into rigPid by $! at its own start, signalled once at the check'"'"'s exit' \
		'mcp/AgentsMcpToolTaskCheck.test.sh|1|kill -TERM -- "-$reapPid"|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort reap at the checks own exit, from a pid file with no start kept beside it; the checks own result never depends on it, only a stray process on a busy host might' \
		'mcp/AgentsMcpToolTaskCheck.test.sh|1|kill -TERM "$reapPid" 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the fallback plain-pid form of the same reap, for a run with no real process group; the same gap as the group kill just before it' \
		'mcp/AgentsMcpToolTaskCheck.test.sh|1|pkill -TERM -f "$rigTmp"|@own-path' \
		'session/AgentsToolTaskCheck.test.sh|1|kill -TERM -- "-$reapPid"|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort reap at the checks own exit, from a pid file with no start kept beside it; the checks own result never depends on it, only a stray process on a busy host might' \
		'session/AgentsToolTaskCheck.test.sh|1|kill -TERM "$reapPid" 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the fallback plain-pid form of the same reap, for a run with no real process group; the same gap as the group kill just before it' \
		'member/AgentsIdleWaitForkCheck.test.sh|1|kill -TERM "$rigOrphanPid"|@probed' \
		'check-fixtures/manager-screen.driver.py|1|process.kill()|@uncollected' \
		'check-fixtures/manager-screen.driver.py|1|os.killpg(process.pid, signal.SIGKILL)|@uncollected' \
		'check-fixtures/manager-screen.vt.stub.py|1|process.send_signal(getattr(signal, words[0]))|@uncollected' \
		'check-fixtures/manager-screen.vt.stub.py|2|process.kill()|@uncollected' \
		'member/AgentsWaitOwnPostRepliesCheck.test.sh|1|kill -TERM "$waitPid"|@probed' \
		'member/AgentsWaitOwnPostRepliesCheck.test.sh|1|kill -KILL "$waitPid"|@probed' \
		'member/AgentsWaitOwnPostRepliesCheck.test.sh|1|kill -TERM "$waitWatch"|@own-watch' \
		'member/AgentsWaitChatFloorCheck.test.sh|1|kill -TERM "$waitPid"|@probed' \
		'member/AgentsWaitChatFloorCheck.test.sh|1|kill -KILL "$waitPid"|@probed' \
		'member/AgentsWaitChatFloorCheck.test.sh|1|kill -TERM "$waitWatch"|@own-watch' \
		'member/AgentsWaitSourceModeCheck.test.sh|1|kill -TERM "$waitPid"|@probed' \
		'member/AgentsWaitSourceModeCheck.test.sh|1|kill -KILL "$waitPid"|@probed' \
		'member/AgentsWaitWakeLatencyCheck.test.sh|1|kill -TERM "$waitPid"|@probed' \
		'member/AgentsWaitWakeLatencyCheck.test.sh|1|kill -TERM "$rigScanPid"|@probed' \
		'questions/AgentsEscalationWaitTrapCheck.test.sh|1|kill -"$2" "$waitPid"|@uncollected' \
		'member/AgentsWaitSourceModeCheck.test.sh|1|kill -TERM "$waitWatch"|@own-watch' \
		'comms/AgentsWakePokeCheck.test.sh|1|kill $( jobs -pr )|@running-job' \
		'harness/AgentsToolWindowCheck.test.sh|1|kill -TERM -- "-$reapPid" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort reap at the rig'"'"'s end of the group from a pid file the rig'"'"'s session wrote, with no start kept beside it; the check'"'"'s result never depends on it, only a stray process of the rig does' \
		'member/AgentsWaitRepliesFirstLookCheck.test.sh|1|kill "$watchSleep" 2> /dev/null|the watchdog subshell'"'"'s own sleep, started by & and read into watchSleep by $! in that subshell, waited on right after, signalled from the subshell'"'"'s own TERM trap: a child whose number the subshell keeps' \
		'member/AgentsWaitRepliesFirstLookCheck.test.sh|1|kill -0 "$waitPid" 2> /dev/null|a probe that ends nothing, of the wait the parent shell started by & and waits on' \
		'member/AgentsWaitRepliesFirstLookCheck.test.sh|1|kill -TERM "$waitPid" 2> /dev/null ; sleep 2 ; kill -KILL "$waitPid" 2> /dev/null|the wait the parent shell started by & and read into waitPid by $!, which the parent is waiting on while this watchdog runs, so the system keeps its number until that wait returns' \
		'member/AgentsWaitRepliesFirstLookCheck.test.sh|1|kill -TERM "$waitWatch" 2>/dev/null|the watchdog subshell this shell started by & and read into waitWatch by $!, waited on in the next line, its number kept' \
		'member/AgentsWaitSharedThreadLeakCheck.test.sh|1|kill -0 "$waitPid" 2> /dev/null|a probe that ends nothing, of the wait the parent shell started by & and waits on' \
		'member/AgentsWaitSharedThreadLeakCheck.test.sh|1|kill -TERM "$waitPid" 2> /dev/null ; sleep 2 ; kill -KILL "$waitPid" 2> /dev/null|the wait the parent shell started by & and read into waitPid by $!, which the parent is waiting on while this watchdog runs, so the system keeps its number until that wait returns' \
		'member/AgentsWaitSharedThreadLeakCheck.test.sh|1|kill -TERM "$waitWatch" 2> /dev/null|the watchdog subshell this shell started by & and read into waitWatch by $!, waited on in the next line, its number kept' \
		'session/AgentsAcceptEndsRunCheck.test.sh|1|for rigOne in $rigPids ; do kill -KILL "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort KILL at the rig'"'"'s end of the processes this check started by & and disowned, read by $! with no start kept beside them; a disowned child is reaped as it ends, so its number may be another'"'"'s by the exit; the check'"'"'s result never depends on it' \
		'session/AgentsActivityStatesCheck.test.sh|1|for rigOne in $rigPids ; do kill -KILL "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the same best-effort KILL at the rig'"'"'s end of disowned processes read by $!, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsAuthorityUpCheck.test.sh|1|for rigOne in $rigPids ; do kill -KILL "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the same best-effort KILL at the rig'"'"'s end of disowned processes read by $!, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsCloseChildrenCheck.test.sh|1|for rigOne in $rigPids ; do kill -KILL "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the same best-effort KILL at the rig'"'"'s end of disowned processes read by $!, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsCloseOwnsRunsCheck.test.sh|1|for rigOne in $rigPids ; do kill -KILL "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the same best-effort KILL at the rig'"'"'s end of disowned processes read by $!, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsControlEndsCheck.test.sh|1|for rigOne in $rigPids ; do kill -KILL "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the same best-effort KILL at the rig'"'"'s end of disowned processes read by $!, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsSuperviseScanCheck.test.sh|1|for rigOne in $rigPids ; do kill -KILL "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the same best-effort KILL at the rig'"'"'s end of disowned processes read by $!, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsSuperviseRigCheck.test.sh|1|for rigOne in $rigPids ; do kill -KILL "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort KILL at the rig'"'"'s end of processes this check started by & and kept by $!, no start kept beside them; the check'"'"'s result never depends on it' \
		'session/AgentsSuperviseRigCheck.test.sh|1|for rigOne in $rigPids ; do kill -TERM "$rigOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the TERM before the KILL of the same best-effort end' \
		'session/AgentsBusyRunImmediateMessageCheck.test.sh|1|kill -TERM -- "-$reapPid" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort reap at the rig'"'"'s end of the group from a pid file the rig'"'"'s session wrote, with no start kept beside it; the check'"'"'s result never depends on it' \
		'session/AgentsBusyRunImmediateMessageCheck.test.sh|1|kill -TERM "$reapPid" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the plain-pid form of the same reap, for a run with no process group of its own' \
		'session/AgentsBusyRunImmediateMessageCheck.test.sh|1|for reapOne in $rigPids ; do kill -KILL "$reapOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort KILL at the rig'"'"'s end of processes this check started by & and kept by $!, no start kept beside them; the check'"'"'s result never depends on it' \
		'session/AgentsBusyRunImmediateMessageCheck.test.sh|1|kill -TERM -- "-$endPid" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort end of a run'"'"'s group from a pid file the rig'"'"'s session wrote, with no start kept beside it; the check'"'"'s result never depends on it' \
		'session/AgentsBusyRunImmediateMessageCheck.test.sh|1|kill -TERM "$endPid" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the plain-pid form of the same end, for a run with no process group of its own' \
		'session/AgentsSuperviseResumeCheck.test.sh|1|for cleanOne in $rigPids ; do kill -TERM "$cleanOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort TERM at the rig'"'"'s end of processes this check started by & and kept by $!, no start kept beside them; the check'"'"'s result never depends on it' \
		'session/AgentsSuperviseResumeCheck.test.sh|1|for cleanOne in $rigPids ; do kill -KILL "$cleanOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the KILL after the TERM of the same best-effort end' \
		'session/AgentsSuperviseStallCheck.test.sh|1|for reapOne in $rigPids ; do kill -TERM "$reapOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort TERM at the rig'"'"'s end of disowned processes read by $!, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsSuperviseStallCheck.test.sh|1|for reapOne in $rigPids ; do kill -KILL "$reapOne" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the KILL after the TERM of the same best-effort end' \
		'check-fixtures/rig-temp.include.sh|1|rigProcSignal TERM "$threadPid" ; else kill -TERM "$threadPid" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the plain kill is the fallback of rigCommsThreadEnd where the processes helper is not loaded; every check that sources this fixture has it, and the signal then goes through rigProcSignal, which keeps the thread by when it began' \
		'session/AgentsDutyKillRestartCheck.test.sh|1|for rigEach in $rigPids ; do kill -9 "$rigEach" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort KILL at the rig'"'"'s end of the check'"'"'s own sleeps, read by $! in rigProcess, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsSpawnQueueCheck.test.sh|1|for rigEach in $rigPids ; do kill -9 "$rigEach" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort KILL at the rig'"'"'s end of the check'"'"'s own sleep, read by $! in a subshell, no start kept; the check'"'"'s result never depends on it' \
		'session/AgentsDutyKillRestartCheck.test.sh|1|kill -9 "$killPid" 2> /dev/null|a sleep 600 of the check'"'"'s own, started in rigProcess a few statements before and read by $! there, each killed once and then waited for until gone: the check ends long before the sleep would, so its number cannot have come round' \
		'session/AgentsSpawnQueueCheck.test.sh|1|kill -9 "$rigDutyPid" 2> /dev/null|a sleep 600 of the check'"'"'s own, started in a subshell a few statements before and read by $! there, killed once and then waited for until gone: the check ends long before the sleep would, so its number cannot have come round' \
		'session/AgentsRegistryTtlCheck.test.sh|1|kill -KILL "$rigLivePid" 2> /dev/null|@uncollected' \
		'session/AgentsScheduleOneThreadCheck.test.sh|1|kill -TERM "$rigServe1" 2> /dev/null|@uncollected' \
		'session/AgentsScheduleOneThreadCheck.test.sh|1|kill -TERM "$rigSchThread" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the schedule thread'"'"'s pid read from its thread.lock, which holds no start beside it; the thread was shown holding that lock in the statement before, and serves until this TERM' \
		'team-data/AgentsKnowledgeStoreCheck.test.sh|1|kill "$rigHoldPid" 2> /dev/null|@uncollected' \
		'team-data/AgentsTeamDataWriteUnderLockCheck.test.sh|1|kill -TERM "$stopPid" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the pid of a thread this rig left running, read from its lock file in rigThreadStop, which holds no start beside it; the rig made that thread and waits for its lock to go after the TERM' \
		'session/AgentsScheduleThreadCheck.test.sh|1|kill -9 "$rigPid1" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the schedule thread'"'"'s pid read from its thread.lock by rigThreadPid, which holds no start beside it; a probe in the statement before found it alive, and the thread serves until this KILL' \
		'member/AgentsIncomingSyncBoundCheck.test.sh|1|for rigOne in $rigPids ; do kill -TERM "$rigOne" 2> /dev/null|no signal of the check: rigPids is set empty once and never filled, so the trap'"'"'s loop runs over nothing; a stand-in of the check that keeps a pid there would have to note it through rig-processes' \
		'harness/AgentsToolWindowCheck.test.sh|1|pkill -TERM -f "$rigTmp"|@own-path' \
		'harness/AgentsToolWindowCheck.test.sh|1|kill -TERM "$reapPid" 2> /dev/null|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the plain-pid form of the same reap, for a run with no process group of its own; the same gap as the group kill before it' \
		'harness/AgentsInterruptedStatesCheck.test.sh|1|kill -KILL "$1" $( rigUnder "$1" ) 2> /dev/null|a background job of this shell (jobs -pr) that is still running, not waited on, so its number is kept for it, with what runs under it read from the process list in the same statement' \
		'harness/AgentsInterruptedStatesCheck.test.sh|1|kill -TERM -- "-$rigStopPid"|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a best-effort reap at the rig'"'"'s end of a process group from a pid file the rig'"'"'s sessions wrote, with no start kept beside it; the check'"'"'s result never depends on it' \
		'harness/AgentsBashKillGuardCheck.test.sh|2|pkill -f rig-nothing-named-so|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|killall rig-nothing-named-so|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|kill -TERM $(pgrep -f rig-nothing-named-so)|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|xargs kill|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|kill -9 -1|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|pkill -TERM -f rig-nothing-named-so|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|pkill is a word here|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|kill -0 99999999|@text' \
		'config/AgentsTempNamesCheck.test.sh|1|kill -s TERM $$|@text' \
		'config/AgentsTempNamesCheck.test.sh|1|kill -s INT $$|@text' \
		'config/AgentsTempNamesCheck.test.sh|1|kill -s HUP $$|@text' \
		'harness/AgentsBashCwdRefusalHintCheck.test.sh|1|pkill -TERM -f "$rigTmp"|the processes whose command names the unique rig folder of this check, read at that moment, so no kept number is signalled and no process outside the rig matches' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|# pkill nothing|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|2|kill -TERM $rigSleep|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|kill -0 $rigSleep|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|kill -TERM -- -$rigSleep|@text' \
		'harness/AgentsBashKillGuardCheck.test.sh|1|kill -0 "$rigSleep" 2> /dev/null|a probe that ends nothing, of the sleep this check started by & and has not waited on yet' \
		'harness/AgentsBashKillGuardCheck.test.sh|2|kill "$rigSleep" 2> /dev/null|the sleep this check started by & as the process no run owns, read into rigSleep by $!, signalled at the end of its section and once more in the EXIT trap; the shell has not waited on it before the first, so the system keeps its number for this child, and it sleeps 300 s while the check runs under a minute' \
		'AgentsRunTestsSweepCheck.test.sh|2|kill "$rigBusyPid" 2> /dev/null|the sleep this check started as the process that names its busy rig, read into rigBusyPid by $! at its start, signalled at the end of its last section and once more in the EXIT trap; it sleeps 300 s and the check runs under a minute, so its number is not given again before' \
		'grants/AgentsPassPermissionUrlTargetCheck.test.sh|1|kill -0 "$boundPid"|a probe that ends nothing, of a child this shell started by & and has not waited on yet' \
		'grants/AgentsPassPermissionUrlTargetCheck.test.sh|1|kill -TERM "$boundPid" 2> /dev/null ; sleep 1 ; kill -KILL "$boundPid" 2> /dev/null|the child this shell started by & the statement before and read into boundPid by $!; the shell has not waited on it, so the system keeps its number for this child, dead or alive, until the wait that follows the signals' \
		'grants/AgentsPermissionSetRecordCheck.test.sh|2|kill -0 "$askPid" 2>/dev/null|a probe that ends nothing, of a child this shell started by & and has not waited on yet' \
		'grants/AgentsPermissionSetRecordCheck.test.sh|1|kill -TERM "$askPid" 2>/dev/null ; sleep 1 ; kill -KILL "$askPid" 2>/dev/null|the ask this shell started by & and read into askPid by $!; the shell has not waited on it, so the system keeps its number for this child, dead or alive, until the wait on the line after' \
		'grants/AgentsPermissionHoldsCheck.test.sh|1|kill -TERM $$ 2|the own pid of the top-level script, read by $$, which a subshell never shadows with its own, so the number is this very process while it is still the one running this line' \
		'grants/AgentsPermissionHoldsCheck.test.sh|1|kill -KILL $$ 2|the same own pid as just above, five seconds later if the first signal did not already end the script' \
		'grants/AgentsPermissionHoldsCheck.test.sh|1|kill "${rigWatchdog:-}" 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the watchdog started at the top of this check, read by $! at that moment, with no start kept beside it to recheck at the trap that signals it' \
		'session/AgentsSpawnSessionParentCheck.test.sh|1|kill $rigChildPids 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: a trap-time sweep of every child pid this check started, each read by $! when it began, with no start kept beside any of them to recheck' \
		'session/AgentsSpawnSessionParentCheck.test.sh|1|kill "$rigChildPid" 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the child started a few lines above, read by $! at that moment, with no start kept beside it to recheck' \
		'session/AgentsSpawnSessionParentCheck.test.sh|1|kill "$rigParentPid" 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the parent loop started a few lines above by this check, read by a command substitution of $!, with no start kept beside it to recheck' \
		'session/AgentsSpawnSessionParentCheck.test.sh|1|kill "$rigChildPid2" 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the same gap as rigChildPid above, for this scenes own second child' \
		'session/AgentsSpawnSessionParentCheck.test.sh|1|kill "$rigParentPid2" 2|NOT SAFE, AND LEFT AS IT IS ON PURPOSE: the same gap as rigParentPid above, for this scenes own second parent loop' \
		'session/AgentsWaitChildSourcesCheck.test.sh|1|kill -TERM "$waitPid" 2>/dev/null ; sleep 2 ; kill -KILL "$waitPid"|@probed' \
		'AgentsRunTestsSweepCheck.test.sh|2|pkill -TERM -P "$rigBusyPid"|the children of this check'"'"'s own child, read by their parent pid at that moment: the parent is not yet waited on, so only its children carry that number' \
		'common/AgentsHookFireCheck.test.sh|2|kill $( jobs -pr )|@running-job' \
		'common/AgentsOnDemandWakeCoalesceCheck.test.sh|2|kill "$rigServer" 2> /dev/null|@uncollected' \
		'common/AgentsOnDemandWakeCoalesceCheck.test.sh|1|kill "$rigAsker" 2> /dev/null|@uncollected' \
		'common/AgentsRigTempRemoveCheck.test.sh|1|kill "$rigOne" 2> /dev/null|@uncollected' \
		'common/AgentsRunTestsYieldBoundCheck.test.sh|1|kill -KILL "$1" $( rigUnder "$1" )|a running background job of this shell, not yet waited on, and every process under it read at that very moment' \
		'common/AgentsScheduleTickAndAskCheck.test.sh|1|kill -KILL $rigStarted|@uncollected' \
		'comms/AgentsDutyDispatchCheck.test.sh|1|kill "$rigAnswerJob"|@uncollected' \
		'comms/AgentsSlackReadBoundedPollCheck.test.sh|1|kill(){|@handed-on' \
		'comms/AgentsSlackReadBoundedPollCheck.test.sh|1|builtin kill "$@"|@handed-on' \
		'config/AgentsTempExitCheck.test.sh|2|kill -s TERM $$|@self' \
		'grants/AgentsPermissionHoldsCheck.test.sh|1|kill "${rigTick:-}" 2> /dev/null|@live-sleep' \
		'harness/AgentsHarnessAskOwnerAboutCheck.test.sh|1|kill -TERM -- "-$callPid" ; sleep 1 ; kill -KILL -- "$callPid"|@uncollected' \
		'harness/AgentsHarnessAskTaggedWakeCheck.test.sh|1|kill -TERM -- "-$askPid" ; sleep 1 ; kill -KILL -- "-$askPid"|@uncollected' \
		'harness/AgentsHarnessAskTaskCheck.test.sh|1|pkill -TERM -f "$rigTmp"|@own-path' \
		'harness/AgentsHarnessRootsIndexParseCheck.test.sh|1|pkill -P "$rigPid"|the children of this check'"'"'s own child, read by their parent pid at that moment: the parent is not yet waited on, so only its children carry that number' \
		'harness/AgentsHarnessRootsIndexParseCheck.test.sh|1|kill "$rigPid" 2> /dev/null|@uncollected' \
		'magic/AgentsRoutineStateUpsertCheck.test.sh|1|kill "$rigLockPid" 2> /dev/null|@uncollected' \
		'manager/AgentsManagerKillOwnChainCheck.test.sh|1|kill -TERM "$rigChild"|@uncollected' \
		'manager/AgentsManagerRestartOneRunCheck.test.sh|2|kill -TERM "$rigPeer"|@uncollected' \
		'member/AgentsOwedRepliesWaitNoteCheck.test.sh|1|kill -TERM "$waitPid" 2>/dev/null ; sleep 2 ; kill -KILL "$waitPid"|@probed' \
		'member/AgentsWaitFloorByRoutineCheck.test.sh|1|kill -TERM "$waitPid" 2>/dev/null ; sleep 2 ; kill -KILL "$waitPid"|@probed' \
		'member/AgentsWaitChatFloorCheck.test.sh|1|pkill -TERM -P "$waitWatch"|the sleep of this check'"'"'s own watchdog, read by its parent pid at that moment: the watchdog is a child of this shell not yet waited on, so only its own children carry that number' \
		'member/AgentsWaitOwnPostRepliesCheck.test.sh|1|pkill -TERM -P "$waitWatch"|the sleep of this check'"'"'s own watchdog, read by its parent pid at that moment: the watchdog is a child of this shell not yet waited on, so only its own children carry that number' \
		'member/AgentsWaitRepliesFirstLookCheck.test.sh|1|pkill -TERM -P "$waitWatch"|the sleep of this check'"'"'s own watchdog, read by its parent pid at that moment: the watchdog is a child of this shell not yet waited on, so only its own children carry that number' \
		'member/AgentsWaitSharedThreadLeakCheck.test.sh|1|pkill -TERM -P "$waitWatch"|the sleep of this check'"'"'s own watchdog, read by its parent pid at that moment: the watchdog is a child of this shell not yet waited on, so only its own children carry that number' \
		'member/AgentsWaitSourceModeCheck.test.sh|1|pkill -TERM -P "$waitWatch"|the sleep of this check'"'"'s own watchdog, read by its parent pid at that moment: the watchdog is a child of this shell not yet waited on, so only its own children carry that number' \
		'member/AgentsWaitDirProbeCheck.test.sh|1|kill -TERM "$rigWaitPid"|@uncollected' \
		'monitoring/AgentsMonitoringHealthCheck.test.sh|1|kill "$rigLivePid"|@uncollected' \
		'questions/AgentsOrphanAskSectionCheck.test.sh|1|kill -KILL "$rigOne"|@uncollected' \
		'runner/AgentsRunExecute.sh|1|kill -TERM -- "-$turnChild"|@probed' \
		'runner/AgentsRunExecute.sh|1|kill -TERM "$turnChild"|@probed' \
		'runner/AgentsRunExecute.sh|1|kill -TERM "$oneHolder"|a thread a rig lock names as `<pid> <start>`, signalled only where AgentsRunHolderLives, in the statement before, found that pid still the process that began then' \
		'runner/AgentsRunExecute.sh|1|kill -KILL "$oneHolder"|the hard end of the same thread, only after AgentsRunHolderLives, at the last turn of the loop before, still found it that process' \
		'session/AgentsAuditLogOneFormatCheck.test.sh|1|kill "$rigLivePid"|@uncollected' \
		'session/AgentsDutyKeptSessionCheck.test.sh|1|kill -9 "$rigLivePid"|@uncollected' \
		'session/AgentsDutyKeptSessionDropCheck.test.sh|1|kill -9 "$proxyPid"|NOT SAFE, LEFT: the pid the spawn proxy printed as PID=, read from its output, with no start compared' \
		'session/AgentsExecutorToolsCheck.test.sh|1|kill "$rigLivePid"|@uncollected' \
		'session/AgentsScheduleManualSupervisionCheck.test.sh|1|printf '"'"'kill %s|@text' \
		'session/AgentsThreadCodeWatchCheck.test.sh|2|kill -TERM "$rigPid"|@uncollected' \
		'team-data/AgentsStoreLockFairnessCheck.test.sh|1|kill "$rigPid" 2> /dev/null|@uncollected' \
		'team-data/AgentsStoreLockFairnessCheck.test.sh|1|kill "$rigWaiter" 2> /dev/null|@uncollected' \
		'team-data/AgentsStoreLockFairnessCheck.test.sh|1|kill "$rigHolder" 2> /dev/null|@uncollected'
}
rigToolingList(){
	printf '%s\n' \
		'sh-lib/manager/AgentsConsoleShellScript.template.sh|1|[ -n "$claudePid" ] && kill -TERM "$claudePid"|@waited-on' \
		'sh-lib/harness/AgentsHarnessHooks.sh|1|= "$hookRunBegan" ] && kill -TERM "$hookRunPid"|@still-itself' \
		'sh-lib/harness/AgentsHarnessHooks.sh|1|kill -TERM "$hookWatchPid"|@own-watch' \
		'sh-lib/harness/AgentsHarnessMcpClient.sh|1|= "$runBegan" ] && kill -TERM "$runPid"|@still-itself' \
		'sh-lib/harness/AgentsHarnessMcpClient.sh|1|kill -TERM "$runWatchPid"|@own-watch' \
		'sh-lib/manager/AgentsManagerScreen.Sessions.py|1|kill asked of the tooling: the %s %s|@text' \
		'sh-lib/manager/AgentsTools.OpManagerSessionRestart.include|1|the run still lives: stop or kill it first|@text' \
		'sh-lib/mcp/AgentsTools.InternMcpServer.include|1|kill -TERM "$1" 2> /dev/null|the end of the MCP server alone (S12.3): a request handler kept in flight as pid and start, signalled only while AgentsToolsRunProcessesBegan still gives that start, and below it each process the ps of that moment lists as its child, deepest first, as the myx.common server ends its own handlers' \
		'sh-lib/manager/AgentsManagerScreen.Reads.py|1|call["process"].terminate()|@uncollected' \
		'sh-lib/manager/AgentsManagerScreen.Reads.py|1|call["process"].kill()|@uncollected' \
		'sh-lib/manager/AgentsManagerScreen.Terminal.py|1|os.killpg(process.pid, signal.SIGCONT)|@uncollected' \
		'sh-lib/manager/AgentsManagerScreen.Reads.py|1|os.killpg(call["process"].pid, number)|@uncollected' \
		'sh-lib/manager/AgentsTools.ConsoleSession.include|1|= "$signalLine" ] && kill "-$1" "$signalPid"|@file-start' \
		'sh-lib/mcp/AgentsTools.InternMcpRequest.include|1|kill "$beatSleep"|@live-sleep' \
		'sh-lib/mcp/AgentsTools.InternMcpRequest.include|1|kill -TERM -- "-$3"|@probed' \
		'sh-lib/mcp/AgentsTools.InternMcpRequest.include|1|AgentsToolsRunGroupBegan "$watchBegan" 2> /dev/null )" && { : > "$3" ; kill -TERM -- "-$2"|@own-group' \
		'sh-lib/mcp/AgentsTools.InternMcpRequest.include|1|= "$watchBegan" ] ; then kill -KILL -- "-$2"|@own-group' \
		'sh-lib/mcp/AgentsTools.InternMcpRequest.include|1|kill -KILL $watchLeft|the hard end of a call whose leader the polite one has ended: the group of that number is no longer signalled, and this goes, at once, to what AgentsToolsRunGroupLeft gave at that moment, the members kept while the leader lived that are still the processes they were and what those started since' \
		'sh-lib/mcp/AgentsTools.InternMcpRequest.include|1|kill -TERM -- "-$mcpWatchPid"|@own-watch' \
		'sh-lib/mcp/AgentsTools.InternMcpRequestExecute.include|1|kill -TERM -- "-$mcpWatchPid"|@own-watch' \
		'sh-lib/mcp/AgentsTools.InternMcpRequestSecondary.include|1|kill -TERM -- "-$mcpWatchPid"|@own-watch' \
		'sh-lib/mcp/AgentsTools.InternMcpRequest.include|1|kill -TERM "$mcpBeatPid"|the heartbeat of the call that has just returned: it ends only as that call ends, or on the stop file written in the statement before' \
		'sh-lib/mcp/AgentsTools.InternMcpRequestExecute.include|1|= "$mcpJobKept" ] && kill -TERM -- "-$mcpJobPid"|the kill action of a job: the group of the pid its file names, only while that pid is still the process that began when the file says, kept there with the pid by one rename as the job started (AgentsToolsRunProcessesBegan); the line of the list holds that comparison with the signal, and a file that holds no start is not signalled by the number alone' \
		'sh-lib/harness/AgentsTools.BatchTools.include|1|kill -TERM $cancelTree|a call of a batch and what it started, read from the process list at that very moment from its leader down, the leader an uncollected child of this shell, and signalled at once' \
		'sh-lib/harness/AgentsTools.BatchTools.include|1|kill -KILL $cancelStill|two seconds on, only to those of that call that are still the processes they were when read, by the one reading a process is kept by (AgentsToolsRunProcessesBegan)' \
		'sh-lib/spawn/AgentsTools.SpawnProxyHandbackMissing.include|1|= "$warnRetryBegan" ] && kill -TERM "$warnRetryPid"|@still-itself' \
		'sh-lib/spawn/AgentsTools.SpawnProxyHandbackMissing.include|1|= "$warnRetryBegan" ] && kill -KILL "$warnRetryPid"|@still-itself' \
		'sh-lib/spawn/AgentsTools.SpawnProxyHandbackMissing.include|1|kill "$warnWatchSleep"|@live-sleep' \
		'sh-lib/spawn/AgentsTools.SpawnProxyHandbackMissing.include|1|kill "$warnWatchPid"|@own-watch' \
		'sh-lib/spawn/AgentsTools.SpawnProxyHelpers.include|1|= "$1" ] && kill "-${2:-TERM}" "${1%% *}"|a helper of a run, the reader of its log, the poster of its feed or the poller of its launch, kept with when it began as it was started and signalled only while its pid is still that process, by the one reading a process is kept by (AgentsToolsRunProcessesBegan): the line of the list holds that comparison with the signal' \
		'sh-lib/spawn/AgentsTools.SpawnProxyWaitClose.include|1|kill -TERM "$spawnPid" 2>/dev/null ; AgentsToolsSpawnProxyHelperEnd "$tailBegan"|@waited-on' \
		'sh-lib/spawn/AgentsTools.SpawnProxyWaitClose.include|1|kill -TERM "$spawnPid"|@probed' \
		'sh-lib/spawn/AgentsTools.SpawnProxyWaitClose.include|1|kill -KILL "$spawnPid"|@probed' \
		'sh-lib/manager/AgentsTools.ManagerCheck.include|1|kill -TERM $endFound|the polite end of a check past its bound, at once, to what AgentsToolsRunGroupLeft gave at that moment: the check while it is still the process that began when it was started, and every process it started that stayed in its group, each by its own pid, never the group by its number' \
		'sh-lib/manager/AgentsTools.ManagerCheck.include|1|kill -KILL $endLeft|the hard end of a check past its bound, two seconds after the polite one, at once, to what AgentsToolsRunGroupLeft gave at that moment: of the processes signalled, those that are still the processes they were, each kept with when it began, and what those started since, each by its own pid' \
		'sh-lib/manager/AgentsTools.ManagerRunActivity.include|1|kill -TERM "$hostPid"|@probed' \
		'sh-lib/run/AgentsTools.ManagerSessionKill.include|2|kill -TERM "$killPid"|@walk-now' \
		'sh-lib/run/AgentsTools.ManagerSessionKill.include|1|kill -KILL "$killPid"|@walk-now' \
		'sh-lib/slack/AgentsTools.MemberCommsSlackPresence.include|1|pkill -TERM -f "$presenceMatch"|a sweep by the command line of the tooling'"'"'s own presence holder for one key, its script and that key: no pid is kept, and whatever else carries both on its command line is reached too' \
		'sh-lib/slack/AgentsTools.MemberCommsSlackPresence.include|1|pkill -USR1 -f "$presenceMatch"|a sweep by the command line of the tooling'"'"'s own presence holder for one key, its script and that key: no pid is kept, and whatever else carries both on its command line is reached too' \
		'sh-lib/slack/AgentsTools.MemberCommsSlackSocket.include|1|pkill -TERM -f "$socketMatch"|a sweep by the command line of the tooling'"'"'s own socket receiver for one app: no pid is kept, and whatever else carries that on its command line is reached too' \
		'sh-lib/slack/AgentsTools.CommsSlack.include|1|kill -KILL "$boundSleep"|@uncollected' \
		'sh-lib/slack/AgentsTools.CommsSlack.include|1|kill -TERM "$boundPid"|the read the caller started and still waits on: the probe at the head of this turn of the watch found it, and the caller collects it only once it has ended' \
		'sh-lib/slack/AgentsTools.CommsSlack.include|1|kill -KILL "$boundPid"|the hard end of the same read, a second after the polite one, only while the caller has not ended this watch, which it does only after collecting the read' \
		'sh-lib/slack/AgentsTools.CommsSlack.include|1|kill -TERM "$boundWatch"|@own-watch' \
		'sh-lib/session/AgentsTools.SessionControlDeath.include|1|kill -TERM -- "-$postPid"|@probed' \
		'sh-lib/session/AgentsTools.SessionControlDeath.include|1|kill -KILL -- "-$postPid"|@probed' \
		'sh-lib/session/AgentsTools.SessionControlRequest.include|1|= "$wakeLine" ] && kill -USR1 "$wakePid"|the wake of a control thread, which holds USR1 and ends nothing on it: the pid its pid file names, kept there with when it began by one rename, and signalled only while that pid is still the process that began then (AgentsToolsRunProcessesBegan): the line of the list holds that comparison with the signal; before it the command line of that process is read as the thread of that session, never a call of one tick, and its file of what it takes names the kind, which a thread empties before its shell is replaced' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -TERM -- "-$leftoverPid" 2> /dev/null|@file-start' \
		'sh-lib/comms/AgentsTools.CommsCache.include|1|kill -USR1 "$wantPid" 2> /dev/null|@file-start' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|2|kill $( jobs -p ) 2>/dev/null ; exit 0'"'"' TERM|@uncollected' \
		'sh-lib/harness/AgentsHarnessMcpClient.sh|1|kill $( jobs -p ) 2>/dev/null ; exit 0'"'"' TERM|@uncollected' \
		'sh-lib/harness/AgentsHarnessHooks.sh|1|kill "$watchSleep" 2>/dev/null ; exit 0'"'"' TERM|@waited-on' \
		'sh-lib/mcp/AgentsTools.InternMcpRequest.include|1|kill "$watchSleep" 2>/dev/null ; exit 0'"'"' TERM|@waited-on' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -TERM "$leftoverPid" 2> /dev/null|the pid of the same leftover, after its group was signalled: kept beside it with when it began (AgentsToolsRunProcessesBegan), and signalled only while it is still that process' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -KILL -- "-$leftoverPid" 2> /dev/null|the hard end of the same leftover, two seconds after the polite one: the pid is signalled at once, only while it is still the process that began when the Bash tool started it, kept beside it (AgentsToolsRunProcessesBegan), and a file that holds no start is not signalled by the number alone' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -KILL "$leftoverPid" 2> /dev/null|the hard end of that same pid, after its group: the number kept beside the process it began as, signalled at once' \
		'sh-lib/session/AgentsTools.SessionControlRequest.include|1|kill -TERM -- "-$carryPid"|@probed' \
		'sh-lib/session/AgentsTools.SessionControlRequest.include|1|kill -KILL -- "-$carryPid"|@probed' \
		'sh-lib/harness/AgentsHarnessAccess.include|1|kill -TERM "$reapPid"|the one cleanup of the harness: a pid record stands in its scratch only while the process it names is in flight, and is removed as that process is waited for' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -TERM "$1" 2> /dev/null|@walk-now' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -TERM -- -"$repSendPid"|@probed' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|2|kill -TERM "$harnessWatchPid"|@own-watch' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|= "$harnessRunBegan" ] && kill -TERM -- "-$harnessRunPid"|@still-itself' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|= "$processBegan" ] && processMine=1 && { kill -TERM -"$processPid" 2>/dev/null|@file-start' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -TERM "$processPid" 2>/dev/null|@file-start' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -KILL -"$processPid" 2>/dev/null|the hard end of a stop, sent only inside the branch that signalled the group a moment before and only while that group still has members (kill -0 -"$processPid" in the statement before): a group id is not given to another process while it has members' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|kill -KILL "$processPid" 2>/dev/null|the hard end of a stop, sent only inside the branch that signalled the group a moment before and only while that group still has members (kill -0 -"$processPid" in the statement before): a group id is not given to another process while it has members' \
		'sh-lib/harness/AgentsHarnessWait.include|1|kill -TERM "$afterPid"|after a wait, to the processes read at that moment by the one rule a run is recognised by: no pid is kept across the wait' \
		'sh-lib/harness/AgentsHarnessSpawn.include|1|kill -TERM "$stopPid"|@walk-now' \
		'sh-lib/harness/AgentsHarnessSpawn.include|1|kill -KILL "$stopPid"|@walk-now' \
		'sh-lib/session/AgentsTools.ToolTask.include|3|kill -USR1 "$callSelf"|@self' \
		'sh-lib/common/AgentsTools.TempFiles.include|1|kill -s TERM $$|@self' \
		'sh-lib/common/AgentsTools.TempFiles.include|1|kill -s INT $$|@self' \
		'sh-lib/common/AgentsTools.TempFiles.include|1|kill -s HUP $$|@self' \
		'sh-lib/session/AgentsTools.ToolTask.include|1|kill -TERM -- "-$callTimer"|NOT SAFE, LEFT: the timer started a moment before by this very shell, with no start kept beside its pid or its group to recheck' \
		'sh-lib/session/AgentsTools.ToolTask.include|1|kill -TERM -- "-$callMessenger"|NOT SAFE, LEFT: the messenger started a moment before by this very shell, with no start kept beside its pid or its group to recheck' \
		'sh-lib/session/AgentsTools.ToolTask.include|2|kill -TERM "$callTimer" ${callMessenger:+"$callMessenger"} ${callGrace:+"$callGrace"}|NOT SAFE, LEFT: the fallback plain-pid end of the same two and of the grace timer, for a shell with no real process group, the same gap as the group kill just above; the grace timer is disowned, so its number may already be given again' \
		'sh-lib/session/AgentsTools.ToolTask.include|4|kill -TERM -- "-$callPid"|NOT SAFE, LEFT: the task own pid, signalled with no start kept beside it to recheck' \
		'sh-lib/session/AgentsTools.ToolTask.include|2|kill -TERM "$callPid" 2|NOT SAFE, LEFT: the fallback plain-pid form of the same end, for a shell with no real process group, the same gap' \
		'sh-lib/session/AgentsTools.ToolTask.include|2|kill -KILL -- "-$callPid"|NOT SAFE, LEFT: the hard end of the same task, with no start kept beside its pid to recheck' \
		'sh-lib/session/AgentsTools.ToolTask.include|2|kill -KILL "$callPid" 2|NOT SAFE, LEFT: the fallback plain-pid form of the hard end, for a shell with no real process group, the same gap' \
		'sh-lib/session/AgentsTools.ToolTask.include|1|timeout_action=kill|@text' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|harnessKillPattern="pkill or killall"|@text' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|harnessKillPattern="kill of what pgrep or ps lists"|@text' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|xargs([[:space:]]+-[^[:space:]]+)*[[:space:]]+kill|@text' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|harnessKillPattern="kill through xargs"|@text' \
		'sh-lib/harness/AgentsHarnessToolsBash.include|1|harnessKillPattern="kill of every process"|@text' \
		'sh-lib/member/AgentsTools.Incoming.include|1|kill -TERM -- "-$syncPid"|@probed' \
		'sh-lib/member/AgentsTools.Incoming.include|1|kill -TERM "$syncPid"|@probed' \
		'sh-lib/supervise/AgentsTools.SuperviseClose.include|1|kill -TERM "$closePid"|the pid a run keeps in its `<pid> <start>` file under spawned/, signalled on the one branch where AgentsToolsRunProcessesBegan, read three lines above, gave the start the file holds; a file with no start, or a start that differs, takes another branch and sends nothing' \
		'sh-lib/supervise/AgentsTools.SuperviseClose.include|1|kill -TERM "$closeLivePid"|the pid of a session control thread, read in the statement before from AgentsToolsSessionControlLive, which names it only while its pid file and the process give the same start' \
		'sh-lib/supervise/AgentsTools.SuperviseClose.include|1|kill -KILL "$closePid"|the harder signal of the same branch, one pass later: the note beside the pid file names that very pid and began moment, read in the same pass by AgentsSessionRigTermNoteInto, which says `same` only for the run the pid file and the process both give; a note naming another process is removed and takes this branch with it' \
		'sh-lib/schedule/AgentsTools.ScheduleThread.include|1|kill -TERM "${askHolder%% *}"|the schedule thread that holds `thread.lock`, kept there as `<pid> <start>`, signalled only when AgentsToolsThreadLockHolderLives, read three lines above, found that pid still the process that began then and its code had changed since' \
		'sh-lib/member/AgentsTools.RetestQueue.include|1|kill -TERM -- "-$endRunPid"|the runner tree of a drain, by the pid its lock record keeps with when it began, signalled only where AgentsToolsRetestProcess gives that same start in the statement before' \
		'sh-lib/member/AgentsTools.RetestQueue.include|1|kill -TERM "$endRunPid"|the same pid of the same statement, signalled alone only where its group is refused' \
		'sh-scripts/DistroAgentsDispatcher.fn.sh|1|kill -TERM "${stopHolder%% *}"|the schedule thread that holds `thread.lock`, kept there as `<pid> <start>` by one write as it took the lock, and signalled only when AgentsToolsThreadLockHolderLives, in the statement before, found that pid still the process that began then (AgentsToolsRunProcessesBegan); its other answers, gone or alive with no start to compare, send nothing'
}
## THE READER. A signal is the word of a command that sends one, where it stands as a command: first of its line,
## after what ends or opens a command, or after a word that takes a command; or a call of that name in
## python. A probe sends nothing and is not one. What the list holds for the file is taken out of the line first;
## a signal that is left is not on the list.
rigGuard(){ ## list file, then the files
	LC_ALL=C awk -F'|' '
		function guardSignal( text,    word, pre, post, last ) {
			while ( match( text, /pkill|killall|killpg|kill|\.terminate[ \t]*\(|\.send_signal[ \t]*\(/ ) ) {
				word = substr( text, RSTART, RLENGTH ) ;
				pre = substr( text, 1, RSTART - 1 ) ;
				post = substr( text, RSTART + RLENGTH ) ;
				text = post ;
				if ( substr( word, 1, 1 ) == "." ) { return 1 ; }
				if ( pre ~ /[A-Za-z0-9_]$/ || post ~ /^[A-Za-z0-9_-]/ ) { continue ; }
				if ( post ~ /^[ \t]*\(/ ) {
					if ( post ~ /^[ \t]*\([ \t]*0[ \t]*,/ || post ~ /^[ \t]*\([^,()]*,[ \t]*0[ \t]*\)/ ) { continue ; }
					return 1 ;
				}
				if ( pre ~ /\.$/ ) { continue ; }
				if ( post != "" && post !~ /^[ \t]/ ) { continue ; }
				sub( /[ \t]+$/, "", pre ) ;
				last = pre ; sub( /^.*[^A-Za-z0-9_-]/, "", last ) ;
				if ( pre == "" || pre ~ /[;&|(){!`\047"]$/ || last ~ /^(do|then|else|elif|if|while|until|builtin|command|exec|-exec|xargs|nohup|time|sudo|and|or|unless)$/ ) {
					if ( post ~ /^[ \t]+-0([ \t]|$)/ || post ~ /^[ \t]+-s[ \t]+0([ \t]|$)/ || post ~ /^[ \t]+0[ \t]*(,|=>)/ ) { continue ; }
					return 1 ;
				}
			}
			return 0 ;
		}
		FNR == NR {
			if ( $0 == "" ) { next ; }
			if ( NF != 4 || $2 !~ /^[0-9]+$/ || $3 == "" || $4 == "" ) { print "LIST: not `file|times|text|reason`: " $0 ; next ; }
			listTotal++ ; listFile[listTotal] = $1 ; listWant[listTotal] = $2 + 0 ; listText[listTotal] = $3 ; listGot[listTotal] = 0 ;
			next ;
		}
		{
			lineText = $0 ; sub( /^[ \t]+/, "", lineText ) ;
			if ( substr( lineText, 1, 1 ) == "#" ) { next ; }
			if ( lineText !~ /kill|\.terminate|\.send_signal/ ) { next ; }
			## the longest text of the list first, so no signal is taken for the start of a longer one
			do {
				bestAt = 0 ; bestLen = 0 ;
				for ( listAt = 1 ; listAt <= listTotal ; listAt++ ) {
					if ( listFile[listAt] == FILENAME && length( listText[listAt] ) > bestLen && index( lineText, listText[listAt] ) ) { bestAt = listAt ; bestLen = length( listText[listAt] ) ; }
				}
				if ( bestAt ) {
					textAt = index( lineText, listText[bestAt] ) ; listGot[bestAt]++ ;
					lineText = substr( lineText, 1, textAt - 1 ) " " substr( lineText, textAt + bestLen ) ;
				}
			} while ( bestAt ) ;
			if ( guardSignal( lineText ) ) { print "NOT ON THE LIST: " FILENAME ":" FNR ": " $0 ; }
		}
		END {
			for ( listAt = 1 ; listAt <= listTotal ; listAt++ ) {
				if ( listGot[listAt] != listWant[listAt] ) { print "LIST: " listFile[listAt] " holds `" listText[listAt] "` " listGot[listAt] " time(s), the list says " listWant[listAt] ; }
			}
		}
	' "$@"
}
rigList > "$rigTmp/list"
rigReasons > "$rigTmp/reasons"
## Every file of sh-test but two: the helper, where the signals of a kept pid are meant to stand, and this check, whose
## list and controls are the texts of signals. What this check itself sends is read further down.
## Its own path is resolved, so the check started by a relative path (`bash sh-test/common/...`) still leaves itself out.
case "$0" in */*) rigSelf="$( cd "${0%/*}" && pwd -P )/${0##*/}" ;; *) rigSelf="$( pwd -P )/$0" ;; esac
rigSelf="${rigSelf#"$( cd "$rigTest" && pwd -P )"/}"
( cd "$rigTest" && find . -type f | LC_ALL=C sed 's|^\./||' | LC_ALL=C grep -v -x -F -e 'check-fixtures/rig-processes.include.sh' -e "$rigSelf" | LC_ALL=C sort ) > "$rigTmp/files"
rigAssert "control: the files of sh-test are read, the runner, the fixtures and the checks among them, and none has a space in its name" \
	"$( [ "$( wc -l < "$rigTmp/files" | LC_ALL=C tr -d ' ' )" -ge 200 ] && echo many ) $( LC_ALL=C grep -c -x -F -e 'AgentsRunTests.sh' -e 'check-fixtures/manager-screen.driver.py' -e 'check-fixtures/AgentsHarnessHooks.legacy.sh' -e 'board/AgentsReviewFlowCheck.test.sh' "$rigTmp/files" || : ) $( LC_ALL=C grep -c ' ' "$rigTmp/files" || : )" "many 4 0"
rigGuardOut="$( cd "$rigTest" && rigGuard "$rigTmp/list" $( cat "$rigTmp/files" ) )"
rigAssert "every signal of sh-test outside the helper is on the list, and every line of the list stands in the code as often as it says (a signal to a pid that was kept goes through the helper, or is listed with the reason its target cannot be gone and its number given again)" "${rigGuardOut:-none}" "none"
rigAssert "every line of the list gives its reason: one of the named ones, or one written out" \
	"$( LC_ALL=C awk -F'|' 'FNR == NR { reasonNamed[$1] = 1 ; next ; } { if ( substr( $4, 1, 1 ) == "@" ? ! ( $4 in reasonNamed ) : length( $4 ) < 20 ) { bad++ ; } ; } END { print FNR + 0 " lines, " bad + 0 " without a reason" ; }' "$rigTmp/reasons" "$rigTmp/list" )" "$( wc -l < "$rigTmp/list" | LC_ALL=C tr -d ' ' ) lines, 0 without a reason"
rigToolingList > "$rigTmp/tooling.list"
rigAssert "and every named reason is used, by the list of the checks or by the list of the tooling below, and says why" "$( cat "$rigTmp/list" "$rigTmp/tooling.list" | LC_ALL=C awk -F'|' 'FILENAME == "-" { reasonUsed[$4] = 1 ; next ; } { if ( ! ( $1 in reasonUsed ) || length( $2 ) < 20 ) { bad++ ; } ; } END { print bad + 0 ; }' - "$rigTmp/reasons" )" 0
## CONTROL LINES: the reader does find a new signal, in each shape, takes a listed one, and reads no probe, no comment, no other text
mkdir -p "$rigTmp/probe/check-fixtures"
printf '%s\n' '	## a comment that says kill "$probePid" is not read' \
	'	while kill -0 "$probePid" 2> /dev/null ; do sleep 1 ; done' \
	'	rigProcSignal TERM "$probePid"' \
	'	rigAssert "the kill key asks first" "[ keys: k kill l log]" "[--manager-session-kill]"' \
	'	{ kill -TERM -- "-$probeOld" ; sleep 1 ; wait "$probeOld" ; } 2> /dev/null' \
	'	trap '"'"'for probeEach in $probePids ; do pkill -P "$probeEach" ; done'"'"' EXIT' \
	'	[ -z "$probeNew" ] || kill "$probeNew" 2> /dev/null' \
	'	( sleep 60 ; kill -KILL -- "-$probeGroup" ) &' \
	'	killall -u "$USER" sleep' \
	'	bash -c '"'"'kill "$1"'"'"' rig-probe "$probeQuoted"' > "$rigTmp/probe/Probe.test.sh"
printf '%s\n' 'if process.poll() is None:' '    process.terminate()' '    os.kill(childPid, signal.SIGTERM)' '    os.kill(childPid, 0)' > "$rigTmp/probe/check-fixtures/probe.py"
printf '%s\n' 'Probe.test.sh|1|kill -TERM -- "-$probeOld"|a reason long enough to stand in a control' > "$rigTmp/probe/list"
rigAssert "control: each signal that is not on the list is found, with its file and line, whatever its shape, and nothing else of those files is" \
	"$( cd "$rigTmp/probe" && rigGuard "$rigTmp/probe/list" Probe.test.sh check-fixtures/probe.py | LC_ALL=C sed 's/^\(NOT ON THE LIST: [^:]*:[0-9]*\):.*/\1/' | LC_ALL=C tr '\n' ' ' )" \
	"NOT ON THE LIST: Probe.test.sh:6 NOT ON THE LIST: Probe.test.sh:7 NOT ON THE LIST: Probe.test.sh:8 NOT ON THE LIST: Probe.test.sh:9 NOT ON THE LIST: Probe.test.sh:10 NOT ON THE LIST: check-fixtures/probe.py:2 NOT ON THE LIST: check-fixtures/probe.py:3 "
printf '%s\n' 'Probe.test.sh|2|kill -TERM -- "-$probeOld"|a reason long enough to stand in a control' 'Probe.test.sh|1|pkill -P "$probeEach"|a reason long enough to stand in a control' 'Probe.test.sh|1|kill "$probeNew"|a reason long enough to stand in a control' \
	'Probe.test.sh|1|kill -KILL -- "-$probeGroup"|a reason long enough to stand in a control' 'Probe.test.sh|1|killall -u "$USER" sleep|a reason long enough to stand in a control' 'Probe.test.sh|1|kill "$1"|a reason long enough to stand in a control' \
	'check-fixtures/probe.py|1|process.terminate()|a reason long enough to stand in a control' 'check-fixtures/probe.py|1|os.kill(childPid, signal.SIGTERM)|a reason long enough to stand in a control' > "$rigTmp/probe/list"
rigAssert "control: with each of them listed nothing is found, and a line of the list that the code holds another number of times is said" \
	"$( cd "$rigTmp/probe" && rigGuard "$rigTmp/probe/list" Probe.test.sh check-fixtures/probe.py )" 'LIST: Probe.test.sh holds `kill -TERM -- "-$probeOld"` 1 time(s), the list says 2'
## END OF CONTROL LINES
## This check itself: what it sends goes through the helper, and nothing else does. Its list, its reasons and its
## control lines are texts of signals and are taken out before it is read.
LC_ALL=C sed -e '/^rigList(){$/,/^}$/d' -e '/^rigToolingList(){$/,/^}$/d' -e '/^rigReasons(){$/,/^}$/d' -e '/^## CONTROL LINES/,/^## END OF CONTROL LINES/d' "$0" > "$rigTmp/Self.test.sh"
printf '%s\n' 'Self.test.sh|0|nothing of this check is listed|whatever it signals goes through the helper' > "$rigTmp/self.list"
rigAssert "this check itself sends no signal outside the helper" "$( cd "$rigTmp" && rigGuard "$rigTmp/self.list" Self.test.sh )$( LC_ALL=C grep -c 'rigProcSignal' "$rigTmp/Self.test.sh" | LC_ALL=C awk '{ print ( $1 > 5 ) ? "" : " and too few through the helper: " $1 ; }' )" ""

echo "-- 3. the same guard over the tooling: every signal of sh-lib, sh-scripts and builders is on its own list --"
( cd "$rigPackage" && find sh-lib sh-scripts builders ../myx.distro-.local/sh-lib/markdown ../myx.distro-.local/sh-lib/output -type f ! -name '*.md' ! -name '*.keep' | LC_ALL=C sort ) > "$rigTmp/tooling.files"
rigAssert "control: the files of the tooling are read, the harness, the spawn proxy, the console template and the builders among them, and none has a space in its name" \
	"$( [ "$( wc -l < "$rigTmp/tooling.files" | LC_ALL=C tr -d ' ' )" -ge 150 ] && echo many ) $( LC_ALL=C grep -c -x -F -e 'sh-lib/harness/AgentsUniversalHarness.sh' -e 'sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include' -e 'sh-lib/manager/AgentsConsoleShellScript.template.sh' -e 'sh-scripts/DistroAgentsTools.fn.sh' -e 'builders/source-prepare/1201-agents-indices.sh' "$rigTmp/tooling.files" || : ) $( LC_ALL=C grep -c ' ' "$rigTmp/tooling.files" || : )" "many 5 0"
rigToolingOut="$( cd "$rigPackage" && rigGuard "$rigTmp/tooling.list" $( cat "$rigTmp/tooling.files" ) )"
rigAssert "every signal of the tooling is on its list, and every line of the list stands in the code as often as it says (a signal sent after a wait keeps its process by when it began, or is listed with where its target comes from)" "${rigToolingOut:-none}" "none"
rigAssert "every line of that list gives its reason: one of the named ones, or one written out" \
	"$( LC_ALL=C awk -F'|' 'FNR == NR { reasonNamed[$1] = 1 ; next ; } { if ( substr( $4, 1, 1 ) == "@" ? ! ( $4 in reasonNamed ) : length( $4 ) < 20 ) { bad++ ; } ; } END { print FNR + 0 " lines, " bad + 0 " without a reason" ; }' "$rigTmp/reasons" "$rigTmp/tooling.list" )" "$( wc -l < "$rigTmp/tooling.list" | LC_ALL=C tr -d ' ' ) lines, 0 without a reason"
## What is left unsafe in the tooling is said so on its line, and counted here: a place that is made safe changes its
## text, so its line and this count go with it, and a new one cannot be added quietly as one more of them.
rigAssert "what is left by the number alone says so: the places not safe, and those not proved, by their lines and how often they stand" \
	"$( LC_ALL=C awk -F'|' 'index( $4, "NOT SAFE, LEFT: " ) == 1 { unsafeLines++ ; unsafePlaces += $2 ; } index( $4, "NOT PROVED, LEFT: " ) == 1 { unprovedLines++ ; unprovedPlaces += $2 ; } END { print "not safe " unsafeLines + 0 " lines " unsafePlaces + 0 " places, not proved " unprovedLines + 0 " lines " unprovedPlaces + 0 " places" ; }' "$rigTmp/tooling.list" )" \
	"not safe 7 lines 14 places, not proved 0 lines 0 places"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ TEST SIGNALS CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'TEST_SIGNALS: OK (%d assertions, offline)\n' "$rigPasses"
