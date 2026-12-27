#!/usr/bin/env bash
## Behavioural check on the temp files a tool makes: every one of them goes, whatever ends the shell.
## Held, both ends of one observation: a shell that claims two files under the rig's own .local/temp and
## is then ended by SIGTERM leaves that folder empty, and the same shell ended by its own return leaves it
## empty too. The claim is the one the design names: sh-lib/common/AgentsTools.TempFiles.decl.include, with
## AgentsToolsTempFiles, AgentsToolsTempFilesRelease and AgentsToolsTempArm.
## Red before the build: no claim exists, so the two files made between the mktemp and the rm survive both
## ends, and the assertion reads 2:2 where it wants 0:0.
## A process that declares its signals owned (a daemon thread ignores some and ends on TERM by its own flag) keeps them across a claim, with the undeclared case as the control.
## A claim made in a command substitution of such a process leaves the process's EXIT trap to its own end, with the process's own claim and a substitution's own trap as the controls.
## Offline: a stub shell of this check's own, and a rig workspace of this check's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/common/AgentsTools.TempFiles.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigPackage/sh-lib/common" ] || rigRefuse "the package's sh-lib/common is not at the origin this workspace resolves: $rigPackage/sh-lib/common"
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTempExitCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigProcSignal TERM "$rigStubPid" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigWs="$rigTmp/ws"
rigTemp="$rigWs/.local/temp"
rigHoldDir="$rigTmp/hold"
mkdir -p "$rigTemp" "$rigHoldDir" "$rigWs/.local/agents" || exit 1

## THE STUB: one temp family, as the build leaves it. It makes its two files inside the rig's .local/temp,
## claims them, and then waits to be ended from outside. Its hold stands outside that folder, so the count
## the assertion reads has the tooling's own entries only. The hold is a pipe the stub holds both ends of,
## a shell builtin, so the stub has no child of its own and nothing of it can outlive the check. Its second
## end is its own return, the same observation by the other exit path.
cat > "$rigTmp/claim-stub.sh" <<'RIG-STUB'
set -u
rigDir="$1" rigInclude="$2" rigEnd="$3" rigHoldDir="$4"
: > "$rigDir/mdat-rig-one.tmp" || exit 1
: > "$rigDir/mdat-rig-two.tmp" || exit 1
if [ -f "$rigInclude" ] ; then
	. "$rigInclude" || exit 1
fi
if type AgentsToolsTempFiles > /dev/null 2>&1 ; then
	AgentsToolsTempFiles "$rigDir/mdat-rig-one.tmp" "$rigDir/mdat-rig-two.tmp" || exit 1
else
	echo "RIG-NO-CLAIM: $rigInclude holds no AgentsToolsTempFiles" >&2
fi
echo "RIG-CLAIMED"
[ "$rigEnd" != return ] || exit 0
rigHold="$rigHoldDir/hold.fifo"
mkfifo "$rigHold" || exit 1
exec 9<>"$rigHold"
read -r -t 120 -u 9 rigLine
RIG-STUB

rigLeft(){ ## -- how many entries stand directly under the rig's .local/temp
	find "$rigTemp" -mindepth 1 -maxdepth 1 2> /dev/null | grep -c . || :
}
rigFresh(){ ## -- the rig's .local/temp, empty, and a fresh hold folder, for the end that follows
	rm -rf "$rigTemp" "$rigHoldDir" || exit 1
	mkdir -p "$rigTemp" "$rigHoldDir" || exit 1
}

echo "-- 1. ended by SIGTERM --"
rigFresh
bash "$rigTmp/claim-stub.sh" "$rigTemp" "$rigInclude" wait "$rigHoldDir" > "$rigTmp/term.out" 2> "$rigTmp/term.err" &
rigStubPid=$!
rigProcNote "$rigStubPid"
rigReady=""
for rigTurn in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 ; do
	grep -q 'RIG-CLAIMED' "$rigTmp/term.out" 2> /dev/null && { rigReady=yes ; break ; }
	sleep 0.2
done
[ -n "$rigReady" ] || rigRefuse "the claim stub never reached its claim, so nothing was measured: $( LC_ALL=C tr '\n' ' ' < "$rigTmp/term.err" )"
[ "$( rigLeft )" = 2 ] || rigRefuse "the stub left $( rigLeft ) entries rather than the two it made, so the signal has nothing to remove"
rigProcSignal TERM "$rigStubPid" 2> /dev/null || :
wait "$rigStubPid" 2> /dev/null || :
rigAfterTerm="$( rigLeft )"

echo "-- 2. ended by its own return --"
rigFresh
bash "$rigTmp/claim-stub.sh" "$rigTemp" "$rigInclude" return "$rigHoldDir" > "$rigTmp/return.out" 2> "$rigTmp/return.err" || :
rigAfterReturn="$( rigLeft )"
rigAssert "the rig's .local/temp is empty after SIGTERM and after a return" "$rigAfterTerm:$rigAfterReturn" "0:0"
[ ! -s "$rigTmp/term.err" ] || printf '  # the claim is not there yet, as the stub found it: %s\n' "$( LC_ALL=C sed -n 1p "$rigTmp/term.err" )"

