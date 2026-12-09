#!/usr/bin/env bash
## Behavioural check on `--supervise-close-orphans` (S5.2; AgentsTools.SuperviseClose.include), run against a rig of this check's own:
## a test rig left running is a control thread alive inside a run's output folder after that run's record closed, and the tooling
## closes it only after checking that the pid still names the process the file recorded. Held:
##   1. The readout names what it would close and signals nothing: a matching pid reads `would-close`, a pid whose began moment is
##      not the process's own reads `kept-mismatch`, and both processes still live after.
##   2. --execute closes the matching one, which reads `closed` and is gone, and leaves the mismatched one alive.
##   3. A second --execute finds the closed one no more, and the mismatched one still kept.
##   4. A workspace with nothing to close says `none`.
##   5. A control thread that answers no TERM reads `still-alive` and lives, and the pass leaves a note beside its pid file
##      naming that process.
##   6. The readout then says `would-kill` for it and signals nothing, and the note is what says so.
##   7. The next --execute ends it with KILL: it reads `killed`, its process is gone, and the note has gone with it.
##   8. A note naming another process is not obeyed: it is removed, the row reads `would-close`, and nothing is signalled.
##   9. A note whose process has gone is cleared by the next pass, which reads no row and signals nothing.
##  10. A process that outlives KILL reads `survived-kill`, and its note stays for the next pass. A real process cannot outlive KILL,
##      so the began reader's ps is a stand-in for that one pass (check-fixtures/supervise-close-orphans.ps.stub.sh): the KILL is real.
##  11. A rig under no record the writer names closed is kept, with no row and no signal: a record with no status line, a status the
##      writer gives no closed run (spawn-awaiting-review), and a sandbox with no record. Its control: a record still spawn-started.
##  12. A session's control thread that outlived its session is closed with TERM only: its pid and start match, its log is quiet past the
##      no-run limit, and every record of its session is closed. It reads would-close, then closed, or still-alive on every pass, never KILL.
##      Kept with no row: a session with an open record, one with no record, a fresh log, a start mismatch, the supervising session's own.
##  13. A stuck thread whose pid names no such process by the time its session's records are read is sent no TERM: the signal goes to the
##      pid the thread's own files give at that moment, checked against its start, never to the number read before the records were walked.
##      The began reader's ps is a stand-in that names no process at its second call naming that pid, as when the number came round.
## Red before the operation: each call is refused as an invalid option, so 1 to 4 fail. Red before the harder signal: no pass writes a
## note and no pass sends KILL, so 5 to 8 fail, and 8's first assertion fails because the owner's note call is not there to write one.
## Red before the note sweep: a note whose process ended on its own stands for ever, so 9 fails.
## Red before the closed-status rule: each of 11's rigs but the started one reads would-close, then closed, and its process is gone.
## Red before the session close: none of 12's threads has a row, and the one that answers TERM is never sent it.
## Red on a pass that signals the pid it read before walking the records: 13's thread is ended.
## Offline: the tool from the package under test, over a rig workspace; the control threads are sleepers, ended at the end.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigFn="$rigPackage/sh-scripts/AgentDispatcherTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "the supervising tool is not at $rigFn"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSuperviseCloseOrphansCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rigProcSignal TERM "${rigPidA:-0}" || : ; rigProcSignal TERM "${rigPidB:-0}" || : ; rigProcSignal KILL "${rigPidC:-0}" || : ; rigProcSignal TERM "${rigPidD:-0}" || : ; rigProcSignal KILL "${rigPidE:-0}" || : ; rigProcSignal KILL "${rigPidF:-0}" || : ; for rigEach in ${rigPidsK:-} ; do rigProcSignal TERM "$rigEach" || : ; done ; for rigEach in ${rigPidsS:-} ; do rigProcSignal KILL "$rigEach" || : ; done ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
case "$rigPackage" in
	*/myx/myx.distro-agents) rigOrigin="${rigPackage%/myx/myx.distro-agents}" ;;
	*) rigRefuse "the package under test is not at <origin>/myx/myx.distro-agents: $rigPackage" ;;
