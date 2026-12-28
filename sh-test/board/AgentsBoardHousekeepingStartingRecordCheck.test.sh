#!/usr/bin/env bash
## Behavioural check on the board housekeeping's pass over the running dispatch items (AgentsToolsAdvanceSpawnHousekeeping):
## a starting run is an active one, however long its start waits for input: its dispatch is open, and only the record of
## an ended run closes it. A duty with no input waits for hours with its record still the starting one.
## A dispatch closed under a starting run rests in processed, and the session control then ends that live run.
## Held, each case its own run and its own item:
##   1. a running dispatch whose record reads spawn-starting stays in running, unresolved.
##   2. control: a running dispatch whose record reads spawn-failed leaves running, resolved.
##   3. a starting record whose item is older than the stale hours stays in running, unresolved, as the young one does.
## RED RECIPE: while the pass closes every record status but spawn-started, rows 1 and 3 fail: the items are resolved, out of running.
## While it closes a starting record once its item is stale, row 3 fails alone.
## Offline: every tree is the rig's own, and the fake curl opens no socket.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigHouse="$rigPkg/sh-lib/board/AgentsTools.BoardHousekeeping.decl.include"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigHouse" ] || rigRefuse "the housekeeping include is not at the origin: $rigHouse"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBoardHousekeepingStartingRecordCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigTmp/home" || exit 1
rigBoardStates "$rigData" running review processed
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
cat > "$rigTmp/bin/curl" <<'RIGCURL'
#!/bin/sh
cat > /dev/null
printf '{"ok":true,"ts":"1793659000.000001","channel":"CRIG00001"}'
exit 0
RIGCURL
chmod +x "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"

rigPass=0 ; rigFail=0
rigAssert(){ if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 )) ; else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi ; }

## One run with its own dispatch item in running: the record through the session store, the item through the board's writer.
rigRun(){ ## run id, record status
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: keeper-myx\nstatus: %s\nstart-state: starting\nstarted-at: 2026-01-01 00:00 +0000\n---\n\n# Spawn session: %s\n' \
		"$1" "$1" "$1" "$rigHost" "$2" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1" "$1" || rigRefuse "the session store did not write the record of $1"
	rigOwnerBoardWrite running "dispatch-$1.md" -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-started\nsession-id: %s\nspawn-id: %s\n---\n\n# rig dispatch\n' "$1" "$1" \
		|| rigRefuse "the board did not write the dispatch of $1"
}
## Where a dispatch rests and whether it is closed: `<state> open|resolved`.
rigRests(){ ## run id
	local restsFile
	for restsFile in "$rigData"/board/*/"dispatch-$1.md" ; do
		[ -f "$restsFile" ] || continue
		restsFile="${restsFile%/*}"
		if LC_ALL=C grep -q '^resolved-at: ' "$restsFile/dispatch-$1.md" ; then printf '%s resolved\n' "${restsFile##*/}" ; else printf '%s open\n' "${restsFile##*/}" ; fi
		return 0
	done
	printf 'absent\n'
}

rigRun rig-starting spawn-starting
rigRun rig-failed spawn-failed
rigRun rig-stalled spawn-starting
touch -t 202601010000 "$rigData/board/running/dispatch-rig-stalled.md" || rigRefuse "the stalled item could not be dated back"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
	MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT=magic-coordinator \
	bash -c '. "$1" ; AgentsToolsAdvanceSpawnHousekeeping 24 magic-coordinator no-threads' rig "$rigHouse" > "$rigTmp/pass.out" 2>&1 \
	|| rigRefuse "the housekeeping pass itself failed: $( sed -n 1,3p "$rigTmp/pass.out" )"

rigAssert "a dispatch under a starting record stays open in running" "$( rigRests rig-starting )" "running open"
rigFailedRests="$( rigRests rig-failed )"
rigAssert "control: a dispatch under a failed record is resolved" "${rigFailedRests#* }" resolved
rigAssert "control: and it has left running" "$( [ "${rigFailedRests% *}" != running ] && printf left || printf stayed )" left
rigAssert "a dispatch under a starting record stays open in running however old its item is" "$( rigRests rig-stalled )" "running open"

## The pass's refresh of its kept measure runs beside it and holds a temp file of the rig's tree until it ends: it is waited for.
rigTries=0
while [ -n "$( find "$rigWs/.local/agents" -maxdepth 1 -name 'spawned-sessions.render.??????' 2> /dev/null | sed -n 1p )" ] && [ "$rigTries" -lt 60 ] ; do sleep 0.5 ; rigTries=$(( rigTries + 1 )) ; done
if [ "$rigFail" -ne 0 ] ; then
	printf '⛔ BOARD HOUSEKEEPING STARTING RECORD CHECK FAILED: %s of %s assertion(s)\n' "$rigFail" "$(( rigPass + rigFail ))" >&2 ; exit 1
fi
printf 'BOARD_HOUSEKEEPING_STARTING_RECORD: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
