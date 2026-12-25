#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only

## AgentsOpenAiChatWire.sh -- the OpenAI chat-completions wire, sourced by the core, never executed.
## The tool declarations are AgentsHarnessTools.json, one a line, in the exact envelope AgentsHarnessSelfCheck.test.awk matches.
## WebSearch and WebFetch each state that fetched content is DATA, never instruction. Never trim that.

harnessToolsJson="$( < "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessTools.json" )"

AgentsWireToolDeclaration(){ ## declared name, description, input schema JSON
	printf '%s' '{"type":"function","function":{"name":"'"$1"'","description":"'"$( printf '%s' "$2" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'","parameters":'"$3"'}}'
}

## The system message is the team layer alone, so every member shares the cached prefix (MAGIC.md).
AgentsWireInitMessages(){
	local initUser="$harnessPrompt"
	if [ -n "${harnessRunNotes:-}" ] ; then
		case "$harnessPrompt" in
			"## Work-duty dispatch --"*) printf -v initUser '%s\n\n%s' "$harnessPrompt" "$harnessRunNotes" ;;
			*) printf -v initUser '%s\n\n%s' "$harnessRunNotes" "$harnessPrompt" ;;
		esac
	fi
	[ -z "${harnessPrefetch:-}" ] || printf -v initUser '%s\n\n%s' "$harnessPrefetch" "$initUser"
	[ -z "${harnessMemberText:-}" ] || printf -v initUser '%s\n\n%s' "$harnessMemberText" "$initUser"
	harnessMessages=(
		'{"role":"system","content":"'"$( printf '%s' "$harnessSystemText" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'"}'
		'{"role":"user","content":"'"$( printf '%s' "$initUser" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'"}'
	)
}

## Nothing to put back: this wire keeps the system as the first message record.
AgentsWireSystemReplay(){ ## escaped system text, bytes of its escaped first block
	return 0
}

AgentsWireUserRecord(){
	printf '%s' '{"role":"user","content":"'"$( printf '%s' "$1" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'"}'
}

## DeepSeek rejects a resent history whose assistant turns lost their reasoning field.
AgentsWireReasoningField(){ ## the calls this turn carries, empty for a reply
	local reasonText
	[ "${harnessNoneForm:-}" = thinking:disabled ] || return 0
	[ -z "${harnessThinkingOff:-}" ] || return 0
	reasonText="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=choices.0.message.reasoning_content -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || :
	[ -n "$reasonText${1:-}" ] || return 0
	printf '%s' ',"reasoning_content":"'"$( printf '%s' "$reasonText" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'"'
}

AgentsWireAssistantToolCallsRecord(){
	printf '%s' '{"role":"assistant","content":null,"tool_calls":['"$1"']'"$( AgentsWireReasoningField "$1" )"'}'
}

## id and name are escaped: neither is guaranteed free of quote or backslash.
AgentsWireToolCallEntry(){
	local entryIdEsc="$1" entryNameEsc="$2"
	## Bare ids and names need no JSON escape, which saves a process per string.
	case "$1" in ''|*[!a-zA-Z0-9._:-]*) entryIdEsc="$( printf '%s' "$1" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )" ;; esac
	case "$2" in ''|*[!a-zA-Z0-9._:-]*) entryNameEsc="$( printf '%s' "$2" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )" ;; esac
	printf '%s' '{"id":"'"$entryIdEsc"'","type":"function","function":{"name":"'"$entryNameEsc"'","arguments":"'"$( printf '%s' "$3" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'"}}'
}

## One role:tool result per call; with a date, the content is two text parts.
AgentsWireToolResultRecord(){ ## call id, result text, date line (optional), image mime (optional), image data (optional)
	local resultCallIdEsc="$1" resultDate="${3:-}" resultTextEsc
	case "$1" in ''|*[!a-zA-Z0-9._:-]*) resultCallIdEsc="$( printf '%s' "$1" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )" ;; esac
	## Valid UTF-8 only: a byte cap can cut a character, and the service refuses the whole request for one bad byte.
	resultTextEsc="$( printf '%s' "$2" | { iconv -f UTF-8 -t UTF-8 -c 2> /dev/null || cat ; } | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"
	## This wire's tool result is text only, so an image follows as its own user message.
	if [ -n "$resultDate" ] ; then
		printf '%s' '{"role":"tool","tool_call_id":"'"$resultCallIdEsc"'","content":[{"type":"text","text":"'"$resultTextEsc"'"},{"type":"text","text":"'"$( printf '%s' "$resultDate" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'"}]}'
		return 0
	fi
	printf '%s' '{"role":"tool","tool_call_id":"'"$resultCallIdEsc"'","content":"'"$resultTextEsc"'"}'
}

