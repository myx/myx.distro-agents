#!/usr/bin/env bash
## Behavioural check on the two supervisor readings that name a process of a rig (board task 20261106T1031Z, S5.2 and S12.15;
## `AgentsToolsSuperviseScan` in AgentsTools.SuperviseScan.include). Both decide from a `control/pid` file, and the file's real shape
## is `<pid> <rest of the line>`: a reader that took the whole line for the number, or that read a file of another shape, would report
## nobody. Held, run rather than read, each row with the control that the same rig reports nothing while its process is gone:
##   1. `rig-orphan` NAMES A CONTROL THREAD STILL ALIVE inside a run's own output folder after that run's record closed.
##   2. IT IS QUIET WHILE NOTHING IS ALIVE, so the row is about a process and not about a file standing there.
##   3. `control-stuck` NAMES A SESSION'S CONTROL THREAD alive past the no-run limit with its log silent and no record of it open.
##   4. IT IS QUIET while a record of that session is still open, so a thread with something to watch is not called stuck.
##   5. IT IS QUIET for a pid file whose number a later process reused: alive is the pid begun when the file says
##      (AgentsToolsSessionControlLive), as a session's control pid file is written, `<pid> <start>`.
##   6. IT IS QUIET under a record the writer does not name closed: a record with no status line, and a sandbox with no record.
##   7. `rig-orphan` IS QUIET for a pid file whose number a later process reused, as `control-stuck` already is: with the began word
##      replaced by another moment, the same live process names no thread, so the scan reads no row and the close sends no signal.
##      Its control, in the same scan: the rig whose began word is its own process's is reported.
##   8. `control-stuck` IS QUIET under a record with no status line, so the scan and the close agree that a record the writer does not
##      name closed is kept. Its control, in the same scan: a session whose only record reads `spawn-succeeded` is reported.
## The real scan runs over a rig of this check's own. The control threads are sleepers, noted before their pid files are written, and
## ended through the shared helper.
## RED RECIPE, measured on a copy under this check's own scratch on 2026-11-06: read the pid file as a whole line instead of its first
## word (both `<pid> <rest>` reads, at :319 and :339) and rows 1 and 3 fail, while 2 and 4 stay quiet.
## Red before the closed-status rule: 6 reports both of its rigs as rig orphans.
## Red before the began rule (row 7) and before the kept-record rule (row 8), run 2026-12-05 on live: 7 reports `rig-tmis` as a rig
## orphan for a pid whose began is not its own, and 8 reports the statusless record of `rig-session-x` as `control-stuck`.
## Offline: the scan and a rig of its own.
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
rigTmp="$( rigTempDir AgentsSupervisePidFileCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rigProcSignal TERM "${rigCtlPidA:-0}" || : ; rigProcSignal TERM "${rigCtlPidB:-0}" || : ; for rigEach in ${rigPidsK:-} ; do rigProcSignal TERM "$rigEach" || : ; done ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws"
rigAgents="$rigWs/.local/agents"
mkdir -p "$rigAgents/spawned" "$rigAgents/sessions" || exit 1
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
## ONE SLEEPER, and the pid file the tooling writes for it: `<pid> <began>`, as AgentsToolsRunProcessesBegan reads a start, or the
## rest the caller gives where the row is about a file of another shape.
rigControlThread(){ ## the pid-file path, `began` for the real moment, or the rest of the line
	local rigRest="$2"
	python3 -I -B -c 'import time; time.sleep(300)' > /dev/null 2>&1 &
	rigLastPid="$!" ; rigProcNote "$rigLastPid"
	sleep 0.2
	## `rigProcBegan` gives the whole `<pid> <began>` note; the file holds the began word alone, and a caller's own word has no pid to strip.
	[ "$rigRest" != began ] || rigRest="$( rigProcBegan "$rigLastPid" )"
	mkdir -p "${1%/*}" || exit 1
	printf '%s %s\n' "$rigLastPid" "${rigRest#"$rigLastPid" }" > "$1"
}
## THE SCAN, over this rig's workspace, with the real tool from the package under test.
rigScan(){ ## the workspace
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDAT_SUPERVISE_RIG_WALK_SECONDS=0 \
		MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDSC_CMD=AgentDispatcherTools \
		bash "$rigFn" --supervise-scan --workspace "$1" 2>&1
}
case "$rigPackage" in
	*/myx/myx.distro-agents) rigOrigin="${rigPackage%/myx/myx.distro-agents}" ;;
	*) rigRefuse "the package under test is not at <origin>/myx/myx.distro-agents: $rigPackage" ;;
esac

