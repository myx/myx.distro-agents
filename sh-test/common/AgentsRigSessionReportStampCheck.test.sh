#!/usr/bin/env bash
## AgentsRigSessionReportStampCheck -- the rig client's session report walks its spawn records only after the store changed
## (AgentsToolsRigFlowClientReport, sh-lib/rig/AgentsTools.RigFlowClient.decl.include): the store's stamp is kept beside the report
## state, an unchanged store returns before the find, and a new back-dated record still reaches the report.
## Held here, on a rig store of this check's own, with find a logging stand-in on PATH:
##   1. the first report announces the running sessions only
##   2. an unchanged store report makes no spawned-tree find and sends nothing
##   3. a new back-dated record reaches the report, and the next round sends no duplicate
##   4. a changed record is announced again with its new state
##   5. an unreadable store stamp falls back to the old find
##   6. a missing kept stamp still announces a new record without echoing history
## RED RECIPE: before the stamp guard, case 2 makes one spawned-tree find, case 3 misses the back-dated record, and case 4 makes
## another spawned-tree find. Offline: the rig's own store, removed at its end; no store of this machine is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsTools.RigFlowClient.decl.include" ] || rigRefuse "the rig flow client include is not at the origin: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's store owner is missing from the package"
rigTmp="$( rigTempDir AgentsRigSessionReportStampCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/temp" "$rigTmp/bin" "$rigHome" "$rigData" || exit 1
printf 'MDAT_RIG_REPORT_SESSIONS=yes\n' > "$rigWs/.local/.agents/magic-team.agent.env" || rigRefuse "the report setting could not be written"
rigFlowDir="$rigWs/.local/agents/rig-client/flow" rigFindLog="$rigTmp/find.calls"
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"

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

## The find stand-in logs every argument list, then runs the host's own find.
rigRealFind="$( command -v find 2> /dev/null )" || rigRefuse "no find on PATH to hand the other calls to"
cat > "$rigTmp/bin/find" <<RIGFIND
#!/bin/sh
printf '%s\n' "\$*" >> "$rigFindLog"
exec "$rigRealFind" "\$@"
RIGFIND
chmod +x "$rigTmp/bin/find" || rigRefuse "the rig's find stand-in could not be made executable"
: > "$rigFindLog"

## One run record of the rig's store, written whole by the store's own writer.
rigRecord(){ ## run, status, owner
	printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-spawn-id: none\nhost: %s\nworkspace: rigws\nowner: %s\nstatus: %s\nstarted-at: 2026-12-24 10:00 +0200\nresolved-at: 2026-12-24 10:30 +0200\n---\n\n# Spawn session: %s\n' \
		"$1" "$1" "$rigHost" "$3" "$2" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1"
}
## The report, in a clean child of the rig, as the rig client's own operation calls it. `nostamp` shadows the store's
## stamp reader with one that cannot read it: the fallback branch this check measures.
rigReport(){ ## optional: nostamp
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=rig-client HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlowClient.decl.include" || exit 3
if [ "${1:-}" = nostamp ] ; then
	AgentsSpawnedStoreStampInto(){ printf -v "$1" "%s" "" ; return 1 ; }
fi
AgentsToolsRigFlowClientReport' rig-report "${1:-}" )
}
## Clear the queued messages and the find log before the call that is measured.
rigReset(){
	rm -rf -- "$rigFlowDir/out"
	: > "$rigFindLog"
}
## The session id and state of every queued `session` message, sorted, on one line.
rigRows(){
	local rowFile rowRows=""
	for rowFile in "$rigFlowDir/out"/[0-9]* ; do
		[ -f "$rowFile" ] || continue
		rowRows="$rowRows$( awk -F': ' '$1 == "sessionId" { id = $2 } $1 == "status" { state = $2 } END { print id ":" state }' "$rowFile" )"$'\n'
	done
	printf '%s' "$rowRows" | LC_ALL=C sort | tr '\n' ' '
}
## How many find calls the stand-in has logged over the spawned store.
rigFindCount(){
	LC_ALL=C grep -c -F -- "$rigWs/.local/agents/spawned" "$rigFindLog" 2> /dev/null || :
}

