#!/usr/bin/env bash
## Behavioural check on the contract report of the spawn record writer (AgentsSpawnRecordWrite, sh-lib/session/AgentsTools.SessionStore.Write.decl.include):
## every spawn record is asked of `session-item.spawn` as it would be on save, and what it fails is said as a warning on stderr. It is never refused:
## the writers run inside live sessions and a refused write would end a run's bookkeeping. Held:
##   1. A RECORD THE CONTRACT ACCEPTS is written, and nothing is said about it
##   2. A RECORD THAT FAILS A RULE (a status that is none of the five words) is written as it is, rc 0, and the fault is said once, naming the contract kind and the key
##   3. A REWRITE of a record that already had the fault says nothing new beyond its own row, and the record is replaced
##   4. THE REPORT IS STDERR ONLY: stdout holds nothing of it
## Offline, in a rig workspace of its own; only its tree is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnRecordContractCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/temp" || rigRefuse "the rig folders could not be made"
rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigWrite(){ ## run id, status word -- the record written by the writer from stdin, its rc in rigRc, its output in out and err
	rigRc=0
	printf -- '---\nsession-id: %s\nspawn-id: %s\nstatus: %s\nstarted-at: 2026-12-25 04:00 +0200\n---\n# Spawn session\n' "$1" "$1" "$2" \
	| env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_RUN="$1" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" && AgentsSpawnRecordWrite "$RIG_RUN"' > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
}
rigRecord(){ ## run id -- the status line of the written record, or none
	if [ -f "$rigWs/.local/agents/spawned/$1/$1.spawn.md" ] ; then sed -n 's/^status: //p' "$rigWs/.local/agents/spawned/$1/$1.spawn.md" ; else printf none ; fi
}

echo "-- 1. a record the contract accepts --"
rigWrite rig-ok spawn-started
rigAssert "it is written, rc 0, and the contract is not mentioned" "$rigRc $( rigRecord rig-ok ) $( LC_ALL=C grep -c 'session-item.spawn' "$rigTmp/err" || : )" "0 spawn-started 0"

echo "-- 2. a record that fails a rule --"
rigWrite rig-bad spawn-bogus
rigAssert "it is written as it is, rc 0" "$rigRc $( rigRecord rig-bad )" "0 spawn-bogus"
rigAssert "the fault is said once, as a warning that names the kind and the key status" "$( LC_ALL=C grep -c -E 'WARNING.*session-item\.spawn.*status' "$rigTmp/err" || : )" "1"
rigAssert "and nothing of it is on stdout" "$( LC_ALL=C grep -c 'session-item.spawn' "$rigTmp/out" || : )" "0"

echo "-- 3. a rewrite --"
rigWrite rig-bad spawn-failed
rigAssert "the record is replaced by the new one, and the new one is clean" "$rigRc $( rigRecord rig-bad ) $( LC_ALL=C grep -c 'session-item.spawn' "$rigTmp/err" || : )" "0 spawn-failed 0"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPass" "$rigFail"
[ "$rigFail" = 0 ]
