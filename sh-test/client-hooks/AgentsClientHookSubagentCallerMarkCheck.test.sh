#!/usr/bin/env bash
## The PreToolUse hook client-hooks/subagent-caller-mark.sh, run as a *-native client runs it, with a payload on stdin:
##   1. a call made inside a subagent gets `caller_agent_id` added to its tool input, every other field kept as it was,
##      the text of the fields holding quotes, braces and brackets included
##   2. a call of the main session, which has no agent_id, gets no answer and so no change
##   3. an agent_id that sits inside the tool input, not at the top of the payload, names no agent: no answer
##   4. an empty tool input gets the id alone
##   5. an id that is no bare name gets no answer
##   6. the hook is wired as a native PreToolUse entry for the myx.distro tools, and keyed for the verifier
##   7. control: a copy of the hook with no reader beside it gives no answer, exits 1 and names the reader, so a silent hook cannot pass 1
## Offline: the hook runs as the package holds it, with no MDLT_ORIGIN. AgentsClaudeSettingsHooksCheck runs it as installed.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigHook="$rigHere/client-hooks/subagent-caller-mark.sh"
[ -f "$rigHook" ] || { echo "⛔ ERROR: the hook is not at the origin this workspace resolves: $rigHook -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsClientHookSubagentCallerMarkCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
cp "$rigHook" "$rigTmp/subagent-caller-mark.sh" || exit 1

rigPass=0 rigFail=0
## Every payload with braces is built in a variable: a literal {a,b} inside "$( )" is brace-expanded by bash 3.2 into several words.
rigAssert(){ ## what is asserted, got, want
	[ "$#" -eq 3 ] || { rigFail=$(( rigFail + 1 )) ; printf '  FAIL  %s\n        the assertion took %s arguments, not 3\n' "$1" "$#" ; return 0 ; }
	if [ "$2" = "$3" ] ; then rigPass=$(( rigPass + 1 )) ; else rigFail=$(( rigFail + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; fi
}
rigRun(){ ## payload
	printf '%s' "$1" | env -u MDLT_ORIGIN -u MMDAPP bash "$rigHook"
}
rigOpen='{"hookEventName":"PreToolUse","hook_event_name":"PreToolUse","session_id":"s-1","tool_name":"mcp__myx_distro__PostHandback",'
rigWrap='{"hookSpecificOutput":{"hookEventName":"PreToolUse","updatedInput":'

echo "-- 1. a call inside a subagent gets the id, and keeps its fields --"
rigInput='{"outcome":"done } with \"quotes\" and {braces} [x]","checklist_pending_count":0}'
rigWant="${rigWrap}{\"outcome\":\"done } with \\\"quotes\\\" and {braces} [x]\",\"checklist_pending_count\":0,\"caller_agent_id\":\"agent-ab12\"}}}"
rigAssert "the input with the id added" "$( rigRun "${rigOpen}\"agent_id\":\"agent-ab12\",\"agent_type\":\"general-purpose\",\"tool_input\":$rigInput,\"tool_use_id\":\"toolu_1\"}" )" "$rigWant"
rigAssert "the same with the agent_id after the tool input" "$( rigRun "${rigOpen}\"tool_input\":$rigInput,\"agent_id\":\"agent-ab12\"}" )" "$rigWant"

echo "-- 2. a call of the main session gets no answer --"
rigAssert "no agent_id, no answer" "$( rigRun "${rigOpen}\"tool_input\":$rigInput}" )" ""

echo "-- 3. an agent_id inside the tool input names no agent --"
rigText='{"outcome":"the \"agent_id\":\"x\" field","findings":{"agent_id":"agent-zz"}}'
rigPayload="${rigOpen}\"tool_input\":$rigText}"
rigAssert "the text of the call, not the payload, holds it" "$( rigRun "$rigPayload" )" ""

echo "-- 4. an empty tool input gets the id alone --"
rigAssert "empty input" "$( rigRun "${rigOpen}\"agent_id\":\"agent-ab12\",\"tool_input\":{}}" )" "${rigWrap}{\"caller_agent_id\":\"agent-ab12\"}}}"
rigAssert "empty input with space" "$( rigRun "${rigOpen}\"agent_id\":\"agent-ab12\",\"tool_input\": { }}" )" "${rigWrap}{\"caller_agent_id\":\"agent-ab12\"}}}"

echo "-- 5. an id that is no bare name gets no answer --"
rigAssert "a path as the id" "$( rigRun "${rigOpen}\"agent_id\":\"../x\",\"tool_input\":$rigInput}" )" ""

echo "-- 6. the wiring --"
rigRecords="$( . "$rigHere/client/AgentsTools.ClientToolPolicy.decl.include" && AgentsToolsClientToolPolicyHookRecords )"
rigAssert "one native PreToolUse record for the myx.distro tools" "$( printf '%s\n' "$rigRecords" | grep -cF "PreToolUse$( printf '\t' )native$( printf '\t' ).claude/hooks/subagent-caller-mark.sh$( printf '\t' )mcp__myx_distro__.*$( printf '\t' )subagent-caller-mark.sh" )" "1"
rigKeys="$( . "$rigHere/client/AgentsTools.ClientToolPolicy.decl.include" && AgentsToolsClientToolPolicyHookKeys )"
rigAssert "the verifier key" "$( printf '%s\n' "$rigKeys" | grep -cxF '.claude/hooks/subagent-caller-mark.sh' )" "1"

echo "-- 7. control: a hook with no reader beside it says so --"
rigStatus=0
rigOut="$( printf '%s' "${rigOpen}\"agent_id\":\"agent-ab12\",\"tool_input\":$rigInput}" | bash "$rigTmp/subagent-caller-mark.sh" 2> "$rigTmp/err" )" || rigStatus=$?
rigAssert "no answer, exit 2 so the call is blocked, the reader named" "$rigOut:$rigStatus:$( grep -c 'reader subagent-caller-mark.awk' "$rigTmp/err" )" ":2:1"

echo "-- 8. the key is the hook's own: a call that already carries it is denied --"
rigDenied='"permissionDecision":"deny"'
rigForged='{"outcome":"x","caller_agent_id":"agent-zz"}'
rigPayload="${rigOpen}\"tool_input\":$rigForged}"
rigAssert "from the main session" "$( rigRun "$rigPayload" | grep -c -F -- "$rigDenied" )" "1"
rigAssert "from a subagent" "$( rigRun "${rigOpen}\"agent_id\":\"agent-ab12\",\"tool_input\":{\"caller_agent_id\":\"agent-zz\"}}" | grep -c -F -- "$rigDenied" )" "1"
rigAssert "control: the name inside a text value is no key" "$( rigRun "${rigOpen}\"tool_input\":{\"outcome\":\"about caller_agent_id\"}}" )" ""

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ CLIENT HOOK SUBAGENT CALLER MARK CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'CLIENT_HOOK_SUBAGENT_CALLER_MARK: OK (%d assertions, offline)\n' "$rigPass"
