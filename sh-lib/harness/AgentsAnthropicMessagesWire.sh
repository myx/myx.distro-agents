#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only

## AgentsAnthropicMessagesWire.sh -- the Anthropic Messages wire adapter, sourced by AgentsUniversalHarness.sh and never executed, as AgentsOpenAiChatWire.sh is.
## It defines the same AgentsWire* names, so the core sources one or the other without knowing which; the contract it meets is recorded in AgentsAnthropicStub.sh.
## The prefix is replayed, never regenerated: `system` is rendered once per leg, `tools` once per process, and an assistant turn goes back as the exact blocks the stream delivered, thinking text and signature included, because a changed byte there is a 400 at replay.

## The cache markers, in two lifetimes: the armed floor (the tool floor's end and the member block's end) asks the hour, and the growing tail keeps the provider's five minutes, so the top-level marker stays plain.
## A ttl 1h block after a 5m one is refused outright. The preset 1h puts the hour on the moving marker too, and 5m puts it on none.
agentsWireCacheControlFloor='{"type":"ephemeral","ttl":"1h"}'
[ "${HARNESS_INPUT_CACHE_TIME:-}" != 5m ] || agentsWireCacheControlFloor='{"type":"ephemeral"}'
agentsWireCacheControl='{"type":"ephemeral"}'
[ "${HARNESS_INPUT_CACHE_TIME:-}" != 1h ] || agentsWireCacheControl='{"type":"ephemeral","ttl":"1h"}'

## The floor is the mirror's rendering of the chat wire's own literal, renamed here with sed, not ${var//}: bash 3.2 substitutes over a string this long slowly enough to stall the start by minutes.
agentsWireToolsJson="$( MDAT_READ_CAP_BYTES="${harnessReadCap:-}" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpMirror.sh" )" || {
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the tool floor did not render for the Anthropic Messages wire -- the mirror's own error is above" >&2
	exit 1
}
agentsWireToolsJson="$( printf '%s\n' "$agentsWireToolsJson" | sed 's/"inputSchema":/"input_schema":/g' )"
## The floor sorted by name, with a cache marker on its last tool: byte for byte one block in every request of every member, ahead of the workspace's MCP tools (AgentsHarnessMcpClient.sh). A sort that changed the byte count is not trusted.
agentsWireToolsSorted="$( printf '%s\n' "$agentsWireToolsJson" | LC_ALL=C awk -v wireShape=array -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsSort.awk" )"
[ "${#agentsWireToolsSorted}" -ne "${#agentsWireToolsJson}" ] || agentsWireToolsJson="$agentsWireToolsSorted"
case "$agentsWireToolsJson" in
	*"}]") agentsWireToolsJson="${agentsWireToolsJson%\}\]}"',"cache_control":'"$agentsWireCacheControlFloor"'}]' ;;
esac
agentsWireSystemJson=""
agentsWireSystemBlocks=""
## The bytes of the escaped first system block, 0 where the system goes as one string: kept in the header of the context, so a resumed leg splits the stored system where it was split.
agentsWireSystemSharedBytes=0

## JSON string body for any text, trailing newlines kept: the escaper is awk, which cannot see a final newline, so a sentinel carries it through and is cut after.
AgentsWireJsonEscape(){ ## raw text
	local escapeOut
	## An id or a tool name carries nothing JSON escapes: choosing that in the shell saves a process per string.
	case "$1" in
		''|*[!a-zA-Z0-9._:-]*) ;;
		*) printf '%s' "$1" ; return 0 ;;
	esac
	escapeOut="$( printf '%sX' "$1" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"
	printf '%s' "${escapeOut%X}"
}

AgentsWireToolDeclaration(){ ## declared name, description, input schema JSON
	printf '%s' '{"name":"'"$1"'","description":"'"$( AgentsWireJsonEscape "$2" )"'","input_schema":'"$3"'}'
}