esac
rigWs="$rigTmp/ws"
rigEmpty="$rigTmp/empty"
rigAgents="$rigWs/.local/agents"
rigSkills="$rigTmp/skills"
rigData="$rigTmp/data"
mkdir -p "$rigAgents/spawned" "$rigAgents/sessions" "$rigEmpty/.local/agents/spawned" "$rigSkills/magic-coordinator" "$rigData" || exit 1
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
	return 0
}
. "$rigPackage/sh-lib/team-data/AgentsTools.Registries.include" ; . "$rigPackage/sh-lib/run/AgentsTools.RunProcesses.include" ; . "$rigPackage/sh-lib/run/AgentsTools.RunProcessesBegan.include" ; . "$rigPackage/sh-lib/run/AgentsTools.RunState.include" ; . "$rigPackage/sh-lib/run/AgentsTools.RunLeft.include" ; . "$rigPackage/sh-lib/run/AgentsTools.RunRecords.include" ; . "$rigPackage/sh-lib/session/AgentsTools.SessionStore.include" ; . "$rigPackage/sh-lib/spawn/AgentsTools.SpawnSandbox.include" > /dev/null 2>&1 || rigRefuse "the registries' functions could not be sourced"
type AgentsToolsRunProcessesBegan > /dev/null 2>&1 || rigRefuse "AgentsToolsRunProcessesBegan is not defined"
type AgentsSessionRigTermNoteInto > /dev/null 2>&1 || rigRefuse "AgentsSessionRigTermNoteInto is not defined"
## One sleeper and its pid file: `<pid> <began>` as the tooling writes it, or the rest the caller gives.
rigControlThread(){ ## the pid-file path, the rest of the line or `began` for the real one
	local rest="$2"
	python3 -I -B -c 'import time; time.sleep(300)' > /dev/null 2>&1 &
	rigLastPid="$!" ; rigProcNote "$rigLastPid"
	sleep 0.2
	[ "$rest" != began ] || { rest="$( printf '%s\n' "$rigLastPid" | AgentsToolsRunProcessesBegan )" ; rest="${rest#"$rigLastPid" }" ; }
	mkdir -p "${1%/*}" || exit 1
	printf '%s %s\n' "$rigLastPid" "$rest" > "$1"
}
## One control thread that answers no TERM, the same pid file: the polite signal is one it was started to ignore.
rigDeafThread(){ ## the pid-file path
	sh -c 'trap "" TERM ; exec sleep 300' > /dev/null 2>&1 &
	rigLastPid="$!" ; rigProcNote "$rigLastPid"
	sleep 0.3
	local deafRest
	deafRest="$( printf '%s\n' "$rigLastPid" | AgentsToolsRunProcessesBegan )" ; deafRest="${deafRest#"$rigLastPid" }"
	mkdir -p "${1%/*}" || exit 1
	printf '%s %s\n' "$rigLastPid" "$deafRest" > "$1"
}
rigClosedRun(){ ## the spawn id -- its output folder, its closed record and its control pid file, no thread yet
	mkdir -p "$rigAgents/spawned/$1/sessions/run-a/output/control" || exit 1
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-keeper\nstatus: spawn-succeeded\nstarted-at: 2026-11-06 10:00 +0000\nresolved-at: 2026-11-06 10:30 +0000\n---\n' "$1" "$1" > "$rigAgents/spawned/$1/$1.spawn.md"
}
rigClose(){ ## the workspace, the options...
	local ws="$1" ; shift
	## A supervisor write runs as magic-coordinator's session, as the hands check calls one.
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="${rigClosePath:-/usr/bin:/bin:/usr/sbin:/sbin}" RIG_SURVIVOR="${rigSurvivor:-}" RIG_SURVIVOR_BEGAN="${rigSurvivorBegan:-}" RIG_GONE_AFTER="${rigGoneAfter:-}" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDSC_CMD=AgentDispatcherTools \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDAT_SPAWN_AGENT=magic-coordinator ${rigOwnSession:+"MDAT_SPAWN_SESSION_ID=$rigOwnSession"} \
		MDAT_SUPERVISE_RIG_WALK_SECONDS=0 \
		bash "$rigFn" --supervise-close-orphans --workspace "$ws" "$@" 2>&1
}
rigRow(){ ## the output, the spawn id -- that row's verdict, or `absent`
	local row
	row="$( printf '%s\n' "$1" | LC_ALL=C awk -v id="$2" '$1 == "rig-orphan" && $3 == id { print $NF ; exit ; }' )"
	printf '%s' "${row:-absent}"
}

