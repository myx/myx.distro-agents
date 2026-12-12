#!/usr/bin/env bash
## Behavioural check on a joined leg's run: its record is the file of the session it joins, `<session>/<session>.spawn.md`,
## with its own run id as `spawn-id:`, and its process carries the session id on its line, as the launcher writes it. A kill
## or a stop that asks for that run finds its record and its process. Held:
##   1. the session's record is found by the session id (AgentsToolsRunOwnRecord), though its spawn-id names the leg
##   2. the leg's live process is found by its run id and its record, though the record's run-process names a gone process
##   3. control: a process of another session is not taken for the leg
##   4. control: a fresh run, its session and its run one id, is found by its own word as before
##   5. the word is the record's `cli-session-id:`, never its file's name: a record kept under another name finds its run
## Offline: a rig workspace and rig processes of this check's own; nothing outside the rig is signalled.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigHere/run/AgentsTools.RunProcesses.decl.include" "$rigHere/run/AgentsTools.RunRecords.decl.include" "$rigTest/check-fixtures/rig-temp.include.sh" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRunJoinedLegCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigPids=""
trap 'for rigPid in $rigPids ; do kill -TERM "$rigPid" 2> /dev/null || : ; done ; for rigPid in $rigPids ; do wait "$rigPid" 2> /dev/null || : ; done ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSession="rig-joined-session-$$"
rigLeg="rig-joined-leg-$$"
rigOther="rig-other-session-$$"
rigFresh="rig-fresh-run-$$"
rigNamed="rig-named-word-$$"
rigKept="rig-kept-name-$$"
mkdir -p "$rigWs/.local/agents" || exit 1
## A harness stand-in: a script of the rig's own, so its line is no tooling line, that carries `--session-id <id>` as the launcher writes it.
## It sleeps a second at a time and ends its sleep on TERM, so it leaves no process behind; it ends on its own after five minutes.
printf '%s\n' '#!/bin/bash' 'trap '\''kill "$rigSleep" 2> /dev/null ; exit 0'\'' TERM' \
	'for rigTurn in $( seq 300 ) ; do sleep 1 & rigSleep=$! ; wait "$rigSleep" ; done' > "$rigTmp/rig-harness-bash.sh"
## Started from this shell, so they are its children and its exit waits for them.
bash "$rigTmp/rig-harness-bash.sh" --session-id "$rigSession" > /dev/null 2>&1 & rigLegPid=$!
bash "$rigTmp/rig-harness-bash.sh" --session-id "$rigOther" > /dev/null 2>&1 & rigOtherPid=$!
bash "$rigTmp/rig-harness-bash.sh" --session-id "$rigFresh" > /dev/null 2>&1 & rigFreshPid=$!
bash "$rigTmp/rig-harness-bash.sh" --session-id "$rigNamed" > /dev/null 2>&1 & rigNamedPid=$!
rigPids="$rigLegPid $rigOtherPid $rigFreshPid $rigNamedPid"
sleep 1
## The joined leg's record, as the spawn proxy writes it: the session's file, the leg's run id, and a run-process that is gone.
## Written by the session store's own writer (rig-owner-writes), which names the file by the run it is given: the session.
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the owner-writes fixture did not load"
printf -- '---\nsession-id: %s\nspawn-id: %s\nstart-context: joined\nstatus: spawn-started\ncli-session-id: %s\nrun-process: 1 Thu_Jan_1_00:00:00_1970\n---\n' \
	"$rigSession" "$rigLeg" "$rigSession" | rigOwnerSpawnPut "$rigSession" || rigRefuse "the store did not write the joined leg's record"
printf -- '---\nsession-id: %s\nspawn-id: %s\nstart-context: spawned\nstatus: spawn-started\ncli-session-id: %s\n---\n' "$rigFresh" "$rigFresh" "$rigFresh" \
	| rigOwnerSpawnPut "$rigFresh" || rigRefuse "the store did not write the fresh run's record"
printf -- '---\nsession-id: %s\nspawn-id: %s\nstart-context: spawned\nstatus: spawn-started\ncli-session-id: %s\nrun-process: 1 Thu_Jan_1_00:00:00_1970\n---\n' \
	"$rigKept" "$rigKept" "$rigNamed" | rigOwnerSpawnPut "$rigKept" || rigRefuse "the store did not write the record kept under another name"
rigLegRecord="$rigWs/.local/agents/spawned/$rigSession/$rigSession.spawn.md"
rigFreshRecord="$rigWs/.local/agents/spawned/$rigFresh/$rigFresh.spawn.md"
rigKeptRecord="$rigWs/.local/agents/spawned/$rigKept/$rigKept.spawn.md"
[ -f "$rigLegRecord" ] && [ -f "$rigFreshRecord" ] && [ -f "$rigKeptRecord" ] || rigRefuse "the records are not where the store keeps a run's record"

export MMDAPP="$rigWs" MDLT_ORIGIN
. "$rigHere/run/AgentsTools.RunRecords.decl.include" || rigRefuse "the run records include did not load"
. "$rigHere/run/AgentsTools.RunProcesses.decl.include" || rigRefuse "the run processes include did not load"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHas(){ ## pid list, pid -- yes where the list holds it
	case " $( printf '%s ' $1 ) " in *" $2 "*) printf 'yes\n' ;; *) printf 'no\n' ;; esac
}

rigAssert "the joined session's record is found by the session id" "$( AgentsToolsRunOwnRecord "$rigSession" < /dev/null )" "$rigLegRecord"
rigLegFound="$( AgentsToolsRunProcesses "$rigLeg" "$rigLegRecord" - < /dev/null )"
rigAssert "the leg's live process is found by its run id and record" "$( rigHas "$rigLegFound" "$rigLegPid" )" "yes"
rigAssert "a process of another session is not taken for the leg"     "$( rigHas "$rigLegFound" "$rigOtherPid" )" "no"
rigFreshFound="$( AgentsToolsRunProcesses "$rigFresh" "$rigFreshRecord" - < /dev/null )"
rigAssert "a fresh run is found by its own word"                      "$( rigHas "$rigFreshFound" "$rigFreshPid" )" "yes"
rigAssert "and the joined leg's process is not taken for it"          "$( rigHas "$rigFreshFound" "$rigLegPid" )" "no"
rigKeptFound="$( AgentsToolsRunProcesses "$rigKept" "$rigKeptRecord" - < /dev/null )"
rigAssert "a record kept under another name finds the run its header names" "$( rigHas "$rigKeptFound" "$rigNamedPid" )" "yes"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ RUN JOINED LEG CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'RUN_JOINED_LEG: OK (%d assertions, offline)\n' "$rigPassCount"