## `system` is a top-level field on this wire: the team layer only, as one string, rendered once per leg and replayed by AgentsWireRequestBody.
## The first user message carries the member layer and the prefetch (one block, with a marker), then the task.
AgentsWireInitMessages(){
	local initTask="$harnessPrompt" initMember
	## The task block carries the notes of this run alone (its sandbox, its results folder) first, except on a work-duty run: there the dispatch heads the block and the notes come last,
	## so every byte before them is the same on every work-duty run of the member.
	if [ -n "${harnessRunNotes:-}" ] ; then
		case "$harnessPrompt" in
			"## Work-duty dispatch --"*) printf -v initTask '%s\n\n%s' "$harnessPrompt" "$harnessRunNotes" ;;
			*) printf -v initTask '%s\n\n%s' "$harnessRunNotes" "$harnessPrompt" ;;
		esac
	fi
	agentsWireSystemJson="$( AgentsWireJsonEscape "$harnessSystemText" )"
	agentsWireSystemBlocks="" agentsWireSystemSharedBytes=0
	## The member layer, then the prefetch where the run carries one: one block with a marker at its end, caching the member's prefix for every session of that member.
	initMember=""
	if [ -n "${harnessMemberText:-}" ] ; then
		initMember="$harnessMemberText"
		[ -z "${harnessPrefetch:-}" ] || printf -v initMember '%s\n\n%s' "$initMember" "$harnessPrefetch"
	elif [ -n "${harnessPrefetch:-}" ] ; then
		initMember="$harnessPrefetch"
	fi
	if [ -n "$initMember" ] ; then
		harnessMessages=(
			'{"role":"user","content":[{"type":"text","text":"'"$( AgentsWireJsonEscape "$initMember" )"'","cache_control":'"$agentsWireCacheControlFloor"'},{"type":"text","text":"'"$( AgentsWireJsonEscape "$initTask" )"'"}]}'
		)
		return 0
	fi
	harnessMessages=(
		'{"role":"user","content":"'"$( AgentsWireJsonEscape "$initTask" )"'"}'
	)
}

## A resumed leg's system, from the bytes the context kept: the escaped text as it was sent, and the bytes of its escaped first block (0 where it went as one string, and for a context kept before it was written).
## A kept split system goes back as the two blocks it was sent as, never rendered again from the skillset as it is now, so the resumed request is the original byte for byte.
AgentsWireSystemReplay(){ ## escaped system text, bytes of its escaped first block
	## Cut by bytes, by the shell itself: no process.
	local replayFirst replaySecond LC_ALL=C
	agentsWireSystemJson="$1" agentsWireSystemBlocks="" agentsWireSystemSharedBytes=0
	case "${2:-}" in ''|*[!0-9]*|0) return 0 ;; esac
	replayFirst="${1:0:$2}"
	replaySecond="${1:$(( $2 + 4 ))}"
	[ "${1:$2:4}" = '\n\n' ] && [ -n "$replaySecond" ] || return 0
	agentsWireSystemBlocks='[{"type":"text","text":"'"$replayFirst"'","cache_control":'"$agentsWireCacheControlFloor"'},{"type":"text","text":"'"$replaySecond"'"}]'
	agentsWireSystemSharedBytes="$2"
}

AgentsWireUserRecord(){
	printf '%s' '{"role":"user","content":"'"$( AgentsWireJsonEscape "$1" )"'"}'
}

