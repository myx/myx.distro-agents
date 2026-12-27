#!/usr/bin/env bash
## Behavioural check on the age gate of the manager session rows cache (AgentsToolsManagerSessionRows,
## sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include): a kept copy is served only while younger than its TTL.
## Held, run rather than read:
##   1. a cache older than rowsTtl is rebuilt into the same rows, replacing stale kept content
##   2. an expired cache runs no freshness find whose argument names the kept copy
##   3. a cache younger than rowsTtl checks the session/pending finds but not the spawned-record tree and returns the same rows
##   4. a newer spawn record makes a young cache rebuild through that freshness test
## RED RECIPE: before the age gate, row 2 fails with three freshness finds; rows 1, 3 and 4 pass.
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
rigRows(){ ## [rebuild] -- the list rows in a clean environment of the rig's own, the clock pinned
	local rowsEnv=( "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
		"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" "MDAT_MANAGER_NOW_MINUTES=$rigBaseMinutes" )
	[ "${1:-}" != rebuild ] || rowsEnv+=( "MDAT_ROWS_REBUILD=1" )
	env -i "${rowsEnv[@]}" bash -c '. "$1" ; AgentsToolsManagerSessionRows --manager-session-list' rig "$rigInclude" 2>&1
}
rigFinds(){ ## -- how many find calls name the kept copy
	LC_ALL=C grep -c -F -- "$rigCache" "$rigTmp/find.calls" 2> /dev/null || :
}

rigSession rig-a
rigSession rig-b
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
rigAssert "a cache younger than rowsTtl still runs the two non-spawn freshness finds" "$rigYoungFinds" 2
rigAssert "a cache younger than rowsTtl does not find over the spawned record tree" "$( LC_ALL=C grep -c -F -- '/.local/agents/spawned' "$rigTmp/find.calls" 2> /dev/null || : )" 0

echo "-- 3. a younger cache still rebuilds when a spawn record is newer --"
touch -t "$( rigStamp "$(( $( date +%s ) - 5 ))" )" "$rigCache" || rigRefuse "the kept copy could not be dated young"
rigSession rig-c
rigNew="$( rigRows )"
rigNewListed="$( printf '%s\n' "$rigNew" | awk -F'\t' '$1 == "session" && $2 == "rig-c" { print "listed" ; exit ; }' )"
rigAssert "a session record newer than a young cache is listed by its rebuild" "$rigNewListed" listed

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SESSION ROWS CACHE AGE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'MANAGER_SESSION_ROWS_CACHE_AGE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
