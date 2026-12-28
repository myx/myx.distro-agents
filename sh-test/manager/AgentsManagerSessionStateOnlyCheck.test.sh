#!/usr/bin/env bash
## Behavioural check that a state-only write reaches the manager session list:
## AgentsToolsInternSessionControlStateWrite moves sessions-state.stamp and the list row shows the new
## session-state and session-state-at. The spawned-sessions registry and its record tree are left alone.
## Held, run rather than read:
##   1. the list row before the write carries the state the state writer stored
##   2. a state-only write makes the next young-cache list row carry the new state and its date
##   3. the state-only read runs no find over the spawned record tree and changes no registry byte
##   4. without another state write the next list read leaves the row as it is
##   5. the state writer keeps the state index, and a full-list render reads no rendered control/state
##   6. a missing state index falls back to reading the rendered control/state files
##   7. a one-time backfill creates a missing index, and its marker prevents another build
##   8. a state write updates its index entry without opening another session's state file
##   9. a state write leaves a missing index absent, and the manager keeps its per-file fallback
##  10. the registry rebuild reads states from the index instead of opening control/state files
##  11. a failed index update clears the index and its backfill marker so housekeeping can rebuild
##  12. session retention removes the pruned session's state-index entry
## RED RECIPE: before the rendered rows read the session's control/state, rows 2 fail: the stored
## state and its date stay those of the registry's last rebuild.
## The read census checks its own sensor: a read of one state file moves its access time.
## Offline: a rig workspace of spawn records; find is a logging stand-in on PATH.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the manager session include is not at $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerSessionStateOnlyCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigSpawned="$rigWs/.local/agents/spawned"
rigStores="$rigWs/.local/agents/sessions"
rigCache="$rigWs/.local/agents/manager-sessions.ready.manager-session-list"
rigRegistry="$rigWs/.local/agents/spawned-sessions.registry"
rigStateIndex="$rigWs/.local/agents/sessions-state.index"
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
rigAtime(){ ## file -- its access time in epoch seconds, BSD or GNU stat
	stat -f '%a' "$1" 2> /dev/null || stat -c '%X' "$1"
}
## The read census: a reader moves an access time off the mark; both rendered state files are set to it again.
rigStateMark(){ touch -a -t "200001010000" "$rigStores/rig-a/control/state" "$rigStores/rig-b/control/state" || rigRefuse "the rendered control/state files could not be marked" ; }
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
## The date stand-in decides only the state writer's state-at: its format, and its own rig file.
rigRealDate="$( command -v date 2> /dev/null )" || rigRefuse "no date on PATH to hand the other calls to"
cat > "$rigTmp/bin/date" <<RIGDATE
#!/bin/sh
if [ "\$1" = '+%Y-%m-%d %H:%M %z' ] && [ -f "$rigTmp/state-date" ] ; then
	cat "$rigTmp/state-date"
	exit 0
fi
exec "$rigRealDate" "\$@"
RIGDATE
chmod +x "$rigTmp/bin/date" || rigRefuse "the rig's date stand-in could not be made executable"
rigDateSet(){ printf '%s\n' "$1" > "$rigTmp/state-date" || exit 1 ; }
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
rigStateIndexBuild(){ ## build the kept index through the state-index owner
	( cd "$rigWs" && env -i "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
		"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" \
		bash -c '. "$1" ; AgentsToolsSessionStateIndex' rig \
			"$rigPackage/sh-lib/session/AgentsTools.SessionStateIndex.decl.include" ) 2>&1
}
rigStatePrune(){ ## prune old session folders through their owner
	( cd "$rigWs" && env -i "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
		"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" \
		bash -c '. "$1" ; AgentsToolsSessionStorePrune 1 20' rig \
			"$rigPackage/sh-lib/session/AgentsTools.SpawnedRetentionRun.decl.include" ) 2>&1
}
rigPendingAsk(){ ## session id -- a new pending record through the pending-reply writer
	( cd "$rigWs" && printf 'Rig question?\n' | env -i "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
		"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" \
		bash -c 'rigOpen(){ . "$1" --intern-op-pending-reply-open magic-tester --to human-owner --session-id "$2" ; } ; rigOpen "$1" "$2"' \
		rig "$rigPackage/sh-lib/questions/AgentsTools.InternOpPendingReply.exec.include" "$1" ) 2>&1
}
rigRow(){ ## rows text, session id -- that session's row
	printf '%s\n' "$1" | LC_ALL=C awk -F'\t' -v rowId="$2" '$1 == "session" && $2 == rowId { print ; exit ; }'
}
rigRowField(){ ## rows text, session id, field number -- that field of its session row
	printf '%s\n' "$1" | LC_ALL=C awk -F'\t' -v rowId="$2" -v wantField="$3" '$1 == "session" && $2 == rowId { print $wantField ; exit ; }'
}
rigSession rig-a
rigSession rig-b
rigDateSet '2026-11-06 10:00 +0000'
rigStateWrite rig-a running > /dev/null
rigStateWrite rig-b running > /dev/null
rigStateIndexBuild > /dev/null || rigRefuse "the state index could not be built for the fixture"
rigStateMark
rigIndexRebuildMark="$( rigAtime "$rigStores/rig-a/control/state" )"
rigPendingAsk rig-a > /dev/null
sleep 1
rigBase="$( rigRows rebuild )"
rigAssert "the registry rebuild reads the kept state index and opens no control/state" \
	"$( rigAtime "$rigStores/rig-a/control/state" ) $( rigAtime "$rigStores/rig-b/control/state" )" \
	"$rigIndexRebuildMark $rigIndexRebuildMark"
