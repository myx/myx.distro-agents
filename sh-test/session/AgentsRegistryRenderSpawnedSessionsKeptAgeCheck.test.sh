#!/usr/bin/env bash
## Behavioural check on the age gate of the spawned-sessions kept render
## (AgentsToolsRegistryRenderSpawnedSessionsKept, sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include):
## a kept copy is served only while it is younger than its TTL and its stamp, its registry and its records still match.
## Held here, on a rig store of this check's own, with find a logging stand-in on PATH:
##   1. a young current copy validates, returning its cached rows without a refresh
##   2. a changed registry makes a young copy take the rebuild path
##   3. a record newer than a young copy makes it take the rebuild path
##   4. an expired copy returns its kept rows at once and rebuilds without the stamp's record-count walk
## RED RECIPE: before the age gate, case 4 counts two record-listing finds: the stamp's walk and the rebuild's.
## Offline: the rig's own store, removed at its end; no store of this machine is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" ] || rigRefuse "the render include is not at the origin: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's store owner is missing from the package"
rigTmp="$( rigTempDir AgentsRegistryRenderSpawnedSessionsKeptAgeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/temp" "$rigTmp/bin" "$rigHome" "$rigData" || exit 1
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
rigBoardStates "$rigData" pending || rigRefuse "the board's pending folder could not be made"
rigKeep="$rigWs/.local/agents/spawned-sessions.render.agents.all.all"

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigStamp(){ ## epoch -- a touch -t stamp of it, BSD or GNU date
	date -r "$1" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$1" +%Y%m%d%H%M.%S
}
rigMtime(){ ## the kept copy's epoch
	LC_ALL=C date -r "$rigKeep" +%s 2> /dev/null || :
}

## The find stand-in logs every argument list, then runs the host's own find.
rigRealFind="$( command -v find 2> /dev/null )" || rigRefuse "no find on PATH to hand the other calls to"
cat > "$rigTmp/bin/find" <<RIGFIND
#!/bin/sh
printf '%s\n' "\$*" >> "$rigTmp/find.calls"
exec "$rigRealFind" "\$@"
RIGFIND
chmod +x "$rigTmp/bin/find" || rigRefuse "the rig's find stand-in could not be made executable"
: > "$rigTmp/find.calls"

## One settled run record of the rig's store, written whole by the store's own writer.
rigRecord(){ ## run, status
	printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-spawn-id: none\nhost: %s\nworkspace: rigws\nowner: keeper-rig\nstatus: %s\nstarted-at: 2026-12-01 09:00 +0200\nresolved-at: 2026-12-01 09:30 +0200\n---\n\n# Spawn session: %s\n' \
		"$1" "$1" "$rigHost" "$2" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1"
}
## The kept render, in a shell of its own, as a pass of the tooling makes it.
rigKept(){ ## the kept render's own arguments
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" || exit 3 ; AgentsToolsRegistryRenderSpawnedSessionsKept "$@"' rig-kept "$@" ) 2> /dev/null < /dev/null
}
## The same render, direct: it rebuilds the registry and leaves the kept copy alone.
rigRender(){ ## the render's own arguments
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" || exit 3 ; AgentsToolsRegistryRenderSpawnedSessions "$@"' rig-render "$@" ) 2> /dev/null < /dev/null
}
rigRefreshTemp(){ find "$rigWs/.local/agents" -maxdepth 1 -name 'spawned-sessions.render.??????' 2> /dev/null | sed -n 1p ; }
## Wait for a refresh the kept call started beside its answer: its temp copy appears, then lands.
rigWaitRefresh(){
	local waitTries=0 waitSeen=""
	while [ "$waitTries" -lt 160 ] ; do
		if [ -n "$( rigRefreshTemp )" ] ; then
			waitSeen=1
		elif [ -n "$waitSeen" ] ; then
			return 0
		elif [ "$waitTries" -ge 12 ] ; then
			return 0
		fi
		sleep 0.25
		waitTries=$(( waitTries + 1 ))
	done
	return 1
}
## Leave the rig with a young kept copy that validates from its stamp: a call that replaces it has refreshed nothing else.
rigSettle(){
	local settleTries=0 settleBefore settleAfter
	while [ "$settleTries" -lt 6 ] ; do
		settleBefore="$( rigMtime )"
		rigKept agents 600 > /dev/null
		rigWaitRefresh || return 1
		settleAfter="$( rigMtime )"
		[ "$settleBefore" = "$settleAfter" ] && return 0
		settleTries=$(( settleTries + 1 ))
	done
	return 1
}

