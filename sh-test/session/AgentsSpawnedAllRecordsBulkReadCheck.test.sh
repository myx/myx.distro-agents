#!/usr/bin/env bash
## Behavioural check on AgentsToolsSpawnedAllRecordsInto: the registry is read by one awk pass,
## and a 23,524-row registry returns every record path within the 30-second budget.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
[ -f "$rigPackage/sh-lib/session/AgentsTools.SpawnedAllRecordsInto.decl.include" ] || {
	echo "⛔ ERROR: the started-records include is missing under $MDLT_ORIGIN" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnedAllRecordsBulkReadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigStore="$rigWs/.local/agents/spawned"
rigRegistry="$rigWs/.local/agents/spawned-sessions.registry"
rigRowCount=23524
mkdir -p "$rigStore" || exit 1
rigId="rig-bulk-record"
printf -- '---\nspawn-id: %s\nsession-id: %s\nowner: magic-tester\nstatus: spawn-started\n---\n' "$rigId" "$rigId" \
	| rigOwnerSpawnPut "$rigId" || exit 1
rigOwnerSpawnRegistry || exit 1
IFS= read -r rigRow < "$rigRegistry" || :
[ -n "$rigRow" ] || { echo "⛔ ERROR: the owner rebuild wrote no registry row" >&2 ; exit 1 ; }
RIG_ROW="$rigRow" RIG_ROWS="$rigRowCount" awk 'BEGIN { for (i = 0; i < ENVIRON["RIG_ROWS"]; i++) print ENVIRON["RIG_ROW"] ; }' > "$rigRegistry"

rigPass=0
rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}

. "$rigPackage/sh-lib/session/AgentsTools.SpawnedAllRecordsInto.decl.include" || exit 1
records=()
SECONDS=0
AgentsToolsSpawnedAllRecordsInto records "$rigWs"
rigReadRc=$?
rigSeconds=$SECONDS
rigExpected="$rigStore/$rigId/$rigId.spawn.md"
rigAssert "the $rigRowCount-row registry returns every record path" "${#records[@]}" "$rigRowCount"
rigAssert "the first path is the registry record" "${records[0]:-}" "$rigExpected"
rigAssert "the last path is the registry record" "${records[${#records[@]}-1]:-}" "$rigExpected"
rigAssert "the read succeeds" "$rigReadRc" "0"
rigAssert "the read finishes within the 30-second budget" "$(( rigSeconds < 30 ))" "1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SPAWNED ALL RECORDS BULK READ CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'SPAWNED_ALL_RECORDS_BULK_READ: OK (%d assertions, offline, %ss)\n' "$rigPass" "$rigSeconds"
