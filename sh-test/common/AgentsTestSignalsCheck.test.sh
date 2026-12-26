#!/usr/bin/env bash
## Holds the helper a check signals a kept process with, and guards every other signal of sh-test and of the tooling.
## Offline: stand-ins of its own alone. What it holds: MAGIC.md, "AgentsTestSignalsCheck: what it holds".
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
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
## Every stand-in with when it began, apart from the helper's notes: each is ended at the end only while still itself.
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
rigStand(){ ## variable to fill with the pid of a stand-in that only waits; the helper is not told of it, a scenario notes it or not
	sleep 300 > /dev/null 2>&1 < /dev/null &
	printf -v "$1" '%s' "$!"
	disown "$!" 2> /dev/null || :
	rigKeep "$!"
}
rigAlive(){ ## pid... -- how many of them are processes now
	local aliveCount=0 alivePid
	for alivePid in "$@" ; do ! kill -0 "$alivePid" 2> /dev/null || aliveCount=$(( aliveCount + 1 )) ; done
	printf '%s' "$aliveCount"
}
rigLeftAfter(){ ## pid... -- how many of them are still processes once they had a bounded time to end
	local leftTurns=25
	while [ "$( rigAlive "$@" )" != 0 ] && [ "$leftTurns" -gt 0 ] ; do sleep 0.2 ; leftTurns=$(( leftTurns - 1 )) ; done
	rigAlive "$@"
}
rigWaitFile(){ ## file -- waits a bounded time for it to hold something
	local fileTurns=50
	while [ ! -s "$1" ] && [ "$fileTurns" -gt 0 ] ; do sleep 0.2 ; fileTurns=$(( fileTurns - 1 )) ; done
	[ -s "$1" ]
}
rigGroupOf(){ ## group id -- its members now, a space between them
	ps -A -o pid=,pgid= 2> /dev/null | awk -v wantGroup="$1" '$2 == wantGroup { printf "%s ", $1 ; }'
}
## A start that no process of this host has: the note of a process that had a number before the one that has it now.
rigOtherStart="Mon_Jan__1_00:00:00_2001"

echo "-- 1a. a process that was noted and is still itself is signalled; one never noted is not --"
rigStand rigOwn
rigProcNote "$rigOwn"
## A variable, not inline text: brace expansion of bash would split a brace count written into the word, substitution and all.
rigNoteShape="^$rigOwn [A-Z][a-z]{2}_[A-Z][a-z]{2}_[0-9]{1,2}_[0-9:]{8}_[0-9]{4}\$"
rigAssert "control: the note is the pid and when it began, as the tooling keeps a process" "$( printf '%s\n' "$rigProcNoted" | LC_ALL=C grep -c -E "$rigNoteShape" )" 1
rigRc=0 ; rigProcSignal TERM "$rigOwn" || rigRc=$?
rigAssert "a noted process that is still itself is signalled: rc 0, and it is gone" "$rigRc $( rigLeftAfter "$rigOwn" )" "0 0"
rigRc=0 ; rigProcSignal KILL "$rigOwn" || rigRc=$?
rigAssert "once it is gone and nobody has its number, there is nothing to signal: rc 1" "$rigRc" 1
rigStand rigNever
rigRc=0 ; rigProcSignal KILL "$rigNever" || rigRc=$?
rigRcWith=0 ; rigProcSignalWithChildren KILL "$rigNever" || rigRcWith=$?
rigAssert "a pid that was never noted is not signalled, alone or with its children: rc 1, and it lives on" "$rigRc $rigRcWith $( rigAlive "$rigNever" )" "1 1 1"

