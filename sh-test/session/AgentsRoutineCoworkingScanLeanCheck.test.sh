#!/usr/bin/env bash
## Behavioural check on the routine-coworking input scan's lean switches:
##   - the real scan calls neither AgentsToolsSessionTokensSessionTokensRollupRows nor AgentsToolsSpawnedAllRecordsInto;
##   - the only output it drops is the tokens-total, held and handler-routine lines.
## Offline: one temp workspace and store, written through the owners; nothing is requested.
## Guards: sh-lib/routine/AgentsTools.RoutineCoworking.exec.include sh-lib/session/AgentsTools.InternOpSessionContextScan.exec.include
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTest="$rigPackage/sh-test"
rigFn="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigFn"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRoutineCoworkingScanLeanCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap '[ -n "${RIG_KEEP:-}" ] || rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigData="$rigWs/.local/store" ; rigHome="$rigTmp/home" ; rigSkills="$rigTmp/skills"
rigOrigin="$MDLT_ORIGIN"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigHome" "$rigSkills"
export HOME="$rigHome"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCount(){ ## file, extended regex
	[ -f "$1" ] || { printf '0\n' ; return 0 ; }
	LC_ALL=C grep -c -E -- "$2" "$1" 2> /dev/null || :
}

## A board item with a token sum, an investigation type (a default handler), and a live holder under its owner.
rigBoardStates "$rigData" running || rigRefuse "the board's state folders could not be made"
rigItemName="investigation-20261227T000000Z-coworking-scan-lean.md"
printf -- '---\ntype: investigation\nowner: magic-tester\ntokens: in=11 cache-read=22 cache-write=33 out=44\n---\n\n# Coworking scan lean fixture\n\nBody.\n' \
	| rigStoreItem "$rigData" board running "$rigItemName" || rigRefuse "the board item could not be written"
rigHolderId="s-d4-hold"
printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: magic-tester\nstatus: spawn-started\n---\n' "$rigHolderId" "$rigHolderId" \
	| rigOwnerSpawnPut "$rigHolderId" || rigRefuse "the live holder's spawn record could not be written"
mkdir -p "$rigWs/.local/agents/liveness"
printf 'alive %s\n' "$( date +%s )" > "$rigWs/.local/agents/liveness/$rigHolderId"

## The context scan's own invocation of the routine's phase B, without the two lean switches: the output the
## coworking scan showed before the switches were passed.
rigStates="backlog pending running review blocked parked processed archived retained"
rigWideArgs=()
for rigState in $rigStates ; do rigWideArgs+=( --state "$rigState" ) ; done
rigWideArgs+=( --item "$rigItemName" --all-types --item-include-inbox \
	--do-inbox-inquiry-active --do-inbox-reflections --do-inbox-notes --do-inbox-other \
	--no-slack --no-email --no-trello --no-board-related \
	--context --intern-op-routine-coworking-session-input-scan )
rigWideRc=0
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" \
	MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
	MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" AGENTS_LIVENESS_TTL=3600 \
	bash "$rigFn" --intern-op-session-context-scan magic-tester "${rigWideArgs[@]}" \
	> "$rigTmp/wide.out" 2> "$rigTmp/wide.err" || rigWideRc=$?
rigLeanRc=0
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" \
	MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
	MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" AGENTS_LIVENESS_TTL=3600 \
	bash "$rigFn" --intern-op-routine-coworking-session-input-scan magic-tester "$rigItemName" \
	> "$rigTmp/lean.out" 2> "$rigTmp/lean.err" || rigLeanRc=$?
rigWideOut="$( cat "$rigTmp/wide.out" )"
rigLeanOut="$( cat "$rigTmp/lean.out" )"