echo "-- the rig: two closed runs, each with a control thread in its output folder --"
for rigSpid in rig-amat rig-bmis ; do
	rigClosedRun "$rigSpid"
done
rigControlThread "$rigAgents/spawned/rig-amat/sessions/run-a/output/control/pid" began ; rigPidA="$rigLastPid"
rigControlThread "$rigAgents/spawned/rig-bmis/sessions/run-a/output/control/pid" 'Mon_Jan_1_00:00:00_2001' ; rigPidB="$rigLastPid"

echo "-- 1. the readout names what it would close and signals nothing --"
rigOut="$( rigClose "$rigWs" )"
rigAssert "a matching pid reads would-close" "$( rigRow "$rigOut" rig-amat )" "would-close"
rigAssert "a pid whose began moment is not the process's own reads kept-mismatch" "$( rigRow "$rigOut" rig-bmis )" "kept-mismatch"
rigAssert "both still live after the readout" "$( kill -0 "$rigPidA" 2> /dev/null && kill -0 "$rigPidB" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- 2. --execute closes the matching one and keeps the mismatched one --"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "the matching one reads closed" "$( rigRow "$rigOut" rig-amat )" "closed"
sleep 0.3
rigAssert "and its process is gone" "$( kill -0 "$rigPidA" 2> /dev/null && echo alive || echo gone )" "gone"
rigAssert "the mismatched one is kept" "$( rigRow "$rigOut" rig-bmis )" "kept-mismatch"
rigAssert "and its process lives" "$( kill -0 "$rigPidB" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- 3. a second --execute finds the closed one no more --"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "the closed one has no row" "$( rigRow "$rigOut" rig-amat )" "absent"
rigAssert "the mismatched one is still kept" "$( rigRow "$rigOut" rig-bmis )" "kept-mismatch"

echo "-- 4. a workspace with nothing to close says none --"
rigOut="$( rigClose "$rigEmpty" --execute )"
rigAssert "none is said" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '^none - - no rig-orphan' )" "1"

echo "-- 5. a control thread that answers no TERM is left alive, and the pass notes the process it left --"
rigClosedRun rig-cdef
rigDeafThread "$rigAgents/spawned/rig-cdef/sessions/run-a/output/control/pid" ; rigPidC="$rigLastPid"
rigNoteC="$rigAgents/spawned/rig-cdef/sessions/run-a/output/control/pid.term"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "it reads still-alive" "$( rigRow "$rigOut" rig-cdef )" "still-alive"
rigAssert "and it is not ended: its process lives" "$( kill -0 "$rigPidC" 2> /dev/null && echo alive || echo gone )" "alive"
rigAssert "a note stands beside that rig's pid file" "$( [ -f "$rigNoteC" ] && echo kept || echo none )" "kept"
rigAssert "and it names the process the pid file names" "$( LC_ALL=C awk '{ print $1 ; }' "$rigNoteC" 2> /dev/null )" "$rigPidC"
rigAssert "and with the began moment the tooling reads for it" "$( LC_ALL=C awk '{ print $2 ; }' "$rigNoteC" 2> /dev/null )" "$( printf '%s\n' "$rigPidC" | AgentsToolsRunProcessesBegan | LC_ALL=C awk '{ print $2 ; }' )"

echo "-- 6. the readout says it would be killed, and signals nothing --"
rigOut="$( rigClose "$rigWs" )"
rigAssert "the noted one reads would-kill" "$( rigRow "$rigOut" rig-cdef )" "would-kill"
rigAssert "and it is not signalled: its process lives" "$( kill -0 "$rigPidC" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- 7. the next --execute ends it harder, and the note goes with it --"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "the noted one reads killed" "$( rigRow "$rigOut" rig-cdef )" "killed"
rigAssert "its process is gone" "$( ps -o stat= -p "$rigPidC" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" "0"
rigAssert "and its note is gone" "$( [ -f "$rigNoteC" ] && echo kept || echo none )" "none"

