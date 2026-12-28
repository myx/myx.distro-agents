#!/usr/bin/env bash
## Behavioural check on the kept refusal-id lookup of AgentsToolsPermissionRefusalRecordInto:
##   - a refusal recorded by --intern-op-permission-refusal-log is found by its id without a session argument;
##   - the direct session folder still answers first, with no session-folder scan;
##   - a missing or unusable lookup entry falls back to AgentsToolsSessionStoreSessionFoldersFind and is backfilled;
##   - a refusal id no record holds keeps rc 1 with an empty variable and creates no entry.
## Offline: the workspace, registry and stores are this check's own rig tree.
## Guards: sh-lib/grants/AgentsTools.PermissionRecord.decl.include sh-lib/grants/AgentsTools.InternOpPermissionRefusalLog.exec.include
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
[ -f "$rigPackage/sh-lib/grants/AgentsTools.PermissionRecord.decl.include" ] || {
	echo "⛔ ERROR: the permission record include is not at the origin -- refusing to report a result" >&2
	exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionRefusalLookupCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap '[ -n "${RIG_KEEP:-}" ] || { chmod -R u+w "$rigTmp" 2> /dev/null || : ; rm -rf -- "$rigTmp" ; }' EXIT
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/spawned" \
	"$rigWs/.local/agents/refusal-index" "$rigData" "$rigHome" "$rigSkills/magic-coordinator" "$rigTmp/bin" || exit 1
printf '# magic-coordinator\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md" || exit 1
printf '#!/bin/sh\necho "rig fake curl: no request leaves this box" >&2\nexit 7\n' > "$rigTmp/bin/curl" || exit 1
chmod +x "$rigTmp/bin/curl" || exit 1
rigOwnerWs="$rigWs"
rigOwnerData="$rigData"
rigOwnerHome="$rigHome"
rigOwnerSkills="$rigSkills"
rigOwnerOrigin="$MDLT_ORIGIN"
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

rigSession="rig-refusal-session"
rigSessionDir="$rigWs/.local/agents/sessions/$rigSession"
printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-member: magic-coordinator\nreports-to: none\nstatus: spawn-succeeded\nstarted-at: 2026-12-27 00:00 +0200\n---\n\n# Spawn session: %s\n' \
	"$rigSession" "$rigSession" "$rigSession" | rigOwnerSpawnPut "$rigSession" || {
	echo "⛔ ERROR: the spawn record could not be written through the store owner" >&2
	exit 1
}
rigOwnerSpawnRegistry || {
	echo "⛔ ERROR: the spawned-sessions registry could not be rebuilt through its owner" >&2
	exit 1
}
[ -s "$rigWs/.local/agents/spawned-sessions.registry" ] || {
	echo "⛔ ERROR: the rebuilt registry is empty" >&2
	exit 1
}

rigRunTool(){ ## result file, operation and arguments...
	local runOut="$1"
	shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:$PATH" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		"MDLT_OPTION=--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" \
		bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" "$@" > "$runOut" 2> "$runOut.err"
}

rigLookupScript="$rigTmp/lookup.sh"
cat > "$rigLookupScript" <<'RIG_LOOKUP'
#!/usr/bin/env bash
set -u
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionRecord.decl.include" || exit 90
lookupValue=""
if AgentsToolsPermissionRefusalRecordInto lookupValue "$1" "${2:-}" ; then
	printf '%s\n' "$lookupValue"
	exit 0
fi
exit 1
RIG_LOOKUP
cat > "$rigTmp/trace.sh" <<'RIG_TRACE'
set -T
trap 'case "$BASH_COMMAND" in *AgentsToolsSessionStoreSessionFoldersFind*|*spawned-sessions.registry*) printf "%s\n" "$BASH_COMMAND" >> "$DBGLOG" ;; esac' DEBUG
RIG_TRACE
rigLookupRc=0
rigLookup(){ ## refusal id, session id, result file
	local lookupRc=0
	: > "$rigTmp/trace.log"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		BASH_ENV="$rigTmp/trace.sh" DBGLOG="$rigTmp/trace.log" \
		bash "$rigLookupScript" "$1" "${2:-}" > "$3" 2> "$3.err" || lookupRc=$?
	rigLookupRc=$lookupRc
}
rigTraceCount(){ ## pattern
	LC_ALL=C grep -c "$1" "$rigTmp/trace.log" 2> /dev/null || :
}
rigIndexFile(){
	printf '%s/.local/agents/refusal-index/%s' "$rigWs" "$1"
}
rigIndexLineCount(){ ## file, exact line
	[ -f "$1" ] || { printf 0 ; return 0 ; }
	LC_ALL=C grep -cxF -- "$2" "$1" 2> /dev/null || :
}

echo "-- 1. the writer keeps the refusal-id lookup --"
rigWriteRc=0
rigRunTool "$rigTmp/refusal.out" --intern-op-permission-refusal-log magic-coordinator \
	--session-id "$rigSession" --tool Write --target "$rigWs/denied/rig.txt" --reason "rig refusal lookup" || rigWriteRc=$?
rigAssert "the refusal writer exits zero" "$rigWriteRc" 0
rigId="$( LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/refusal.out" | sed -n 1p )"
rigAssert "the refusal writer printed a refusal id" "$( [ -n "$rigId" ] && printf yes || printf no )" yes
if [ -n "$rigId" ] ; then
	rigAssert "the writer keeps a lookup entry for the new refusal id" \
		"$( [ -f "$( rigIndexFile "$rigId" )" ] && printf present || printf absent )" present
	rigLookupValue=""
	{ IFS= read -r rigLookupValue < "$( rigIndexFile "$rigId" )" ; } 2> /dev/null || :
	rigAssert "the lookup entry names the refusal session" "$rigLookupValue" "$rigSession"
	rigAssert "the writer lists the refusal id in the session-local refusal registry" \
		"$( rigIndexLineCount "$rigSessionDir/refusals.index" "$rigId" )" 1
