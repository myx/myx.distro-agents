#!/usr/bin/env bash
## Behavioural check on `--supervise-close-orphans` (AgentsTools.SuperviseClose.include), run against a rig of this check's own: a test rig left running is a control thread alive inside a run's output folder after that run's record closed, and the tooling closes it only after checking that the pid still names the process the file recorded.
## Held: the readout names what it would close (`would-close`, or `kept-mismatch` for a pid whose began moment is not the process's own) and signals nothing; --execute closes the matching one (`closed`) and keeps the mismatched one; a second --execute finds the closed one no more; a workspace with nothing to close says `none`; a thread that answers no TERM reads `still-alive` and leaves a note beside its pid file, the readout then says `would-kill`, the next --execute ends it with KILL (`killed`, the note gone); a note naming another process is removed and not obeyed; a note whose process has gone is cleared; a process that outlives KILL reads `survived-kill` with its note kept (the began reader's ps is a stand-in for that one pass, check-fixtures/supervise-close-orphans.ps.stub.sh).
## Also held: a rig under no record the writer names closed is kept with no row and no signal; a session's control thread that outlived its session is closed with TERM only, and kept with no row where its session has an open record, no record, a fresh log, a start mismatch or is the supervising session's own; a stuck thread whose pid names no such process by the time its session's records are read is sent no TERM. Offline: the tool from the package under test, over a rig workspace; the control threads are sleepers, ended at the end.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
[ -f "$rigPackage/sh-scripts/AgentDispatcherTools.fn.sh" ] || { echo "⛔ ERROR: the supervising tool is not at $rigPackage/sh-scripts/AgentDispatcherTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSuperviseCloseOrphansCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rigProcSignal TERM "${rigPidA:-0}" || : ; rigProcSignal TERM "${rigPidB:-0}" || : ; rigProcSignal KILL "${rigPidC:-0}" || : ; rigProcSignal TERM "${rigPidD:-0}" || : ; rigProcSignal KILL "${rigPidE:-0}" || : ; rigProcSignal KILL "${rigPidF:-0}" || : ; for rigEach in ${rigPidsK:-} ; do rigProcSignal TERM "$rigEach" || : ; done ; for rigEach in ${rigPidsS:-} ; do rigProcSignal KILL "$rigEach" || : ; done ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
case "$rigPackage" in
	*/myx/myx.distro-agents) rigOrigin="${rigPackage%/myx/myx.distro-agents}" ;;
	*) { echo "⛔ ERROR: the package under test is not at <origin>/myx/myx.distro-agents: $rigPackage -- refusing to report a result" >&2 ; exit 1 ; } ;;