echo "-- 1b. a noted pid whose process is gone and whose number another process has taken is not signalled --"
## The note is of an earlier process of that number; the one holding it now is a stand-in, so a wrong signal harms nobody.
rigStand rigTaken
rigTakenChild="$rigTmp/taken.child"
bash -c 'sleep 300 > /dev/null 2>&1 < /dev/null & echo "$!" > "$1" ; wait' rig-taken "$rigTakenChild" > /dev/null 2>&1 < /dev/null &
rigTakenParent=$! ; disown "$rigTakenParent" 2> /dev/null || :
rigWaitFile "$rigTakenChild" || rigRefuse "the stand-in with a child did not start, so nothing below would be measured"
rigKeep "$rigTakenParent" "$( < "$rigTakenChild" )"
rigNotedBefore="$rigProcNoted"
rigProcNoted="$rigTaken $rigOtherStart
$rigTakenParent $rigOtherStart"
rigRc=0 ; rigProcSignal KILL "$rigTaken" || rigRc=$?
rigAssert "its number taken by another process, a noted pid is not signalled: rc 1, and that process lives on" "$rigRc $( rigAlive "$rigTaken" )" "1 1"
rigRc=0 ; rigProcSignalWithChildren KILL "$rigTakenParent" || rigRc=$?
rigAssert "nor is what that other process started: rc 1, and it and its child live on" "$rigRc $( rigAlive "$rigTakenParent" "$( < "$rigTakenChild" )" )" "1 2"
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
rigAssert "a noted process and the child it started are both ended, though only the process was noted" "$rigRc $( rigLeftAfter "$rigTakenParent" "$( < "$rigTakenChild" )" )" "0 0"

echo "-- 1d. a process group is signalled only while a process this check noted is still itself and a member of it --"
## A job under job control leads a group of its own: it starts a member, says which, and stays until let go.
rigJob(){ ## name, variable to fill with the leader's pid, which is the group id; the member's pid is in <name>.member
	rm -f "$rigTmp/$1.member" "$rigTmp/$1.go"
	set -m
	( sleep 300 > /dev/null 2>&1 < /dev/null & echo "$!" > "$rigTmp/$1.member" ; while [ ! -e "$rigTmp/$1.go" ] ; do sleep 0.2 ; done ) > /dev/null 2>&1 < /dev/null &
	printf -v "$2" '%s' "$!"
	set +m
	disown "$!" 2> /dev/null || :
	rigWaitFile "$rigTmp/$1.member" || rigRefuse "the job $1 did not start its member, so nothing of its group would be measured"
	rigKeep "$!" "$( < "$rigTmp/$1.member" )"
}
rigJob led rigLed
rigAssert "control: the job leads a group of its own, with its member in it, and that is not this check's group" \
	"$( rigGroupOf "$rigLed" | LC_ALL=C grep -c -w -e "$rigLed" ) $( rigGroupOf "$rigLed" | LC_ALL=C grep -c -w -e "$( < "$rigTmp/led.member" )" ) $( rigGroupOf "$rigLed" | LC_ALL=C grep -c -w -e "$$" )" "1 1 0"
