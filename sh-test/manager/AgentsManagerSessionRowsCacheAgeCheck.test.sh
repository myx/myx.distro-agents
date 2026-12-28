#!/usr/bin/env bash
## Behavioural check on the age gate and the store stamps of the manager session rows cache (AgentsToolsManagerSessionRows,
## sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include): a kept copy is served only while younger than its TTL
## and only while both stores' change stamps equal those kept with it; a missing or unusable stamp falls back to the find.
## Held, run rather than read:
##   1. a cache older than rowsTtl is rebuilt into the same rows, replacing stale kept content
##   2. an expired cache runs no freshness find whose argument names the kept copy
##   3. a cache younger than rowsTtl whose store stamps equal the kept ones makes no freshness find and returns the same rows
##   4. a newer spawn record makes a young cache rebuild through the spawn-store stamp
##   5. a new state file and a new pending file each invalidate a young cache through their stores' change stamps
##   6. a missing store stamp falls back to the existing freshness find
##   7. a young cache with no kept stamps file serves a caller that refuses unset names
## RED RECIPE: before the store stamps, row 3 fails with two freshness finds and the fixture's stamps are missing.
## Row 7 fails on an unbound rowsStampsSaved while that name is declared and never set, under a bash newer than 3.2 only:
## bash 3.2 reads a declared local as empty. The row itself is not yet watched red, since no such bash ran this rig.
## Offline: the package's own reader over a rig workspace of spawn records; find is a logging stand-in on PATH.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the manager session include is not at $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerSessionRowsCacheAgeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigSpawned="$rigWs/.local/agents/spawned"
rigStores="$rigWs/.local/agents/sessions"
rigCache="$rigWs/.local/agents/manager-sessions.ready.manager-session-list"
rigStateStamp="$rigWs/.local/agents/sessions-state.stamp"
rigPendingStamp="$rigWs/.local/agents/pending-store.stamp"
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigWs/.local/.agents" "$rigSpawned" "$rigStores" \
	"$rigWs/.local/agents/pending" "$rigWs/.local/temp" || exit 1
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"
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
rigSame(){ ## one text, another text -- same or differs
	if [ "$1" = "$2" ] ; then printf same ; else printf differs ; fi
}
rigStamp(){ ## epoch -- a touch -t stamp of it, BSD or GNU date
	date -r "$1" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$1" +%Y%m%d%H%M.%S
}
case "$rigPackage" in
	*/myx/myx.distro-agents) rigOrigin="${rigPackage%/myx/myx.distro-agents}" ;;
	*) rigRefuse "the package under test is not at <origin>/myx/myx.distro-agents: $rigPackage" ;;
esac
rigClock="$( date -u -j -f '%Y-%m-%d %H:%M' '2026-11-06 11:00' '+%s' 2> /dev/null || date -u -d '2026-11-06 11:00' '+%s' )" || :
[ -n "$rigClock" ] || rigRefuse "this host's date cannot give the epoch of the rig's hour"
rigBaseMinutes="$(( rigClock / 60 ))"

## The find stand-in logs every argument list, then runs the host's own find.
rigRealFind="$( command -v find 2> /dev/null )" || rigRefuse "no find on PATH to hand the other calls to"
cat > "$rigTmp/bin/find" <<RIGFIND
#!/bin/sh
printf '%s\n' "\$*" >> "$rigTmp/find.calls"
exec "$rigRealFind" "\$@"
RIGFIND
chmod +x "$rigTmp/bin/find" || rigRefuse "the rig's find stand-in could not be made executable"
## A fixed load average, so the counters row reads the same on every call.
printf '11:00  up 1 day,  0:00, 1 user, load averages: 0.10 0.20 0.30\n' > "$rigTmp/uptime.line"
printf '#!/bin/sh\ncat "${0%%/*}/../uptime.line" 2> /dev/null\n' > "$rigTmp/bin/uptime"
chmod +x "$rigTmp/bin/uptime" || rigRefuse "the rig's uptime stand-in could not be made executable"