## The whole assistant turn goes back as the stream delivered it, in its own block order, so the core's assembled calls are not used: rebuilt from them, the turn would lose its thinking blocks and the next request 400s.
## Only a block whose tool name the provider broke is built again, from its id, its repaired name and its own input: the API refuses a name carrying the provider's own markup.
AgentsWireAssistantToolCallsRecord(){ ## the core's assembled calls (this wire does not use them), then `<id><TAB><repaired name>` a line
	local recordIdx=0 recordCount=0 recordRaw recordBlocks="" recordId recordName
	if [ -n "${2:-}" ] ; then
		recordCount="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=content.__count -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || recordCount=0
		case "$recordCount" in ''|*[!0-9]*) recordCount=0 ;; esac
	fi
	if [ "$recordCount" -eq 0 ] ; then
		printf '%s' '{"role":"assistant","content":'"$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=content -v readMode=raw -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" )"'}'
		return 0
	fi
	while [ "$recordIdx" -lt "$recordCount" ] ; do
		recordId="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath="content.$recordIdx.id" -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || :
		recordName=""
		[ -z "$recordId" ] || recordName="$( printf '%s\n' "$2" | awk -F'\t' -v wantId="$recordId" '$1 == wantId && ! nameFound { print $2 ; nameFound = 1 ; }' )" || :
		if [ -z "$recordName" ] ; then
			recordRaw="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath="content.$recordIdx" -v readMode=raw -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || :
		else
			recordRaw="$( AgentsWireToolCallEntry "$recordId" "$recordName" "$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath="content.$recordIdx.input" -v readMode=raw -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" )"
		fi
		recordBlocks="${recordBlocks}${recordBlocks:+,}$recordRaw"
		recordIdx=$(( recordIdx + 1 ))
	done
	printf '%s' '{"role":"assistant","content":['"$recordBlocks"']}'
}

## `input` is the call's own JSON object, placed raw; the stream gives none for a call
## that takes no arguments, and that call's input is the empty object.
AgentsWireToolCallEntry(){ ## id, name, input JSON
	[ -n "$3" ] || set -- "$1" "$2" '{}'
	printf '%s' '{"type":"tool_use","id":"'"$( AgentsWireJsonEscape "$1" )"'","name":"'"$( AgentsWireJsonEscape "$2" )"'","input":'"$3"'}'
}

## One user turn per result: consecutive user turns are joined into one by the API, so several results still reach it as one turn with every tool_result first.
## With a date line the tool_result's content is two text parts, the result and the date.
AgentsWireToolResultRecord(){ ## call id, result text, date line (optional), image mime (optional), image data (optional)
	if [ -n "${4:-}" ] && [ -n "${5:-}" ] ; then
		printf '%s' '{"role":"user","content":[{"type":"tool_result","tool_use_id":"'"$( AgentsWireJsonEscape "$1" )"'","content":[{"type":"text","text":"'"$( AgentsWireJsonEscape "$2" )"'"},{"type":"image","source":{"type":"base64","media_type":"'"$4"'","data":"'"$5"'"}}]}]}'
		return 0
	fi
	if [ -n "${3:-}" ] ; then
		printf '%s' '{"role":"user","content":[{"type":"tool_result","tool_use_id":"'"$( AgentsWireJsonEscape "$1" )"'","content":[{"type":"text","text":"'"$( AgentsWireJsonEscape "$2" )"'"},{"type":"text","text":"'"$( AgentsWireJsonEscape "$3" )"'"}]}]}'
		return 0
	fi
	printf '%s' '{"role":"user","content":[{"type":"tool_result","tool_use_id":"'"$( AgentsWireJsonEscape "$1" )"'","content":"'"$( AgentsWireJsonEscape "$2" )"'"}]}'
}

## Appends in a fixed order, for the prompt cache. The top-level cache_control caches the whole prefix up to the last message and moves with it, which keeps a long session cheap.
## Two markers more stand on the prefix a member shares: the end of the floor's tools and the end of the member block. A request of a member carries three, never more than the four the API allows.
## max_tokens is required on this wire, so a stub declaring none is refused rather than given a number nobody chose.
## An empty $harnessReasoningEffort omits output_config entirely, and an empty $harnessToolChoice is `auto`.
## This wire sends no routing key.
AgentsWireSessionInit(){
	return 0
}

