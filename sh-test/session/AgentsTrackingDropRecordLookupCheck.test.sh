#!/usr/bin/env bash
## Behavioural check on the record lookup of Wait's tracking drop:
##   - 500 distinct rendered ids, half of them resumed runs, resolve under a small budget;
##   - the same rendering names each record once and resolves every one through the registry index;
##   - a single id, a parent-member that differs and a run that reports to the reading member keep the drop's filtering unchanged;
##   - a rendering with no marks passes through unchanged;
##   - the rendered ids are not looked up one by one through AgentsToolsSessionStoreSessionRunRecordInto.
## The store and its registry are the store owner's own; the 500 records are written through its writer.
## Guards: sh-lib/wait/AgentsTools.TrackingDrop.decl.include sh-lib/wait/AgentsTrackingDrop.awk sh-lib/wait/AgentsTrackingDropRecords.awk sh-lib/wait/AgentsWaitTrackingIds.awk
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
[ -f "$rigPackage/sh-lib/wait/AgentsTools.TrackingDrop.decl.include" ] || {
	echo "⛔ ERROR: the tracking drop's include is not at the origin -- refusing to report a result" >&2
	exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTrackingDropRecordLookupCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigData="$rigWs/.local/data"
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
rigOrigin="$MDLT_ORIGIN"
rigStore="$rigWs/.local/agents/spawned"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigData" "$rigHome" "$rigSkills" || exit 1
export HOME="$rigHome"
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs"
rigOwnerData="$rigData"
rigOwnerHome="$rigHome"
rigOwnerSkills="$rigSkills"
rigOwnerOrigin="$rigOrigin"
rigPass=0
rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1"
		rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
		rigFail=$(( rigFail + 1 ))
	fi
}
rigMillis(){
	python3 -I -B -c 'import time ; print(int(time.monotonic() * 1000))'
}

## The runner installs the lookup instrument after the include is sourced: a call through the old per-id lookup is recorded and refused.
rigDropScript="$rigTmp/rig-drop.sh"
cat > "$rigDropScript" <<'RIG_DROP_SCRIPT'
#!/usr/bin/env bash
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.TrackingDrop.decl.include" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.decl.include" || exit 1
AgentsToolsSessionStoreSessionRunRecordInto(){ printf '%s\n' "${2:-}" >> "$RIG_LOOKUP_LOG" ; return 1 ; }
AgentsToolsTrackingDrop "$1" < "$2"
RIG_DROP_SCRIPT
rigPlainScript="$rigTmp/rig-drop-plain.sh"
cat > "$rigPlainScript" <<'RIG_PLAIN_SCRIPT'
#!/usr/bin/env bash
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.TrackingDrop.decl.include" || exit 1
AgentsToolsTrackingDrop "$1" < "$2"
RIG_PLAIN_SCRIPT
rigDropCall(){ ## runner script, member, rendering file, stdout file, stderr file
	( cd "$rigWs" || exit 1
		exec env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" \
			MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
			MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
			RIG_LOOKUP_LOG="$rigTmp/lookup.called" \
			bash "$1" "$2" "$3"
	) > "$4" 2> "$5"
}
rigDrop(){ ## member, rendering file, stdout file, stderr file
	rigDropCall "$rigDropScript" "$1" "$2" "$3" "$4"
}

## The owner's record writer puts one record at the path its folder names.
rigPutRecord(){ ## folder, file stem, session id, spawn id, parent member, reports-to
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-member: %s\nreports-to: %s\nstatus: spawn-succeeded\nstarted-at: 2026-12-27 00:00 +0200\n---\n\n# Spawn session: %s\n' \
		"$3" "$4" "$5" "$6" "$4" | rigOwnerStore AgentsSpawnRecordWrite "$rigStore/$1/$2.spawn.md"
}

## The 500 ids: 250 with their own folder and 250 resumed runs under another session's folder.
rigBulkCount=250
rigBulkKinds="own resumed"
rigWorkerCount=10
rigWriteBulk(){ ## kind, first index, last index
	local writeKind="$1" writeAt="$2" writeEnd="$3" writeId writeSession
	while [ "$writeAt" -le "$writeEnd" ] ; do
		printf -v writeId 'dropbig-%s-%04d' "$writeKind" "$writeAt"
		if [ "$writeKind" = own ] ; then
			rigPutRecord "$writeId" "$writeId" "$writeId" "$writeId" keeper-rig none || return 1
		else
			printf -v writeSession 'dropbig-sess-%04d' "$writeAt"
			rigPutRecord "$writeSession" "$writeId" "$writeSession" "$writeId" keeper-rig none || return 1
		fi
		writeAt=$(( writeAt + 1 ))
	done
}
rigWorkerPids=()
rigWorker=0
while [ "$rigWorker" -lt "$rigWorkerCount" ] ; do
	rigFrom=$(( rigWorker * (rigBulkCount / rigWorkerCount) + 1 ))
	rigTo=$(( rigFrom + (rigBulkCount / rigWorkerCount) - 1 ))
	for rigKind in $rigBulkKinds ; do
		rigWriteBulk "$rigKind" "$rigFrom" "$rigTo" &
		rigWorkerPids+=( "$!" )
	done
	rigWorker=$(( rigWorker + 1 ))