## The call trace: a DEBUG trap that survives command substitutions, so a call behind `2> /dev/null` is seen too.
cat > "$rigTmp/call-trap.sh" <<'RIG_CALL_TRAP'
set -T
trap 'case "$BASH_COMMAND" in *AgentsToolsSessionTokensSessionTokensRollupRows*|*AgentsToolsSpawnedAllRecordsInto*) printf "%s\n" "$BASH_COMMAND" >> "$DBGLOG" ;; esac' DEBUG
RIG_CALL_TRAP
## The wide output run left its rollup cache fresh; the unflagged trace must rebuild to reach the all-records walk.
rm -f "$rigWs/.local/agents/tokens-rollup.rows"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" \
	MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
	MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" AGENTS_LIVENESS_TTL=3600 \
	BASH_ENV="$rigTmp/call-trap.sh" DBGLOG="$rigTmp/wide.calls" \
	bash "$rigFn" --intern-op-session-context-scan magic-tester "${rigWideArgs[@]}" \
	> /dev/null 2> "$rigTmp/wide-calls.err" || :
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" \
	MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
	MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" AGENTS_LIVENESS_TTL=3600 \
	BASH_ENV="$rigTmp/call-trap.sh" DBGLOG="$rigTmp/lean.calls" \
	bash "$rigFn" --intern-op-routine-coworking-session-input-scan magic-tester "$rigItemName" \
	> /dev/null 2> "$rigTmp/lean-calls.err" || :

echo "-- 1. the control: the unflagged scan shows the token, holder and handler lines --"
rigAssert "the unflagged scan succeeded" "$rigWideRc" 0
rigAssert "a tokens-total line is shown" "$( [ "$( rigCount "$rigTmp/wide.out" '^tokens-total: ' )" -gt 0 ] && echo yes || echo no )" yes
rigAssert "a held (by ...) line is shown" "$( [ "$( rigCount "$rigTmp/wide.out" '^held \(by ' )" -gt 0 ] && echo yes || echo no )" yes
rigAssert "a handler-routine line is shown" "$( [ "$( rigCount "$rigTmp/wide.out" '^handler-routine \(resolved\): ' )" -gt 0 ] && echo yes || echo no )" yes

echo "-- 2. the route, traced: the lean scan calls neither the rollup nor the all-records walk --"
rigCalls='(^|[[:space:]])AgentsToolsSessionTokensSessionTokensRollupRows([[:space:]]|$)'
rigAllCalls='(^|[[:space:]])AgentsToolsSpawnedAllRecordsInto([[:space:]]|$)'
rigAssert "control: the trace instrument sees the rollup called by the unflagged scan" \
	"$( [ "$( rigCount "$rigTmp/wide.calls" "$rigCalls" )" -gt 0 ] && echo called || echo none )" called
rigAssert "control: the trace instrument sees the all-records walk called by the unflagged scan" \
	"$( [ "$( rigCount "$rigTmp/wide.calls" "$rigAllCalls" )" -gt 0 ] && echo called || echo none )" called
rigAssert "the coworking scan calls no AgentsToolsSessionTokensSessionTokensRollupRows" "$( rigCount "$rigTmp/lean.calls" "$rigCalls" )" 0
rigAssert "the coworking scan calls no AgentsToolsSpawnedAllRecordsInto" "$( rigCount "$rigTmp/lean.calls" "$rigAllCalls" )" 0

echo "-- 3. only the intended output changes --"
rigAssert "the lean scan succeeded" "$rigLeanRc" 0
rigAssert "it shows no tokens-total line" "$( rigCount "$rigTmp/lean.out" '^tokens-total: ' )" 0
rigAssert "it shows no held (by ...) line" "$( rigCount "$rigTmp/lean.out" '^held \(by ' )" 0
rigAssert "it shows no handler-routine line" "$( rigCount "$rigTmp/lean.out" '^handler-routine \(resolved\): ' )" 0
rigStrippedOut="$( printf '%s\n' "$rigWideOut" | LC_ALL=C grep -v -E '^(tokens-total: |held \(by |handler-routine \(resolved\): )' || : )"
rigAssert "apart from those three line kinds, the output is unchanged" "$rigStrippedOut" "$rigLeanOut"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ROUTINE COWORKING SCAN LEAN CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ROUTINE_COWORKING_SCAN_LEAN: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
