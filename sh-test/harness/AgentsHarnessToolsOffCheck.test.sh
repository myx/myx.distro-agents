#!/usr/bin/env bash
## Behavioural check on a run with no tools (MDAT_HARNESS_TOOLS_OFF=yes), the switch the plain agent starts with: its request carries no
## tools and no tool choice, and every other request is the body it was. Held:
##   1. the chat wire's body with the switch holds no tools key and no tool_choice key, and still parses, its messages and model kept
##   2. control: the same body without the switch holds both, so the instrument sees the difference
##   3. the messages wire and the harness read the same switch: the first sends no tools under it, the second starts no MCP server
## Red before the change: the switch is read nowhere, so the body with it holds the tools.
## Offline: the builders are called directly; nothing opens a socket.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigHere/harness/AgentsOpenAiChatWire.sh" ] || rigRefuse "the chat wire is not in the package"
rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 )) ; fi
}
rigBody(){ ## the switch value or empty -- one chat request body
	(
		set -u
		harnessHere="$rigHere" harnessWire=OpenAiChat harnessDim="" harnessTool="" harnessOff="" harnessValue="" harnessWarn="" harnessBad="" harnessSelfName=rig
		. "$rigHere/harness/AgentsOpenAiChatWire.sh"
		harnessModel=rig-model harnessOutputTokens=64 harnessReasoningEffort="" harnessThinkingOff="" harnessNoneForm=""
		harnessMessages=( '{"role":"user","content":"RIG-TASK"}' )
		harnessMcpToolsJson="" agentsWireToolsSortedDone=yes agentsWirePromptCacheKey="" harnessToolChoice=""
		MDAT_HARNESS_TOOLS_OFF="$1" AgentsWireRequestBody
	)
}
rigField(){ ## body, dot path -- the value, absent, or corrupt
	local fieldRc=0 fieldValue
	fieldValue="$( printf '%s\n' "$1" | LC_ALL=C awk -v path="$2" -v optional=1 -v sentinel=1 -f "$rigHere/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || fieldRc=$?
	[ "$fieldRc" = 0 ] || { [ "$fieldRc" = 3 ] && printf absent || printf corrupt ; return 0 ; }
	printf '%s' "${fieldValue%X}"
}
echo "-- 1. a body with the switch --"
rigOff="$( rigBody yes )"
rigAssert "no tools key and no tool_choice key" "$( rigField "$rigOff" tools ):$( rigField "$rigOff" tool_choice )" "absent:absent"
rigAssert "and it parses, its model and its message kept" "$( rigField "$rigOff" model ):$( rigField "$rigOff" messages.0.content )" "rig-model:RIG-TASK"
echo "-- 2. control: the same body without it --"
rigOn="$( rigBody "" )"
rigAssert "control: the tool choice is there" "$( rigField "$rigOn" tool_choice )" "auto"
rigAssert "control: so is the tools key" "$( case "$rigOn" in (*'"tools":['*) printf present ;; (*) printf absent ;; esac )" "present"
echo "-- 3. the messages wire and the harness read the same switch --"
rigAssert "the messages wire sends no tools under it" "$( LC_ALL=C grep -c 'MDAT_HARNESS_TOOLS_OFF:-}" = yes ] || bodyOut=' "$rigHere/harness/AgentsAnthropicMessagesWire.sh" )" 1
rigAssert "the harness starts no MCP server under it" "$( LC_ALL=C grep -c 'MDAT_HARNESS_TOOLS_OFF:-}" != yes ] || harnessMcpServers=()' "$rigHere/harness/AgentsUniversalHarness.sh" )" 1
rigAssert "and still loads its wire: the switch never clears harnessNeedsMcp" "$( LC_ALL=C grep -c 'MDAT_HARNESS_TOOLS_OFF:-}" != yes ] .*harnessNeedsMcp=' "$rigHere/harness/AgentsUniversalHarness.sh" )" 0
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS TOOLS OFF CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_TOOLS_OFF: OK (%d assertions, offline)\n' "$rigPassCount"