rigRecord sess-old spawn-succeeded keeper-x || rigRefuse "the sess-old record could not be written"
rigRecord sess-run spawn-started keeper-x || rigRefuse "the sess-run record could not be written"
rigRecord sess-plain spawn-started plain-agent || rigRefuse "the sess-plain record could not be written"
sleep 1

echo "-- 1. the first report announces the running sessions only --"
rigReset
rigReport ; rigRc=$?
rigAssert "the first report returns 0" "$rigRc" 0
rigAssert "the first report lists only the running session" "$( rigRows )" "sess-run:running "
rigAssert "control: the report keeps the store's stamp beside its state" "$( [ -s "$rigFlowDir/reported.spawn-stamp" ] && printf yes || printf no )" yes

echo "-- 2. an unchanged store report makes no spawned-tree find and sends nothing --"
rigReset
rigReport ; rigRc=$?
rigAssert "an unchanged store report returns 0" "$rigRc" 0
rigAssert "an unchanged store report makes no spawned-tree find" "$( rigFindCount )" 0
rigAssert "an unchanged store report sends nothing" "$( rigRows )" ""

echo "-- 3. a new back-dated record still reaches the report --"
sleep 1
rigRecord sess-back spawn-started keeper-z || rigRefuse "the sess-back record could not be written"
touch -t "$( rigStamp "$(( $( date +%s ) - 120 ))" )" "$rigWs/.local/agents/spawned/sess-back/sess-back.spawn.md" || rigRefuse "the sess-back record could not be back-dated"
sleep 1
rigReset
rigReport ; rigRc=$?
rigAssert "a changed store report returns 0" "$rigRc" 0
rigAssert "a new back-dated record reaches the report" "$( rigRows )" "sess-back:running "
rigAssert "a changed store report walks the spawned tree" "$( [ "$( rigFindCount )" -gt 0 ] && printf yes || printf no )" yes

echo "-- 4. a duplicate round after the changed report does nothing --"
rigReset
rigReport ; rigRc=$?
rigAssert "a round after the changed report returns 0" "$rigRc" 0
rigAssert "a round after the changed report makes no spawned-tree find" "$( rigFindCount )" 0
rigAssert "a round after the changed report sends no duplicate session" "$( rigRows )" ""

echo "-- 5. a changed record is announced again with its new state --"
sleep 1
rigRecord sess-run spawn-succeeded keeper-x || rigRefuse "the changed sess-run record could not be written"
sleep 1
rigReset
rigReport ; rigRc=$?
rigAssert "a changed record's report returns 0" "$rigRc" 0
rigAssert "a changed record is announced again with its new state" "$( rigRows )" "sess-run:ended "

echo "-- 6. an unreadable store stamp falls back to the old find --"
sleep 1
rigRecord sess-fallback spawn-failed keeper-y || rigRefuse "the sess-fallback record could not be written"
sleep 1
rigReset
rigReport nostamp ; rigRc=$?
rigAssert "an unreadable store stamp's report returns 0" "$rigRc" 0
rigAssert "an unreadable store stamp still announces the changed record" "$( rigRows )" "sess-fallback:failed "
rigAssert "an unreadable store stamp runs a spawned-tree find" "$( [ "$( rigFindCount )" -gt 0 ] && printf yes || printf no )" yes

echo "-- 7. a missing kept stamp still announces a new record without echoing history --"
sleep 1
rm -f "$rigFlowDir/reported.spawn-stamp"
rigRecord sess-missing spawn-started keeper-w || rigRefuse "the sess-missing record could not be written"
sleep 1
rigReset
rigReport ; rigRc=$?
rigAssert "a missing kept stamp's report returns 0" "$rigRc" 0
rigAssert "a missing kept stamp still announces only the new record" "$( rigRows )" "sess-missing:running "

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ RIG SESSION REPORT STAMP CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'RIG_SESSION_REPORT_STAMP: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
