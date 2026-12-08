#!/usr/bin/env bash
## Behavioural check on the population the spawn cap counts (S23.1, task-20261208T0950Z): a run takes a place in the cap
## only while it is live. The state column is a control thread's tick and it lags a death, so a row whose run has gone
## keeps reading running and takes a place no start can use. Held, each arm its own count through the store's own reader
## (AgentsToolsRegistryRunningRows), over a registry its owner rebuilds:
##   1. CONTROL: one live run counts one, so the count is shown to see a live row at all.
##   2. A ROW WHOSE PROCESS IS GONE, its record still reading spawn-started and its state column running, takes no place.
##   3. A ROW WHOSE RECORD NAMES NO RUN-PROCESS launched no console, so it takes no place.
##   4. CONTROL: a second live run counts two, so the count is shown to see every live row and not only the first.
##   5. THE REFUSAL NAMES ITS RUNS: at the cap the answer names the count, the limit and every live run it counted, and
##      names no run that has gone.
## Red before the change: the reader counted the state column alone, so 2 counted two, 3 counted three, 4 counted four,
## and 5 named no run at all.
## Offline: every tree is this rig's own, the registry is the owner's own rebuild, and nothing is requested.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/session/AgentsTools.RegistrySpawnedSessions.include" ] || rigRefuse "the reader this check holds is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's store owner is missing from the package"
. "$rigPackage/sh-test/check-fixtures/spawn-limit.rig.include.sh" || rigRefuse "the rig's spawn-limit fixture is missing from the package"
. "$rigPackage/sh-lib/run/AgentsTools.RunProcesses.include" || rigRefuse "the run-process reader this check holds is not in the package"
rigTmp="$( rigTempDir AgentsSpawnLimitLiveRunsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigTmp/bin" "$rigHome" "$rigData" || exit 1
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
rigBoardStates "$rigData" pending || rigRefuse "the board's pending folder could not be made"