echo "-- 3. a process that owns its signals keeps them across a claim --"
rigFresh
rigOwned="$( bash -c '. "$1" ; trap "echo handled" TERM ; agentsTempSignalsOwned=yes ; AgentsToolsTempFiles "$2" ; kill -s TERM $$ ; echo survived' rig "$rigInclude" "$rigTemp/mdat-rig-own.tmp" 2> /dev/null | LC_ALL=C tr '\n' ' ' )"
rigControl="$( bash -c '. "$1" ; trap "echo handled" TERM ; AgentsToolsTempFiles "$2" ; kill -s TERM $$ ; echo survived' rig "$rigInclude" "$rigTemp/mdat-rig-ctl.tmp" 2> /dev/null | LC_ALL=C tr '\n' ' ' )"
rigAssert "a daemon that declares its signals keeps its own TERM handler across a claim, and its control, which declares nothing, loses it and is ended" "$rigOwned:$rigControl" "handled survived :"

echo "-- 4. a command substitution of a process that owns its EXIT trap never runs it --"
## The owner's trap says OWNER-EXIT on standard error. A line before AFTER is the trap run by the substitution, one after it is the owner's own end.
rigFresh
rigSubst="$( bash -c '. "$1" ; agentsTempSignalsOwned=yes ; trap "echo OWNER-EXIT >&2" EXIT ; v="$( : > "$2" ; AgentsToolsTempFiles "$2" ; echo val )" ; echo "AFTER $v $( [ -e "$2" ] && echo kept || echo gone )"' rig "$rigInclude" "$rigTemp/mdat-rig-sub.tmp" 2>&1 | LC_ALL=C tr '\n' ' ' )"
rigAssert "a claim made in a substitution of a daemon frees its file and leaves the daemon's EXIT trap for the daemon's own end" "$rigSubst" "AFTER val gone OWNER-EXIT "
rigOwnEnd="$( bash -c '. "$1" ; agentsTempSignalsOwned=yes ; trap "echo OWNER-EXIT >&2" EXIT ; AgentsToolsTempFiles "$2" ; echo AFTER' rig "$rigInclude" "$rigTemp/mdat-rig-own-end.tmp" 2>&1 | LC_ALL=C tr '\n' ' ' )"
rigAssert "the control, a claim in the daemon's own process: its EXIT trap is chained and runs once, at its own end" "$rigOwnEnd" "AFTER OWNER-EXIT "
rigOwnSub="$( bash -c '. "$1" ; v="$( trap "echo SUB-OWN >&2" EXIT ; AgentsToolsTempFiles "$2" ; echo val )" ; echo "AFTER $v"' rig "$rigInclude" "$rigTemp/mdat-rig-own-sub.tmp" 2>&1 | LC_ALL=C tr '\n' ' ' )"
rigAssert "the control, a substitution that sets its own EXIT trap and then claims: its own trap is still chained and runs in it" "$rigOwnSub" "SUB-OWN AFTER val "

echo "-- 5. a signal to a claim in a subshell ends that subshell, not the shell that started it --"
rigFresh
bash -c '
	. "$1" || exit 1
	: > "$2" || exit 1
	( AgentsToolsTempFiles "$2" ; : > "$3" ; while : ; do sleep 1 ; done ) &
	echo "$!" > "$4"
	while [ ! -e "$3" ] ; do sleep 0.1 ; done
	wait
	echo PARENT-SURVIVED
' rig "$rigInclude" "$rigTemp/mdat-rig-in-sub.tmp" "$rigTmp/sub.ready" "$rigTmp/sub.pid" > "$rigTmp/sub.out" 2> "$rigTmp/sub.err" &
rigParentPid=$!
for rigTurn in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 ; do
	[ ! -e "$rigTmp/sub.ready" ] || break
	sleep 0.1
done
[ -e "$rigTmp/sub.ready" ] || rigRefuse "the subshell of the claim never reached its claim, so nothing was measured: $( LC_ALL=C tr '\n' ' ' < "$rigTmp/sub.err" )"
rigSubPid=""
{ IFS= read -r rigSubPid < "$rigTmp/sub.pid" ; } 2> /dev/null || :
rigProcNote "$rigSubPid"
rigProcSignal TERM "$rigSubPid" 2> /dev/null || :
wait "$rigParentPid" 2> /dev/null || :
rigSubOut="$( LC_ALL=C tr '\n' ' ' < "$rigTmp/sub.out" )"
rigSubLeft="$( rigLeft )"
rigProcSignalWithChildren KILL "$rigSubPid" 2> /dev/null || :
rigAssert "the shell that claimed in a subshell removes the file and survives the signal that ends the child" "$rigSubOut:$rigSubLeft" "PARENT-SURVIVED :0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ TEMP EXIT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'TEMP_EXIT: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