rigBaseB="$( rigRow "$rigBase" rig-b )"
rigBaseRegistry="$( LC_ALL=C cksum < "$rigRegistry" )"
rigAssert "the fixture's forced rebuild lists its two sessions" \
	"$( printf '%s\n' "$rigBase" | awk -F'\t' '$1 == "session" { sessionCount++ ; } END { print sessionCount + 0 ; }' )" 2
rigAssert "the row before the write carries the state and state-at the state writer stored" \
	"$( rigRowField "$rigBase" rig-a 9 ) $( rigRowField "$rigBase" rig-a 10 )" \
	"running $( LC_ALL=C awk '/^state-at: / { sub( /^state-at: /, "" ) ; gsub( /[ \t]+$/, "" ) ; gsub( /[ \t]+/, "_" ) ; print ; exit ; }' "$rigStores/rig-a/control/state" )"
[ "$( rigRowField "$rigBase" rig-a 9 )" = "running" ] || rigRefuse "the fixture's first state row is not the writer's running state"
[ -s "$rigCache" ] || rigRefuse "the forced rebuild left no kept copy at $rigCache"

echo "-- 1. a state-only write reaches the rendered session-state and its date --"
rigDateSet '2026-11-06 11:30 +0000'
rigStateMark
rigOtherStateMark="$( rigAtime "$rigStores/rig-b/control/state" )"
rigStateWrite rig-a waiting > /dev/null
rigAssert "the state write opens no other session's control/state" \
	"$( rigAtime "$rigStores/rig-b/control/state" )" "$rigOtherStateMark"
rigAssert "the state writer keeps the state index entry for the session" \
	"$( LC_ALL=C awk -F'\t' -v wantId='rig-a' '$1 == wantId { print $2 " " $3 ; exit ; }' "$rigStateIndex" 2> /dev/null )" \
	"waiting 2026-11-06_11:30_+0000"
sleep 1
touch -t "$( rigStamp "$(( $( date +%s ) - 5 ))" )" "$rigCache" || rigRefuse "the kept copy could not be dated young"
: > "$rigTmp/find.calls"
rigStateMark
rigStateMarkAt="$( rigAtime "$rigStores/rig-a/control/state" )"
rigAssert "the read census sees an opened state file: its access time moves after a read" \
	"$( cat "$rigStores/rig-a/control/state" > /dev/null ; rigSame "$( rigAtime "$rigStores/rig-a/control/state" )" "$rigStateMarkAt" )" differs
rigStateMark
rigAfter="$( rigRows )"
rigAfterB="$( rigRow "$rigAfter" rig-b )"
rigAfterState="$( rigRowField "$rigAfter" rig-a 9 )"
rigAfterStateAt="$( rigRowField "$rigAfter" rig-a 10 )"
rigAssert "the full-list render opens no rendered control/state: their access times stand at the mark" \
	"$( rigAtime "$rigStores/rig-a/control/state" ) $( rigAtime "$rigStores/rig-b/control/state" )" \
	"$rigStateMarkAt $rigStateMarkAt"