echo "-- 8. a note naming another process is removed and is not obeyed --"
rigClosedRun rig-efgh
rigControlThread "$rigAgents/spawned/rig-efgh/sessions/run-a/output/control/pid" began ; rigPidD="$rigLastPid"
rigNoteE="$rigAgents/spawned/rig-efgh/sessions/run-a/output/control/pid.term"
MMDAPP="$rigWs" AgentsSessionRigTermNoteSet rig-efgh sessions/run-a/output/control/pid "$$" 'Mon_Jan_1_00:00:00_2001' || rigRefuse "the note could not be written for the rig"
rigAssert "a note naming another process stood beside its pid file" "$( [ -f "$rigNoteE" ] && echo kept || echo none )" "kept"
rigOut="$( rigClose "$rigWs" )"
rigAssert "the row reads would-close, as for a rig no pass has signalled yet" "$( rigRow "$rigOut" rig-efgh )" "would-close"
rigAssert "and that note is removed" "$( [ -f "$rigNoteE" ] && echo kept || echo none )" "none"
rigAssert "and that one is not signalled either" "$( kill -0 "$rigPidD" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- 9. a note whose process has gone is cleared by the next pass --"
rigClosedRun rig-gijk
rigDeafThread "$rigAgents/spawned/rig-gijk/sessions/run-a/output/control/pid" ; rigPidE="$rigLastPid"
rigNoteG="$rigAgents/spawned/rig-gijk/sessions/run-a/output/control/pid.term"
rigClose "$rigWs" --execute > /dev/null
rigAssert "the noted one is left alive for this case" "$( [ -f "$rigNoteG" ] && echo kept || echo none )" "kept"
rigProcSignal KILL "$rigPidE" || :
rigWaitE=0
while [ "$rigWaitE" -lt 20 ] && [ "$( ps -o stat= -p "$rigPidE" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] ; do sleep 0.1 ; rigWaitE=$(( rigWaitE + 1 )) ; done
rigAssert "its process has gone before the pass" "$( ps -o stat= -p "$rigPidE" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" "0"
rigOut="$( rigClose "$rigWs" )"
rigAssert "a pass reads no row for it" "$( rigRow "$rigOut" rig-gijk )" "absent"
rigAssert "and its note is cleared" "$( [ -f "$rigNoteG" ] && echo kept || echo none )" "none"

echo "-- 10. a process that outlives KILL reads survived-kill, and its note stays --"
rigClosedRun rig-lmno
rigDeafThread "$rigAgents/spawned/rig-lmno/sessions/run-a/output/control/pid" ; rigPidF="$rigLastPid"
rigNoteF="$rigAgents/spawned/rig-lmno/sessions/run-a/output/control/pid.term"
rigOut="$( rigClose "$rigWs" --execute )"
rigAssert "the deaf one reads still-alive first" "$( rigRow "$rigOut" rig-lmno )" "still-alive"
rigAssert "and a note stands for it" "$( [ -f "$rigNoteF" ] && echo kept || echo none )" "kept"
mkdir -p "$rigTmp/bin" || exit 1
cp "$rigPackage/sh-test/check-fixtures/supervise-close-orphans.ps.stub.sh" "$rigTmp/bin/ps" && chmod +x "$rigTmp/bin/ps" || rigRefuse "the stand-in ps fixture is missing from the package"
rigSurvivorBegan="$( LC_ALL=C awk '{ print $2 ; }' "$rigNoteF" 2> /dev/null )"
[ -n "$rigSurvivorBegan" ] || rigRefuse "the note names no began moment, so the stand-in has nothing to show"
rigOut="$( rigClosePath="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" rigSurvivor="$rigPidF" rigSurvivorBegan="$rigSurvivorBegan" rigClose "$rigWs" --execute )"
rigAssert "the pass whose reader still sees it after KILL reads survived-kill" "$( rigRow "$rigOut" rig-lmno )" "survived-kill"
rigAssert "and its note stays for the next pass" "$( [ -f "$rigNoteF" ] && echo kept || echo none )" "kept"
rigWaitF=0
while [ "$rigWaitF" -lt 20 ] && [ "$( ps -o stat= -p "$rigPidF" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] ; do sleep 0.1 ; rigWaitF=$(( rigWaitF + 1 )) ; done
rigAssert "the KILL was real: the host's own ps finds the process gone" "$( ps -o stat= -p "$rigPidF" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" "0"

echo "-- 11. a rig under no record the writer names closed is kept: no row, no signal --"
rigPidsK=""
for rigSpid in rig-nost rig-word rig-none rig-open ; do
	mkdir -p "$rigAgents/spawned/$rigSpid/sessions/run-a/output/control" || exit 1
	rigControlThread "$rigAgents/spawned/$rigSpid/sessions/run-a/output/control/pid" began ; rigPidsK="$rigPidsK $rigLastPid"
done
printf -- '---\nsession-id: rig-nost\nspawn-id: rig-nost\nowner: rig-keeper\nstarted-at: 2026-11-06 10:00 +0000\n---\n' > "$rigAgents/spawned/rig-nost/rig-nost.spawn.md"
printf -- '---\nsession-id: rig-word\nspawn-id: rig-word\nowner: rig-keeper\nstatus: spawn-awaiting-review\nstarted-at: 2026-11-06 10:00 +0000\n---\n' > "$rigAgents/spawned/rig-word/rig-word.spawn.md"
printf -- '---\nsession-id: rig-open\nspawn-id: rig-open\nowner: rig-keeper\nstatus: spawn-started\nstarted-at: 2026-11-06 10:00 +0000\n---\n' > "$rigAgents/spawned/rig-open/rig-open.spawn.md"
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

echo "-- 12. a session's control thread that outlived its session is closed with TERM only --"
rigPidsS=""
rigSessionThread(){ ## session id, deaf (yes|no), log age in minutes, its record's status or none
	mkdir -p "$rigAgents/sessions/$1/control" || exit 1
	if [ "$2" = yes ] ; then sh -c 'trap "" TERM ; exec sleep 300' > /dev/null 2>&1 & else python3 -I -B -c 'import time; time.sleep(300)' > /dev/null 2>&1 & fi
	rigLastPid="$!" ; rigProcNote "$rigLastPid" ; rigPidsS="$rigPidsS $rigLastPid"
	sleep 0.3
	rigProcBegan "$rigLastPid" > "$rigAgents/sessions/$1/control/pid"
	: > "$rigAgents/sessions/$1/control/log"
	touch -t "$( date -r $(( $( date +%s ) - 60 * $3 )) '+%Y%m%d%H%M' 2> /dev/null || date -d "$3 minutes ago" '+%Y%m%d%H%M' )" "$rigAgents/sessions/$1/control/log" || exit 1
	[ "$4" = none ] || { mkdir -p "$rigAgents/spawned/$1" && printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-keeper\nstatus: %s\nstarted-at: 2026-11-06 10:00 +0000\n---\n' "$1" "$1" "$4" > "$rigAgents/spawned/$1/$1.spawn.md" ; } || exit 1
}
rigCtlRow(){ ## the output, the session id -- that row's verdict, or `absent`
	local row
	row="$( printf '%s\n' "$1" | LC_ALL=C awk -v id="$2" '$1 == "control-stuck" && $3 == id { print $NF ; exit ; }' )"
	printf '%s' "${row:-absent}"
}
rigAlive(){ ## pid -- alive or gone, a process the host still runs and not one ended and uncollected
	[ "$( ps -o stat= -p "$1" 2> /dev/null | LC_ALL=C grep -c '[^Z ]' )" != 0 ] && echo alive || echo gone
}
rigSessionThread rig-sq01 no 120 spawn-succeeded ; rigPidSq="$rigLastPid"
rigSessionThread rig-sd01 yes 120 spawn-failed ; rigPidSd="$rigLastPid"
rigSessionThread rig-so01 no 120 spawn-started
rigSessionThread rig-sn01 no 120 none
rigSessionThread rig-sf01 no 1 spawn-succeeded
rigSessionThread rig-sm01 no 120 spawn-succeeded
rigSessionThread rig-sw01 no 120 spawn-ended-without-close
printf '%s Mon_Jan__1_00:00:00_2001\n' "$( LC_ALL=C awk '{ print $1 ; }' "$rigAgents/sessions/rig-sm01/control/pid" )" > "$rigAgents/sessions/rig-sm01/control/pid"
rigOut="$( rigOwnSession=rig-sw01 rigClose "$rigWs" )"
rigAssert "the readout names the quiet thread of a closed session would-close" "$( rigCtlRow "$rigOut" rig-sq01 )" "would-close"
rigAssert "and the one that will ignore TERM the same" "$( rigCtlRow "$rigOut" rig-sd01 )" "would-close"
for rigSid in rig-so01 rig-sn01 rig-sf01 rig-sm01 rig-sw01 ; do
	rigAssert "the readout gives $rigSid no row" "$( rigCtlRow "$rigOut" "$rigSid" )" "absent"
done
for rigEach in $rigPidsS ; do
	rigAssert "the readout signals nothing: $rigEach lives" "$( rigAlive "$rigEach" )" "alive"
done
rigOut="$( rigOwnSession=rig-sw01 rigClose "$rigWs" --execute )"
rigAssert "--execute closes it with TERM" "$( rigCtlRow "$rigOut" rig-sq01 )" "closed"
rigAssert "and its process is gone" "$( rigAlive "$rigPidSq" )" "gone"
rigAssert "the one that ignores TERM reads still-alive" "$( rigCtlRow "$rigOut" rig-sd01 )" "still-alive"
for rigSid in rig-so01 rig-sn01 rig-sf01 rig-sm01 rig-sw01 ; do
	rigAssert "--execute gives $rigSid no row" "$( rigCtlRow "$rigOut" "$rigSid" )" "absent"
done
rigOut="$( rigOwnSession=rig-sw01 rigClose "$rigWs" --execute )"
rigAssert "the next --execute reads it still-alive again" "$( rigCtlRow "$rigOut" rig-sd01 )" "still-alive"
rigAssert "and sends no KILL: its process lives" "$( rigAlive "$rigPidSd" )" "alive"
rigAssert "the closed one has no row" "$( rigCtlRow "$rigOut" rig-sq01 )" "absent"
for rigEach in $rigPidsS ; do
	[ "$rigEach" = "$rigPidSq" ] || rigAssert "no thread but the closed one was ended: $rigEach lives" "$( rigAlive "$rigEach" )" "alive"
done

echo "-- 13. a stuck thread whose pid names no such process by the time its session's records are read is sent no TERM --"
rigSessionThread rig-sg01 no 120 spawn-succeeded ; rigPidSg="$rigLastPid"
mkdir -p "$rigTmp/gone" || exit 1
cat > "$rigTmp/gone/ps" <<'RIGPS'
#!/bin/sh
## The rig's ps: the host's own, except that from its second call naming the pid in RIG_GONE_AFTER on it names no process.
case ",$( printf '%s' "$*" | tr ' ' ',' )," in
	*",$RIG_GONE_AFTER,"*) ! read -r rigSeen 2> /dev/null < "$HOME/rig-gone.seen" || exit 0 ; printf 'seen\n' > "$HOME/rig-gone.seen" ;;
esac
PATH="/usr/bin:/bin:/usr/sbin:/sbin" exec ps "$@"
RIGPS
chmod +x "$rigTmp/gone/ps" || exit 1
rigOut="$( rigClosePath="$rigTmp/gone:/usr/bin:/bin:/usr/sbin:/sbin" rigGoneAfter="$rigPidSg" rigOwnSession=rig-sw01 rigClose "$rigWs" --execute )"
rigAssert "control: the pass took it for a stuck thread at its first look" "$( rigCtlRow "$rigOut" rig-sg01 )" "closed"
rigAssert "and sent it no TERM once its pid read as no such process: it lives" "$( rigAlive "$rigPidSg" )" "alive"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SUPERVISE CLOSE ORPHANS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
echo "SUPERVISE_CLOSE_ORPHANS: OK ($rigPassCount assertions, offline)"