done
rigBulkRc=0
for rigWorkerPid in "${rigWorkerPids[@]}" ; do
	wait "$rigWorkerPid" || rigBulkRc=1
done

## The filtering controls: a run of the reader reporting to the reader, a run of another member, a resumed run and a restarted session's record.
rigPutRecord control-home control-home control-home control-home keeper-rig keeper-rig || rigBulkRc=1
rigPutRecord control-other control-other control-other control-other keeper-other none || rigBulkRc=1
rigPutRecord control-away control-away control-away control-away keeper-rig none || rigBulkRc=1
rigPutRecord control-resumed-session control-resumed-run control-resumed-session control-resumed-run keeper-rig none || rigBulkRc=1
rigPutRecord control-restart-session control-restart-session control-restart-session control-restart-run keeper-rig none || rigBulkRc=1
rigAssert "the store owner wrote the 500 bulk records and the filtering controls" "$rigBulkRc" 0
rigAssert "control: an own-folder record and a resumed run's record exist at their paths" \
	"$( [ -f "$rigStore/dropbig-own-0001/dropbig-own-0001.spawn.md" ] && [ -f "$rigStore/dropbig-sess-0250/dropbig-resumed-0250.spawn.md" ] && echo yes || echo no )" yes

## The store is big enough that a spawn-folder glob per id costs far more than the whole test: 30000 other spawn folders stand beside the records.
rigPadDirs=()
rigPadAt=0
while [ "$rigPadAt" -lt 30000 ] ; do
	rigPadAt=$(( rigPadAt + 1 ))
	printf -v rigPadName 'pad%05d' "$rigPadAt"
	rigPadDirs+=( "$rigStore/$rigPadName" )
	if [ "${#rigPadDirs[@]}" -ge 500 ] ; then
		mkdir -p "${rigPadDirs[@]}" || rigBulkRc=1
		rigPadDirs=()
	fi
done
[ "${#rigPadDirs[@]}" -eq 0 ] || mkdir -p "${rigPadDirs[@]}" || rigBulkRc=1
rigAssert "the store has 30000 other spawn folders around the records" "$( ls "$rigStore" | wc -l | LC_ALL=C tr -d ' ' )" 30505

## The registry is built by its owner, with the store's stamp old enough that the recorded stamp is the directory's mtime.
touch -t 202612240000 "$rigStore" || rigBulkRc=1
rigOwnerSpawnRegistry || rigBulkRc=1
rigAssert "the store owner built the spawned-sessions registry" "$rigBulkRc" 0
rigAssert "the registry names 500 distinct bulk spawn ids" "$( LC_ALL=C awk '$8 ~ /^dropbig-/ { seen[$8] = 1 ; } END { print length(seen) ; }' "$rigWs/.local/agents/spawned-sessions.registry" )" 500

## The 500-id rendering: every handback reports to nobody, so a resolved id takes its line out.
rigBigRender="$rigTmp/render.500"
LC_ALL=C awk 'BEGIN {
	for ( i = 1 ; i <= 250 ; i++ ) {
		printf "1792422595.%06d | URIGBOT01 | [tracking: handback] [session: dropbig-own-%04d] RIG-OWN-%04d\n", i, i, i ;
		printf "1792422596.%06d | URIGBOT01 | [tracking: handback] [session: dropbig-resumed-%04d] RIG-RESUMED-%04d\n", i, i, i ;
	}
}' > "$rigBigRender" || rigBulkRc=1
rigAssert "the 500-id rendering holds 500 distinct session marks" \
	"$( LC_ALL=C awk -f "$rigPackage/sh-lib/wait/AgentsWaitTrackingIds.awk" "$rigBigRender" | LC_ALL=C sort -u | wc -l | LC_ALL=C tr -d ' ' )" 500

## The control renderings, written with the same head shape as a Slack rendering.
rigSingleRender="$rigTmp/render.single"
printf '1792422595.100001 | URIGBOT01 | [tracking: handback] [session: control-away] RIG-AWAY-LINE\n1792422595.100002 | URIGFRIEND | RIG-PLAIN-LINE\n' > "$rigSingleRender"
printf '1792422595.100002 | URIGFRIEND | RIG-PLAIN-LINE\n' > "$rigTmp/single.want"
rigFilterRender="$rigTmp/render.filter"
printf '%s\n' \
	'1792422595.200001 | URIGBOT01 | [tracking: handback] [session: control-home] RIG-HOME-LINE' \
	'1792422595.200002 | URIGBOT01 | [tracking: handback] [session: control-other] RIG-OTHER-LINE' \
	'1792422595.200003 | URIGBOT01 | [tracking: handback] [session: control-away] RIG-AWAY-LINE' \
	'1792422595.200004 | URIGBOT01 | [tracking: handback] [session: control-resumed-run] RIG-RESUMED-LINE' \
	'1792422595.200005 | URIGBOT01 | [tracking: handback] [session: control-restart-session] RIG-RESTART-LINE' \
	'1792422595.200006 | URIGBOT01 | [tracking: activity] [session: control-home] RIG-ACTIVITY-LINE' \
	'1792422595.200007 | URIGFRIEND | RIG-PLAIN-LINE' > "$rigFilterRender"