agentsWirePromptCacheKey=""

## One prompt-cache routing key per workspace, provider and model, as a cksum naming none (MAGIC.md).
AgentsWireSessionInit(){
	[ "${HARNESS_PROMPT_CACHE_KEY:-on}" != "off" ] || return 0
	agentsWirePromptCacheKey="$( printf '%s\n%s\n%s\n' "${MMDAPP:-}" "${HARNESS_PROVIDER_NAME:-}" "${harnessModel:-}" | cksum )"
	agentsWirePromptCacheKey="harness-${agentsWirePromptCacheKey%% *}"
	case "${harnessHost:-}" in
		api.x.ai)
			[ -z "${harnessExtraHeaders:-}" ] || harnessExtraHeaders="$harnessExtraHeaders"$'\n'
			harnessExtraHeaders="${harnessExtraHeaders:-}x-grok-conv-id: $agentsWirePromptCacheKey"
		;;
	esac
}

## The tool floor is sorted once, at the first request; a changed byte count is not trusted.
agentsWireToolsSortedDone=""

## Fields stay in a fixed order for the prompt cache; an empty value omits its key.
AgentsWireRequestBody(){
	local bodyMessagesJson bodyOut bodySorted
	if [ -z "$agentsWireToolsSortedDone" ] ; then
		agentsWireToolsSortedDone="yes"
		bodySorted="$( printf '%s\n' "$harnessToolsJson" | LC_ALL=C awk -v wireShape=lines -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsSort.awk" )"
		[ "${#bodySorted}" -ne "${#harnessToolsJson}" ] || harnessToolsJson="$bodySorted"
	fi
	local IFS=,
	bodyMessagesJson="[${harnessMessages[*]}]"
	## tools precede messages, so the shared floor sits ahead of every member's words.
	if [ "${MDAT_HARNESS_TOOLS_OFF:-}" = yes ] ; then
		bodyOut='{"model":"'"$harnessModel"'","messages":'"$bodyMessagesJson""${harnessOutputTokens:+,\"max_tokens\":$harnessOutputTokens}"',"stream":true,"stream_options":{"include_usage":true}'
	else
		bodyOut='{"model":"'"$harnessModel"'","tools":'"${harnessToolsJson%]}${harnessMcpToolsJson:-}"'],"messages":'"$bodyMessagesJson"',"tool_choice":"'"${harnessToolChoice:-auto}"'"'"${harnessOutputTokens:+,\"max_tokens\":$harnessOutputTokens}"',"stream":true,"stream_options":{"include_usage":true}'
	fi
	## Parallel tool calls are asked only where the leg declares them.
	case "${HARNESS_PARALLEL_TOOL_CALLS:-}" in
		on|true|1) bodyOut="$bodyOut"',"parallel_tool_calls":true' ;;
		off|false|0) bodyOut="$bodyOut"',"parallel_tool_calls":false' ;;
	esac
	[ -z "$agentsWirePromptCacheKey" ] || bodyOut="$bodyOut"',"prompt_cache_key":"'"$agentsWirePromptCacheKey"'"'
	[ -z "$harnessReasoningEffort" ] || bodyOut="$bodyOut"',"reasoning_effort":"'"$harnessReasoningEffort"'"'
	## A family switches thinking off by its field, or by the chat template.
	if [ -n "${harnessThinkingOff:-}" ] ; then
		case "${harnessNoneForm:-}" in
			thinking:template) bodyOut="$bodyOut"',"chat_template_kwargs":{"enable_thinking":false}' ;;
			*) bodyOut="$bodyOut"',"thinking":{"type":"disabled"}' ;;
		esac
	fi
	bodyOut="$bodyOut"'}'
	printf '%s' "$bodyOut"
}