rigRc=0 ; rigProcGroupSignal TERM "$rigLed" || rigRc=$?
rigAssert "a group none of whose members was noted is not signalled: rc 1, the leader and its member live on" "$rigRc $( rigAlive "$rigLed" "$( < "$rigTmp/led.member" )" )" "1 2"
rigNotedBefore="$rigProcNoted"
rigProcNoted="$rigLed $rigOtherStart"
rigRc=0 ; rigProcGroupSignal KILL "$rigLed" || rigRc=$?
rigAssert "nor a group whose leader's number is noted for a process begun at another time: rc 1, and they live on" "$rigRc $( rigAlive "$rigLed" "$( < "$rigTmp/led.member" )" )" "1 2"
rigProcNoted="$rigNotedBefore"
rigProcNote "$rigLed"
rigRc=0 ; rigProcGroupSignal TERM "$rigLed" || rigRc=$?
rigAssert "its leader noted and still itself, the group is signalled: rc 0, the leader and its member are gone" "$rigRc $( rigLeftAfter "$rigLed" "$( < "$rigTmp/led.member" )" )" "0 0"
## The leader gone, a member left: the group is its own still by that member, noted while the leader stood.
rigJob left rigLeft
rigProcNote "$rigLeft"
rigRc=0 ; rigProcGroupSignal 0 "$rigLeft" || rigRc=$?
rigAssert "signal 0 sends nothing and notes the members: rc 0, both live on, and the member is noted" "$rigRc $( rigAlive "$rigLeft" "$( < "$rigTmp/left.member" )" ) $( printf '%s\n' "$rigProcNoted" | LC_ALL=C grep -c "^$( < "$rigTmp/left.member" ) " )" "0 2 1"
: > "$rigTmp/left.go"
rigAssert "control: the leader ends by itself, and its member stays in the group it led" "$( rigLeftAfter "$rigLeft" ) $( rigGroupOf "$rigLeft" | LC_ALL=C grep -c -w -e "$( < "$rigTmp/left.member" )" )" "0 1"
rigRc=0 ; rigProcGroupSignal TERM "$rigLeft" || rigRc=$?
rigAssert "the leader gone, the group is signalled by the member noted while it stood: rc 0, and the member is gone" "$rigRc $( rigLeftAfter "$( < "$rigTmp/left.member" )" )" "0 0"
## The same, with no member noted while the leader stood: nothing shows the group to be this check's own.
rigJob lost rigLost
rigProcNote "$rigLost"
: > "$rigTmp/lost.go"
rigAssert "control: the leader, the one process of that group that was noted, is gone, and its member stays" "$( rigLeftAfter "$rigLost" ) $( rigAlive "$( < "$rigTmp/lost.member" )" )" "0 1"
rigRc=0 ; rigProcGroupSignal KILL "$rigLost" || rigRc=$?
rigAssert "the leader gone and no member noted, the group is not signalled: rc 1, and the member lives on" "$rigRc $( rigAlive "$( < "$rigTmp/lost.member" )" )" "1 1"
rigOwnGroup="$( ps -o pgid= -p $$ 2> /dev/null | LC_ALL=C tr -d ' ' )"
rigProcNote $$
rigRc=0 ; rigProcGroupSignal 0 "$rigOwnGroup" || rigRc=$?
rigAssert "the group this check itself runs in is never signalled, though the check is noted: rc 1" "${rigOwnGroup:+known} $rigRc" "known 1"

echo "-- 1e. a stand-in notes itself into a file, and a subshell has the notes of the shell that started it --"
bash -c '. "$1" ; rigProcNoteFile "$2" $$ ; exec sleep 300' rig-self "$rigHelper" "$rigTmp/self.began" > /dev/null 2>&1 < /dev/null &
rigSelf=$! ; disown "$rigSelf" 2> /dev/null || :
rigWaitFile "$rigTmp/self.began" || rigRefuse "the stand-in that notes itself did not start, so nothing of its note would be measured"
rigKeep "$rigSelf"
rigAssert "the note a stand-in keeps of itself is its own pid and when it began, one line" "$( awk -v wantPid="$rigSelf" '$1 == wantPid && NF == 2 { hitCount++ ; } END { print NR + 0, hitCount + 0 ; }' "$rigTmp/self.began" )" "1 1"
rigAssert "control: this shell had no note of it" "$( printf '%s\n' "$rigProcNoted" | LC_ALL=C grep -c "^$rigSelf " )" 0
rigRc=0 ; rigProcSignalKept KILL "$rigTmp/self.began" || rigRc=$?
rigAssert "it is signalled from the note it kept: rc 0, and it is gone" "$rigRc $( rigLeftAfter "$rigSelf" )" "0 0"
rigStand rigGuarded
rigProcNote "$rigGuarded"
( sleep 1 ; rigProcSignal TERM "$rigGuarded" ) > /dev/null 2>&1 &
wait $!
rigAssert "a watchdog in a subshell signals what was noted before it was started: gone" "$( rigLeftAfter "$rigGuarded" )" 0

echo "-- 1f. when a process began is read by the tooling's own reading, and by no second one --"
rigAssert "the helper reads it through AgentsToolsRunProcessesBegan of the tooling, and names no start column of ps itself" \
	"$( awk '/^[[:space:]]*#/ { next ; } /AgentsToolsRunProcessesBegan/ { readCount++ ; } /lstart|etime|start_time/ { columnCount++ ; } END { printf "%d %d", readCount, columnCount ; }' "$rigHelper" )" "2 0"
