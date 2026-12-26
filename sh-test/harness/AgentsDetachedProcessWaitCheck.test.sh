#!/usr/bin/env bash
## Behavioural check on the detached Bash of the harness and on Wait over the process it leaves running
## (sh-lib/harness/AgentsUniversalHarness.sh, AgentsHarnessToolBash and AgentsHarnessToolWait; the process
## source is AgentsToolsMemberWaitLocalProcess, AgentsTools.MemberWaitLocal.decl.include). Every call is a real one through the
## harness's own served entry point -- `--intern-tool Bash`, `--intern-tool Wait` -- against this check's own
## rig workspace, and a real detached process that writes real files, never a stand-in. Held:
##   1. a detached start hands back a handle (`process-<n>`), and the Wait source of that handle resolves:
##      the process's own state and output arrive under it; a handle this session never started is not read
##      at all, and is named as never read rather than as a source that found nothing
##   2. Wait on the process brings its lines as they come: the first wait returns while the process is still
##      running, with the line written so far alone, and the next returns the rest, and the end itself
##   3. stopping the process closes its handle, and the wait that had been watching it says so: its next
##      return is State: CLOSED, never FINISHED, and a wait after it brings nothing more from that source
##   4. stdin: a process started with the caller's stdin reads it, line for line; one started with none reads
##      /dev/null, so `cat` does not block and the command reaches its own end
##   5. the prefixes: a line on stdout is prefixed `>` and one on stderr `!`, each stream in the order it was
##      written, and one mixed rendering tells the two apart -- no line of either stream wears the other's mark
##   6. two detached starts in one session take two handles, and each handle keeps its own command and its own
##      output: the second start does not overwrite the first, and a read of the first still names the first
##   7. a stop stops the process group, not the wrapper shell alone: a command that ignores TERM is killed and
##      writes nothing after the stop, and a closed handle delivers nothing written to it after the close
##   8. a stop signals the pid only while it is still the process that began under the handle: a record made to
##      name another start is not signalled, and the same stop signals it once the record is put right
##   9. the call itself returns while the process it started still runs: a caller that reads the call's result
##      through a capture pipe, and keeps a descriptor at 10 on that pipe, is handed back in seconds while the
##      process runs on -- a call that waited for the process would hold for that process's whole life
##  10. a process that had already ended when the wait began arrives at once, with its end, and once only: the
##      wait after it brings nothing more from that source
## A fixture writes its line at once and says so, then waits at a gate for its next: a wait never races a line
## already written. Each first wait reads from an empty baseline, so it takes the handle as it stands.
## The rig is a workspace of its own, under the scratch of this one, with its own MMDAPP and a member the
## served identity resolves; the package under it is the one at the origin, never a copy. Every call is
## bounded by its own alarm, and the check itself needs no endpoint, no credential and no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigOrigin="${MDLT_ORIGIN:-$MMDAPP/.local}"
rigMember="rig-a"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "the harness is not at the origin this workspace resolves: $rigHarness"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDetachedProcessWaitCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/skills/$rigMember" "$rigTmp/home" "$rigTmp/work" || exit 1
printf -- '---\nmaintainers: rig\n---\nRIG-A-BASIC own words\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf -- '---\nname: %s\n---\nmember skill\n' "$rigMember" > "$rigTmp/skills/$rigMember/SKILL.md"
rigPath="/usr/bin:/bin:/usr/sbin:/sbin"