rigSession(){ ## session id
	local recId="$1"
	mkdir -p "$rigSpawned/$recId" "$rigStores/$recId" || exit 1
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: keeper-myx\nstatus: spawn-succeeded\nstarted-at: 2026-11-06 10:00 +0000\nresolved-at: 2026-11-06 10:05 +0000\n---\n' \
		"$recId" "$recId" "$recId" "$rigHost" > "$rigSpawned/$recId/$recId.spawn.md"
}
rigRows(){ ## [rebuild] [operation] -- the list rows in a clean environment of the rig's own, the clock pinned
	local rowsEnv=( "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
		"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" "MDAT_MANAGER_NOW_MINUTES=$rigBaseMinutes" )
	[ "${1:-}" != rebuild ] || rowsEnv+=( "MDAT_ROWS_REBUILD=1" )
	env -i "${rowsEnv[@]}" bash -c '. "$1" ; AgentsToolsManagerSessionRows "$2"' rig "$rigInclude" "${2:---manager-session-list}" 2>&1
}
rigFinds(){ ## -- how many find calls name the kept copy
	LC_ALL=C grep -c -F -- "$rigCache" "$rigTmp/find.calls" 2> /dev/null || :
}
rigStateWrite(){ ## session id, state word -- the session control's own state writer
	mkdir -p "$rigStores/$1/control" || exit 1
	( cd "$rigWs" && env -i "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
		"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" \
		bash -c '. "$1" ; controlDir="$2" ; controlPid="$$" ; controlSession="" ; AgentsToolsInternSessionControlStateWrite "$3" "rig"' \
		rig "$rigPackage/sh-lib/session/AgentsTools.InternSessionControl.decl.include" "$rigStores/$1/control" "$2" ) 2>&1
}
rigPendingAsk(){ ## session id -- a new pending record through the pending-reply writer
	( cd "$rigWs" && printf 'Rig question?\n' | env -i "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
		"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" \
		bash -c 'rigOpen(){ . "$1" --intern-op-pending-reply-open magic-tester --to human-owner --session-id "$2" ; } ; rigOpen "$1" "$2"' \
		rig "$rigPackage/sh-lib/questions/AgentsTools.InternOpPendingReply.exec.include" "$1" ) 2>&1
}

rigSession rig-a
rigSession rig-b
rigStateWrite rig-a running > /dev/null
rigPendingAsk rig-a > /dev/null
rigAssert "the state and pending store writers leave their change stamps" \
	"$( [ -e "$rigStateStamp" ] && [ -e "$rigPendingStamp" ] && echo both || echo missing )" both
: > "$rigTmp/find.calls"
sleep 1
rigBase="$( rigRows rebuild )"
rigBaseCount="$( printf '%s\n' "$rigBase" | awk -F'\t' '$1 == "session" { sessionCount++ ; } END { print sessionCount + 0 ; }' )"
rigAssert "the fixture's forced rebuild lists its two sessions" "$rigBaseCount" 2
[ -s "$rigCache" ] || rigRefuse "the forced rebuild left no kept copy at $rigCache"

echo "-- 1. a cache older than rowsTtl is rebuilt, with no freshness find --"
printf 'session\tstale-kept-row\t-\tfinished\trig\n' > "$rigCache"
touch -t "$( rigStamp "$(( $( date +%s ) - 300 ))" )" "$rigCache" || rigRefuse "the kept copy could not be dated back"
: > "$rigTmp/find.calls"
rigOld="$( rigRows )"
rigOldFinds="$( rigFinds )"
rigOldStale="$( LC_ALL=C grep -c -F -- 'stale-kept-row' "$rigCache" 2> /dev/null || : )"
rigAssert "a cache older than rowsTtl is rebuilt into the same rows" "$( rigSame "$rigOld" "$rigBase" )" same
rigAssert "the rebuild replaced the stale kept content" "$rigOldStale" 0
rigAssert "no freshness find runs for an expired cache" "$rigOldFinds" 0

echo "-- 2. a cache younger than rowsTtl is checked and served with the same rows --"
touch -t "$( rigStamp "$(( $( date +%s ) - 5 ))" )" "$rigCache" || rigRefuse "the kept copy could not be dated young"
: > "$rigTmp/find.calls"
rigYoung="$( rigRows )"
rigYoungFinds="$( rigFinds )"
rigAssert "a cache younger than rowsTtl returns the same rows" "$( rigSame "$rigYoung" "$rigBase" )" same
rigAssert "a stamp-valid cache younger than rowsTtl makes no freshness find" "$rigYoungFinds" 0
rigAssert "a cache younger than rowsTtl does not find over the spawned record tree" "$( LC_ALL=C grep -c -F -- '/.local/agents/spawned' "$rigTmp/find.calls" 2> /dev/null || : )" 0

echo "-- 3. a younger cache still rebuilds when a spawn record is newer --"
touch -t "$( rigStamp "$(( $( date +%s ) - 5 ))" )" "$rigCache" || rigRefuse "the kept copy could not be dated young"
rigSession rig-c
rigNew="$( rigRows )"
rigNewListed="$( printf '%s\n' "$rigNew" | awk -F'\t' '$1 == "session" && $2 == "rig-c" { print "listed" ; exit ; }' )"
rigAssert "a session record newer than a young cache is listed by its rebuild" "$rigNewListed" listed