AgentsWireRequestBody(){
	local bodyOut
	if [ -z "$harnessOutputTokens" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: this wire requires max_tokens, and the stub declares no HARNESS_OUTPUT_TOKENS_* for the $harnessTier tier -- set it to $harnessModel's own maximum output" >&2
		exit 1
	fi
	bodyOut='{"model":"'"$harnessModel"'","max_tokens":'"$harnessOutputTokens"',"stream":true,"cache_control":'"$agentsWireCacheControl"',"system":'
	if [ -n "$agentsWireSystemBlocks" ] ; then bodyOut="$bodyOut$agentsWireSystemBlocks" ; else bodyOut="$bodyOut"'"'"$agentsWireSystemJson"'"' ; fi
	## A run with no tools (MDAT_HARNESS_TOOLS_OFF=yes, the plain agent) sends no tools and no tool choice.
	[ "${MDAT_HARNESS_TOOLS_OFF:-}" = yes ] || bodyOut="$bodyOut"',"tools":'"${agentsWireToolsJson%]}${harnessMcpToolsJson:-}"'],"tool_choice":{"type":"'"${harnessToolChoice:-auto}"'"}'
	local IFS=,
	bodyOut="$bodyOut"',"messages":'"[${harnessMessages[*]}]"
	[ -z "$harnessReasoningEffort" ] || bodyOut="$bodyOut"',"output_config":{"effort":"'"$harnessReasoningEffort"'"}'
	## The effort none: the thinking off (AgentsHarnessEffortApply).
	[ -z "${harnessThinkingOff:-}" ] || bodyOut="$bodyOut"',"thinking":{"type":"disabled"}'
	printf '%s' "$bodyOut}"
}

## A stated, loud failure in place of the bare set -e kill an unguarded assignment
## produces when the reader's own rc is non-zero. Internal to this adapter.
AgentsWireResponseField(){
	local fieldPath="$1" fieldRc=0 fieldValue
	fieldValue="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath="$fieldPath" -v optionalFlag=1 -v sentinelFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || fieldRc=$?
	if [ "$fieldRc" != "0" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: round $harnessRound: response is missing required field '$fieldPath' (rc=$fieldRc) -- the model/API returned a tool_use shape this harness cannot use" >&2
		exit 1
	fi
	printf '%s' "${fieldValue%X}"
}

AgentsWireToolCallId(){
	AgentsWireResponseField "tool_calls.$1.id"
}

AgentsWireToolCallName(){
	AgentsWireResponseField "tool_calls.$1.name"
}

AgentsWireToolCallArgs(){
	AgentsWireResponseField "tool_calls.$1.arguments"
}

AgentsWireFinishReason(){
	printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=stop_reason -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null || :
}

## One field of this SSE event, trailing newlines kept.
AgentsWireEventField(){ ## event JSON, key path
	local eventValue
	eventValue="$( printf '%s\n' "$1" | LC_ALL=C awk -v jsonPath="$2" -v optionalFlag=1 -v sentinelFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || :
	printf '%s' "${eventValue%X}"
}

## One field of a record from the stream consumer, into $agentsWireField: a line
## holding its count of newlines, then that many lines and one more. Builtins only.
agentsWireField=""
AgentsWireStreamField(){
	local fieldLines fieldPart
	IFS= read -r fieldLines || return 1
	IFS= read -r agentsWireField || return 1
	while [ "$fieldLines" -gt 0 ] ; do
		IFS= read -r fieldPart || return 1
		agentsWireField="$agentsWireField"$'\n'"$fieldPart"
		fieldLines=$(( fieldLines - 1 ))
	done
}

## Reads SSE off stdin and, on `message_stop`, leaves this round's blocks in $harnessScratch for AgentsWireSynthesizeResponse.
## One awk, AgentsAnthropicMessagesStream.awk, reads the whole stream and writes every stream.* file; this loop only shows what it hands back, in the order it arrives.
AgentsWireStreamConsume(){
	local streamTag blockSeen=0 usagePrompt usageRead blockIndex usageInput usageWrite usageOutput
	: > "$harnessScratch/stream.content"
	## The count the block step starts from, as it read it: absent is 0.
	{ IFS= read -r blockSeen ; } 2> /dev/null < "$harnessScratch/stream.block.count" || :
	while IFS= read -r streamTag ; do
		case "$streamTag" in
			H)
				printf '   🧠 %s%s%s\n' "$harnessTool" "thinking" "$harnessOff" >&2
			;;
			C)
				AgentsWireStreamField || break
				## Live prose echo; ESC, CR and BS dropped so it cannot forge our chrome.
				printf '%s' "${agentsWireField//[$'\033'$'\r'$'\b']/ }" >&2
			;;
			M)
				AgentsWireStreamField || break
				usagePrompt="$agentsWireField"
				AgentsWireStreamField || break
				usageRead="$agentsWireField"
				AgentsWireStreamField || break
				## Every prompt token this round, whichever of the three counts it landed in.
				printf '\n%s\n' "   💾 ${harnessDim}prompt cache -- $usagePrompt prompt tokens this round, cached:${harnessOff} ${harnessValue}${usageRead:-absent}${harnessOff}${harnessDim}, written: ${agentsWireField:-absent}${harnessOff}" >&2
				## Round 1 says what became of the shared prefix: read from the cache, written for the next session, or neither (under the model's minimum, or its markers not honoured).
				## Round 1 of a leg is the run's first and the first after each rewind, restart or wake, so the last such line is the cache's figure at the run's last wake.
				if [ "${harnessLegRound:-${harnessRound:-0}}" = "1" ] ; then
					if [ "${usageRead:-0}" -gt 0 ] 2>/dev/null ; then
						printf '%s\n' "   💾 ${harnessDim}shared prefix -- round 1 read ${usageRead} tokens from the cache${harnessOff}" >&2
					elif [ "${agentsWireField:-0}" -gt 0 ] 2>/dev/null ; then
						printf '%s\n' "   💾 ${harnessDim}shared prefix -- round 1 wrote ${agentsWireField} tokens to the cache for the next session${harnessOff}" >&2
					else
						printf '%s\n' "   💾 ${harnessDim}shared prefix -- round 1 cached nothing: the prefix is under the model's minimum, or its markers were not honoured${harnessOff}" >&2
					fi
				fi
			;;
			X)
				## The stream awk found a value bash's own arithmetic refuses and stopped there: repeating that step stops this loop exactly where, and with exactly the message, it always did.
				AgentsWireStreamField || break
				case "$agentsWireField" in
					count)
						AgentsWireStreamField || break
						blockIndex="$agentsWireField"
						: "$(( blockIndex + 1 ))"
					;;
					usage)
						AgentsWireStreamField || break
						usageInput="$agentsWireField"
						AgentsWireStreamField || break
						usageWrite="$agentsWireField"
						AgentsWireStreamField || break
						usageRead="$agentsWireField"
						AgentsWireStreamField || break
						usageOutput="$agentsWireField"
						usagePrompt=$(( ${usageInput:-0} + ${usageWrite:-0} + ${usageRead:-0} ))
						: "$(( usagePrompt + ${usageOutput:-0} ))"
					;;
				esac
			;;
		esac
	done < <( agentsWireStreamScratch="$harnessScratch" agentsWireStreamSeen="$blockSeen" agentsWireStreamFlags="$-" LC_ALL=C awk \
		-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" \
		-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsAnthropicMessagesStream.awk" )
}

