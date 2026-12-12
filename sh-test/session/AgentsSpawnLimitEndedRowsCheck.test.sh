#!/usr/bin/env bash
## Behavioural check on the population the spawn cap counts (S23.1): only a run that is live takes a place, and one run
## takes one place however many rows the registry lists for it. A start is held against this count, so a row whose record
## names its end while the session's state still reads running takes a place no live run can use. Held, each arm its own
## count through the store's own reader (AgentsToolsRegistryRunningRows), over a registry its owner rebuilds:
##   1. CONTROL: one live run counts one, so the count is shown to see a live row at all. It reads one before the change
##      and after it, which is what makes the arms below measurements rather than a count of nothing.
##   2. AN ENDED ROW whose state column still reads running takes no place, whatever its state column reads.
##   3. CONTROL: a second live run counts two, so the count is shown to see every live row and not only the first.
##   4. ONE RUN'S RECORD STANDING IN TWO SANDBOXES holds one place, so no run is counted twice.
##   5. TWO ENDED ROWS OF ONE SESSION, both reading running, hold no place: the pair of the live store's own case.
## Red before the change: the reader counted the state column alone, so 2 read two, 3 read three, 4 read four, 5 six.
## Offline: every tree is this rig's own, the registry is the owner's own rebuild, and nothing is requested.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" ] || rigRefuse "the reader this check holds is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's store owner is missing from the package"
. "$rigPackage/sh-test/check-fixtures/spawn-limit.rig.include.sh" || rigRefuse "the rig's spawn-limit fixture is missing from the package"
rigTmp="$( rigTempDir AgentsSpawnLimitEndedRowsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
## The data root is read by the control thread's call that writes each session's state word, so it is made here.
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigTmp/bin" "$rigHome" "$rigData" || exit 1
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
rigBoardStates "$rigData" pending || rigRefuse "the board's pending folder could not be made"

## The rig's own process list, as the sibling spawn-limit check builds it: a session this check marks running carries a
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
## which is the number. The runs it names after that are held by AgentsSpawnLimitLiveRunsCheck.
rigCount(){
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '
			case "$MMDAPP" in "$0"/*) ;; *) exit 99 ;; esac
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" > /dev/null 2>&1 || exit 1
			AgentsToolsRegistryRunningRows
		' "$rigTmp" 2> /dev/null | awk 'NF { print $1 ; exit ; }'
}
rigRegistry="$rigWs/.local/agents/spawned-sessions.registry"
## The rows of the registry its owner rebuilt, under a condition of the arm's own, so an arm whose seeding wrote nothing
## is caught at its own seeding line rather than passing on a count of nothing.
rigRowCount(){ ## awk condition
	printf '%s\n' "$( LC_ALL=C awk "$1" "$rigRegistry" 2> /dev/null )"
}
## One run's record, its end already written and its session's state left reading running: the live fault's own shape. The
## state comes first from the control thread's own call, then the record from the store's.
rigEndedRun(){ ## run, status
	rigSpawnLimitRecord "$1" "$rigHost" spawn-started running
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nowner: keeper-rig\nstatus: %s\nexit-code: 143\nstarted-at: 2026-12-07 20:06 +0200\nresolved-at: 2026-12-07 20:44 +0200\n---\n\n# Spawn session: %s\n' \
		"$1" "$1" "$rigHost" "$2" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1"
}

echo "-- 1. control: one live run of this host counts one --"
rigSpawnLimitRecord run-live-a "$rigHost" spawn-started running
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "the rig's registry holds the live row, its state column reading running" \
	"$( rigRowCount 'NF == 17 && $6 == "spawn-started" && $15 == "running" { rows++ ; } END { printf "%d\n", rows + 0 ; }' )" "1"
rigAssert "one live run counts one, so the count is shown to see a live row" "$( rigCount )" "1"

echo "-- 2. an ended row whose state still reads running takes no place --"
rigEndedRun run-ended spawn-failed || rigRefuse "the ended run's record could not be written"
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "the ended row reads running in its state column, as the live fault does" \
	"$( rigRowCount 'NF == 17 && $8 == "run-ended" && $15 == "running" { rows++ ; } END { printf "%d\n", rows + 0 ; }' )" "1"
rigAssert "an ended run holds no place: the one live run still counts one" "$( rigCount )" "1"

echo "-- 3. control: a second live run of another session counts two --"
rigSpawnLimitRecord run-live-b "$rigHost" spawn-started running
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "two live runs count two, so the count is shown to see every live row" "$( rigCount )" "2"

echo "-- 4. one run's record standing in two sandboxes holds one place --"
## A registry that lists one run twice is one run: both rows name one spawn-id, so they take one place between them.
printf -- '---\nsession-id: run-live-a\nspawn-id: run-live-a\ntracking-name: run-pair\nhost: %s\nowner: keeper-rig\nstatus: spawn-started\nstarted-at: 2026-12-07 21:10 +0200\n---\n\n# Spawn session: run-live-a\n' "$rigHost" \
	| rigOwnerStore AgentsSpawnRecordWrite run-live-a run-pair || rigRefuse "the run's second record could not be written"
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "the run's record stands in two sandboxes, both rows reading running" \
	"$( rigRowCount 'NF == 17 && $8 == "run-live-a" && $15 == "running" { rows++ ; } END { printf "%d\n", rows + 0 ; }' )" "2"
rigAssert "one run's two rows hold one place between them" "$( rigCount )" "2"

echo "-- 5. two ended rows of one session, both reading running, hold no place --"
## The live store's own case: one session's sandbox holds two records, each a run of its own, both long ended, and the
## state of their session still reads running.
rigEndedRun run-pair-a spawn-succeeded || rigRefuse "the first ended run's record could not be written"
rigEndedRun run-pair-b spawn-succeeded || rigRefuse "the second ended run's record could not be written"
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "the session's two ended rows both read running, so the arm is not passing on absent rows" \
	"$( rigRowCount 'NF == 17 && ( $8 == "run-pair-a" || $8 == "run-pair-b" ) && $15 == "running" { rows++ ; } END { printf "%d\n", rows + 0 ; }' )" "2"
rigAssert "two ended runs of one session hold no place: the two live runs still count two" "$( rigCount )" "2"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN LIMIT ENDED ROWS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_LIMIT_ENDED_ROWS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
