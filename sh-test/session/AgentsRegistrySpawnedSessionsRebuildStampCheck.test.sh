#!/usr/bin/env bash
## Behavioural check on the spawned-sessions registry rebuild's currency decision
## (AgentsToolsRegistrySpawnedSessionsRebuild, sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include):
## the store's stamp and the registry's own date decide whether the registry is current, and the record count
## is the fallback only where that stamp is unreadable. Held here, on a rig store of this check's own, with find a
## logging stand-in on PATH:
##   1. equal store stamp and registry mtime: the rebuild returns, making no spawned-tree find
##   2. a back-dated record added to the store moves the stamp and rebuilds, without a count walk
##   3. an unreadable stamp uses the old count: a changed count rebuilds, an equal count returns
##   4. a stamp-readable rebuild drops a count from an earlier store state, so a later unreadable-stamp
##      fallback rebuilds instead of trusting the stale count
## RED RECIPE: case 1 counts one record-listing find against the pre-change rebuild, which walks the store before it decides.
## Offline: the rig's own store, removed at its end; no store of this machine is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" ] || rigRefuse "the registry include is not at the origin: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's store owner is missing from the package"
rigTmp="$( rigTempDir AgentsRegistrySpawnedSessionsRebuildStampCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/temp" "$rigTmp/bin" "$rigHome" "$rigData" || exit 1
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
rigBoardStates "$rigData" pending || rigRefuse "the board's pending folder could not be made"
rigRegistry="$rigWs/.local/agents/spawned-sessions.registry" rigRecordsFile="$rigWs/.local/agents/spawned-sessions.records.stamp"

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
rigMtime(){ ## path -- its epoch
	LC_ALL=C date -r "$1" +%s 2> /dev/null || :
}
rigFindCount(){ ## -- how many find calls the stand-in has logged over the spawned store
	LC_ALL=C grep -c -F -- "$rigWs/.local/agents/spawned" "$rigTmp/find.calls" 2> /dev/null || :
}
rigRecordCount(){ ## file, run -- the registry rows whose eighth column names that run
	LC_ALL=C awk -v wantedRun="$2" '$8 == wantedRun { seen++ ; } END { print seen + 0 ; }' "$1"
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
## The rebuild, in a shell of its own, as a pass of the tooling makes it. `nostamp` shadows the store's stamp reader
## with one that cannot read it: the fallback branch this check measures.
rigRebuild(){ ## optional: nostamp
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" AGENTS_REGISTRY_HOUSEKEEPING=1 \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" || exit 3
if [ "${1:-}" = "nostamp" ] ; then
	AgentsToolsStartedRecords(){ return 0 ; }
	AgentsSpawnedStoreStampInto(){ printf -v "$1" "%s" "" ; return 1 ; }
fi
AgentsToolsRegistrySpawnedSessionsRebuild' rig-rebuild "${1:-}" ) 2> /dev/null < /dev/null
}

rigRecord run-a spawn-succeeded || rigRefuse "the record of run-a could not be written"
rigRecord run-b spawn-succeeded || rigRefuse "the record of run-b could not be written"
sleep 1
rigRebuild || rigRefuse "the first rebuild could not build the registry"
rigAssert "control: the rebuilt registry holds both records" "$( rigRecordCount "$rigRegistry" run-a ):$( rigRecordCount "$rigRegistry" run-b )" "1:1"
rigAssert "control: the rebuilt registry is dated with the store's stamp" "$( rigMtime "$rigRegistry" )" "$( rigMtime "$rigWs/.local/agents/spawned" )"

echo "-- 1. equal store stamp and registry mtime return with no spawned-tree find --"
: > "$rigTmp/find.calls"
rigRebuild ; rigRc=$?
rigAssert "a current registry's rebuild returns 0" "$rigRc" 0
rigAssert "a current registry's rebuild makes no spawned-tree find" "$( rigFindCount )" 0
rigAssert "a current registry's rebuild leaves the registry's date alone" "$( rigMtime "$rigRegistry" )" "$( rigMtime "$rigWs/.local/agents/spawned" )"

echo "-- 2. a back-dated record add moves the stamp and rebuilds without a count walk --"
sleep 1
rigStampBefore="$( rigMtime "$rigWs/.local/agents/spawned" )"
rigRecord run-c spawn-succeeded || rigRefuse "the record of run-c could not be written"
touch -t "$( rigStamp "$(( $( date +%s ) - 120 ))" )" "$rigWs/.local/agents/spawned/run-c/run-c.spawn.md" || rigRefuse "the record of run-c could not be dated before the registry"
rigAssert "control: the added back-dated record moved the store's stamp" "$( [ "$( rigMtime "$rigWs/.local/agents/spawned" )" != "$rigStampBefore" ] && printf moved || printf stayed )" moved
sleep 1
: > "$rigTmp/find.calls"
rigRebuild ; rigRc=$?
rigAssert "a moved store stamp's rebuild returns 0" "$rigRc" 0
rigAssert "a moved store stamp's rebuild lists the record it had not seen" "$( rigRecordCount "$rigRegistry" run-c )" 1
rigAssert "a moved store stamp's rebuild makes no spawned-tree find" "$( rigFindCount )" 0
rigAssert "the rebuilt registry is dated with the moved stamp" "$( rigMtime "$rigRegistry" )" "$( rigMtime "$rigWs/.local/agents/spawned" )"

echo "-- 3. an unreadable stamp still uses the old count --"
rm -f "$rigRecordsFile"
: > "$rigTmp/find.calls"
rigRebuild nostamp ; rigRc=$?
rigAssert "a missing stamp's first rebuild returns 0" "$rigRc" 0
rigAssert "a missing stamp walks the store's records once" "$( LC_ALL=C grep -c -F -- '-name *.spawn.md -type f' "$rigTmp/find.calls" 2> /dev/null || : )" 1
rigAssert "a missing stamp's rebuild writes the count it saw" "$( LC_ALL=C sed -n 1p "$rigRecordsFile" 2> /dev/null )" 3
sleep 1
rigRegistryOwn="$( rigMtime "$rigRegistry" )"
: > "$rigTmp/find.calls"
rigRebuild nostamp ; rigRc=$?
rigAssert "an equal old count returns 0 without a rebuild" "$rigRc" 0
rigAssert "an equal old count is still counted, not trusted from the stamp" "$( LC_ALL=C grep -c -F -- '-name *.spawn.md -type f' "$rigTmp/find.calls" 2> /dev/null || : )" 1
rigAssert "an equal old count leaves the registry's date alone" "$( rigMtime "$rigRegistry" )" "$rigRegistryOwn"
rigRecord run-d spawn-succeeded || rigRefuse "the record of run-d could not be written"
: > "$rigTmp/find.calls"
rigRebuild nostamp ; rigRc=$?
rigAssert "a changed old count's rebuild returns 0" "$rigRc" 0
rigAssert "a changed old count rebuilds the registry" "$( rigRecordCount "$rigRegistry" run-d )" 1
rigAssert "a changed old count walks the store's records once" "$( LC_ALL=C grep -c -F -- '-name *.spawn.md -type f' "$rigTmp/find.calls" 2> /dev/null || : )" 1
rigAssert "a changed old count's rebuild writes the count it saw" "$( LC_ALL=C sed -n 1p "$rigRecordsFile" 2> /dev/null )" 4

echo "-- 4. a stamp-readable rebuild invalidates a stale count for a later unreadable-stamp fallback --"
printf '0\n' > "$rigRecordsFile"
sleep 1
rigRecord run-e spawn-succeeded || rigRefuse "the record of run-e could not be written"
: > "$rigTmp/find.calls"
rigRebuild ; rigRc=$?
rigAssert "control: the stamp-readable rebuild returns 0" "$rigRc" 0
rigAssert "control: the stamp-readable rebuild lists the new record" "$( rigRecordCount "$rigRegistry" run-e )" 1
rigAssert "a stamp-readable rebuild invalidates the earlier count" "$( [ -n "$( LC_ALL=C sed -n 1p "$rigRecordsFile" 2> /dev/null )" ] && printf counted || printf none )" none
rm -rf -- "$rigWs/.local/agents/spawned"
: > "$rigTmp/find.calls"
rigRebuild nostamp ; rigRc=$?
rigAssert "an unreadable store after a stamp-readable rebuild rebuilds, not returns current" "$rigRc" 0
rigAssert "the rebuild from the removed store leaves no old row" "$( rigRecordCount "$rigRegistry" run-e )" 0
rigAssert "the fallback counted the removed store's records" "$( LC_ALL=C grep -c -F -- '-name *.spawn.md -type f' "$rigTmp/find.calls" 2> /dev/null || : )" 1

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ REGISTRY SPAWNED SESSIONS REBUILD STAMP CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'REGISTRY_SPAWNED_SESSIONS_REBUILD_STAMP: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
