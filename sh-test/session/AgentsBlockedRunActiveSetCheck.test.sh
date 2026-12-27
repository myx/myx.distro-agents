#!/usr/bin/env bash
## Behavioural check on the run state a blocked item's blocked-on names (AgentsTools.InternOpSessionContextScan.exec.include):
## the lookup reads the active set's own live blocks and never the historical spawned-sessions registry.
## Held, run rather than read:
##   1. A blocked item naming a run of the active set gets the state the active set holds for it.
##   2. A UUID-shaped run id the active set does not hold is reported as outside the active set.
##   3. Free-text blocked-on words are not run ids and get no run-state line.
##   4. The 23524-row historical registry fixture is neither read nor rebuilt: its row is not the answer and no render cache is made.
##   5. The active run's state line comes from the measured thirteen-column rows the unchanged AgentsContextScanBlockedRuns.awk consumes.
## Red before the fix: the full renderer read the registry fixture (its conflicting row, and a cache of it was written), and a missing id got no line.
## Offline: a board, a record and a live block of this check's own rig tree; no real store or registry is read.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/session/AgentsTools.InternOpSessionContextScan.exec.include"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the session-context scan is not at $rigInclude"
[ -f "$rigTool" ] || rigRefuse "the tool is not at $rigTool"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig store writer is missing from the package"
rigTmp="$( rigTempDir AgentsBlockedRunActiveSetCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" \
	"$rigWs/.local/agents/live" "$rigWs/.local/temp" "$rigHome" || exit 1
rigInboxReady "$rigData" rig-keeper || exit 1
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nMDAT_WORKSPACE_MODE=team-rig\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome"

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

## Two UUID-shaped run ids: the active set holds the first, and the historical registry fixture names the first in a row of its own too.
rigActiveRun="aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
rigMissingRun="bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"
rigItemActive="task-20261227T1000Z-rig-blocked-active"
rigItemMissing="task-20261227T1001Z-rig-blocked-missing"
rigItemProse="task-20261227T1002Z-rig-blocked-prose"

## The board's blocked items: one naming the active run, one naming an id outside the active set, one whose blocked-on is prose.
rigBlockedItem(){ ## item name, blocked-on text
	rigBoardStates "$rigData" blocked || exit 1
	printf -- '---\ntype: task\nfrom: magic-coordinator\nowner: rig-keeper\ndate: 2026-12-27 10:00 +0200\nblocked-on: %s\nrecheck-date: 2099-01-01 00:00 +0000\n---\n\n# %s\n\nRig blocked item.\n' "$2" "$1" \
		| rigStoreItem "$rigData" board blocked "$1.md"
}
rigBlockedItem "$rigItemActive" "$rigActiveRun"
rigBlockedItem "$rigItemMissing" "$rigMissingRun"
rigBlockedItem "$rigItemProse" "the vendor contract"

## The active run: its record, written by the store's own writer, and its live block, written by the session store's own writer.
printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: rig-keeper\nstatus: spawn-succeeded\nexit-code: 0\nstarted-at: 2026-12-01 09:00 +0200\nresolved-at: 2026-12-01 09:30 +0200\n---\n\n# Spawn session: %s\n' \
	"$rigActiveRun" "$rigActiveRun" "$rigActiveRun" "$rigHost" "$rigActiveRun" | rigOwnerSpawnPut "$rigActiveRun" \
	|| rigRefuse "the record of the active run could not be written"
type AgentsToolsSessionStores > /dev/null 2>&1 || . "$rigPackage/sh-lib/session/AgentsTools.SessionStores.decl.include" || exit 1
rigOwnerStore AgentsToolsSessionLiveBlockStartWrite "$rigActiveRun" "$rigActiveRun" "$rigActiveRun" > /dev/null \
	|| rigRefuse "the live block of the active run could not be written"
[ -s "$rigWs/.local/agents/live/$rigActiveRun.rows" ] || rigRefuse "the live block of the active run is missing"