## Builds this adapter's own response document: the assistant `content` exactly as it will be replayed, the stop reason, the answer text, and the calls indexed the way the core asks for them.
## File contents are read with a sentinel, because a `$( )` that drops a thinking block's trailing newline breaks its signature.
AgentsWireSynthesizeResponse(){
	local synthCount=0 synthIdx=0 synthType synthBlocks="" synthCalls="" synthText="" synthBlock
	local synthThinking synthSignature synthPart synthInput synthId synthName synthStop="" synthRaw
	{ IFS= read -r synthCount ; } 2> /dev/null < "$harnessScratch/stream.block.count" || :
	while [ "$synthIdx" -lt "${synthCount:-0}" ] 2>/dev/null ; do
		{ IFS= read -r synthType ; } 2> /dev/null < "$harnessScratch/stream.block.$synthIdx.type" || :
		synthBlock=""
		case "$synthType" in
			thinking)
				## Read whole by the shell, trailing newlines kept; an absent file reads as empty.
				synthThinking="" synthSignature=""
				{ IFS= read -r -d '' synthThinking < "$harnessScratch/stream.block.$synthIdx.thinking" ; } 2>/dev/null || :
				{ IFS= read -r -d '' synthSignature < "$harnessScratch/stream.block.$synthIdx.signature" ; } 2>/dev/null || :
				synthBlock='{"type":"thinking","thinking":"'"$( AgentsWireJsonEscape "$synthThinking" )"'","signature":"'"$( AgentsWireJsonEscape "$synthSignature" )"'"}'
			;;
			text)
				## An empty text block is refused on replay, so it is not carried.
				synthPart=""
				{ IFS= read -r -d '' synthPart < "$harnessScratch/stream.block.$synthIdx.text" ; } 2>/dev/null || :
				synthText="$synthText$synthPart"
				[ -z "$synthPart" ] || synthBlock='{"type":"text","text":"'"$( AgentsWireJsonEscape "$synthPart" )"'"}'
			;;
			tool_use)
				synthInput=""