rigAssert "the state-only write is shown as the row's session-state" "$rigAfterState" waiting
rigAssert "and as its session-state-at, as the state writer wrote it" "$rigAfterStateAt" "2026-11-06_11:30_+0000"
rigAssert "the state-at is the new one, not the one the registry carries" "$( rigSame "$rigAfterStateAt" "$( rigRowField "$rigBase" rig-a 10 )" )" differs
rigAssert "the row's derived state is unchanged: the write stored a state, it did not rewrite a record" \
	"$( rigRowField "$rigAfter" rig-a 4 ) $( rigRowField "$rigBase" rig-a 4 )" "finished finished"
rigAssert "a session with no state write keeps its row" "$( rigSame "$rigAfterB" "$rigBaseB" )" same
rigAssert "the state invalidation makes no freshness find" "$( rigFinds )" 0
rigAssert "the state-only read walks no spawn record tree" \
	"$( LC_ALL=C grep -c -F -- '/.local/agents/spawned' "$rigTmp/find.calls" 2> /dev/null || : )" 0
rigAssert "the spawned-sessions registry is unchanged: no record walk rebuilt it" \
	"$( [ "$( LC_ALL=C cksum < "$rigRegistry" )" = "$rigBaseRegistry" ] && echo same || echo changed )" same
rigAssert "the registry row still carries the old stored state" \
	"$( LC_ALL=C awk '$2 == "rig-a" { print $15, $16 ; exit ; }' "$rigRegistry" )" \
	"running 2026-11-06_10:00_+0000"

echo "-- 2. no further state change leaves the row alone --"
: > "$rigTmp/find.calls"
rigAgain="$( rigRows )"
rigAssert "a second list read returns the same rows and the same written state" \
	"$( rigSame "$rigAgain" "$rigAfter" )" same
rigAssert "and it makes no freshness find either" "$( rigFinds )" 0

echo "-- 3. a missing state index falls back to the per-session control/state read --"
rm -f "$rigStateIndex" || rigRefuse "the state index could not be removed"
rigStateMark
rigFallback="$( rigRows rebuild )"
rigAssert "a missing state index falls back: the row still carries the state the session wrote" \
	"$( rigRowField "$rigFallback" rig-a 9 ) $( rigRowField "$rigFallback" rig-a 10 )" "waiting 2026-11-06_11:30_+0000"
rigAssert "the fallback reads the rendered control/state: its access time moves" \
	"$( rigSame "$( rigAtime "$rigStores/rig-a/control/state" )" "$rigStateMarkAt" )" differs

echo "-- 4. a one-time backfill creates the missing index, and its marker stops a second build --"
rigBackfillScript="$rigTmp/state-index-backfill.sh"
cat > "$rigBackfillScript" <<'RIG_BACKFILL'
#!/usr/bin/env bash
set -u
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStateIndex.decl.include" || exit 90
AgentsToolsSessionStateIndexBackfillOnce || exit 1
RIG_BACKFILL
rigBackfillRc=0
rigBackfill(){ ## output file
	rigBackfillRc=0
	env -i "MDAT_WORKSPACE_MODE=team-rig" "HOME=$rigTmp/home" "PATH=$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" \
		"MDAT_SPAWN_AGENT=magic-coordinator" "MDSC_CMD=DistroAgentsTools" \
		bash "$rigBackfillScript" > "$1.out" 2> "$1.err" || rigBackfillRc=$?
}
rigBackfillMarker="$rigWs/.local/agents/sessions-state.index.backfilled"
rm -f -- "$rigStateIndex" "$rigBackfillMarker" || rigRefuse "the state index or its marker could not be removed"
rigBackfill "$rigTmp/backfill-one"
rigAssert "the one-time state-index backfill exits zero" "$rigBackfillRc" 0
rigAssert "the backfill creates the state index for the existing state files" \
	"$( LC_ALL=C awk -F'\t' -v wantId='rig-a' '$1 == wantId { print $2 " " $3 ; exit ; }' "$rigStateIndex" 2> /dev/null )" \
	"waiting 2026-11-06_11:30_+0000"
rigAssert "the backfill records its one-time marker" "$( [ -f "$rigBackfillMarker" ] && printf yes || printf no )" yes
rigStateMark
rigRestored="$( rigRows rebuild )"
rigAssert "the restored index shows the state the state writer stored" \
	"$( rigRowField "$rigRestored" rig-a 9 ) $( rigRowField "$rigRestored" rig-a 10 )" "waiting 2026-11-06_11:30_+0000"
