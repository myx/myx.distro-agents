#!/usr/bin/env bash
## Behavioural check on the folder a wait writes its result in, and on the temp claim that can take it away.
## Held: a wait writes its result when its folder is missing; a claim made in a command substitution runs no
## trap the process named in agentsTempProcessExit; a task's own folder stands while its call runs.
## Offline: a stub shell and a rig temp tree of this check's own. Red before the guard, green after it.
set -u
[ -n "${MMDAPP:-}" ] || { echo '⛔ ERROR: MMDAPP is not set' >&2 ; exit 1 ; }
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHere/sh-lib/harness/AgentsHarnessWait.decl.include" ] || rigRefuse "the wait include is not at the origin this workspace resolves: $rigHere/sh-lib/harness/AgentsHarnessWait.decl.include"
[ -f "$rigHere/sh-lib/common/AgentsTools.TempFiles.decl.include" ] || rigRefuse "the temp-claim include is not at the origin this workspace resolves: $rigHere/sh-lib/common/AgentsTools.TempFiles.decl.include"
. "$rigHere/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitScratchFolderCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## THE STUBS: two programs in a process of their own, from check-fixtures beside this check's own fixtures folder.
rigStubs="$rigHere/sh-test/check-fixtures"
printf 'RIG-WAIT-BODY\n' > "$rigTmp/source.txt"


echo "-- 1. the folder is not there when the wait starts --"
bash "$rigStubs/wait-scratch-folder.stub.sh" "$MDLT_ORIGIN" "$rigTmp/scratch-gone" "$rigTmp/source.txt" gone > "$rigTmp/gone.out" 2> "$rigTmp/gone.err" || :
rigAssert "the wait leaves the folder it names in place, with its result written there" "$( [ -d "$rigTmp/scratch-gone" ] && printf present || printf missing ) $( [ -s "$rigTmp/scratch-gone/wait.out" ] && printf written || printf absent )" "present written"
rigAssert "and it does not report that the wait could not be performed" "$( grep -c -F -- 'could not be performed' "$rigTmp/gone.out" 2> /dev/null || : )" "0"

echo "-- 2. the folder is already there --"
mkdir -p "$rigTmp/scratch-there"
bash "$rigStubs/wait-scratch-folder.stub.sh" "$MDLT_ORIGIN" "$rigTmp/scratch-there" "$rigTmp/source.txt" > "$rigTmp/there.out" 2> "$rigTmp/there.err" || :
rigAssert "control: the same call writes its result when the folder stands" "$( [ -d "$rigTmp/scratch-there" ] && printf present || printf missing ) $( [ -s "$rigTmp/scratch-there/wait.out" ] && printf written || printf absent )" "present written"

echo "-- 3. a claim in a command substitution, with the process's own trap named --"
bash -c '. "$1" ; agentsTempProcessExit="echo RUN-NAMED-TRAP >&2" ; trap "$agentsTempProcessExit" EXIT ; captureOut="$( : > "$2" ; AgentsToolsTempFiles "$2" ; echo val )" ; echo "AFTER $captureOut"' rig "$rigHere/sh-lib/common/AgentsTools.TempFiles.decl.include" "$rigTmp/named.tmp" > "$rigTmp/named.out" 2>&1 || :
rigAssert "the named process trap is not run by the substitution, and runs at the process end" "$( tr '\n' ' ' < "$rigTmp/named.out" 2> /dev/null || : )" "AFTER val RUN-NAMED-TRAP "

echo "-- 4. a claim in a command substitution, with a trap the process did not name --"
bash -c '. "$1" ; trap "echo RUN-OTHER-TRAP >&2" EXIT ; captureOut="$( : > "$2" ; AgentsToolsTempFiles "$2" ; echo val )" ; echo "AFTER $captureOut"' rig "$rigHere/sh-lib/common/AgentsTools.TempFiles.decl.include" "$rigTmp/other.tmp" > "$rigTmp/other.out" 2>&1 || :
rigAssert "control: a trap the process did not name is chained in the substitution and runs there" "$( tr '\n' ' ' < "$rigTmp/other.out" 2> /dev/null || : )" "RUN-OTHER-TRAP AFTER val RUN-OTHER-TRAP "

echo "-- 5. a claim in the process itself, with the same named trap --"
bash -c '. "$1" ; agentsTempProcessExit="echo RUN-NAMED-TRAP >&2" ; trap "$agentsTempProcessExit" EXIT ; AgentsToolsTempFiles "$2" ; echo AFTER' rig "$rigHere/sh-lib/common/AgentsTools.TempFiles.decl.include" "$rigTmp/own.tmp" > "$rigTmp/own.out" 2>&1 || :
rigAssert "control: in the process itself the named trap is chained and runs once, at its end" "$( tr '\n' ' ' < "$rigTmp/own.out" 2> /dev/null || : )" "AFTER RUN-NAMED-TRAP "

echo "-- 6. a task's own folder, with a claim made in a capture of the call it runs --"
## The harness runs every tool call as a task in a folder of its own (AgentsHarnessTaskBody). A claim made in a
## capture of that call must not remove the folder the call is still writing in.
bash "$rigStubs/wait-scratch-task.stub.sh" "$rigHere" "$rigTmp/task-ws" > "$rigTmp/task.out" 2> "$rigTmp/task.err" || :
rigAssert "the call's own folder stands while the call runs, and its result is given back" "$( tr '\n' ' ' < "$rigTmp/task.out" 2> /dev/null || : )" "task folder present RIG-TASK-DONE "

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT SCRATCH FOLDER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_SCRATCH_FOLDER: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