echo "-- the rig: a closed run with a control thread in its output folder, and one that was never started --"
## THE CONTROL THREAD OF A RUN'S OWN OUTPUT FOLDER, where the scan looks for one: six levels below the spawned root, which is the shape
## a run's own session folder makes (spawned/<spawn>/sessions/<run>/output/control/pid).
mkdir -p "$rigAgents/spawned/rig-closed/sessions/run-a/output/control" "$rigAgents/spawned/rig-open/output/control" || exit 1
printf -- '---\nsession-id: rig-closed\nspawn-id: rig-closed\nowner: rig-keeper\nstatus: spawn-succeeded\nstarted-at: 2026-11-06 10:00 +0000\nresolved-at: 2026-11-06 10:30 +0000\n---\n' > "$rigAgents/spawned/rig-closed/rig-closed.spawn.md"
printf -- '---\nsession-id: rig-open\nspawn-id: rig-open\nowner: rig-keeper\nstatus: spawn-started\nstarted-at: 2026-11-06 11:00 +0000\n---\n' > "$rigAgents/spawned/rig-open/rig-open.spawn.md"
rigControlThread "$rigAgents/spawned/rig-closed/sessions/run-a/output/control/pid" began
rigCtlPidA="$rigLastPid"

echo "-- 1. rig-orphan names a control thread alive after its run closed --"
rigOut="$( rigScan "$rigWs" )"
rigAssert "the closed run's live control thread is reported as a rig orphan" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "^rig-orphan ${rigWs##*/} rig-clos pid=$rigCtlPidA " )" 1
rigAssert "and the folder the run was left in is named, without the workspace prefix" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^rig-orphan ' | LC_ALL=C awk '{ print $NF ; }' )" 'sessions/run-a/output/control/pid'

echo "-- 2. and it is quiet while nothing is alive --"
rigProcSignal TERM "$rigCtlPidA" || :
sleep 1
rigAssert "no rig orphan is reported once its process is gone" "$( rigScan "$rigWs" | LC_ALL=C grep -c '^rig-orphan ' )" 0

echo "-- 3. control-stuck names a session's thread alive with nothing to watch --"
mkdir -p "$rigAgents/sessions/rig-session-x/control" || exit 1
rigControlThread "$rigAgents/sessions/rig-session-x/control/pid" began
rigCtlPidB="$rigLastPid"
## A session's control pid file as the thread writes it: the pid and the moment its process began.
rigProcBegan "$rigCtlPidB" > "$rigAgents/sessions/rig-session-x/control/pid"
touch -t "$( date -v-2H '+%Y%m%d%H%M' 2> /dev/null || date -d '2 hours ago' '+%Y%m%d%H%M' )" "$rigAgents/sessions/rig-session-x/control/log" 2> /dev/null || : > "$rigAgents/sessions/rig-session-x/control/log"
[ -e "$rigAgents/sessions/rig-session-x/control/log" ] || : > "$rigAgents/sessions/rig-session-x/control/log"
touch -t "$( date -v-2H '+%Y%m%d%H%M' 2> /dev/null || date -d '2 hours ago' '+%Y%m%d%H%M' )" "$rigAgents/sessions/rig-session-x/control/log" || exit 1
rigOut="$( rigScan "$rigWs" )"
rigAssert "the quiet control thread of a session with no record open is reported as stuck" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "^control-stuck .* rig-session-x pid=$rigCtlPidB quiet-over=" )" 1

echo "-- 5. and it is quiet for a pid a later process reused --"
rigBeganB="$( cat "$rigAgents/sessions/rig-session-x/control/pid" )"
printf '%s Mon_Jan__1_00:00:00_2001\n' "$rigCtlPidB" > "$rigAgents/sessions/rig-session-x/control/pid"
rigAssert "an alive pid begun at another time than the file says is no stuck thread" \
	"$( rigScan "$rigWs" | LC_ALL=C grep -c '^control-stuck .* rig-session-x ' )" 0
printf '%s\n' "$rigBeganB" > "$rigAgents/sessions/rig-session-x/control/pid"

echo "-- 4. and it is quiet while a record of that session is open --"
printf -- '---\nsession-id: rig-session-x\nspawn-id: rig-session-x-run\nowner: rig-keeper\nstatus: spawn-started\nstarted-at: 2026-11-06 11:00 +0000\n---\n' > "$rigAgents/spawned/rig-session-x-run.spawn.md" 2> /dev/null || :
mkdir -p "$rigAgents/spawned/rig-session-x-run" || exit 1
printf -- '---\nsession-id: rig-session-x\nspawn-id: rig-session-x-run\nowner: rig-keeper\nstatus: spawn-started\nstarted-at: 2026-11-06 11:00 +0000\n---\n' > "$rigAgents/spawned/rig-session-x-run/rig-session-x-run.spawn.md"
rigAssert "a thread whose session still has an open record is not called stuck" \
	"$( rigScan "$rigWs" | LC_ALL=C grep -c '^control-stuck .* rig-session-x ' )" 0