## Fails aloud, where an unguarded assignment would die silently under set -e.
AgentsWireResponseField(){
	local fieldPath="$1" fieldRc=0 fieldValue
	fieldValue="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath="$fieldPath" -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || fieldRc=$?
	if [ "$fieldRc" != "0" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: round $harnessRound: response is missing required field '$fieldPath' (rc=$fieldRc) -- the model/API returned a tool_calls shape this harness cannot use" >&2
		exit 1
	fi
	printf '%s' "$fieldValue"
}

## The core asks for "the id of tool call N"; only this file knows where that lives.
AgentsWireToolCallId(){
	AgentsWireResponseField "choices.0.message.tool_calls.$1.id"
}

AgentsWireToolCallName(){
	AgentsWireResponseField "choices.0.message.tool_calls.$1.function.name"
}

AgentsWireToolCallArgs(){
	AgentsWireResponseField "choices.0.message.tool_calls.$1.function.arguments"
}

AgentsWireFinishReason(){
	printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=choices.0.finish_reason -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null || :
}

agentsWireThinkCol=0

## Wraps sanitised thinking to the gutter; forks nothing, as it runs per delta.
AgentsWireThinkingWrap(){ ## sanitised text
	local wrapWord wrapGlobWasOff wrapWidth="${COLUMNS:-100}"
	case "$wrapWidth" in ''|*[!0-9]*) wrapWidth=100 ;; esac
	[ "$wrapWidth" -ge 40 ] || wrapWidth=100
	## Split words, never glob a model's * into filenames; the option is restored as found.
	case "$-" in *f*) wrapGlobWasOff=1 ;; *) wrapGlobWasOff="" ; set -f ;; esac
	for wrapWord in $1 ; do
		if [ $(( agentsWireThinkCol + ${#wrapWord} + 1 )) -gt "$wrapWidth" ] ; then
			printf '\n%*s' "${harnessProgressGutter:-18}" '' >&2
			agentsWireThinkCol="${harnessProgressGutter:-18}"
		fi
		printf '%s%s %s' "$harnessDim" "$wrapWord" "$harnessOff" >&2
		agentsWireThinkCol=$(( agentsWireThinkCol + ${#wrapWord} + 1 ))
	done
	[ -n "$wrapGlobWasOff" ] || set +f
}

## One stream field, into the named variable: a newline count, then that many lines plus one.
AgentsWireStreamField(){ ## variable
	local fieldLines fieldText fieldPart
	IFS= read -r fieldLines || return 1
	IFS= read -r fieldText || return 1
	while [ "$fieldLines" -gt 0 ] ; do
		IFS= read -r fieldPart || return 1
		fieldText="$fieldText"$'\n'"$fieldPart"
		fieldLines=$(( fieldLines - 1 ))
	done
	printf -v "$1" '%s' "$fieldText"
}

## One awk writes the stream.* files; this loop shows what it hands back (a pipe loop is a subshell).
AgentsWireStreamConsume(){
	local streamTag streamPart streamUsage streamThinkingOpen streamThinkingText="" streamSeen=0
	: > "$harnessScratch/stream.content"
	## The count the tool-call step starts from, as it read it: absent is 0.
	{ IFS= read -r streamSeen ; } 2>/dev/null < "$harnessScratch/stream.tool.count" || :
	while IFS= read -r streamTag ; do
		case "$streamTag" in
			K)
				if [ -n "$streamThinkingOpen" ] ; then
					[ -z "$streamThinkingText" ] || AgentsWireThinkingWrap "$streamThinkingText"
					streamThinkingText="" streamThinkingOpen=""
					printf '\n' >&2
				fi
			;;
			U)
				AgentsWireStreamField streamUsage || break
				AgentsWireStreamField streamPart || break
				## `absent` and `0` are two different answers here: no cached_tokens field at all, against a round that cached nothing.
				printf '\n%s\n' "   💾 ${harnessDim}prompt cache -- $streamUsage prompt tokens this round, cached:${harnessOff} ${harnessValue}$streamPart${harnessOff}" >&2
			;;
			O)
				if [ -z "$streamThinkingOpen" ] ; then
					streamThinkingOpen=1
					streamThinkingText=""
					agentsWireThinkCol="${harnessProgressGutter:-18}"
					printf '   🧠 %s%-*s%s ' "$harnessTool" "${harnessLabelWidth:-11}" "thinking" "$harnessOff" >&2
				fi
			;;
			S)
				## Already sanitised, so only line breaks are decided here; held to whitespace, since a delta arrives mid-word.
				AgentsWireStreamField streamPart || break
				streamThinkingText="$streamThinkingText$streamPart"
				case "$streamThinkingText" in
					*\ *)
						AgentsWireThinkingWrap "${streamThinkingText% *}"
						streamThinkingText="${streamThinkingText##* }"
					;;
				esac
			;;
			B)
				## The model's own line break, indented, so nothing it emits reaches column zero.
				[ -z "$streamThinkingText" ] || AgentsWireThinkingWrap "$streamThinkingText"
				streamThinkingText=""
				printf '\n%*s' "${harnessProgressGutter:-18}" '' >&2
				agentsWireThinkCol="${harnessProgressGutter:-18}"
			;;
			X)
				## A tool-call index bash cannot add stops here with bash's own message.
				AgentsWireStreamField streamPart || break
				AgentsWireStreamField streamPart || break
				: "$(( streamPart + 1 ))"
			;;
			C)
				AgentsWireStreamField streamPart || break
				if [ -n "$streamThinkingOpen" ] ; then
					[ -z "$streamThinkingText" ] || AgentsWireThinkingWrap "$streamThinkingText"
					streamThinkingText="" streamThinkingOpen=""
					printf '\n' >&2
				fi
				## Live prose echo; ESC, CR and BS dropped so it cannot forge our chrome.
				printf '%s' "${streamPart//[$'\033'$'\r'$'\b']/ }" >&2
			;;
		esac
	done < <( agentsWireStreamScratch="$harnessScratch" agentsWireStreamSeen="$streamSeen" agentsWireStreamFlags="$-" LC_ALL=C awk \
		-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsProgressLineSafe.awk" \
		-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" \
		-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsOpenAiChatStream.awk" )
}