## The 23524-row historical registry fixture: 23523 settled old rows, and a row for the active run whose state contradicts the active set.
## The registry is stamped current for the store, so the old full renderer reads it instead of rebuilding it.
rigRegistry="$rigWs/.local/agents/spawned-sessions.registry"
LC_ALL=C awk -v activeRun="$rigActiveRun" -v hostName="$rigHost" -v historyRows=23524 '
BEGIN {
	printf "%s %s - %s plain-agent spawn-failed 1 %s - - ws-rig 2026-12-01_09:00_+0200 2026-12-01_09:30_+0200 - - - - -\n", activeRun, activeRun, hostName, activeRun
	for ( oldAt = 2 ; oldAt <= historyRows ; oldAt++ ) {
		printf "oldrun%05d oldrun%05d - %s plain-agent spawn-succeeded 0 oldrun%05d - - ws-rig 2026-01-01_00:00_+0000 2026-01-01_00:01_+0000 - - - - -\n", oldAt, oldAt, hostName, oldAt
	}
}' > "$rigRegistry" || rigRefuse "the historical registry fixture could not be written"
[ "$( LC_ALL=C awk 'END { print NR ; }' "$rigRegistry" )" = 23524 ] || rigRefuse "the historical registry fixture is not 23524 rows"
printf '%s\n' "$( find "$rigWs/.local/agents/spawned" -mindepth 2 -maxdepth 2 -name '*.spawn.md' -type f | awk 'END { print NR ; }' )" > "$rigWs/.local/agents/spawned-sessions.records.stamp"
touch -r "$rigWs/.local/agents/spawned" "$rigRegistry"
rigRegistrySum="$( cksum "$rigRegistry" )"

## One scan of the rig's blocked items, in the environment the tooling's scan has.
rigScan(){ ## the scan's own flags...
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDSC_CMD=DistroAgentsTools \
		bash "$rigTool" --intern-op-session-context-scan rig-keeper --state blocked --all-types \
		--no-inbox-inquiry --no-inbox-reflections --no-inbox-notes --no-inbox-other --no-slack --no-email --no-trello \
		--board-no-held-tokens --board-no-handler-line "$@" 2>&1
}
rigOut="$( rigScan )"
rigRc=$?
rigAssert "the scan ran and exited zero" "$rigRc" 0
printf '%s\n' "$rigOut" > "$rigTmp/scan.out"

echo "-- 1. a blocked item naming a run of the active set --"
rigAssert "gets the state the active set holds for it" \
	"$( printf '%s\n' "$rigOut" | grep -c -x -F "blocked-on run state: $rigActiveRun ended (finished: spawn-succeeded, exit 0), review none (no dispatch item)" )" 1
rigAssert "not the contradicting state of the historical registry fixture" \
	"$( printf '%s\n' "$rigOut" | grep -c -F "blocked-on run state: $rigActiveRun ended (failed: spawn-failed, exit 1)" )" 0

echo "-- 2. a run id absent from the active set --"
rigAssert "is reported as outside the active set" \
	"$( printf '%s\n' "$rigOut" | grep -c -x -F "blocked-on run state: $rigMissingRun outside the active set" )" 1

echo "-- 3. free-text blocked-on words are no run ids --"
rigAssert "the prose item has its section" "$( printf '%s\n' "$rigOut" | grep -c -x -F "## blocked/$rigItemProse.md" )" 1
rigAssert "and no run-state line is made from its words" "$( printf '%s\n' "$rigOut" | grep -c '^blocked-on run state: ' )" 2

echo "-- 4. the historical registry fixture was neither read nor rebuilt --"
rigAssert "its 23524 rows and bytes are unchanged" "$( cksum "$rigRegistry" )" "$rigRegistrySum"
rigAssert "no render cache of the registry was written" "$( find "$rigWs/.local/agents" -maxdepth 1 -name 'spawned-sessions.render.*' | awk 'END { print NR + 0 ; }' )" 0

echo "-- 5. the active state line is the measured thirteen-column row the blocked-runs awk consumes --"
rigAssert "the active run's ended line carries its measured state, status and exit" \
	"$( printf '%s\n' "$rigOut" | grep -c -x -F "blocked-on run state: $rigActiveRun ended (finished: spawn-succeeded, exit 0), review none (no dispatch item)" )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BLOCKED RUN ACTIVE SET CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'BLOCKED_RUN_ACTIVE_SET: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