## The rig's own process list, as the sibling spawn-limit checks build it: a session this check marks running carries a
## stand-in process of this rig on it, so the control thread writes its state running as a working machine writes it.
rigSpawnLimitPsRig "$rigTmp/bin" || rigRefuse "the rig's own process list could not be made"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH"
sleep 900 > /dev/null 2>&1 < /dev/null &
rigSpawnLimitStandIn=$!
trap 'kill -9 "$rigSpawnLimitStandIn" 2> /dev/null ; chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The count the cap takes for this rig's workspace, in a shell of its own, as the cap calls the reader: its first word,
## which is the number, so the runs it names beside it are read by the arm that holds them.
rigCount(){
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '
			case "$MMDAPP" in "$0"/*) ;; *) exit 99 ;; esac
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.include" > /dev/null 2>&1 || exit 1
			AgentsToolsRegistryRunningRows
		' "$rigTmp" 2> /dev/null | LC_ALL=C awk 'NF { print $1 ; exit ; }'
}
## The cap's own answer for the rig, `<rc>:<what it printed>`.
rigCap(){
	local capOut capRc
	capOut="$( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" ${rigLimit:+MDAT_SPAWN_LIMIT="$rigLimit"} \
		bash -c '
			case "$MMDAPP" in "$0"/*) ;; *) exit 99 ;; esac
			set +e
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSessionParent.include" > /dev/null 2>&1
			AgentsToolsSpawnLimitReached "$@"
		' "$rigTmp" "$@" 2> /dev/null )"
	capRc=$?
	printf '%s:%s' "$capRc" "$capOut"
}
rigLimit=""
rigRegistry="$rigWs/.local/agents/spawned-sessions.registry"
## The rows of the registry its owner rebuilt, under a condition of the arm's own, so an arm whose seeding wrote nothing
## is caught at its own seeding line rather than passing on a count of nothing.
rigRowCount(){ ## awk condition
	LC_ALL=C awk "$1" "$rigRegistry" 2> /dev/null | LC_ALL=C awk 'END { printf "%d\n", NR ; }'
}

## One run's record, written whole: the store's own writer takes it, so the shape the reader parses is the store's.
rigRecord(){ ## run, the run-process line's value (may be empty)
	if [ -n "$2" ] ; then
		printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nowner: keeper-rig\nstatus: spawn-started\nstarted-at: 2026-12-08 09:00 +0200\nrun-process: %s\n---\n\n# Spawn session: %s\n' \
			"$1" "$1" "$rigHost" "$2" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1"
	else
		printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nowner: keeper-rig\nstatus: spawn-started\nstarted-at: 2026-12-08 09:00 +0200\n---\n\n# Spawn session: %s\n' \
			"$1" "$1" "$rigHost" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1"
	fi
}
## A live run of this host: its record names this rig's stand-in process, and the control thread writes its state running.
rigLiveRun(){ ## run
	rigSpawnLimitRecord "$1" "$rigHost" spawn-started running || return 1
	rigRecord "$1" "$rigSpawnLimitStandIn $( AgentsToolsRunProcessStart "$rigSpawnLimitStandIn" )"
}
## A run whose process has gone: its record names a process that has ended, and its state column still reads running.
rigGoneRun(){ ## run
	rigSpawnLimitRecord "$1" "$rigHost" spawn-started running || return 1
	sleep 60 > /dev/null 2>&1 < /dev/null &
	rigGonePid=$!
	rigGoneNamed="$rigGonePid $( AgentsToolsRunProcessStart "$rigGonePid" )"
	kill -9 "$rigGonePid" 2> /dev/null
	rigGoneLeft=100 ; while kill -0 "$rigGonePid" 2> /dev/null && [ "$rigGoneLeft" -gt 0 ] ; do sleep 0.1 ; rigGoneLeft=$(( rigGoneLeft - 1 )) ; done
	! kill -0 "$rigGonePid" 2> /dev/null || rigRefuse "the ended stand-in process of $1 still runs"
	rigRecord "$1" "$rigGoneNamed"
}

echo "-- 1. control: one live run of this host counts one --"
rigLiveRun run-live-a || rigRefuse "the live run's record could not be written"
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "the rig's registry holds the live row, its state column reading running" \
	"$( rigRowCount 'NF == 17 && $8 == "run-live-a" && $6 == "spawn-started" && $15 == "running" { rows++ ; } END { printf "%d\n", rows + 0 ; }' )" "1"
rigAssert "one live run counts one, so the count is shown to see a live row" "$( rigCount )" "1"

echo "-- 2. a row whose process has gone takes no place --"
rigGoneRun run-gone || rigRefuse "the gone run's record could not be written"
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "the gone row reads spawn-started in its record and running in its state column, as the live fault does" \
	"$( rigRowCount 'NF == 17 && $8 == "run-gone" && $6 == "spawn-started" && $15 == "running" { rows++ ; } END { printf "%d\n", rows + 0 ; }' )" "1"
rigAssert "a run whose process has gone holds no place: the one live run still counts one" "$( rigCount )" "1"

echo "-- 3. a row whose record names no run-process takes no place --"
rigSpawnLimitRecord run-never-launched "$rigHost" spawn-started running || rigRefuse "the unlaunched run's record could not be written"
rigRecord run-never-launched "" || rigRefuse "the unlaunched run's record could not be rewritten"
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "the unlaunched row reads spawn-started and running, and its record names no process" \
	"$( rigRowCount 'NF == 17 && $8 == "run-never-launched" && $6 == "spawn-started" && $15 == "running" { rows++ ; } END { printf "%d\n", rows + 0 ; }' )" "1"
rigAssert "a spawn that launched no console holds no place: the one live run still counts one" "$( rigCount )" "1"

echo "-- 4. control: a second live run of another session counts two --"
rigLiveRun run-live-b || rigRefuse "the second live run's record could not be written"
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "two live runs count two, so the count is shown to see every live row" "$( rigCount )" "2"

echo "-- 5. the refusal names the count, the limit and the runs it counted --"
rigLimit=1
rigAssert "the cap is reached, and its answer opens with the two numbers" "$( rigCap | LC_ALL=C cut -d: -f2 | LC_ALL=C cut -d' ' -f1,2 )" "2 1"
rigAssert "its answer names both live runs it counted" "$( rigCap | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e run-live-a -e run-live-b )" "2"
rigAssert "and it names no run that has gone, nor one that never launched" "$( rigCap | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x -e run-gone -e run-never-launched )" "0"
rigLimit=""
rigAssert "under the cap nothing is held, as it was before" "$( rigCap )" "1:"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN LIMIT LIVE RUNS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_LIMIT_LIVE_RUNS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