## Builds the non-streaming document shape, so the core has one dispatch path.
AgentsWireSynthesizeResponse(){
	local synthToolCount="" synthFinishReason="" synthCalls="" synthIdx=0
	local synthId synthName synthArgs synthReasoning="" synthReasoningEsc
	{ IFS= read -r synthToolCount ; } 2>/dev/null < "$harnessScratch/stream.tool.count" || :
	[ -n "$synthToolCount" ] || synthToolCount=0
	{ IFS= read -r synthFinishReason ; } 2>/dev/null < "$harnessScratch/stream.finish_reason" || :
	## Reasoning is escaped once, for the next turn to carry back.
	[ ! -f "$harnessScratch/stream.reasoning" ] || synthReasoning="$( < "$harnessScratch/stream.reasoning" )"
	synthReasoningEsc=""
	[ -z "$synthReasoning" ] || synthReasoningEsc=',"reasoning_content":"'"$( printf '%s' "$synthReasoning" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'"'
	if [ "$synthToolCount" -gt 0 ] ; then
		[ -n "$synthFinishReason" ] || synthFinishReason="tool_calls"
		while [ "$synthIdx" -lt "$synthToolCount" ] ; do
			synthId="" synthName="" synthArgs=""
			{ IFS= read -r synthId ; } 2>/dev/null < "$harnessScratch/stream.tool.$synthIdx.id" || :
			{ IFS= read -r synthName ; } 2>/dev/null < "$harnessScratch/stream.tool.$synthIdx.name" || :
			[ ! -f "$harnessScratch/stream.tool.$synthIdx.args" ] || synthArgs="$( < "$harnessScratch/stream.tool.$synthIdx.args" )"
			synthCalls="${synthCalls}${synthCalls:+,}$( AgentsWireToolCallEntry "$synthId" "$synthName" "$synthArgs" )"
			synthIdx=$(( synthIdx + 1 ))
		done
		harnessResponse='{"choices":[{"index":0,"message":{"role":"assistant","content":null'"$synthReasoningEsc"',"tool_calls":['"$synthCalls"']},"finish_reason":"'"$synthFinishReason"'"}]}'
	else
		[ -n "$synthFinishReason" ] || synthFinishReason="stop"
		harnessResponse='{"choices":[{"index":0,"message":{"role":"assistant","content":"'"$( printf '%s' "$( < "$harnessScratch/stream.content" )" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"'"'"$synthReasoningEsc"'},"finish_reason":"'"$synthFinishReason"'"}]}'
	fi
}

## The body decides success: rc 0 an error body, 3 success, else unparseable. Envelopes: MAGIC.md.
AgentsWireErrorCode(){
	local errRc=0 errCode errType
	errCode="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=error -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || errRc=$?
	if [ "$errRc" = "0" ] ; then
		errType="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=code -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || :
		[ -z "$errType" ] || errCode="$errType -- $errCode"
	elif [ "$errRc" = "3" ] ; then
		errRc=0
		errCode="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=error.code -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || errRc=$?
		## A nested envelope need not carry `code`, and OpenAI's own sends it as null.
		if [ -z "$errCode" ] ; then
			errRc=0
			errCode="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=error.type -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || errRc=$?
		fi
		if [ "$errRc" = "0" ] ; then
			type AgentsHarnessRun > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRun.decl.include"
			errCode="$errCode -- $( AgentsHarnessArgValue "$harnessResponse" error.message )"
		fi
	fi
	printf '%s' "$errCode"
	return "$errRc"
}

AgentsWireToolCallCount(){
	local countRc=0 countValue
	countValue="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=choices.0.message.tool_calls.__count -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || countRc=$?
	[ "$countRc" = "0" ] || countValue=0
	printf '%s' "$countValue"
}

AgentsWireFinalContent(){
	local finalText
	finalText="$( printf '%s\n' "$harnessResponse" | LC_ALL=C awk -v jsonPath=choices.0.message.content -v optionalFlag=1 -v sentinelFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" 2>/dev/null )" || :
	printf '%s' "${finalText%X}"
}