rigAssert "that reading stands in the tooling" "$( grep -c '^AgentsToolsRunProcessesBegan(){' "$rigPackage"/sh-lib/*/AgentsTools.RunProcessesBegan.decl.include )" 1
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
rigKeep "$rigDeepParent" "$( < "$rigDeepChild" )" "$( < "$rigDeepGrand" )"
rigProcNote "$rigDeepParent"
rigRc=0 ; rigProcSignalWithChildren TERM "$rigDeepParent" || rigRc=$?
rigAssert "a noted process ends what its own child started too, though only the process itself was noted" \
	"$rigRc $( rigLeftAfter "$rigDeepParent" "$( < "$rigDeepChild" )" "$( < "$rigDeepGrand" )" )" "0 0"

echo "-- 2. the guard: every signal of sh-test outside the helper is on the list, with its reason --"
for rigListName in reasons list tooling.list ; do
	case "$rigListName" in tooling.list) rigListFile=test-signals-tooling.list ;; *) rigListFile="test-signals.$rigListName" ;; esac
	LC_ALL=C grep -v '^##' "$rigTest/check-fixtures/$rigListFile" > "$rigTmp/$rigListName" || rigRefuse "a list of the check is missing from the package: sh-test/check-fixtures/$rigListFile"
done

## A signal is the word of a command sending one, standing as a command or a python call; listed texts are taken out first.
rigGuard(){ ## list file, then the files
	LC_ALL=C awk -F'|' -f "$rigTest/common/AgentsTestSignalsGuard.awk" "$@"
}
## All of sh-test but the helper, the guard and its lists, and this check, whose controls are texts of signals.
case "$0" in */*) rigSelf="$( cd "${0%/*}" && pwd -P )/${0##*/}" ;; *) rigSelf="$( pwd -P )/$0" ;; esac
rigSelf="${rigSelf#"$( cd "$rigTest" && pwd -P )"/}"
( cd "$rigTest" && find . -type f | awk -v selfPath="$rigSelf" '{ sub( /^\.\//, "" ) ; } $0 != "check-fixtures/rig-processes.include.sh" && $0 != "common/AgentsTestSignalsGuard.awk" && $0 !~ /^check-fixtures\/test-signals/ && $0 != selfPath' | LC_ALL=C sort ) > "$rigTmp/files"
rigAssert "control: the files of sh-test are read, the runner, the fixtures and the checks among them, and none has a space in its name" \
	"$( [ "$( wc -l < "$rigTmp/files" )" -ge 200 ] && echo many ) $( grep -c -x -e 'AgentsRunTests\.sh' -e 'check-fixtures/manager-screen\.driver\.py' -e 'check-fixtures/AgentsHarnessHooks\.legacy\.sh' -e '.*/AgentsReviewFlowCheck\.test\.sh' "$rigTmp/files" || : ) $( grep -c ' ' "$rigTmp/files" || : )" "many 4 0"
rigGuardOut="$( cd "$rigTest" && rigGuard "$rigTmp/list" $( < "$rigTmp/files" ) )"
rigAssert "every signal of sh-test outside the helper is on the list, and every line of the list stands in the code as often as it says (a signal to a pid that was kept goes through the helper, or is listed with the reason its target cannot be gone and its number given again)" "${rigGuardOut:-none}" "none"
rigAssert "every line of the list gives its reason: one of the named ones, or one written out" \
	"$( LC_ALL=C awk -F'|' 'FNR == NR { reasonNamed[$1] = 1 ; next ; } { if ( substr( $4, 1, 1 ) == "@" ? ! ( $4 in reasonNamed ) : length( $4 ) < 20 ) { badCount++ ; } ; } END { print FNR + 0 " lines, " badCount + 0 " without a reason" ; }' "$rigTmp/reasons" "$rigTmp/list" )" "$(( $( wc -l < "$rigTmp/list" ) )) lines, 0 without a reason"