printf '%s\n' \
	'1792422595.200001 | URIGBOT01 | [tracking: handback] [session: control-home] RIG-HOME-LINE' \
	'1792422595.200002 | URIGBOT01 | [tracking: handback] [session: control-other] RIG-OTHER-LINE' \
	'1792422595.200007 | URIGFRIEND | RIG-PLAIN-LINE' > "$rigTmp/filter.want"
rigNoMarkRender="$rigTmp/render.nomarks"
printf '1792422595.300001 | URIGFRIEND | RIG-NO-MARKS-ONE\n1792422595.300002 | URIGFRIEND | RIG-NO-MARKS-TWO\n' > "$rigNoMarkRender"

echo "-- 1. the filtering and its two controls --"
rigDrop keeper-rig "$rigSingleRender" "$rigTmp/single.out" "$rigTmp/single.err"
rigAssert "a single id drops the away handback and keeps the plain line byte for byte" "$( cmp -s "$rigSingleRender" "$rigTmp/single.out" && echo same || echo differs )" differs
rigAssert "it is the same filtered text as before" "$( cmp -s "$rigTmp/single.want" "$rigTmp/single.out" && echo same || echo differs )" same
rigDrop keeper-rig "$rigFilterRender" "$rigTmp/filter.out" "$rigTmp/filter.err"
rigAssert "the parent-member and run-route filters still decide every control line" "$( cmp -s "$rigTmp/filter.want" "$rigTmp/filter.out" && echo same || echo differs )" same
rigDrop keeper-rig "$rigNoMarkRender" "$rigTmp/nomarks.out" "$rigTmp/nomarks.err"
rigAssert "a rendering with no marks passes through byte for byte" "$( cmp -s "$rigNoMarkRender" "$rigTmp/nomarks.out" && echo same || echo differs )" same
rigAssert "the small renderings made no per-id lookup" "$( [ ! -s "$rigTmp/lookup.called" ] && echo none || echo called )" none

echo "-- 2. 500 distinct ids, resumed ids among them, under one small budget --"
## The old per-id spawn-folder glob over this store passes 90 s for these 500 ids; this check fails at the budget instead of waiting for it.
rigBudgetSeconds=30
rigStartMs="$( rigMillis )" || exit 1
SECONDS=0
rigDropCall "$rigPlainScript" keeper-rig "$rigBigRender" "$rigTmp/big.out" "$rigTmp/big.err" &
rigBigPid=$!
rigTimedOut=0
while kill -0 "$rigBigPid" 2> /dev/null ; do
	if [ "$SECONDS" -ge "$rigBudgetSeconds" ] ; then
		kill -TERM "$rigBigPid" 2> /dev/null || :
		sleep 0.2
		kill -KILL "$rigBigPid" 2> /dev/null || :
		rigTimedOut=1
		break
	fi
	sleep 0.05
done
rigBigRc=0
wait "$rigBigPid" 2> /dev/null || rigBigRc=$?
rigEndMs="$( rigMillis )" || exit 1
rigElapsedMs=$(( rigEndMs - rigStartMs ))
rigElapsedSeconds="$( LC_ALL=C awk -v elapsedMs="$rigElapsedMs" 'BEGIN { printf "%.2f", elapsedMs / 1000 ; }' )"
printf '  MEASURED  tracking drop over 500 distinct ids: %s seconds (budget: less than %s seconds)\n' "$rigElapsedSeconds" "$rigBudgetSeconds"
rigAssert "the 500-id drop finishes inside its budget" "$rigTimedOut" 0
rigAssert "the 500-id drop succeeds" "$rigBigRc" 0
rigAssert "all 500 resolved away handback lines are dropped" "$( LC_ALL=C awk 'END { print NR + 0 ; }' "$rigTmp/big.out" )" 0
## The same 500 ids under the instrument that records a per-id lookup.
: > "$rigTmp/lookup.called"
rigGuardRc=0
rigDrop keeper-rig "$rigBigRender" "$rigTmp/big.guard.out" "$rigTmp/big.guard.err" || rigGuardRc=$?
rigAssert "the guarded 500-id drop succeeds" "$rigGuardRc" 0
rigAssert "all 500 resolved away handback lines are dropped under the guard too" "$( LC_ALL=C awk 'END { print NR + 0 ; }' "$rigTmp/big.guard.out" )" 0
rigAssert "the 500-id drop made no per-id lookup" "$( [ ! -s "$rigTmp/lookup.called" ] && echo none || echo called )" none

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ TRACKING DROP RECORD LOOKUP CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'TRACKING_DROP_RECORD_LOOKUP: OK (%d assertions, offline, rig tree only, %ss)\n' "$rigPass" "$rigElapsedSeconds"