echo "-- 6. and it is quiet under a record the writer does not name closed --"
rigPidsK=""
mkdir -p "$rigAgents/spawned/rig-clo2/sessions/run-a/output/control" "$rigAgents/spawned/rig-nost/sessions/run-a/output/control" "$rigAgents/spawned/rig-none/sessions/run-a/output/control" || exit 1
printf -- '---\nsession-id: rig-clo2\nspawn-id: rig-clo2\nowner: rig-keeper\nstatus: spawn-failed\nstarted-at: 2026-11-06 10:00 +0000\n---\n' > "$rigAgents/spawned/rig-clo2/rig-clo2.spawn.md"
printf -- '---\nsession-id: rig-nost\nspawn-id: rig-nost\nowner: rig-keeper\nstarted-at: 2026-11-06 10:00 +0000\n---\n' > "$rigAgents/spawned/rig-nost/rig-nost.spawn.md"
for rigSpid in rig-clo2 rig-nost rig-none ; do
	rigControlThread "$rigAgents/spawned/$rigSpid/sessions/run-a/output/control/pid" began ; rigPidsK="$rigPidsK $rigLastPid"
done
rigOut="$( rigScan "$rigWs" )"
rigAssert "the control: a closed run's live thread is a rig orphan in the same scan" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "^rig-orphan ${rigWs##*/} rig-clo2 " )" 1
rigAssert "a rig whose record has no status is no rig orphan" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "^rig-orphan ${rigWs##*/} rig-nost " )" 0
rigAssert "a rig with no record is no rig orphan" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "^rig-orphan ${rigWs##*/} rig-none " )" 0

echo "-- 7. rig-orphan is quiet for a pid a later process reused, as control-stuck is --"
mkdir -p "$rigAgents/spawned/rig-amis/sessions/run-a/output/control" "$rigAgents/spawned/rig-tmis/sessions/run-a/output/control" || exit 1
for rigSpid in rig-amis rig-tmis ; do
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-keeper\nstatus: spawn-succeeded\nstarted-at: 2026-11-06 10:00 +0000\nresolved-at: 2026-11-06 10:30 +0000\n---\n' "$rigSpid" "$rigSpid" > "$rigAgents/spawned/$rigSpid/$rigSpid.spawn.md"
	rigControlThread "$rigAgents/spawned/$rigSpid/sessions/run-a/output/control/pid" began ; rigPidsK="$rigPidsK $rigLastPid"
	[ "$rigSpid" != rig-amis ] || rigPidAmis="$rigLastPid"
	[ "$rigSpid" != rig-tmis ] || rigPidTmis="$rigLastPid"
done
## The began word of one rig's pid file names another moment, so the number names a stranger and the file names no thread.
printf '%s Mon_Jan__1_00:00:00_2001\n' "$rigPidTmis" > "$rigAgents/spawned/rig-tmis/sessions/run-a/output/control/pid"
rigOut="$( rigScan "$rigWs" )"
rigAssert "the control: the rig whose began word is its own process's is a rig orphan" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "^rig-orphan ${rigWs##*/} rig-amis pid=$rigPidAmis " )" 1
rigAssert "a rig whose began word is not its process's reads no rig orphan" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "^rig-orphan ${rigWs##*/} rig-tmis " )" 0
rigAssert "and that process is left alive" "$( kill -0 "$rigPidTmis" 2> /dev/null && echo alive || echo gone )" "alive"

echo "-- 8. control-stuck is quiet under a record with no status line --"
## The session of row 3, whose thread the scan reports while its record reads spawn-started: only its record's status line moves.
printf -- '---\nsession-id: rig-session-x\nspawn-id: rig-session-x-run\nowner: rig-keeper\nstarted-at: 2026-11-06 11:00 +0000\n---\n' > "$rigAgents/spawned/rig-session-x-run/rig-session-x-run.spawn.md"
rigAssert "a session whose only record carries no status line reads no stuck thread" \
	"$( rigScan "$rigWs" | LC_ALL=C grep -c '^control-stuck .* rig-session-x ' )" 0
printf -- '---\nsession-id: rig-session-x\nspawn-id: rig-session-x-run\nowner: rig-keeper\nstatus: spawn-succeeded\nstarted-at: 2026-11-06 11:00 +0000\nresolved-at: 2026-11-06 11:30 +0000\n---\n' > "$rigAgents/spawned/rig-session-x-run/rig-session-x-run.spawn.md"
rigAssert "the control: the same session under a record named closed is reported as stuck" \
	"$( rigScan "$rigWs" | LC_ALL=C grep -c '^control-stuck .* rig-session-x ' )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SUPERVISE PID FILE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'SUPERVISE_PID_FILE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