rigAssert "the render reads the restored index and opens no rendered control/state" \
	"$( rigAtime "$rigStores/rig-a/control/state" ) $( rigAtime "$rigStores/rig-b/control/state" )" \
	"$rigStateMarkAt $rigStateMarkAt"
rm -f -- "$rigStateIndex" || rigRefuse "the state index could not be removed for the second pass"
rigBackfill "$rigTmp/backfill-two"
rigAssert "the marker makes a second backfill a no-op even with the index absent" \
	"$rigBackfillRc:$( [ -f "$rigStateIndex" ] && printf present || printf absent )" "0:absent"

echo "-- 5. a state write leaves a missing index absent and the manager keeps the fallback --"
rigDateSet '2026-11-06 12:00 +0000'
rigStateWrite rig-b running > /dev/null
rigAssert "a state write leaves a missing index absent" \
	"$( [ -e "$rigStateIndex" ] && printf present || printf absent )" absent
rigAfterMissing="$( rigRows rebuild )"
rigAssert "with the index absent the row shows the newly written state" \
	"$( rigRowField "$rigAfterMissing" rig-b 9 ) $( rigRowField "$rigAfterMissing" rig-b 10 )" \
	"running 2026-11-06_12:00_+0000"

echo "-- 6. a failed index update clears the index and its backfill marker --"
rm -f -- "$rigBackfillMarker" || rigRefuse "the backfill marker could not be removed for the failure scene"
rigBackfill "$rigTmp/backfill-three"
rigAssert "the backfill rebuilds the index before the failure scene" \
	"$rigBackfillRc:$( [ -f "$rigStateIndex" ] && printf present || printf absent )" "0:present"
rigRealAwk="$( command -v awk 2> /dev/null )" || rigRefuse "no awk on PATH to hand the other calls to"
cat > "$rigTmp/bin/awk" <<RIGAWK
#!/bin/sh
for rigArg in "\$@" ; do
	case "\$rigArg" in *AgentsSessionStateIndexEntry.awk) exit 1 ;; esac
done
exec "$rigRealAwk" "\$@"
RIGAWK
chmod +x "$rigTmp/bin/awk" || rigRefuse "the failing awk stand-in could not be made executable"
rigDateSet '2026-11-06 12:30 +0000'
rigStateWrite rig-b finished > /dev/null
rm -f "$rigTmp/bin/awk" || rigRefuse "the failing awk stand-in could not be removed"
rigAssert "a failed index update leaves no state index" \
	"$( [ -e "$rigStateIndex" ] && printf present || printf absent )" absent
rigAssert "a failed index update clears the backfill marker" \
	"$( [ -e "$rigBackfillMarker" ] && printf present || printf absent )" absent
rigBackfill "$rigTmp/backfill-four"
rigAssert "the next backfill rebuilds the index after a failed update" \
	"$rigBackfillRc:$( LC_ALL=C awk -F'\t' -v wantId='rig-b' '$1 == wantId { print $2 " " $3 ; exit ; }' "$rigStateIndex" 2> /dev/null )" \
	"0:finished 2026-11-06_12:30_+0000"

echo "-- 7. session retention removes the pruned session from the state index --"
touch -t 200001010000 "$rigStores/rig-a" || rigRefuse "the pruned session's folder could not be back-dated"
rigPruned="$( rigStatePrune )"
rigAssert "the session prune removed the old session folder" \
	"$rigPruned:$( [ -e "$rigStores/rig-a" ] && printf present || printf absent )" "1:absent"
rigAssert "the pruned session has no state-index row" \
	"$( LC_ALL=C awk -F'\t' -v wantId='rig-a' '$1 == wantId { count++ ; } END { print count + 0 ; }' "$rigStateIndex" 2> /dev/null )" 0
rigAfterPrune="$( rigRows rebuild )"
rigAssert "the pruned session is still listed by its retained registry record" \
	"$( rigRowField "$rigAfterPrune" rig-a 2 )" rig-a
rigAssert "the pruned session shows no stale stored state" \
	"$( rigRowField "$rigAfterPrune" rig-a 9 ) $( rigRowField "$rigAfterPrune" rig-a 10 )" "- -"
rigAssert "another session keeps its indexed state after the prune" \
	"$( rigRowField "$rigAfterPrune" rig-b 9 ) $( rigRowField "$rigAfterPrune" rig-b 10 )" \
	"finished 2026-11-06_12:30_+0000"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SESSION STATE ONLY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'MANAGER_SESSION_STATE_ONLY: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