rigRecord run-a spawn-succeeded || rigRefuse "the record of run-a could not be written"
rigRecord run-b spawn-succeeded || rigRefuse "the record of run-b could not be written"
sleep 1
rigKept agents 600 > /dev/null || rigRefuse "the kept render of the rig could not be made"
[ -s "$rigKeep" ] || rigRefuse "the kept render wrote no copy at $rigKeep"
rigSeedAt="$( rigMtime )"
rigKept agents 600 > /dev/null
sleep 1
rigAssert "the stamp written with a newly rendered copy validates it" "$( rigMtime )" "$rigSeedAt"
rigSettle || rigRefuse "the rig's kept copy never settled into a current young copy"

echo "-- 1. a young current cache validates and returns its cached rows --"
rigCached="$( cat "$rigKeep" )"
rigYoungAt="$( rigMtime )"
: > "$rigTmp/find.calls"
rigYoung="$( rigKept agents 600 )"
sleep 1
rigAssert "a young current cache returns its cached rows" "$( [ "$rigYoung" = "$rigCached" ] && printf same || printf differs )" same
rigAssert "a young current cache is served without a refresh" "$( rigMtime )" "$rigYoungAt"
rigAssert "a young current cache makes no record-tree find" "$( LC_ALL=C grep -c -F -- "$rigWs/.local/agents/spawned" "$rigTmp/find.calls" 2> /dev/null || : )" 0

echo "-- 2. a changed registry makes a young cache take the rebuild path --"
rigRecord run-c spawn-succeeded || rigRefuse "the record of run-c could not be written"
## An older record leaves the newer-record test out of this case: only the registry's stamp changed.
touch -t "$( rigStamp "$(( $( date +%s ) - 120 ))" )" "$rigWs/.local/agents/spawned/run-c/run-c.spawn.md" || rigRefuse "the record of run-c could not be dated before the kept copy"
rigRender agents > /dev/null 2>&1 || rigRefuse "the direct render could not rebuild the registry"
rigChanged="$( rigKept agents 600 )"
rigAssert "a changed registry does not validate the young kept copy" "$( printf '%s\n' "$rigChanged" | awk '$8 == "run-c" { found = 1 ; } END { print found + 0 ; }' )" 0
rigWaitRefresh || rigRefuse "the changed registry's refresh did not finish"
rigChangedAfter="$( rigKept agents 600 )"
rigAssert "a changed registry's rebuild lists the record the old copy lacked" "$( printf '%s\n' "$rigChangedAfter" | awk '$8 == "run-c" { found = 1 ; } END { print found + 0 ; }' )" 1

echo "-- 3. a record newer than a young cache makes it take the rebuild path --"
sleep 1
rigRecord run-b spawn-failed || rigRefuse "the record of run-b could not be rewritten"
rigNewer="$( rigKept agents 600 )"
rigAssert "a record newer than the young cache does not validate the old rows" "$( printf '%s\n' "$rigNewer" | awk '$8 == "run-b" { print $6 ; }' )" spawn-succeeded
rigWaitRefresh || rigRefuse "the newer record's refresh did not finish"
rigNewerAfter="$( rigKept agents 600 )"
rigAssert "a record newer than the young cache is read by the rebuild" "$( printf '%s\n' "$rigNewerAfter" | awk '$8 == "run-b" { print $6 ; }' )" spawn-failed
rigSettle || rigRefuse "the kept copy never settled after the newer record's rebuild"

echo "-- 4. an expired cache returns its kept rows and rebuilds without the stamp walk --"
rigCachedNow="$( cat "$rigKeep" )"
touch -t "$( rigStamp "$(( $( date +%s ) - 700 ))" )" "$rigKeep" || rigRefuse "the kept copy could not be dated past its TTL"
rigExpiredAt="$( rigMtime )"
: > "$rigTmp/find.calls"
rigExpired="$( rigKept agents 600 )"
rigAssert "an expired cache returns its kept rows" "$( [ "$rigExpired" = "$rigCachedNow" ] && printf same || printf differs )" same
rigWaitRefresh || rigRefuse "the expired cache's refresh did not finish"
rigStampWalks="$( LC_ALL=C grep -c -F -- '-name *.spawn.md -type f' "$rigTmp/find.calls" 2> /dev/null || : )"
printf '  MEASURED  record-listing find calls: %s\n' "$rigStampWalks"
rigAssert "an expired cache rebuilds with one record-listing find, no stamp walk" "$rigStampWalks" 1
rigAssert "the expired copy is replaced by the rebuild" "$( [ "$( rigMtime )" -gt "$rigExpiredAt" ] && printf rebuilt || printf old )" rebuilt
rigExpiredAfter="$( rigKept agents 600 )"
rigAssert "the rebuilt expired copy serves the same rows" "$( [ "$rigExpiredAfter" = "$rigCachedNow" ] && printf same || printf differs )" same

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ REGISTRY RENDER SPAWNED SESSIONS KEPT AGE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'REGISTRY_RENDER_SPAWNED_SESSIONS_KEPT_AGE: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
