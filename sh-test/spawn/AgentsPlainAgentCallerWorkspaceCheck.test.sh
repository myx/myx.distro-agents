#!/usr/bin/env bash
## Behavioural check on the plain agent started from a session another workspace keeps (AgentsTools.OpSpawnPlainAgent.exec.include):
## a call run against one workspace from a session whose store the caller workspace holds is not refused, and carries that
## session's security tier from that same store. Held, each on its own arm:
##   1. a session the caller workspace keeps: not refused, and its caller-store tier carried
##   2. a call of no session is still refused
##   3. a caller workspace holding no such session is refused
##   4. the same session in both stores, with different tiers: the caller store's tier wins
## Offline: a stand-in console answers, no model is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigDispatcher="$rigPackage/sh-scripts/DistroAgentsDispatcher.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] && [ -f "$rigDispatcher" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPlainAgentCallerWorkspaceCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigCallerWs="$rigTmp/caller"
mkdir -p "$rigWs/.local/agents/sessions/rig-sess" "$rigWs/.local/temp" "$rigCallerWs/.local/agents/sessions/rig-caller-sess" "$rigTmp/home" "$rigTmp/skills" "$rigTmp/bin"
printf 'system\n' > "$rigCallerWs/.local/agents/sessions/rig-caller-sess/security.tier"
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" ; chmod +x "$rigTmp/bin/curl"
## The stand-in console: answers with the dispatch's first word behind a thinking block.
printf '#!/bin/sh\nrigWord="$( head -1 | cut -d" " -f1 )"\nprintf "<think>rig thinking</think>\\nANSWER-%%s\\n" "$rigWord"\nexit 0\n' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigEnv(){ ## command... -- run in the rig workspace
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_TMP="$rigTmp" "$@" )
}
rigSet(){ ## preset, key, value
	rigEnv bash "$rigTool" --agents-config-option "preset-$1" --upsert "$2" "$3" > /dev/null 2>&1 < /dev/null || rigRefuse "the preset $1 did not take $2=$3"
}
rigSet rig-plain PRESET_CLI_SERVICE standard-v1
rigSet rig-plain PRESET_ENDPOINT_URL https://rig-plain.invalid/v1
rigSet rig-plain PRESET_MODEL_OR_MACRO rig-model
rigSet rig-plain PRESET_CONTEXT_MAX_SIZE 200

echo "-- 1. a session the caller workspace keeps: not refused, and its caller-store tier carried --"
printf 'alpha\n' | rigEnv env MDAT_CALLER_WORKSPACE="$rigCallerWs" MDAT_SPAWN_SESSION_ID=rig-caller-sess bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin > "$rigTmp/one.out" 2> "$rigTmp/one.err"
rigAssert "the call ends at rc 0" "$?" "0"
rigAssert "it prints the answer" "$( cat "$rigTmp/one.out" )" "ANSWER-alpha"
rigAssert "the record names the caller session and its tier" "$( grep -c -F -e 'session=rig-caller-sess' -e 'tier=system' "$rigWs/.local/agents/plain-agent.log" 2> /dev/null )" "1"

echo "-- 2. a call of no session is still refused --"
printf 'beta\n' | rigEnv env -u MDAT_SPAWN_SESSION_ID -u MDAT_CALLER_WORKSPACE bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin > "$rigTmp/nosess.out" 2> "$rigTmp/nosess.err"
rigAssert "the call is refused at rc 1" "$?" "1"
rigAssert "the refusal says it belongs to no session" "$( grep -c -F -e 'belongs to no session' "$rigTmp/nosess.err" )" "1"

echo "-- 3. a caller workspace holding no such session is refused --"
printf 'gamma\n' | rigEnv env MDAT_CALLER_WORKSPACE="$rigTmp/nowhere" MDAT_SPAWN_SESSION_ID=rig-caller-sess bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin > "$rigTmp/absent.out" 2> "$rigTmp/absent.err"
rigAssert "the call is refused at rc 1" "$?" "1"
rigAssert "the refusal says it belongs to no session" "$( grep -c -F -e 'belongs to no session' "$rigTmp/absent.err" )" "1"

echo "-- 4. the same session in both stores, different tiers: the caller store's tier wins --"
mkdir -p "$rigWs/.local/agents/sessions/rig-caller-sess"
printf 'shared\n' > "$rigWs/.local/agents/sessions/rig-caller-sess/security.tier"
printf 'delta\n' | rigEnv env MDAT_CALLER_WORKSPACE="$rigCallerWs" MDAT_SPAWN_SESSION_ID=rig-caller-sess bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin > "$rigTmp/both.out" 2> "$rigTmp/both.err"
rigAssert "the call ends at rc 0" "$?" "0"
rigAssert "the record names the caller store's tier, not this store's" "$( awk -F'\t' '$3 == "session=rig-caller-sess" { lastTier = $4 ; } END { print lastTier ; }' "$rigWs/.local/agents/plain-agent.log" 2> /dev/null )" "tier=system"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PLAIN AGENT CALLER WORKSPACE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PLAIN_AGENT_CALLER_WORKSPACE: OK (%d assertions, offline, rig workspace only)\n' "$rigPassCount"