[ ! -f "$harnessScratch/stream.block.$synthIdx.json" ] || synthInput="$(< "$harnessScratch/stream.block.$synthIdx.json")"
				[ -n "$synthInput" ] || synthInput='{}'
				synthRaw="$(< "$harnessScratch/stream.block.$synthIdx.raw")"
				synthId="$( AgentsWireEventField "$synthRaw" id )"
				synthName="$( AgentsWireEventField "$synthRaw" name )"
				synthBlock="$( AgentsWireToolCallEntry "$synthId" "$synthName" "$synthInput" )"
				synthCalls="${synthCalls}${synthCalls:+,}"'{"id":"'"$( AgentsWireJsonEscape "$synthId" )"'","name":"'"$( AgentsWireJsonEscape "$synthName" )"'","arguments":"'"$( AgentsWireJsonEscape "$synthInput" )"'"}'
			;;
			*)
				## redacted_thinking and anything newer arrive whole in their start event.
				synthBlock="$(< "$harnessScratch/stream.block.$synthIdx.raw")"
			;;
		esac
		[ -z "$synthBlock" ] || synthBlocks="${synthBlocks}${synthBlocks:+,}$synthBlock"
		synthIdx=$(( synthIdx + 1 ))
	done
	{ IFS= read -r synthStop ; } 2> /dev/null < "$harnessScratch/stream.finish_reason" || :
	harnessResponse='{"content":['"$synthBlocks"'],"stop_reason":"'"$synthStop"'","text":"'"$( AgentsWireJsonEscape "$synthText" )"'","tool_calls":['"$synthCalls"']}'
}

## The body decides success or failure, never curl's exit status: this wire's error envelope is {"type":"error","error":{"type":...,"message":...}}, and a synthesized document carries no `error` at all.
## Prints the code and returns: 0 an error body, 3 the success case, anything else unparseable.
AgentsWireErrorCode(){
	local errRc=0 errType
	errType="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=error.type -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || errRc=$?
	if [ "$errRc" = "0" ] ; then
		type AgentsHarnessRun > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRun.decl.include"
		errType="$errType -- $( AgentsHarnessArgValue "$harnessResponse" error.message )"
	fi
	printf '%s' "$errType"
	return "$errRc"
}

AgentsWireToolCallCount(){
	local countRc=0 countValue
	countValue="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=tool_calls.__count -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || countRc=$?
	[ "$countRc" = "0" ] || countValue=0
	printf '%s' "$countValue"
}

AgentsWireFinalContent(){
	AgentsWireEventField "$harnessResponse" text
}