esac
rigWs="$rigTmp/ws"
rigSkills="$rigTmp/skills"
rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigTmp/empty/.local/agents/spawned" "$rigSkills/magic-coordinator" "$rigData" || exit 1
printf 'rig\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
for rigInclude in Registries RunProcesses RunProcessesBegan RunState RunLeft RunRecords SessionStore SpawnSandbox ; do
	. "$rigPackage"/sh-lib/*/AgentsTools.$rigInclude.include || { echo "⛔ ERROR: the registries' functions could not be sourced: $rigInclude -- refusing to report a result" >&2 ; exit 1 ; }
done
type AgentsToolsRunProcessesBegan > /dev/null 2>&1 || { echo "⛔ ERROR: AgentsToolsRunProcessesBegan is not defined -- refusing to report a result" >&2 ; exit 1 ; }
type AgentsSessionRigTermNoteInto > /dev/null 2>&1 || { echo "⛔ ERROR: AgentsSessionRigTermNoteInto is not defined -- refusing to report a result" >&2 ; exit 1 ; }
## One sleeper and its pid file: `<pid> <began>` as the tooling writes it, or the rest the caller gives.
rigControlThread(){ ## the pid-file path, the rest of the line or `began` for the real one, the variable that takes the pid
	local controlRest="$2" controlPid
	python3 -I -B -c 'import time; time.sleep(300)' > /dev/null 2>&1 &
	controlPid="$!" ; rigProcNote "$controlPid"
	sleep 0.2
	[ "$controlRest" != began ] || { controlRest="$( printf '%s\n' "$controlPid" | AgentsToolsRunProcessesBegan )" ; controlRest="${controlRest#"$controlPid" }" ; }
	mkdir -p "${1%/*}" || exit 1
	printf '%s %s\n' "$controlPid" "$controlRest" > "$1"
	printf -v "$3" '%s' "$controlPid"
}
## One control thread that answers no TERM, the same pid file: the polite signal is one it was started to ignore.
rigDeafThread(){ ## the pid-file path, the variable that takes the pid
	local deafRest deafPid
	sh -c 'trap "" TERM ; exec sleep 300' > /dev/null 2>&1 &
	deafPid="$!" ; rigProcNote "$deafPid"
	sleep 0.3
	deafRest="$( printf '%s\n' "$deafPid" | AgentsToolsRunProcessesBegan )" ; deafRest="${deafRest#"$deafPid" }"
	mkdir -p "${1%/*}" || exit 1
	printf '%s %s\n' "$deafPid" "$deafRest" > "$1"
	printf -v "$2" '%s' "$deafPid"
}
rigClosedRun(){ ## the spawn id -- its output folder, its closed record and its control pid file, no thread yet
	mkdir -p "$rigWs/.local/agents/spawned/$1/sessions/run-a/output/control" || exit 1
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-keeper\nstatus: spawn-succeeded\nstarted-at: 2026-11-06 10:00 +0000\nresolved-at: 2026-11-06 10:30 +0000\n---\n' "$1" "$1" | rigOwnerSpawnPut "$1" || { echo "⛔ ERROR: the spawn record of $1 could not be written by its owner -- refusing to report a result" >&2 ; exit 1 ; }
}
rigClose(){ ## the workspace, the options...
	## A supervisor write runs as magic-coordinator's session, as the hands check calls one.
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="${rigClosePath:-/usr/bin:/bin:/usr/sbin:/sbin}" RIG_SURVIVOR="${rigSurvivor:-}" RIG_SURVIVOR_BEGAN="${rigSurvivorBegan:-}" RIG_GONE_AFTER="${rigGoneAfter:-}" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDSC_CMD=AgentDispatcherTools \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDAT_SPAWN_AGENT=magic-coordinator ${rigOwnSession:+"MDAT_SPAWN_SESSION_ID=$rigOwnSession"} \
		MDAT_SUPERVISE_RIG_WALK_SECONDS=0 \
		bash "$rigPackage/sh-scripts/AgentDispatcherTools.fn.sh" --supervise-close-orphans --workspace "$1" "${@:2}" 2>&1
}
rigRow(){ ## the output, the spawn id -- that row's verdict, or `absent`
	printf '%s\n' "$1" | LC_ALL=C awk -v spawnId="$2" '$1 == "rig-orphan" && $3 == spawnId && ! foundRow { print $NF ; foundRow = 1 ; } END { if ( ! foundRow ) { print "absent" ; } ; }'
}

echo "-- the rig: two closed runs, each with a control thread in its output folder --"
for rigSpid in rig-amat rig-bmis ; do
	rigClosedRun "$rigSpid"
done
rigControlThread "$rigWs/.local/agents/spawned/rig-amat/sessions/run-a/output/control/pid" began rigPidA
rigControlThread "$rigWs/.local/agents/spawned/rig-bmis/sessions/run-a/output/control/pid" 'Mon_Jan_1_00:00:00_2001' rigPidB

echo "-- the readout names what it would close and signals nothing --"
rigOut="$( rigClose "$rigWs" )"
rigAssert "a matching pid reads would-close" "$( rigRow "$rigOut" rig-amat )" "would-close"
rigAssert "a pid whose began moment is not the process's own reads kept-mismatch" "$( rigRow "$rigOut" rig-bmis )" "kept-mismatch"
rigAssert "both still live after the readout" "$( kill -0 "$rigPidA" 2> /dev/null && kill -0 "$rigPidB" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- --execute closes the matching one and keeps the mismatched one --"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "the matching one reads closed" "$( rigRow "$rigOut" rig-amat )" "closed"
sleep 0.3
rigAssert "and its process is gone" "$( kill -0 "$rigPidA" 2> /dev/null && echo alive || echo gone )" "gone"
rigAssert "the mismatched one is kept" "$( rigRow "$rigOut" rig-bmis )" "kept-mismatch"
rigAssert "and its process lives" "$( kill -0 "$rigPidB" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- a second --execute finds the closed one no more --"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "the closed one has no row" "$( rigRow "$rigOut" rig-amat )" "absent"
rigAssert "the mismatched one is still kept" "$( rigRow "$rigOut" rig-bmis )" "kept-mismatch"

echo "-- a workspace with nothing to close says none --"
rigOut="$( rigClose "$rigTmp/empty" --execute )"
rigAssert "none is said" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '^none - - no rig-orphan' )" "1"

echo "-- a control thread that answers no TERM is left alive, and the pass notes the process it left --"
rigClosedRun rig-cdef
rigDeafThread "$rigWs/.local/agents/spawned/rig-cdef/sessions/run-a/output/control/pid" rigPidC
rigNoteC="$rigWs/.local/agents/spawned/rig-cdef/sessions/run-a/output/control/pid.term"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "it reads still-alive" "$( rigRow "$rigOut" rig-cdef )" "still-alive"
rigAssert "and it is not ended: its process lives" "$( kill -0 "$rigPidC" 2> /dev/null && echo alive || echo gone )" "alive"
rigAssert "a note stands beside that rig's pid file" "$( [ -f "$rigNoteC" ] && echo kept || echo none )" "kept"
rigAssert "and it names the process the pid file names" "$( LC_ALL=C awk '{ print $1 ; }' "$rigNoteC" 2> /dev/null )" "$rigPidC"
rigAssert "and with the began moment the tooling reads for it" "$( LC_ALL=C awk '{ print $2 ; }' "$rigNoteC" 2> /dev/null )" "$( printf '%s\n' "$rigPidC" | AgentsToolsRunProcessesBegan | LC_ALL=C awk '{ print $2 ; }' )"

echo "-- the readout says it would be killed, and signals nothing --"
rigOut="$( rigClose "$rigWs" )"
rigAssert "the noted one reads would-kill" "$( rigRow "$rigOut" rig-cdef )" "would-kill"
rigAssert "and it is not signalled: its process lives" "$( kill -0 "$rigPidC" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- the next --execute ends it harder, and the note goes with it --"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "the noted one reads killed" "$( rigRow "$rigOut" rig-cdef )" "killed"
rigAssert "its process is gone" "$( ps -o stat= -p "$rigPidC" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" "0"
rigAssert "and its note is gone" "$( [ -f "$rigNoteC" ] && echo kept || echo none )" "none"

echo "-- a note naming another process is removed and is not obeyed --"
rigClosedRun rig-efgh
rigControlThread "$rigWs/.local/agents/spawned/rig-efgh/sessions/run-a/output/control/pid" began rigPidD
rigNoteE="$rigWs/.local/agents/spawned/rig-efgh/sessions/run-a/output/control/pid.term"
MMDAPP="$rigWs" AgentsSessionRigTermNoteSet rig-efgh sessions/run-a/output/control/pid "$$" 'Mon_Jan_1_00:00:00_2001' || { echo "⛔ ERROR: the note could not be written for the rig -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "a note naming another process stood beside its pid file" "$( [ -f "$rigNoteE" ] && echo kept || echo none )" "kept"
rigOut="$( rigClose "$rigWs" )"
rigAssert "the row reads would-close, as for a rig no pass has signalled yet" "$( rigRow "$rigOut" rig-efgh )" "would-close"
rigAssert "and that note is removed" "$( [ -f "$rigNoteE" ] && echo kept || echo none )" "none"
rigAssert "and that one is not signalled either" "$( kill -0 "$rigPidD" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- a note whose process has gone is cleared by the next pass --"
rigClosedRun rig-gijk
rigDeafThread "$rigWs/.local/agents/spawned/rig-gijk/sessions/run-a/output/control/pid" rigPidE
rigNoteG="$rigWs/.local/agents/spawned/rig-gijk/sessions/run-a/output/control/pid.term"
rigClose "$rigWs" --execute > /dev/null
rigAssert "the noted one is left alive for this case" "$( [ -f "$rigNoteG" ] && echo kept || echo none )" "kept"
rigProcSignal KILL "$rigPidE" || :
rigWaitE=0
while [ "$rigWaitE" -lt 20 ] && [ "$( ps -o stat= -p "$rigPidE" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] ; do sleep 0.1 ; rigWaitE=$(( rigWaitE + 1 )) ; done
rigAssert "its process has gone before the pass" "$( ps -o stat= -p "$rigPidE" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" "0"
rigOut="$( rigClose "$rigWs" )"
rigAssert "a pass reads no row for it" "$( rigRow "$rigOut" rig-gijk )" "absent"
rigAssert "and its note is cleared" "$( [ -f "$rigNoteG" ] && echo kept || echo none )" "none"

echo "-- a process that outlives KILL reads survived-kill, and its note stays --"
rigClosedRun rig-lmno
rigDeafThread "$rigWs/.local/agents/spawned/rig-lmno/sessions/run-a/output/control/pid" rigPidF
rigNoteF="$rigWs/.local/agents/spawned/rig-lmno/sessions/run-a/output/control/pid.term"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "the deaf one reads still-alive first" "$( rigRow "$rigOut" rig-lmno )" "still-alive"
rigAssert "and a note stands for it" "$( [ -f "$rigNoteF" ] && echo kept || echo none )" "kept"
mkdir -p "$rigTmp/bin" || exit 1
cp "$rigPackage/sh-test/check-fixtures/supervise-close-orphans.ps.stub.sh" "$rigTmp/bin/ps" && chmod +x "$rigTmp/bin/ps" || { echo "⛔ ERROR: the stand-in ps fixture is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
rigSurvivorBegan="$( LC_ALL=C awk '{ print $2 ; }' "$rigNoteF" 2> /dev/null )"
[ -n "$rigSurvivorBegan" ] || { echo "⛔ ERROR: the note names no began moment, so the stand-in has nothing to show -- refusing to report a result" >&2 ; exit 1 ; }
rigOut="$( rigClosePath="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" rigSurvivor="$rigPidF" rigSurvivorBegan="$rigSurvivorBegan" rigClose "$rigWs" --execute )"
rigAssert "the pass whose reader still sees it after KILL reads survived-kill" "$( rigRow "$rigOut" rig-lmno )" "survived-kill"
rigAssert "and its note stays for the next pass" "$( [ -f "$rigNoteF" ] && echo kept || echo none )" "kept"
rigWaitF=0
while [ "$rigWaitF" -lt 20 ] && [ "$( ps -o stat= -p "$rigPidF" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] ; do sleep 0.1 ; rigWaitF=$(( rigWaitF + 1 )) ; done
rigAssert "the KILL was real: the host's own ps finds the process gone" "$( ps -o stat= -p "$rigPidF" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" "0"

echo "-- a rig under no record the writer names closed is kept: no row, no signal --"
rigPidsK=""
for rigSpid in rig-nost rig-word rig-none rig-open ; do
	mkdir -p "$rigWs/.local/agents/spawned/$rigSpid/sessions/run-a/output/control" || exit 1
	rigControlThread "$rigWs/.local/agents/spawned/$rigSpid/sessions/run-a/output/control/pid" began rigPidNext ; rigPidsK="$rigPidsK $rigPidNext"
done
printf -- '---\nsession-id: rig-nost\nspawn-id: rig-nost\nowner: rig-keeper\nstarted-at: 2026-11-06 10:00 +0000\n---\n' | rigOwnerSpawnPut rig-nost || { echo "⛔ ERROR: the spawn record of rig-nost could not be written by its owner -- refusing to report a result" >&2 ; exit 1 ; }
printf -- '---\nsession-id: rig-word\nspawn-id: rig-word\nowner: rig-keeper\nstatus: spawn-awaiting-review\nstarted-at: 2026-11-06 10:00 +0000\n---\n' | rigOwnerSpawnPut rig-word || { echo "⛔ ERROR: the spawn record of rig-word could not be written by its owner -- refusing to report a result" >&2 ; exit 1 ; }
printf -- '---\nsession-id: rig-open\nspawn-id: rig-open\nowner: rig-keeper\nstatus: spawn-started\nstarted-at: 2026-11-06 10:00 +0000\n---\n' | rigOwnerSpawnPut rig-open || { echo "⛔ ERROR: the spawn record of rig-open could not be written by its owner -- refusing to report a result" >&2 ; exit 1 ; }
rigOut="$( rigClose "$rigWs" )"
rigAssert "the readout still sees the rigs: the mismatched one reads kept-mismatch" "$( rigRow "$rigOut" rig-bmis )" "kept-mismatch"
for rigSpid in rig-nost rig-word rig-none rig-open ; do
	rigAssert "the readout gives $rigSpid no row" "$( rigRow "$rigOut" "$rigSpid" )" "absent"
done
rigOut="$( rigClose "$rigWs" --execute )"
for rigSpid in rig-nost rig-word rig-none rig-open ; do
	rigAssert "--execute gives $rigSpid no row" "$( rigRow "$rigOut" "$rigSpid" )" "absent"
done
for rigEach in $rigPidsK ; do
	rigAssert "and no signal reached its process $rigEach" "$( kill -0 "$rigEach" 2> /dev/null && echo alive || echo gone )" "alive"
done

echo "-- a session's control thread that outlived its session is closed with TERM only --"
rigPidsS=""
rigSessionThread(){ ## session id, deaf (yes|no), log age in minutes, its record's status or none, the variable that takes the pid (may be empty)
	local threadPid
	mkdir -p "$rigWs/.local/agents/sessions/$1/control" || exit 1
	if [ "$2" = yes ] ; then sh -c 'trap "" TERM ; exec sleep 300' > /dev/null 2>&1 & else python3 -I -B -c 'import time; time.sleep(300)' > /dev/null 2>&1 & fi
	threadPid="$!" ; rigProcNote "$threadPid" ; rigPidsS="$rigPidsS $threadPid"
	sleep 0.3
	rigProcBegan "$threadPid" > "$rigWs/.local/agents/sessions/$1/control/pid"
	: > "$rigWs/.local/agents/sessions/$1/control/log"
	touch -t "$( date -r $(( $( date +%s ) - 60 * $3 )) '+%Y%m%d%H%M' 2> /dev/null || date -d "$3 minutes ago" '+%Y%m%d%H%M' )" "$rigWs/.local/agents/sessions/$1/control/log" || exit 1
	[ "$4" = none ] || printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-keeper\nstatus: %s\nstarted-at: 2026-11-06 10:00 +0000\n---\n' "$1" "$1" "$4" | rigOwnerSpawnPut "$1" || exit 1
	[ -z "${5:-}" ] || printf -v "$5" '%s' "$threadPid"
}
rigCtlRow(){ ## the output, the session id -- that row's verdict, or `absent`
	printf '%s\n' "$1" | LC_ALL=C awk -v sessionId="$2" '$1 == "control-stuck" && $3 == sessionId && ! foundRow { print $NF ; foundRow = 1 ; } END { if ( ! foundRow ) { print "absent" ; } ; }'
}
rigSessionThread rig-sq01 no 120 spawn-succeeded rigPidSq
rigSessionThread rig-sd01 yes 120 spawn-failed rigPidSd
rigSessionThread rig-so01 no 120 spawn-started
rigSessionThread rig-sn01 no 120 none
rigSessionThread rig-sf01 no 1 spawn-succeeded
rigSessionThread rig-sm01 no 120 spawn-succeeded
rigSessionThread rig-sw01 no 120 spawn-ended-without-close
printf '%s Mon_Jan__1_00:00:00_2001\n' "$( LC_ALL=C awk '{ print $1 ; }' "$rigWs/.local/agents/sessions/rig-sm01/control/pid" )" > "$rigWs/.local/agents/sessions/rig-sm01/control/pid"
rigOut="$( rigOwnSession=rig-sw01 rigClose "$rigWs" )"
rigAssert "the readout names the quiet thread of a closed session would-close" "$( rigCtlRow "$rigOut" rig-sq01 )" "would-close"
rigAssert "and the one that will ignore TERM the same" "$( rigCtlRow "$rigOut" rig-sd01 )" "would-close"
for rigSid in rig-so01 rig-sn01 rig-sf01 rig-sm01 rig-sw01 ; do
	rigAssert "the readout gives $rigSid no row" "$( rigCtlRow "$rigOut" "$rigSid" )" "absent"
done
for rigEach in $rigPidsS ; do
	rigAssert "the readout signals nothing: $rigEach lives" "$( [ "$( ps -o stat= -p "$rigEach" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] && echo alive || echo gone )" "alive"
done
rigOut="$( rigOwnSession=rig-sw01 rigClose "$rigWs" --execute )"
rigAssert "--execute closes it with TERM" "$( rigCtlRow "$rigOut" rig-sq01 )" "closed"
rigAssert "and its process is gone" "$( [ "$( ps -o stat= -p "$rigPidSq" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] && echo alive || echo gone )" "gone"
rigAssert "the one that ignores TERM reads still-alive" "$( rigCtlRow "$rigOut" rig-sd01 )" "still-alive"
for rigSid in rig-so01 rig-sn01 rig-sf01 rig-sm01 rig-sw01 ; do
	rigAssert "--execute gives $rigSid no row" "$( rigCtlRow "$rigOut" "$rigSid" )" "absent"
done
rigOut="$( rigOwnSession=rig-sw01 rigClose "$rigWs" --execute )"
rigAssert "the next --execute reads it still-alive again" "$( rigCtlRow "$rigOut" rig-sd01 )" "still-alive"
rigAssert "and sends no KILL: its process lives" "$( [ "$( ps -o stat= -p "$rigPidSd" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] && echo alive || echo gone )" "alive"
rigAssert "the closed one has no row" "$( rigCtlRow "$rigOut" rig-sq01 )" "absent"
for rigEach in $rigPidsS ; do
	[ "$rigEach" = "$rigPidSq" ] || rigAssert "no thread but the closed one was ended: $rigEach lives" "$( [ "$( ps -o stat= -p "$rigEach" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] && echo alive || echo gone )" "alive"
done

echo "-- a stuck thread whose pid names no such process by the time its session's records are read is sent no TERM --"
rigSessionThread rig-sg01 no 120 spawn-succeeded rigPidSg
mkdir -p "$rigTmp/gone" || exit 1
cat > "$rigTmp/gone/ps" <<'RIGPS'
#!/bin/sh
## The rig's ps: the host's own, except that from its second call naming the pid in RIG_GONE_AFTER on it names no process.
case ",$( printf '%s' "$*" | LC_ALL=C tr ' ' ',' )," in
	*",$RIG_GONE_AFTER,"*) ! read -r rigSeen 2> /dev/null < "$HOME/rig-gone.seen" || exit 0 ; printf 'seen\n' > "$HOME/rig-gone.seen" ;;
esac
PATH="/usr/bin:/bin:/usr/sbin:/sbin" exec ps "$@"
RIGPS
chmod +x "$rigTmp/gone/ps" || exit 1
rigOut="$( rigClosePath="$rigTmp/gone:/usr/bin:/bin:/usr/sbin:/sbin" rigGoneAfter="$rigPidSg" rigOwnSession=rig-sw01 rigClose "$rigWs" --execute )"
rigAssert "control: the pass took it for a stuck thread at its first look" "$( rigCtlRow "$rigOut" rig-sg01 )" "closed"
rigAssert "and sent it no TERM once its pid read as no such process: it lives" "$( [ "$( ps -o stat= -p "$rigPidSg" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] && echo alive || echo gone )" "alive"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SUPERVISE CLOSE ORPHANS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
echo "SUPERVISE_CLOSE_ORPHANS: OK ($rigPassCount assertions, offline)"