rigPassCount=0
rigFailCount=0
rigSince="$( date +%s )"
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCall(){ ## tool, argument object, session, call name -- what the call printed in <name>.out, its status in <name>.rc
	local rigStatus=0 rigName="$4"
	( cd "$rigTmp/ws" && printf '%s' "$2" | env -i HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="$3" \
		MDAT_WAIT_REMIND=off MDAT_WAIT_POLL_SECONDS=1 \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigHarness" --intern-tool "$1" --access-read-root "$rigTmp" --access-write-root "$rigTmp" ) \
		> "$rigTmp/$rigName.out" 2> "$rigTmp/$rigName.err" || rigStatus=$?
	printf '%s' "$rigStatus" > "$rigTmp/$rigName.rc"
}
rigSaid(){ ## fixed whole line, call name -- how many lines of what that call printed are exactly it
	grep -c -x -F -- "$1" "$rigTmp/$2.out" 2> /dev/null || :
}
rigSaidRe(){ ## regular expression, call name -- how many lines of what that call printed match it
	LC_ALL=C grep -c -E -- "$1" "$rigTmp/$2.out" 2> /dev/null || :
}
rigHead(){ ## call name -- the first line of what that call printed
	head -1 "$rigTmp/$1.out" 2> /dev/null || :
}
rigHandle(){ ## call name -- the process handle a detached start printed
	sed -n 's/^Process handle: //p' "$rigTmp/$1.out" 2> /dev/null | head -1
}
rigLineOf(){ ## fixed whole line, call name -- the number of its first line, or 0
	LC_ALL=C grep -n -x -F -- "$1" "$rigTmp/$2.out" 2> /dev/null | head -1 | LC_ALL=C cut -d : -f 1
}
rigSection(){ ## process handle, call name -- the lines of what that call printed under the source process:<handle> alone (a session's Wait set keeps the sources of its earlier waits, so one wait can bring several)
	awk -v wantText="# arrived on: process:$1" '$0 == wantText { inSection = 1 ; next ; } /^# arrived on: / { inSection = 0 ; } /^# --- end ---$/ { inSection = 0 ; } inSection { print ; }' "$rigTmp/$2.out" 2> /dev/null
}
rigEarlier(){ ## fixed text, fixed text, call name -- yes where the first stands above the second
	local rigFirst rigSecond
	rigFirst="$( rigLineOf "$1" "$3" )" ; rigSecond="$( rigLineOf "$2" "$3" )"
	[ -n "$rigFirst" ] && [ -n "$rigSecond" ] && [ "$rigFirst" -lt "$rigSecond" ] && printf 'yes' || printf 'no'
}
rigAwaitEnd(){ ## session, handle, call name -- reads the process by its handle until it has ended
	local rigTry=0
	while [ "$rigTry" -lt 60 ] ; do
		rigTry=$(( rigTry + 1 ))
		rigCall Bash "{\"handle\":\"$2\"}" "$1" "$3"
		grep -q -x 'PROCESS-RESULT: FINISHED' "$rigTmp/$3.out" 2> /dev/null && return 0
		sleep 0.25
	done
	return 1
}
rigStart(){ ## session, command, call name -- one detached start of the command, in the rig's work folder
	## The commands this check starts are plain shell words: no quote and no backslash, so they travel as they are.
	rigCall Bash "{\"cwd\":\"$rigTmp/work\",\"command\":\"$2\",\"detach\":true}" "$1" "$3"
}
rigJoin(){ ## marker name -- waits until the fixture has written its line and said so
	local rigTry=0
	while [ "$rigTry" -lt 120 ] ; do
		[ ! -f "$rigTmp/work/$1" ] || return 0
		rigTry=$(( rigTry + 1 )) ; sleep 1
	done
	return 1
}
rigMilliNow(){ ## -- the wall clock in whole milliseconds
	python3 -I -B -c 'import time ; print(int(time.time()*1000))' 2> /dev/null
}
rigServed(){ ## argument object, session, call name -- one served call of the harness, its stderr into <name>.err
	printf '%s' "$1" | env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="$2" RIG_SCENARIO="$rigTmp/scenario" \
		MDAT_WAIT_REMIND=off MDAT_WAIT_POLL_SECONDS=1 \
		python3 -I -B "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 200 -- bash "$rigHarness" --intern-tool Bash \
		--access-read-root "$rigTmp" --access-write-root "$rigTmp" 2> "$rigTmp/$3.err"
}
rigPipedCall(){ ## argument object, session, call name -- one served call whose result the caller reads through a capture pipe, with a descriptor at 10 held on that pipe; what it printed in <name>.out, its status in <name>.rc, and how many whole milliseconds it held in <name>.ms
	## A capture is the shape that shows a held call: `$( )` returns when the pipe has no writer left, so any fork of
	## the call that keeps a descriptor on that pipe holds the caller through the whole life of what it started. The
	## descriptor at 10 stands for the one bash itself saves there when it applies a redirection inside a capture.
	local rigStatus=0 rigName="$3" rigOut="" rigStartMs rigEndMs
	rigStartMs="$( rigMilliNow )"
	rigOut="$( cd "$rigTmp/ws" && rigServed "$1" "$2" "$rigName" 10>&1 )" || rigStatus=$?
	rigEndMs="$( rigMilliNow )"
	printf '%s' "$rigOut" > "$rigTmp/$rigName.out"
	printf '%s' "$rigStatus" > "$rigTmp/$rigName.rc"
	printf '%s' "$(( rigEndMs - rigStartMs ))" > "$rigTmp/$rigName.ms"
}
rigStillRuns(){ ## pid -- yes where that process is still there
	kill -0 "$1" 2> /dev/null && printf 'running' || printf 'gone'
}

## ---- 1. the handle of a detached start is one the Wait source resolves ----
echo "-- 1. a detached start hands back a handle the Wait source resolves --"
rigSessHandle="rig-detached-handle"
rigStart "$rigSessHandle" 'echo RIG-HANDLE-ONE; : > join1; while [ ! -f gate1 ] ; do sleep 1 ; done' start1
rigAssert "the start says the process runs, and names its handle" "$( rigSaid 'PROCESS-RESULT: RUNNING' start1 ):$( printf '%s' "$( rigHandle start1 )" | LC_ALL=C grep -c -E '^process-[0-9]+$' )" "1:1"
rigJoin join1 || rigRefuse "the first fixture never wrote its line"
rigHandleResolve="$( rigHandle start1 )"
rigCall Wait "{\"sources\":\"process:$rigHandleResolve\",\"since_utime\":\"$rigSince\",\"timeout\":40}" "$rigSessHandle" watch1
rigAssert "the wait resolves that handle: the process's own state and output arrive under it" \
	"$( rigHead watch1 ):$( rigSaid "# arrived on: process:$rigHandleResolve" watch1 ):$( rigSaid '>RIG-HANDLE-ONE' watch1 ):$( rigSaidRe '^State: RUNNING$' watch1 )" \
	"WAIT-RESULT: RECEIVED:1:1:1"
rigCall Wait '{"sources":"process:process-9","timeout":0}' "$rigSessHandle" unknown1
rigAssert "control: a handle this session never started is named as never read, not as a source that found nothing" \
	"$( rigSaidRe '^WAIT-RESULT: TIMEOUT' unknown1 ):$( rigSaidRe '^WAIT-NEVER-READ: .*\[process:process-9\]' unknown1 )" "1:1"
rigCall Bash "{\"handle\":\"$rigHandleResolve\",\"stop\":true}" "$rigSessHandle" stop1

## ---- 2. the lines come as they are written, and the end comes too ----
echo "-- 2. Wait brings the lines as they come, and returns when the process ends --"
rigSessGrow="rig-detached-grow"
rigStart "$rigSessGrow" 'echo RIG-GROW-ONE; : > join2; while [ ! -f gate2 ] ; do sleep 1 ; done ; echo RIG-GROW-TWO; echo RIG-GROW-ERR >&2' start2
rigAssert "the second process runs under the handle its own start returned" "$( rigSaid 'PROCESS-RESULT: RUNNING' start2 ):$( printf '%s' "$( rigHandle start2 )" | LC_ALL=C grep -c -E '^process-[0-9]+$' )" "1:1"
rigJoin join2 || rigRefuse "the second fixture never wrote its first line"
rigHandleGrow="$( rigHandle start2 )"
rigCall Wait "{\"sources\":\"process:$rigHandleGrow\",\"since_utime\":\"$rigSince\",\"timeout\":40}" "$rigSessGrow" watch2a
rigAssert "the first wait returns while the process still runs, with the one line written so far" \
	"$( rigHead watch2a ):$( rigSaid '>RIG-GROW-ONE' watch2a ):$( rigSaidRe '^State: RUNNING$' watch2a ):$( rigSaid '>RIG-GROW-TWO' watch2a )" \
	"WAIT-RESULT: RECEIVED:1:1:0"
: > "$rigTmp/work/gate2"
rigCall Wait '{"mode":"continue","timeout":40}' "$rigSessGrow" watch2b
rigAssert "the next wait returns the rest, and the end itself: the other line, the error line, and the exit status" \
	"$( rigHead watch2b ):$( rigSaid '>RIG-GROW-TWO' watch2b ):$( rigSaid '!RIG-GROW-ERR' watch2b ):$( rigSaid 'State: FINISHED, exit status 0' watch2b )" \
	"WAIT-RESULT: RECEIVED:1:1:1"

## ---- 3. stopping it closes the handle, and the wait that watched says so ----
echo "-- 3. stopping the process closes its handle, and the wait watching it says so --"
rigSessStop="rig-detached-stop"
rigProcDirStop="$rigTmp/ws/.local/agents/sessions/$rigSessStop/processes"
rigStart "$rigSessStop" 'echo RIG-STOP-BEFORE; : > join3; while [ ! -f gate3 ] ; do sleep 1 ; done ; echo RIG-STOP-AFTER' start3
rigHandleStop="$( rigHandle start3 )"
rigAssert "the process to stop is the one this start returned" "$( rigSaid 'PROCESS-RESULT: RUNNING' start3 ):$( printf '%s' "$rigHandleStop" | LC_ALL=C grep -c -E '^process-[0-9]+$' )" "1:1"
rigJoin join3 || rigRefuse "the stop fixture never wrote its line"
rigCall Wait "{\"sources\":\"process:$rigHandleStop\",\"since_utime\":\"$rigSince\",\"timeout\":40}" "$rigSessStop" watch3a
rigAssert "control: before the stop, the wait watching it says it runs" "$( rigHead watch3a ):$( rigSaidRe '^State: RUNNING$' watch3a )" "WAIT-RESULT: RECEIVED:1"
rigCall Bash "{\"handle\":\"$rigHandleStop\",\"stop\":true}" "$rigSessStop" stop3
rigAssert "the stop closes that handle and says so" "$( rigSaid 'PROCESS-RESULT: CLOSED' stop3 ):$( rigSaidRe '^You stopped it' stop3 ):$( rigSaid "Process handle: $rigHandleStop" stop3 )" "1:1:1"
## The gate opens only now: a command the stop left running writes its later line and is caught, a stopped one writes nothing.
: > "$rigTmp/work/gate3"
rigAliveAtStop=0
while [ "$rigAliveAtStop" -lt 20 ] && kill -0 "$( cat "$rigProcDirStop/$rigHandleStop.pid" 2> /dev/null )" 2> /dev/null ; do
	rigAliveAtStop=$(( rigAliveAtStop + 1 )) ; sleep 1
done
rigCall Wait '{"mode":"continue","timeout":40}' "$rigSessStop" watch3b
rigAssert "the wait that had been watching returns, and it says the process was stopped: CLOSED, never FINISHED" \
	"$( rigHead watch3b ):$( rigSaidRe '^State: CLOSED$' watch3b ):$( rigSaidRe '^State: FINISHED' watch3b ):$( rigSaid '>RIG-STOP-AFTER' watch3b )" \
	"WAIT-RESULT: RECEIVED:1:0:0"
rigCall Wait '{"mode":"continue","timeout":3}' "$rigSessStop" watch3c
rigAssert "a wait after the stop brings nothing more from that source: the watching has ended" \
	"$( rigSaidRe '^WAIT-RESULT: TIMEOUT' watch3c ):$( rigSaid '>RIG-STOP-BEFORE' watch3c ):$( rigSaid '>RIG-STOP-AFTER' watch3c )" "1:0:0"

## ---- 4. stdin: the caller's is read, and with none the process reads /dev/null ----
echo "-- 4. stdin: the caller's is read; with none the process reads /dev/null and does not block --"
rigSessStdin="rig-detached-stdin"
rigCall Bash "{\"cwd\":\"$rigTmp/work\",\"command\":\"cat\",\"detach\":true,\"stdin\":\"RIG-STDIN-ONE\\nRIG-STDIN-TWO\\n\"}" "$rigSessStdin" start4
rigHandleStdin="$( rigHandle start4 )"
rigEndRc=0 ; rigAwaitEnd "$rigSessStdin" "$rigHandleStdin" read4 || rigEndRc=$?
rigAssert "a process started with the caller's stdin reads it, line for line, and ends on its own" \
	"$rigEndRc:$( rigSaid '>RIG-STDIN-ONE' read4 ):$( rigSaid '>RIG-STDIN-TWO' read4 ):$( rigSaid 'This process ENDED with exit status 0, so its output is complete.' read4 )" "0:1:1:1"
rigSessNostdin="rig-detached-nostdin"
rigStart "$rigSessNostdin" 'cat; echo RIG-STDIN-END' start5
rigHandleNostdin="$( rigHandle start5 )"
rigEndRc=0 ; rigAwaitEnd "$rigSessNostdin" "$rigHandleNostdin" read5 || rigEndRc=$?
rigAssert "with no stdin the process reads /dev/null: cat does not block, and the command reaches its own end" \
	"$rigEndRc:$( rigSaid '>RIG-STDIN-END' read5 ):$( rigSaid 'This process ENDED with exit status 0, so its output is complete.' read5 ):$( rigSaid 'This process is STILL RUNNING' read5 )" "0:1:1:0"

## ---- 5. > for stdout and ! for stderr, each in the order it was written ----
echo "-- 5. a line on stdout is prefixed > and one on stderr !, told apart in one mixed rendering --"
rigSessPrefix="rig-detached-prefix"
rigStart "$rigSessPrefix" 'echo RIG-OUT-ONE; echo RIG-ERR-ONE >&2; echo RIG-OUT-TWO; echo RIG-ERR-TWO >&2' start6
rigHandlePrefix="$( rigHandle start6 )"
rigAwaitEnd "$rigSessPrefix" "$rigHandlePrefix" read6
rigAssert "each line of the process carries its own stream's mark, and no line is left bare" \
	"$( rigSaid '>RIG-OUT-ONE' read6 ):$( rigSaid '>RIG-OUT-TWO' read6 ):$( rigSaid '!RIG-ERR-ONE' read6 ):$( rigSaid '!RIG-ERR-TWO' read6 ):$( rigSaidRe '^RIG-' read6 )" "1:1:1:1:0"
rigAssert "the marks are told apart in one mixed rendering: neither stream wears the other's" \
	"$( rigSaid '!RIG-OUT-ONE' read6 ):$( rigSaid '>RIG-ERR-ONE' read6 ):$( rigSaidRe '^[>!]RIG-' read6 )" "0:0:4"
rigAssert "each stream keeps the order it was written in, and both are in that one rendering" \
	"$( rigEarlier '>RIG-OUT-ONE' '>RIG-OUT-TWO' read6 ):$( rigEarlier '!RIG-ERR-ONE' '!RIG-ERR-TWO' read6 ):$( rigSaidRe '^[>!]RIG-' read6 )" "yes:yes:4"

## ---- 6. two detached starts in one session keep distinct handles, each with its own output ----
echo "-- 6. two detached processes in one session take two handles, and each keeps its own output --"
rigSessTwo="rig-detached-two"
rigStart "$rigSessTwo" 'echo RIG-FIRST-OWN; : > join7a; while [ ! -f gate7a ] ; do sleep 1 ; done' start7a
rigStart "$rigSessTwo" 'echo RIG-SECOND-OWN; : > join7b; while [ ! -f gate7b ] ; do sleep 1 ; done' start7b
rigHandleTwoA="$( rigHandle start7a )"
rigHandleTwoB="$( rigHandle start7b )"
rigJoin join7a || rigRefuse "the first of the two fixtures never wrote its line"
rigJoin join7b || rigRefuse "the second of the two fixtures never wrote its line"
rigDistinctTwo="no"
if [ -n "$rigHandleTwoA" ] && [ -n "$rigHandleTwoB" ] && [ "$rigHandleTwoA" != "$rigHandleTwoB" ] ; then rigDistinctTwo="yes" ; fi
rigAssert "the second start takes a handle of its own: the two processes are named apart" \
	"$( printf '%s' "$rigHandleTwoA" | LC_ALL=C grep -c -E '^process-[0-9]+$' ):$( printf '%s' "$rigHandleTwoB" | LC_ALL=C grep -c -E '^process-[0-9]+$' ):$rigDistinctTwo" "1:1:yes"
rigCall Wait "{\"sources\":\"process:$rigHandleTwoA\",\"since_utime\":\"$rigSince\",\"timeout\":40}" "$rigSessTwo" watch7a
rigAssert "the wait on the first handle resolves the first process, and brings its output alone" \
	"$( rigHead watch7a ):$( rigSaid "# arrived on: process:$rigHandleTwoA" watch7a ):$( rigSaid '>RIG-FIRST-OWN' watch7a ):$( rigSaid '>RIG-SECOND-OWN' watch7a )" \
	"WAIT-RESULT: RECEIVED:1:1:0"
rigCall Wait "{\"sources\":\"process:$rigHandleTwoB\",\"since_utime\":\"$rigSince\",\"timeout\":40}" "$rigSessTwo" watch7b
rigAssert "the wait on the second handle resolves the second process, and brings its output alone" \
	"$( rigHead watch7b ):$( rigSaid "# arrived on: process:$rigHandleTwoB" watch7b ):$( rigSection "$rigHandleTwoB" watch7b | grep -c -x '>RIG-SECOND-OWN' ):$( rigSection "$rigHandleTwoB" watch7b | grep -c -x '>RIG-FIRST-OWN' )" \
	"WAIT-RESULT: RECEIVED:1:1:0"
rigCall Bash "{\"handle\":\"$rigHandleTwoA\"}" "$rigSessTwo" read7a
rigAssert "a read of the first handle still names the first command and its output: the second start overwrote nothing" \
	"$( rigSaid 'Command: echo RIG-FIRST-OWN; : > join7a; while [ ! -f gate7a ] ; do sleep 1 ; done' read7a ):$( rigSaid '>RIG-FIRST-OWN' read7a ):$( rigSaid '>RIG-SECOND-OWN' read7a )" "1:1:0"
rigCall Bash "{\"handle\":\"$rigHandleTwoA\",\"stop\":true}" "$rigSessTwo" stop7a
rigCall Bash "{\"handle\":\"$rigHandleTwoB\",\"stop\":true}" "$rigSessTwo" stop7b
rigAssert "each stop closes the handle it names, and only that one" \
	"$( rigSaid "Process handle: $rigHandleTwoA" stop7a ):$( rigSaid "Process handle: $rigHandleTwoB" stop7b ):$( rigSaid 'PROCESS-RESULT: CLOSED' stop7a ):$( rigSaid 'PROCESS-RESULT: CLOSED' stop7b )" "1:1:1:1"

## ---- 7. a stop stops the process itself, and a closed handle delivers nothing written after it ----
echo "-- 7. a stop ends the command itself, and a closed handle delivers nothing written after the close --"
rigSessClose="rig-detached-after-close"
rigProcDirClose="$rigTmp/ws/.local/agents/sessions/$rigSessClose/processes"
## It ignores TERM on purpose, and starts a child of its own that ignores it too: a stop that signals
## the wrapper alone leaves both running, and the command then writes a line afterwards -- to its own
## `.out` even where nothing reads the handle any more. The child records its own pid, so the check
## can ask the process table whether the stop reached it.
rigStart "$rigSessClose" "trap '' TERM HUP INT; sleep 600 & echo \$! > RIG-CHILD-PID; echo RIG-CLOSE-BEFORE; : > join8; while [ ! -f gate8 ] ; do sleep 1 ; done ; echo RIG-AFTER-CLOSE" start8
rigHandleClose="$( rigHandle start8 )"
rigJoin join8 || rigRefuse "the after-close fixture never wrote its line"
rigCall Wait "{\"sources\":\"process:$rigHandleClose\",\"since_utime\":\"$rigSince\",\"timeout\":40}" "$rigSessClose" watch8a
rigAssert "control: the process runs and has written its line before the stop" \
	"$( rigHead watch8a ):$( rigSaid '>RIG-CLOSE-BEFORE' watch8a ):$( rigSaidRe '^State: RUNNING$' watch8a )" "WAIT-RESULT: RECEIVED:1:1"
rigChildClose=""
read -r rigChildClose < "$rigTmp/work/RIG-CHILD-PID" 2> /dev/null || rigChildClose=""
rigCall Bash "{\"handle\":\"$rigHandleClose\",\"stop\":true}" "$rigSessClose" stop8
rigAliveClose="gone"
rigGoneAt=0
while [ "$rigGoneAt" -lt 20 ] && [ -n "$rigChildClose" ] && kill -0 "$rigChildClose" 2> /dev/null ; do
	rigGoneAt=$(( rigGoneAt + 1 )) ; sleep 1
done
[ -z "$rigChildClose" ] || ! kill -0 "$rigChildClose" 2> /dev/null || rigAliveClose="still running"
rigAssert "the stop ends the command's own children with it, not the wrapper shell alone: the child that ignored TERM is gone" \
	"$( rigSaid 'PROCESS-RESULT: CLOSED' stop8 ):$( printf '%s' "$rigChildClose" | LC_ALL=C grep -c -E '^[0-9]+$' ):$rigAliveClose" "1:1:gone"
rigCall Wait '{"mode":"continue","timeout":40}' "$rigSessClose" watch8b
rigAssert "the wait that watched it returns the CLOSED state, and delivers no line written after the stop" \
	"$( rigHead watch8b ):$( rigSaidRe '^State: CLOSED$' watch8b ):$( rigSaid '>RIG-AFTER-CLOSE' watch8b )" "WAIT-RESULT: RECEIVED:1:0"
## A straggler writes straight into the closed handle's own file, as a child that outlived the stop
## would: the handle was closed at a byte count, so neither reader may deliver a byte past it.
printf 'RIG-STRAggler-AFTER-CLOSE\n' >> "$rigProcDirClose/$rigHandleClose.out"
rigCall Bash "{\"handle\":\"$rigHandleClose\"}" "$rigSessClose" read8
rigAssert "a read of the closed handle stops at the close: the straggler is not delivered, what stood before it is" \
	"$( rigHead read8 ):$( rigSaid '>RIG-CLOSE-BEFORE' read8 ):$( rigSaid '>RIG-STRAggler-AFTER-CLOSE' read8 )" "PROCESS-RESULT: CLOSED:1:0"
rigCall Bash "{\"handle\":\"$rigHandleClose\",\"stop\":true}" "$rigSessClose" stop8again
rigCall Bash "{\"handle\":\"$rigHandleClose\"}" "$rigSessClose" read8b
rigAssert "a second stop leaves the close where the first one took it: the straggler stays undelivered" \
	"$( rigHead read8b ):$( rigSaid '>RIG-CLOSE-BEFORE' read8b ):$( rigSaid '>RIG-STRAggler-AFTER-CLOSE' read8b )" "PROCESS-RESULT: CLOSED:1:0"
## The gate opens only now: a command the stop left running reaches its later line, and the two rows below catch it.
: > "$rigTmp/work/gate8"
rigAliveAtClose=0
while [ "$rigAliveAtClose" -lt 20 ] && kill -0 "$( cat "$rigProcDirClose/$rigHandleClose.pid" 2> /dev/null )" 2> /dev/null ; do
	rigAliveAtClose=$(( rigAliveAtClose + 1 )) ; sleep 1
done
rigCall Wait '{"mode":"continue","timeout":3}' "$rigSessClose" watch8c
rigAssert "nor does a wait on it: the closed source returns nothing more, on the straggler or on the later line" \
	"$( rigSaidRe '^WAIT-RESULT: TIMEOUT' watch8c ):$( rigSaid '>RIG-STRAggler-AFTER-CLOSE' watch8c ):$( rigSaid '>RIG-AFTER-CLOSE' watch8c )" "1:0:0"
rigAssert "the command itself wrote nothing after the stop, even to its own file: nothing was left running to write it" \
	"$( grep -c -F -- 'RIG-AFTER-CLOSE' "$rigProcDirClose/$rigHandleClose.out" 2> /dev/null || : )" "0"
## The rows above have read the stop path: a child the stop missed is ended here, so it outlives no run.
[ "$rigAliveClose" = "still running" ] && kill -9 "$rigChildClose" 2> /dev/null || :

## ---- 8. a stop signals the pid only while it is still the process that began under the handle ----
echo "-- 8. a pid that is no longer the process of its handle is not signalled --"
rigSessPid="rig-detached-pid-kept"
rigProcDirPid="$rigTmp/ws/.local/agents/sessions/$rigSessPid/processes"
rigStart "$rigSessPid" 'sleep 600' start9
rigHandlePid="$( rigHandle start9 )"
rigWrapperPid="$( cat "$rigProcDirPid/$rigHandlePid.pid" 2> /dev/null )"
rigHandleFirst="$rigHandlePid" rigWrapperFirst="$rigWrapperPid"
rigAssert "control: the start kept when the process began, beside its pid" "$( LC_ALL=C grep -c -E "^$rigWrapperPid " "$rigProcDirPid/$rigHandlePid.began" 2> /dev/null || : )" "1"
## The record of the start is made to name another start, as when the number has been given to a process of another since: the stop must not signal it.
cp "$rigProcDirPid/$rigHandlePid.began" "$rigTmp/began.9"
printf '%s Mon_Jan__1_00:00:00_2001\n' "$rigWrapperPid" > "$rigProcDirPid/$rigHandlePid.began"
rigCall Bash "{\"handle\":\"$rigHandlePid\",\"stop\":true}" "$rigSessPid" stop9
rigAssert "the stop closes the handle, says nothing was signalled, and the process it names is still running" \
	"$( rigSaid 'PROCESS-RESULT: CLOSED' stop9 ):$( rigSaidRe '^Nothing was signalled' stop9 ):$( kill -0 "$rigWrapperPid" 2> /dev/null && printf running || printf gone )" "1:1:running"
## Put right, a second handle on a fresh process is stopped as ever.
rigStart "$rigSessPid" 'sleep 600' start9b
rigHandlePid="$( rigHandle start9b )"
rigWrapperPid="$( cat "$rigProcDirPid/$rigHandlePid.pid" 2> /dev/null )"
rigCall Bash "{\"handle\":\"$rigHandlePid\",\"stop\":true}" "$rigSessPid" stop9b
rigGoneAt=0
while [ "$rigGoneAt" -lt 20 ] && kill -0 "$rigWrapperPid" 2> /dev/null ; do
	rigGoneAt=$(( rigGoneAt + 1 )) ; sleep 1
done
rigAssert "a pid that is still the process of its handle is signalled: the stop ends it, and says nothing of not signalling" \
	"$( kill -0 "$rigWrapperPid" 2> /dev/null && printf running || printf gone ):$( rigSaidRe '^Nothing was signalled' stop9b )" "gone:0"
## The first process is ended through its handle, with the start put back, so none is left behind.
cp "$rigTmp/began.9" "$rigProcDirPid/$rigHandleFirst.began"
rm -f "$rigProcDirPid/$rigHandleFirst.closed"
rigCall Bash "{\"handle\":\"$rigHandleFirst\",\"stop\":true}" "$rigSessPid" stop9c
rigGoneAt=0
while [ "$rigGoneAt" -lt 20 ] && kill -0 "$rigWrapperFirst" 2> /dev/null ; do
	rigGoneAt=$(( rigGoneAt + 1 )) ; sleep 1
done
rigAssert "put back, the same stop ends it" "$( kill -0 "$rigWrapperFirst" 2> /dev/null && printf running || printf gone )" "gone"

## ---- 9. the call returns while the process it started still runs ----
echo "-- 9. a detached start returns while its process runs, though the caller keeps a descriptor on its capture --"
## A caller reads a tool call's result through a capture pipe, and a descriptor at 10 on that pipe is the state
## bash itself leaves for a redirection it saves -- the first number it saves one at. Every fork of the call
## inherits that descriptor, and a fork that keeps it keeps the pipe's write end open, so the caller waits for
## the process instead of for the call. The start's wrapper is one such fork, and its reporter a second: the
## reporter starts only where the session has a thread, so this row gives the session one.
rigSessReturn="rig-detached-return"
mkdir -p "$rigTmp/bin" "$rigTmp/scenario" "$rigTmp/ws/.local/agents/sessions/$rigSessReturn" || exit 1
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-A\n' > "$rigTmp/ws/.local/.agents/$rigMember.agent.env"
printf 'CRIG00001:1760000000.000100\n' > "$rigTmp/ws/.local/agents/sessions/$rigSessReturn/session.thread"
printf 0 > "$rigTmp/scenario/posts"
cp "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/session-address-first.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "cannot place the fake curl"
rigPipedCall "{\"cwd\":\"$rigTmp/work\",\"command\":\"echo RIG-RETURN-ONE; while [ ! -f gate10 ] ; do sleep 1 ; done ; echo RIG-RETURN-AFTER\",\"detach\":true}" "$rigSessReturn" start10
rigHandleReturn="$( rigHandle start10 )"
rigPidReturn="$( cat "$rigTmp/ws/.local/agents/sessions/$rigSessReturn/processes/$rigHandleReturn.pid" 2> /dev/null )"
rigStillReturn="gone" ; [ -z "$rigPidReturn" ] || rigStillReturn="$( rigStillRuns "$rigPidReturn" )"
rigHeldReturn="$( cat "$rigTmp/start10.ms" 2> /dev/null )"
printf '  INFO  the call held %s ms, and the process it started was %s when the call returned\n' "${rigHeldReturn:-?}" "$rigStillReturn"
rigAssert "control: the call started the process, and named its handle" \
	"$( rigHead start10 ):$( printf '%s' "$rigHandleReturn" | LC_ALL=C grep -c -E '^process-[0-9]+$' )" "PROCESS-RESULT: RUNNING:1"
rigAssert "the call returns while the process it started still runs: it did not wait that process out" \
	"$rigStillReturn" "running"
rigCall Bash "{\"handle\":\"$rigHandleReturn\",\"stop\":true}" "$rigSessReturn" stop10
rigAssert "the process the call returned from is the one its handle stops: the caller was handed a live process, not a dead one" \
	"$( rigSaid 'PROCESS-RESULT: CLOSED' stop10 ):$( rigStillRuns "$rigPidReturn" )" "1:gone"

## ---- 10. a process that ended before the wait began arrives at once, and once ----
echo "-- 10. a process that had already ended when the wait began arrives at once, and once only --"
rigSessEnded="rig-detached-ended-before"
rigStart "$rigSessEnded" 'echo RIG-ENDED-BEFORE' start11
rigHandleEnded="$( rigHandle start11 )"
rigEndRc=0 ; rigAwaitEnd "$rigSessEnded" "$rigHandleEnded" read11 || rigEndRc=$?
rigAssert "control: the process has ended before any wait looks at it" "$rigEndRc:$( rigSaid '>RIG-ENDED-BEFORE' read11 )" "0:1"
rigCall Wait "{\"sources\":\"process:$rigHandleEnded\",\"since_utime\":\"$rigSince\",\"timeout\":20}" "$rigSessEnded" watch11a
rigAssert "the first wait returns at once with the end it found, not at its timeout" \
	"$( rigHead watch11a ):$( rigSaid "# arrived on: process:$rigHandleEnded" watch11a ):$( rigSaidRe '^State: FINISHED' watch11a )" \
	"WAIT-RESULT: RECEIVED:1:1"
rigCall Wait '{"mode":"continue","timeout":3}' "$rigSessEnded" watch11b
rigAssert "the wait after it brings nothing more from that source: the end arrived once" \
	"$( rigSaidRe '^WAIT-RESULT: TIMEOUT' watch11b ):$( rigSaidRe '^State: FINISHED' watch11b )" "1:0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ DETACHED PROCESS WAIT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'DETACHED_PROCESS_WAIT: OK (%d assertions, offline)\n' "$rigPassCount"