fi
if [ -z "$rigId" ] ; then
	echo "⛔ ERROR: no refusal id was printed; rc=$rigWriteRc" >&2
	sed -n '1,12p' "$rigTmp/refusal.out.err" >&2 || :
	exit 1
fi

echo "-- 2. the direct session folder still answers first, with no scan --"
rigExpected="$rigSessionDir/$rigId.md"
rm -f -- "$( rigIndexFile "$rigId" )"
rigLookup "$rigId" "$rigSession" "$rigTmp/direct.out"
rigAssert "the direct session argument finds the record with no lookup entry" "$rigLookupRc:$( cat "$rigTmp/direct.out" )" "0:$rigExpected"
rigAssert "the direct hit invokes no AgentsToolsSessionStoreSessionFoldersFind" "$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" 0
printf 'rig-no-such-session\n' > "$( rigIndexFile "$rigId" )" || exit 1
rigLookup "$rigId" "$rigSession" "$rigTmp/direct-decoy.out"
rigAssert "the direct session folder wins over a decoy lookup entry" "$rigLookupRc:$( cat "$rigTmp/direct-decoy.out" )" "0:$rigExpected"
rigAssert "the direct hit consults no session-folder scan even with a decoy entry" "$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" 0
rigLookupValue=""
{ IFS= read -r rigLookupValue < "$( rigIndexFile "$rigId" )" ; } 2> /dev/null || :
rigAssert "the direct hit leaves the decoy entry untouched" "$rigLookupValue" "rig-no-such-session"

echo "-- 3. a lookup entry answers by refusal id with no session-folder scan --"
rm -f -- "$( rigIndexFile "$rigId" )"
rigRunTool "$rigTmp/refusal2.out" --intern-op-permission-refusal-log magic-coordinator \
	--session-id "$rigSession" --tool Read --target "$rigWs/denied/rig2.txt" --reason "rig refusal lookup two"
rigId2="$( LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/refusal2.out" | sed -n 1p )"
rigAssert "the second refusal was recorded with its lookup entry" \
	"$( [ -n "$rigId2" ] && [ -f "$( rigIndexFile "$rigId2" )" ] && printf present || printf absent )" present
rigAssert "the second writer adds its id to the session-local refusal registry" \
	"$( rigIndexLineCount "$rigSessionDir/refusals.index" "$rigId2" )" 1
rigLookup "$rigId2" "" "$rigTmp/entry.out"
rigAssert "a refusal logged in its session is found by id alone" "$rigLookupRc:$( cat "$rigTmp/entry.out" )" \
	"0:$rigSessionDir/$rigId2.md"
rigAssert "the lookup entry hit invokes no AgentsToolsSessionStoreSessionFoldersFind" "$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" 0
rigAssert "the lookup entry hit reads no spawned-sessions registry" "$( rigTraceCount 'spawned-sessions.registry' )" 0
rigLookup "$rigId2" "rig-absent-session" "$rigTmp/entry-wrong-session.out"
rigAssert "a session argument that does not hold the record still answers through the lookup entry" \
	"$rigLookupRc:$( cat "$rigTmp/entry-wrong-session.out" )" "0:$rigSessionDir/$rigId2.md"
rigAssert "that miss on the session argument invokes no AgentsToolsSessionStoreSessionFoldersFind" \
	"$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" 0

echo "-- 4. a missing or unusable entry falls back to the session-folder walk and backfills --"
rm -f -- "$( rigIndexFile "$rigId2" )" "$rigSessionDir/refusals.index"
rigLookup "$rigId2" "" "$rigTmp/missing.out"
rigAssert "a missing entry falls back to the read-only session-folder walk and finds the record" \
	"$rigLookupRc:$( cat "$rigTmp/missing.out" )" "0:$rigSessionDir/$rigId2.md"