rigAssert "and every named reason is used, by the list of the checks or by the list of the tooling below, and says why" "$( LC_ALL=C awk -F'|' 'FILENAME ~ /list$/ { reasonUsed[$4] = 1 ; next ; } { if ( ! ( $1 in reasonUsed ) || length( $2 ) < 20 ) { badCount++ ; } ; } END { print badCount + 0 ; }' "$rigTmp/list" "$rigTmp/tooling.list" "$rigTmp/reasons" )" 0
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

## This check itself, its control lines taken out: what it sends goes through the helper.
sed -e '/^## CONTROL LINES/,/^## END OF CONTROL LINES/d' "$0" > "$rigTmp/Self.test.sh"
printf '%s\n' 'Self.test.sh|0|nothing of this check is listed|whatever it signals goes through the helper' > "$rigTmp/self.list"
rigAssert "this check itself sends no signal outside the helper" "$( cd "$rigTmp" && rigGuard "$rigTmp/self.list" Self.test.sh )$( awk '/rigProcSignal/ { signalCount++ ; } END { print ( signalCount > 5 ) ? "" : " and too few through the helper: " signalCount + 0 ; }' "$rigTmp/Self.test.sh" )" ""

echo "-- 3. the same guard over the tooling: every signal of sh-lib, sh-scripts and builders is on its own list --"
( cd "$rigPackage" && find sh-lib sh-scripts builders ../myx.distro-.local/sh-lib/markdown ../myx.distro-.local/sh-lib/output -type f ! -name '*.md' ! -name '*.keep' | LC_ALL=C sort ) > "$rigTmp/tooling.files"
rigAssert "control: the files of the tooling are read, the harness, the spawn proxy, the console template and the builders among them, and none has a space in its name" \
	"$( [ "$( wc -l < "$rigTmp/tooling.files" )" -ge 150 ] && echo many ) $( grep -c -x -e 'sh-lib/.*/AgentsUniversalHarness\.sh' -e 'sh-lib/.*/AgentsTools\.InternOpAgentSpawnProxy\.exec\.include' -e 'sh-lib/.*/AgentsConsoleShellScript\.template\.sh' -e 'sh-scripts/DistroAgentsTools\.fn\.sh' -e 'builders/.*/1201-agents-indices\.sh' "$rigTmp/tooling.files" || : ) $( grep -c ' ' "$rigTmp/tooling.files" || : )" "many 5 0"
rigToolingOut="$( cd "$rigPackage" && rigGuard "$rigTmp/tooling.list" $( < "$rigTmp/tooling.files" ) )"
rigAssert "every signal of the tooling is on its list, and every line of the list stands in the code as often as it says (a signal sent after a wait keeps its process by when it began, or is listed with where its target comes from)" "${rigToolingOut:-none}" "none"
rigAssert "every line of that list gives its reason: one of the named ones, or one written out" \
	"$( LC_ALL=C awk -F'|' 'FNR == NR { reasonNamed[$1] = 1 ; next ; } { if ( substr( $4, 1, 1 ) == "@" ? ! ( $4 in reasonNamed ) : length( $4 ) < 20 ) { badCount++ ; } ; } END { print FNR + 0 " lines, " badCount + 0 " without a reason" ; }' "$rigTmp/reasons" "$rigTmp/tooling.list" )" "$(( $( wc -l < "$rigTmp/tooling.list" ) )) lines, 0 without a reason"
## What is left unsafe says so on its line and is counted here, so a new one cannot be added quietly.
rigAssert "what is left by the number alone says so: the places not safe, and those not proved, by their lines and how often they stand" \
	"$( awk -F'|' 'index( $4, "NOT SAFE, LEFT: " ) == 1 { unsafeLines++ ; unsafePlaces += $2 ; } index( $4, "NOT PROVED, LEFT: " ) == 1 { unprovedLines++ ; unprovedPlaces += $2 ; } END { print "not safe " unsafeLines + 0 " lines " unsafePlaces + 0 " places, not proved " unprovedLines + 0 " lines " unprovedPlaces + 0 " places" ; }' "$rigTmp/tooling.list" )" \
	"not safe 7 lines 14 places, not proved 0 lines 0 places"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ TEST SIGNALS CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'TEST_SIGNALS: OK (%d assertions, offline)\n' "$rigPasses"