## The spawn record above is in the current second, so let its stamp age and reseed the kept stamps.
sleep 1
rigBase="$( rigRows rebuild )"

echo "-- 4. a new state file invalidates the young cache --"
rigStateWrite rig-b running > /dev/null
sleep 1
touch -t "$( rigStamp "$(( $( date +%s ) - 5 ))" )" "$rigCache" || rigRefuse "the kept copy could not be dated young"
rigStateBefore="$( date -r "$rigCache" +%s )"
: > "$rigTmp/find.calls"
rigStateNew="$( rigRows )"
rigStateAfter="$( date -r "$rigCache" +%s )"
rigAssert "a new state file invalidates the young cache and rewrites its kept copy" "$( [ "$rigStateAfter" -gt "$rigStateBefore" ] && echo rewritten || echo kept )" rewritten
rigAssert "the state invalidation makes no freshness find" "$( rigFinds )" 0
rigAssert "the state invalidation returns the same rows as a forced rebuild" "$( rigSame "$rigStateNew" "$( rigRows rebuild )" )" same

echo "-- 5. a new pending file invalidates the young cache --"
rigPendingAsk rig-b > /dev/null
sleep 1
: > "$rigTmp/find.calls"
rigPendingNew="$( rigRows )"
rigPendingCount="$( printf '%s\n' "$rigPendingNew" | awk -F'\t' '$1 == "counters" { print $6 ; }' )"
rigAssert "a new pending file is listed by the young cache's rebuild" "$rigPendingCount" 2
rigAssert "the pending invalidation makes no freshness find" "$( rigFinds )" 0

echo "-- 6. a stamp-valid waiting cache makes no pending freshness find --"
rigWaitBase="$( rigRows no --waiting-sessions )"
rigWaitCache="$rigWs/.local/agents/manager-sessions.ready.waiting-sessions"
rigWaitFinds(){ ## -- how many find calls name the waiting cache's kept copy
	LC_ALL=C grep -c -F -- "$rigWaitCache" "$rigTmp/find.calls" 2> /dev/null || :
}
touch -t "$( rigStamp "$(( $( date +%s ) - 5 ))" )" "$rigWaitCache" || rigRefuse "the waiting kept copy could not be dated young"
: > "$rigTmp/find.calls"
rigWaitYoung="$( rigRows no --waiting-sessions )"
rigAssert "a stamp-valid waiting cache younger than rowsTtl returns the same rows" "$( rigSame "$rigWaitYoung" "$rigWaitBase" )" same
rigAssert "a stamp-valid waiting cache younger than rowsTtl makes no pending freshness find" "$( rigWaitFinds )" 0

echo "-- 7. a missing store stamp falls back to the existing freshness find --"
touch -t "$( rigStamp "$(( $( date +%s ) - 5 ))" )" "$rigCache" || rigRefuse "the kept copy could not be dated young"
rm -f "$rigStateStamp"
: > "$rigTmp/find.calls"
rigFallback="$( rigRows )"
rigAssert "a missing state stamp falls back to the session-state and pending finds" "$( rigFinds )" 2
rigAssert "the fallback returns the same rows" "$( rigSame "$rigFallback" "$rigPendingNew" )" same
rigStateWrite rig-b running > /dev/null
sleep 1
rigBeforePendingMiss="$( rigRows )"
rm -f "$rigPendingStamp"
: > "$rigTmp/find.calls"
rigPendingMiss="$( rigRows )"
rigAssert "a missing pending stamp falls back to the session-state and pending finds" "$( rigFinds )" 2
rigAssert "the fallback after a missing pending stamp returns the same rows" "$( rigSame "$rigPendingMiss" "$rigBeforePendingMiss" )" same

echo "-- 8. a young cache with no kept stamps file serves a caller that refuses unset names --"
rigUnsetBase="$( rigRows rebuild )"
touch -t "$( rigStamp "$(( $( date +%s ) - 5 ))" )" "$rigCache" || rigRefuse "the kept copy could not be dated young"
rm -f "$rigCache.stamp"
rigUnsetRc=0
rigUnsetRows="$( env -i "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
	"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
	"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" "MDAT_MANAGER_NOW_MINUTES=$rigBaseMinutes" \
	bash -c 'set -u ; . "$1" ; AgentsToolsManagerSessionRows --manager-session-list' rig "$rigInclude" 2>&1 )" || rigUnsetRc=$?
rigAssert "a caller that refuses unset names gets status 0 with no kept stamps file" "$rigUnsetRc" 0
rigAssert "it gets the same rows as a forced rebuild" "$( rigSame "$rigUnsetRows" "$rigUnsetBase" )" same

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SESSION ROWS CACHE AGE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'MANAGER_SESSION_ROWS_CACHE_AGE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