rigAssert "the fallback invokes AgentsToolsSessionStoreSessionFoldersFind" \
	"$( [ "$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" -gt 0 ] && printf seen || printf none )" seen
rigLookupValue=""
{ IFS= read -r rigLookupValue < "$( rigIndexFile "$rigId2" )" ; } 2> /dev/null || :
rigAssert "the fallback backfills the entry with the refusal session" "$rigLookupValue" "$rigSession"
rigAssert "the fallback backfills the session-local refusal registry" \
	"$( rigIndexLineCount "$rigSessionDir/refusals.index" "$rigId2" )" 1
rigLookup "$rigId2" "" "$rigTmp/backfilled.out"
rigAssert "the backfilled entry answers with no session-folder scan" "$rigLookupRc:$( cat "$rigTmp/backfilled.out" )" \
	"0:$rigSessionDir/$rigId2.md"
rigAssert "the backfilled entry hit invokes no AgentsToolsSessionStoreSessionFoldersFind" \
	"$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" 0
printf 'rig-no-such-session\n' > "$( rigIndexFile "$rigId2" )" || exit 1
rigLookup "$rigId2" "" "$rigTmp/unusable.out"
rigAssert "an unusable entry falls back to the session-folder walk and finds the record" \
	"$rigLookupRc:$( cat "$rigTmp/unusable.out" )" "0:$rigSessionDir/$rigId2.md"
rigAssert "the unusable-entry fallback invokes AgentsToolsSessionStoreSessionFoldersFind" \
	"$( [ "$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" -gt 0 ] && printf seen || printf none )" seen
rigLookupValue=""
{ IFS= read -r rigLookupValue < "$( rigIndexFile "$rigId2" )" ; } 2> /dev/null || :
rigAssert "the unusable entry is replaced with the refusal session" "$rigLookupValue" "$rigSession"
rigAssert "the unusable-entry backfill leaves one session-local refusal line" \
	"$( rigIndexLineCount "$rigSessionDir/refusals.index" "$rigId2" )" 1

echo "-- 4b. the one-time pre-index builds existing records' lookup without a per-id scan --"
rigBackfillScript="$rigTmp/backfill.sh"
cat > "$rigBackfillScript" <<'RIG_BACKFILL'
#!/usr/bin/env bash
set -u
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionRecord.decl.include" || exit 90
AgentsToolsPermissionRefusalIndexBackfillOnce || exit 1
RIG_BACKFILL
rigBackfillRc=0
rigBackfill(){ ## trace-log file
	: > "$rigTmp/trace.log"
	rigBackfillRc=0
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		BASH_ENV="$rigTmp/trace.sh" DBGLOG="$rigTmp/trace.log" \
		bash "$rigBackfillScript" "$1" > "$1.out" 2> "$1.err" || rigBackfillRc=$?
}
rigBackfillMarker="$rigWs/.local/agents/refusal-index/.backfilled"
rm -f -- "$( rigIndexFile "$rigId2" )" "$rigSessionDir/refusals.index" "$rigBackfillMarker"
rigBackfill "$rigTmp/backfill-one"
rigAssert "the one-time backfill exits zero" "$rigBackfillRc" 0
rigAssert "the backfill creates the global refusal lookup" "$( cat "$( rigIndexFile "$rigId2" )" 2> /dev/null )" "$rigSession"
rigAssert "the backfill creates the session-local refusal registry" \
	"$( rigIndexLineCount "$rigSessionDir/refusals.index" "$rigId2" )" 1
rigAssert "the backfill records its one-time marker" "$( [ -f "$rigBackfillMarker" ] && printf yes || printf no )" yes
rigLookup "$rigId2" "" "$rigTmp/preindexed.out"
rigAssert "the pre-indexed refusal is found" "$rigLookupRc:$( cat "$rigTmp/preindexed.out" )" "0:$rigSessionDir/$rigId2.md"
rigAssert "the pre-indexed lookup invokes no session-folder scan" "$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" 0
rigBackfill "$rigTmp/backfill-two"
rigAssert "a second backfill is a no-op without a session-folder scan" \
	"$rigBackfillRc:$( rigTraceCount 'AgentsToolsSessionStoreSessionFoldersFind' )" "0:0"

echo "-- 5. an id no record holds keeps the not-found result --"
rigMissingId="refusal-00000000-0000-4000-8000-000000000000"
rm -f -- "$( rigIndexFile "$rigMissingId" )"
rigLookup "$rigMissingId" "" "$rigTmp/missing-id.out"
rigAssert "an id no record holds returns rc 1 with an empty variable" "$rigLookupRc:$( cat "$rigTmp/missing-id.out" )" "1:"
rigAssert "the not-found lookup writes no entry" \
	"$( [ -f "$( rigIndexFile "$rigMissingId" )" ] && printf present || printf absent )" absent

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ PERMISSION REFUSAL LOOKUP CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'PERMISSION_REFUSAL_LOOKUP: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
