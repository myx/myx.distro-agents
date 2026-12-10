#!/usr/bin/env bash
## AgentsUniversalHarness.sh -- the universal tool-calling harness: all the logic, no provider specifics.
## A provider stub sets HARNESS_* and execs it. AgentsHarnessSelfCheck and AgentsHarnessContainmentCheck
## find code here by exact spellings, so a rename changes both. Design decisions: MAGIC.md.
set -e

## A PATH with no `bash` gains this bash's directory at its END, so nothing is ever shadowed.
case "$BASH" in /*/bash) command -v bash > /dev/null 2>&1 || { PATH="${PATH:+$PATH:}${BASH%/*}" ; export PATH ; } ;; esac

## A bare name: ASCII letters and digits, enumerated, because a bracket range answers by the host's collation.
harnessBareChars="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

## The git guard goes on PATH before any server starts, so every child and its shells meet it.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitWrite.include" || exit 1
AgentsToolsGitGuardPath "${MMDAPP:-}"

## Also the leg `universal`, run with no stub: each value is filled only where empty, so a stub wins.
HARNESS_PROVIDER_NAME="${HARNESS_PROVIDER_NAME:-Universal}"
HARNESS_SELF_NAME="${HARNESS_SELF_NAME:-AgentsUniversalHarness.sh}"
HARNESS_CREDENTIAL_NAMES="${HARNESS_CREDENTIAL_NAMES:-ANTHROPIC_API_KEY OPENAI_API_KEY}"
HARNESS_TOKEN_LIGHT="${HARNESS_TOKEN_LIGHT:-${ANTHROPIC_API_KEY:-${OPENAI_API_KEY:-}}}"
HARNESS_TOKEN_MAIN="${HARNESS_TOKEN_MAIN:-${ANTHROPIC_API_KEY:-${OPENAI_API_KEY:-}}}"
export HARNESS_PROVIDER_NAME HARNESS_SELF_NAME HARNESS_CREDENTIAL_NAMES HARNESS_TOKEN_LIGHT HARNESS_TOKEN_MAIN

## Set before the HARNESS_* validation below, whose own messages use these.
harnessDim=""
harnessTool=""
harnessValue=""
harnessWarn=""
harnessBad=""
harnessOff=""
if [ -t 2 ] && [ -z "${NO_COLOR:-}" ] && [ -n "${TERM-}" ] && [ "$TERM" != dumb ] && [ "$( tput colors 2>/dev/null )" -ge 8 ] 2>/dev/null ; then
	harnessDim=$'\033[2m'
	harnessTool=$'\033[1;36m'
	harnessValue=$'\033[32m'
	harnessWarn=$'\033[1;33m'
	harnessBad=$'\033[1;31m'
	harnessOff=$'\033[0m'
fi

## COLUMNS is not inherited by an exec'd script, and the awk renderers read it from ENVIRON.
if [ -z "${COLUMNS:-}" ] && [ -t 2 ] ; then
	COLUMNS="$( tput cols 2>/dev/null )" || :
fi
case "${COLUMNS:-}" in ''|*[!0123456789]*) COLUMNS=100 ;; esac
[ "$COLUMNS" -ge 40 ] || COLUMNS=100
export COLUMNS

## The progress gutter: 3 spaces, a 2-column emoji, a space, the label, a space. The wire reads it too.
harnessLabelWidth=11
harnessProgressGutter=$(( 3 + 2 + 1 + harnessLabelWidth + 1 ))
export harnessProgressGutter

## Markdown renders only to a terminal on STDOUT: piped, that stream is the result and stays plain.
harnessMarkdownFilter=""
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] ; then
	harnessMarkdownFilter="$( myx.common which lib/catMarkdown 2>/dev/null )" || :
	[ -n "$harnessMarkdownFilter" ] && [ -x "$harnessMarkdownFilter" ] || harnessMarkdownFilter=""
fi

## A window title cannot be read back, so the restore writes the host name it carried.
harnessTitleActive=""
harnessStatusRows=""
harnessHostName=""
if [ -t 2 ] && [ -n "${TERM-}" ] && [ "$TERM" != dumb ] ; then
	harnessTitleActive=1
	harnessHostName="$( uname -n )"
fi

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessDisplay.include"

## Checked rather than trusted: a missing one otherwise fails silently and far away.
harnessEndpoint="${HARNESS_ENDPOINT:-}"
harnessHost="${HARNESS_HOST:-}"
harnessWire="${HARNESS_WIRE:-}"
## A preset's endpoint is a base URL, whose ending picks the wire, or a whole request URL used as is.
if [ -n "${HARNESS_ENDPOINT_URL:-}" ] ; then
	harnessEndpointUrl="${HARNESS_ENDPOINT_URL%/}"
	case "$harnessEndpointUrl" in
		*/v1/chat/completions|*/chat/completions|*/v1/messages|*/messages)
			harnessEndpoint="$harnessEndpointUrl"
		;;
		*/anthropic)
			harnessEndpoint="$harnessEndpointUrl/v1/messages"
			harnessWire="AnthropicMessages"
		;;
		*/v1)
			harnessEndpoint="$harnessEndpointUrl/chat/completions"
			harnessWire="OpenAiChat"
		;;
		*)
			case "${harnessWire:-OpenAiChat}" in
				AnthropicMessages) harnessEndpoint="$harnessEndpointUrl/v1/messages" ;;
				*) harnessEndpoint="$harnessEndpointUrl/v1/chat/completions" ; harnessWire="OpenAiChat" ;;
			esac
		;;
	esac
	harnessHost="${harnessEndpoint#*://}"
	harnessHost="${harnessHost%%/*}"
fi

## --intern-tool, first argument only: one served tool runs here, with no provider and no model.
harnessToolOnly=""
harnessToolOnlyName=""
harnessServedWaitBound=""
## --intern-checklist-place prints where this session's checklist would be kept, and writes nothing.
harnessPlaceOnly=""
if [ "${1:-}" = --intern-checklist-place ] ; then
	harnessPlaceOnly=1
	set -- --intern-tool CheckList
fi
## The Read and Skill byte caps, stated once in the include; a served one stays under the client's limit.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReadCap.include"
harnessReadCap="$agentsReadCapWire"
harnessWebAllowDefaults="https://wikipedia.org/ https://freebsd.org/"
if [ "${1:-}" = --intern-tool ] ; then
	if [ -z "${2:-}" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: --intern-tool: tool name required" >&2
		exit 1
	fi
	harnessToolOnly=1
	harnessToolOnlyName="$2"
	## Read once and unset, so no child this harness starts can overwrite the caller's head or image file.
	harnessHeadFile="${MDAT_MCP_RESULT_HEAD_FILE:-}" ; unset MDAT_MCP_RESULT_HEAD_FILE
	harnessImageFile="${MDAT_MCP_RESULT_IMAGE_FILE:-}" ; unset MDAT_MCP_RESULT_IMAGE_FILE
	harnessReadCap="$agentsReadCapMcp"
	## A served Wait's bound, under a native client's ~1800s cutoff; unset so no child inherits it.
	harnessServedWaitBound="${MDAT_MCP_WAIT_SERVED_BOUND:-${MDAT_MCP_WAIT_BOUND:-1700}}" ; unset MDAT_MCP_WAIT_SERVED_BOUND
	case "$harnessServedWaitBound" in ''|*[!0123456789]*) harnessServedWaitBound=1700 ;; esac
	shift 2
	## A wire is still needed: the MCP resource tools and ToolSearch declare through it.
	harnessWire="${harnessWire:-OpenAiChat}"
fi

harnessMissing=""
[ -n "$HARNESS_PROVIDER_NAME" ]    || harnessMissing="$harnessMissing HARNESS_PROVIDER_NAME"
[ -n "$harnessEndpoint" ]        || harnessMissing="$harnessMissing HARNESS_ENDPOINT"
[ -n "$harnessHost" ]            || harnessMissing="$harnessMissing HARNESS_HOST"
[ -n "$harnessWire" ]            || harnessMissing="$harnessMissing HARNESS_WIRE"
[ -n "$HARNESS_CREDENTIAL_NAMES" ] || harnessMissing="$harnessMissing HARNESS_CREDENTIAL_NAMES"
[ -n "${HARNESS_MODEL_LIGHT:-}" ] || harnessMissing="$harnessMissing HARNESS_MODEL_LIGHT"
[ -n "${HARNESS_MODEL_MAIN:-}" ]  || harnessMissing="$harnessMissing HARNESS_MODEL_MAIN"
if [ -n "$harnessMissing" ] && [ -z "$harnessToolOnly" ] ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: a value this run needs is not set. A thin stub sets these and execs the core; run as the universal type, the preset supplies them. Not set:$harnessMissing" >&2
	exit 1
fi

## Becomes a path segment below, so it is gated by explicit character enumeration.
case "$harnessWire" in
	''|.|..|*[!"$harnessBareChars"]*)
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_WIRE is not a bare wire name: $harnessWire" >&2
		exit 1
	;;
esac

case "$HARNESS_TOKEN_EXCHANGE" in
	.|..|*[!"$harnessBareChars"]*)
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_TOKEN_EXCHANGE is not a bare exchange name: $HARNESS_TOKEN_EXCHANGE" >&2
		exit 1
	;;
esac

## Checked here: curl sends a header verbatim, and a malformed one reads as an auth failure.
harnessExtraHeaders="${HARNESS_EXTRA_HEADERS:-}"
if [ -n "$harnessExtraHeaders" ] ; then
	while IFS= read -r harnessHeaderLine ; do
		case "$harnessHeaderLine" in
			''|*$'\r'*)
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_EXTRA_HEADERS holds an empty line, or one carrying a carriage return -- a trailing newline on the declared value leaves an empty last line, and is the usual cause" >&2
				exit 1
			;;
			:*)
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_EXTRA_HEADERS holds a line whose field name is empty: $harnessHeaderLine" >&2
				exit 1
			;;
			*:*) ;;
			*)
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_EXTRA_HEADERS holds a line with no colon: $harnessHeaderLine" >&2
				exit 1
			;;
		esac
	done <<< "$harnessExtraHeaders"
fi

harnessTier="normal"
harnessAccessRoots=()
harnessWriteAccessRoots=()
harnessSessionId=""
harnessAgent=""
harnessAgentMissing=""
harnessMcpServers=()
harnessContextFile=""
harnessFromContext=""
## The start arguments, whole: a duty restarts in place with them on newer code.
harnessStartArgv=( "$@" ) harnessStartSelf="$0"
## The root flags as given, in their order: each call of a batch is made with them (AgentsHarnessBatchCall).
harnessRootFlags=()
while [ $# -gt 0 ] ; do
	case "$1" in
		--tier)
			case "${2:-}" in
				light|normal|heavy) harnessTier="$2" ;;
				*)
					echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: --tier must be light, normal or heavy, got: ${2:-<none>}" >&2
					exit 1
				;;
			esac
			shift 2
		;;
		--access-read-root)
			if [ -z "${2:-}" ] ; then
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: $1: value required" >&2
				exit 1
			fi
			harnessAccessRoots+=( "$2" )
			harnessRootFlags+=( "$1" "$2" )
			shift 2
		;;
		--access-write-root|--access-root)
			## A write root is readable by definition, so it joins both sets; --access-root is its alias, which is that flag's original read+write meaning.
			if [ -z "${2:-}" ] ; then
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: $1: value required" >&2
				exit 1
			fi
			harnessWriteAccessRoots+=( "$2" )
			harnessAccessRoots+=( "$2" )
			harnessRootFlags+=( "$1" "$2" )
			shift 2
		;;
		--mcp-server)
			## Naming any replaces the workspace default set with exactly these.
			if [ -z "${2:-}" ] ; then
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: --mcp-server: value required" >&2
				exit 1
			fi
			harnessMcpServers+=( "$2" )
			shift 2
		;;
		--session-id)
			## A value is required and nothing more: the uuid contract is the minter's.
			if [ -z "${2:-}" ] ; then
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: --session-id: value required" >&2
				exit 1
			fi
			harnessSessionId="$2"
			shift 2
		;;
		--context)
			## A value is required and nothing more: the batch wrote the file, and it is read below.
			if [ -z "${2:-}" ] ; then
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: --context: value required" >&2
				exit 1
			fi
			harnessContextFile="$2"
			shift 2
		;;
		--agent)
			## Becomes a path segment fed to cd, so '.' and '..' are rejected outright.
			case "${2:-}" in
				''|.|..|*[!"$harnessBareChars"._-]*)
					echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: --agent is not a bare member name: ${2:-<none>}" >&2
					exit 1
				;;
			esac
			harnessAgent="$2"
			shift 2
		;;
		--)
			shift
			break
		;;
		*)
			break
		;;
	esac
done

harnessServedSkillset="${MDAT_SKILLSET_ROOT:-}"
type AgentsToolsSkillsetRootInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.Root.include"
[ -z "${MMDAPP:-}" ] || AgentsToolsSkillsetRootInto harnessServedSkillset "$MMDAPP"
## A member set up only in another workspace is found in the machine's index, and exported.
harnessBringAgent="$harnessAgent"
[ -n "$harnessBringAgent" ] || [ -z "$harnessToolOnly" ] || harnessBringAgent="${MDAT_SPAWN_AGENT:-${MDAT_TEAM_MEMBER:-}}"
if [ -n "$harnessBringAgent" ] && [ ! -r "$harnessServedSkillset/$harnessBringAgent/$harnessBringAgent.basic.md" ] ; then
	type AgentsToolsMemberSkillsetBring > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.include"
	harnessBrought="$( AgentsToolsMemberSkillsetBring "$harnessBringAgent" --agent 2> /dev/null )" || :
	[ -z "$harnessBrought" ] || { harnessServedSkillset="${harnessBrought%%$'\t'*}" ; export MDAT_SKILLSET_ROOT="$harnessServedSkillset" ; }
fi
## A served call names no --agent: resolved on every call, empty where not in the skillset.
if [ -n "$harnessToolOnly" ] && [ -z "$harnessAgent" ] ; then
	## Else magic-coordinator; TaskStop reads this same value.
	harnessAgent="${MDAT_SPAWN_AGENT:-${MDAT_TEAM_MEMBER:-}}"
	## A native root session is named by the rule every check reads (AgentsToolsActingMember), so a refusal logged here is its own.
	if [ -z "$harnessAgent" ] ; then
		type AgentsToolsActingMemberInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.ActingMember.include" || exit 1
		AgentsToolsActingMemberInto harnessAgent
	fi
	[ -n "$harnessAgent" ] || harnessAgent=magic-coordinator
	case "$harnessAgent" in
		.|..|*[!"$harnessBareChars"._-]*) harnessAgent="" ;;
	esac
	## Announced, then exported, so every later check and every child the call runs reads the same root.
	if [ -z "${MDAT_SKILLSET_ROOT:-}" ] ; then
		printf 'WARNING: MDAT_SKILLSET_ROOT is not set in this process, so the served identity is read from the fallback %s\n' "${harnessServedSkillset:-<MMDAPP unset too>}" >&2
		[ -z "$harnessServedSkillset" ] || export MDAT_SKILLSET_ROOT="$harnessServedSkillset"
	fi
	if [ -n "$harnessAgent" ] && [ ! -r "$harnessServedSkillset/$harnessAgent/$harnessAgent.basic.md" ] ; then
		harnessAgentMissing="no team identity resolved: ${harnessServedSkillset:-<MDAT_SKILLSET_ROOT and MMDAPP unset>}/$harnessAgent/$harnessAgent.basic.md is not readable -- set MDAT_SKILLSET_ROOT in the MCP server environment"
		harnessAgent=""
	fi
fi

## This leg has no external hook observer, so this line is the only session join.
if [ -n "$harnessSessionId" ] ; then
	printf '%s\n' "🔗 ${harnessDim}session${harnessOff} ${harnessValue}$harnessSessionId${harnessOff}" >&2
fi

## Loud: a silent generic prompt would look like an --agent spawn while running as nobody.
harnessAgentBasicText=""
harnessAgentRealDir=""
if [ -n "$harnessAgent" ] ; then
	harnessAgentBasicFile="$harnessServedSkillset/$harnessAgent/$harnessAgent.basic.md"
	if [ -z "$harnessServedSkillset" ] || [ ! -f "$harnessAgentBasicFile" ] || [ ! -r "$harnessAgentBasicFile" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: --agent $harnessAgent: no such file, or unreadable: $harnessAgentBasicFile -- check MDAT_SKILLSET_ROOT in the MCP server environment" >&2
		exit 1
	fi
	## A served tool call ends before the model text is put together, so it reads none of it, as the team text below is read.
	[ -n "$harnessToolOnly" ] || harnessAgentBasicText="$( < "$harnessAgentBasicFile" )"
fi

## magic-team.basic.md opens every member's system text, so the token cache shares that prefix.
harnessSystemShared=""
if [ -z "$harnessToolOnly" ] && [ -n "$harnessAgent" ] && [ "$harnessAgent" != "magic-team" ] && [ -r "$harnessServedSkillset/magic-team/magic-team.basic.md" ] ; then
	harnessSystemShared="$( < "$harnessServedSkillset/magic-team/magic-team.basic.md" )"
fi

## The prompt is argv, else stdin. --intern-tool takes neither: its stdin is the argument object.
harnessPrompt="" harnessRestartArrival=""
if [ -z "$harnessToolOnly" ] ; then
	harnessPrompt="$*"
	if [ -z "$harnessPrompt" ] ; then
		harnessPrompt="$( cat )"
	fi
	if [ -z "$harnessPrompt" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: no prompt given -- pass it as trailing argv, or on stdin" >&2
		exit 1
	fi
	## A restart on new code hands over the arrival that caused it: this cycle's input, not the start task.
	if [ -n "${MDAT_HARNESS_RESTART_ARRIVAL_FILE:-}" ] ; then
		[ ! -f "$MDAT_HARNESS_RESTART_ARRIVAL_FILE" ] || { harnessRestartArrival="$( < "$MDAT_HARNESS_RESTART_ARRIVAL_FILE" )" ; rm -f "$MDAT_HARNESS_RESTART_ARRIVAL_FILE" ; }
		unset MDAT_HARNESS_RESTART_ARRIVAL_FILE
	fi
	[ -z "$harnessRestartArrival" ] || printf -v harnessPrompt '%s\n\n%s' "$harnessPrompt" "$harnessRestartArrival"
fi

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessLimits.include"
harnessReasoningEffort=""
harnessWindowTokens=""
## The preset's effort; the heavy tier is the main model at effort high unless the preset asked one.
harnessEffort="${HARNESS_EFFORT:-unset}"
case "$harnessTier" in
	light)
		harnessModel="$HARNESS_MODEL_LIGHT"
		harnessToken="${HARNESS_TOKEN_LIGHT:-}"
		harnessFallbackOutput="${HARNESS_OUTPUT_TOKENS_LIGHT:-}"
		harnessFallbackWindow="${HARNESS_CONTEXT_TOKENS_LIGHT:-}"
		harnessModelHow="macro low, resolved by this leg" ; [ "${HARNESS_MODEL_FROM_LIGHT:-}" != name ] || harnessModelHow="the model the preset names"
	;;
	normal)
		harnessModel="$HARNESS_MODEL_MAIN"
		harnessToken="${HARNESS_TOKEN_MAIN:-}"
		harnessFallbackOutput="${HARNESS_OUTPUT_TOKENS_MAIN:-}"
		harnessFallbackWindow="${HARNESS_CONTEXT_TOKENS_MAIN:-}"
		harnessModelHow="macro normal, resolved by this leg" ; [ "${HARNESS_MODEL_FROM_MAIN:-}" != name ] || harnessModelHow="the model the preset names"
	;;
	heavy)
		harnessModel="$HARNESS_MODEL_MAIN"
		[ "$harnessEffort" != unset ] || harnessEffort="high"
		harnessToken="${HARNESS_TOKEN_MAIN:-}"
		harnessFallbackOutput="${HARNESS_OUTPUT_TOKENS_MAIN:-}"
		harnessFallbackWindow="${HARNESS_CONTEXT_TOKENS_MAIN:-}"
		harnessModelHow="macro high, resolved by this leg" ; [ "${HARNESS_MODEL_FROM_MAIN:-}" != name ] || harnessModelHow="the model the preset names"
	;;
esac
harnessMaxRounds="${MDAT_HARNESS_MAX_ROUNDS:-2000}"
case "$harnessMaxRounds" in 0) harnessMaxRounds="" ;; esac
harnessMaxRestarts="${MDAT_HARNESS_MAX_RESTARTS:-12}"
case "$harnessMaxRestarts" in 0) harnessMaxRestarts="" ;; esac

harnessContextTokens="" harnessNoneForm="" harnessLimitsSource="" harnessThresholdSource="" harnessEffortNote="" harnessThinkingOff=""
if [ -z "$harnessToolOnly" ] ; then
	AgentsHarnessLimitsResolve "$harnessModel" "$harnessFallbackWindow" "$harnessFallbackOutput" || exit 1
else
	harnessWindowTokens="$harnessFallbackWindow" harnessOutputTokens="$harnessFallbackOutput"
	harnessContextTokens="${MDAT_HARNESS_CONTEXT_TOKENS:-${PRESET_CONTEXT_MAX_SIZE:-$(( ${harnessWindowTokens:-400000} - ${harnessOutputTokens:-0} ))}}"
fi
AgentsHarnessEffortApply || exit 1

if [ -z "$harnessToolOnly" ] ; then
	if [ -z "$harnessToken" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: no credential -- $HARNESS_CREDENTIAL_NAMES must be set in this process's own environment. This leg reads those names itself, exactly as claude reads ANTHROPIC_API_KEY" >&2
		exit 1
	fi
	printf '%s\n' "🤖 ${harnessDim}$HARNESS_PROVIDER_NAME${harnessOff} ${harnessTool}$harnessModel${harnessOff} ${harnessDim}· $harnessTier tier, $harnessModelHow · context window ${harnessWindowTokens:-unknown}, output ${harnessOutputTokens:-unset}, restart at $harnessContextTokens tokens from $harnessThresholdSource; limits from $harnessLimitsSource · stops at ${harnessMaxRounds:-no} rounds, ${harnessMaxRestarts:-no} restarts · $harnessEffortNote${harnessOff}" >&2
fi

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAccess.include"
[ -z "$harnessAgent" ] || AgentsHarnessResolveDir "$harnessServedSkillset/$harnessAgent" harnessAgentRealDir

## The console's name for the tooling, exported so a `bash -c` child has it too.
if ! type DistroAgentsTools >/dev/null 2>&1 ; then
	DistroAgentsTools(){ "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ; }
fi
export -f DistroAgentsTools
harnessGateIndexed=""
harnessRuntimeRoots=""
harnessRuntimeWriteRoots=""
harnessSandboxInReal=""
harnessSandboxOutReal=""

## A batch's shared startup (--context) replaces computing; one that leaves a key out is refused.
if [ -n "$harnessContextFile" ] ; then
	if [ ! -f "$harnessContextFile" ] || [ ! -r "$harnessContextFile" ] ; then
		[ -z "$harnessToolOnly" ] || printf 'ERROR: the shared context this call was started with is not readable: %s -- nothing was done\n' "$harnessContextFile"
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the shared context this call was started with is not readable: $harnessContextFile" >&2
		exit 1
	fi
	harnessContextSeen=" "
	while IFS= read -r harnessContextLine ; do
		[ -n "$harnessContextLine" ] || continue
		harnessContextKey="${harnessContextLine%%$'\t'*}"
		## `printf -v` is never asked for an empty result: bash 3.2 keeps the last buffer.
		harnessContextRaw="${harnessContextLine#*$'\t'}"
		harnessContextValue=""
		[ -z "$harnessContextRaw" ] || printf -v harnessContextValue '%b' "$harnessContextRaw"
		harnessContextSeen="$harnessContextSeen$harnessContextKey "
		case "$harnessContextKey" in
			readroots) harnessRoots="$harnessContextValue" ;;
			writeroots) harnessWriteRoots="$harnessContextValue" ;;
			runroots) harnessRuntimeRoots="$harnessContextValue" ;;
			runwrites) harnessRuntimeWriteRoots="$harnessContextValue" ;;
			systemroots) harnessSystemRoots="$harnessContextValue" ;;
			systemwrites) harnessSystemWriteRoots="$harnessContextValue" ;;
			gateindexed) harnessGateIndexed="$harnessContextValue" ;;
			grantmember) harnessGrantMember="$harnessContextValue" ;;
			sandboxin) harnessSandboxInReal="$harnessContextValue" ;;
			sandboxout) harnessSandboxOutReal="$harnessContextValue" ;;
			scratchbase) harnessScratchBase="$harnessContextValue" ;;
			hookslist) harnessHooksList="$harnessContextValue" ;;
			hooksfault) harnessHooksFault="$harnessContextValue" ;;
			hooksescaped) harnessHooksEscaped="$harnessContextValue" ;;
			hookssession) harnessHooksSessionRaw="$harnessContextValue" ;;
			hookssessionesc) harnessHooksSessionEsc="$harnessContextValue" ;;
			hookscwd) harnessHooksCwdRaw="$harnessContextValue" ;;
			hookscwdesc) harnessHooksCwdEsc="$harnessContextValue" ;;
		esac
	done < "$harnessContextFile"
	for harnessContextKey in readroots writeroots runroots runwrites systemroots systemwrites gateindexed grantmember sandboxin sandboxout scratchbase hookslist hooksfault hooksescaped hookssession hookssessionesc hookscwd hookscwdesc ; do
		case "$harnessContextSeen" in
			*" $harnessContextKey "*) continue ;;
		esac
		[ -z "$harnessToolOnly" ] || printf 'ERROR: the shared context this call was started with leaves out %s, so nothing was done -- a short context is refused, never recomputed\n' "$harnessContextKey"
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the shared context leaves out $harnessContextKey, so this call refuses rather than computing it again: $harnessContextFile" >&2
		exit 1
	done
	harnessFromContext=1
fi

## With no root flags the set is this package's own access-root mechanism, never a rendered copy of it.
if [ -z "$harnessFromContext" ] && [ "${#harnessAccessRoots[@]}" -eq 0 ] ; then
	if [ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.include" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the access-root mechanism is missing from this package: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.include" >&2
		exit 1
	fi
	## The installer's index is used when it vouches for this run; else the set is computed.
	harnessRootsFromIndex=""
	harnessWriteFromIndex=""
	## The index is every member's grants as one union, so a named member's sets never come from it.
	harnessWriteIndexable="${#harnessWriteAccessRoots[@]}"
	## A served call with no MDAT_SPAWN_AGENT is the human-owner's session: it keeps every grant.
	harnessGrantMember="$harnessAgent"
	[ -z "$harnessToolOnly" ] || [ -n "${MDAT_SPAWN_AGENT:-}" ] || harnessGrantMember=""
	[ -z "$harnessGrantMember" ] || harnessWriteIndexable=1
	## A named member's file tools are decided by its permission index, not by the roots below.
	[ -z "$harnessGrantMember" ] || harnessGateIndexed=1
	[ -n "$harnessGrantMember" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRootsIndex.include"
	if [ -z "$harnessGrantMember" ] && AgentsHarnessRootsIndexUse "${MMDAPP:-}" "$harnessAgent" "$harnessWriteIndexable" ; then
		harnessRootsFromIndex=1
		[ "$harnessWriteIndexable" != 0 ] || harnessWriteFromIndex=1
	fi
	## Captured on its own line, stderr too, so a failed producer refuses the run with its reason.
	[ -n "$harnessRootsFromIndex" ] || type AgentsToolsClientAccessRoots > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.include"
	if [ -n "$harnessRootsFromIndex" ] ; then
		:
	elif ! harnessOwnRoots="$( AgentsToolsClientAccessRoots "${MMDAPP:-}" "$harnessAgent" "$harnessGrantMember" 2>&1 )" ; then
		[ -z "$harnessToolOnly" ] || printf 'ERROR: the access-root set could not be computed, so nothing was done: %s\n' "$harnessOwnRoots"
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the access-root set could not be computed, refusing rather than running on a partial set: $harnessOwnRoots" >&2
		exit 1
	else
		while IFS= read -r harnessOwnRoot ; do
			case "$harnessOwnRoot" in
				/*) harnessAccessRoots+=( "$harnessOwnRoot" ) ;;
			esac
		done <<< "$harnessOwnRoots"
		## A call that computed starts the index rewrite once, detached, behind a five-minute marker.
		if [ -z "$harnessGrantMember" ] && [ -n "${MMDAPP:-}" ] && [ -d "$MMDAPP/.local/agents" ] ; then
			harnessIndexMarker="$MMDAPP/.local/agents/harness.indices.rebuilding"
			if [ ! -f "$harnessIndexMarker" ] || [ -n "$( find "$harnessIndexMarker" -mmin +5 2> /dev/null )" ] ; then
				: > "$harnessIndexMarker" 2> /dev/null || :
				( MMDAPP="$MMDAPP" "$BASH" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --make-harness-indices harness.roots harness.hooks > /dev/null 2>&1 || : ; rm -f "$harnessIndexMarker" 2> /dev/null ) > /dev/null 2>&1 &
				printf '%s\n' "${harnessDim}🔁 the access-root index did not vouch for this run, so it computed the slow way and the index is rewritten behind it${harnessOff}" >&2
			fi
		fi
	fi
	## Writes are the write reference roots plus declared Edit grants, never the read set.
	if [ "${#harnessWriteAccessRoots[@]}" -eq 0 ] || [ -n "$harnessWriteFromIndex" ] ; then
		[ -n "$harnessWriteFromIndex" ] || type AgentsToolsClientAccessReferenceRoots > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.include"
		if [ -n "$harnessWriteFromIndex" ] ; then
			:
		elif ! harnessOwnRoots="$( { AgentsToolsClientAccessReferenceRoots write "${MMDAPP:-}" "$harnessAgent" && AgentsToolsClientAccessGrantRoots "$harnessGrantMember" ; } 2>&1 )" ; then
			[ -z "$harnessToolOnly" ] || printf 'ERROR: the write-root set could not be computed, so nothing was done: %s\n' "$harnessOwnRoots"
			echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the write-root set could not be computed, refusing rather than writing wherever reads reach: $harnessOwnRoots" >&2
			exit 1
		else
			while IFS= read -r harnessOwnRoot ; do
				case "$harnessOwnRoot" in
					/*) harnessWriteAccessRoots+=( "$harnessOwnRoot" ) ;;
				esac
			done <<< "$harnessOwnRoots"
		fi
		if [ "${#harnessWriteAccessRoots[@]}" -eq 0 ] ; then
			[ -z "$harnessToolOnly" ] || printf 'ERROR: no write roots resolved, so nothing was done -- check MMDAPP in the MCP server environment\n'
			echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: no write roots resolved, refusing rather than writing wherever reads reach -- check MMDAPP" >&2
			exit 1
		fi
	fi
	## Said because a partial set is otherwise silent.
	printf '%s\n' "🔐 ${harnessDim}access roots${harnessOff} ${harnessValue}${#harnessAccessRoots[@]}${harnessOff} ${harnessDim}from this package's own access-root mechanism${harnessOff}" >&2
fi

## A root the index resolved at install keeps that resolution; every other is resolved here.
if [ -z "$harnessFromContext" ] ; then
harnessRoots=""
## The index's ready answer is taken whole; only the rows it left open are resolved.
if [ -n "${harnessRootsFromIndex:-}" ] && [ -n "${harnessRootsReadyRead:-}" ] ; then
	for harnessRootIdx in ${harnessAccessRootsOpen[@]+"${harnessAccessRootsOpen[@]}"} ; do
		AgentsHarnessResolveDir "${harnessAccessRoots[$harnessRootIdx]}" harnessRootReal
		harnessAccessRootsReal[$harnessRootIdx]="$harnessRootReal"
	done
	[ "${#harnessAccessRootsReal[@]}" -eq 0 ] || printf -v harnessRoots '%s\n' "${harnessAccessRootsReal[@]}"
else
harnessRootIdx=0
for harnessRoot in ${harnessAccessRoots[@]+"${harnessAccessRoots[@]}"} ; do
	if [ -n "${harnessRootsFromIndex:-}" ] && [ -n "${harnessAccessRootsReal[$harnessRootIdx]-}" ] ; then
		harnessRoots="${harnessRoots}${harnessAccessRootsReal[$harnessRootIdx]}"$'\n'
	else
		AgentsHarnessResolveDir "$harnessRoot" harnessRootReal
		harnessRoots="${harnessRoots}$harnessRootReal"$'\n'
	fi
	harnessRootIdx=$(( harnessRootIdx + 1 ))
done
fi
fi
if [ -z "$harnessRoots" ] ; then
	[ -z "$harnessToolOnly" ] || printf 'ERROR: no access roots resolved, so nothing was done -- sh-lib/client/AgentsTools.ClientAccessRoots.include yielded an empty set; check MDAT_SKILLSET_ROOT, HOME and MMDAPP in the MCP server environment\n'
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: no access roots resolved -- refusing to run a tool-calling agent with nowhere it may touch. Pass --access-write-root for a root it may both read and write, or --access-read-root for one it may only read. With no flag at all the set comes from sh-lib/client/AgentsTools.ClientAccessRoots.include, so an empty set means that mechanism yielded nothing -- check MDAT_SKILLSET_ROOT and MMDAPP." >&2
	exit 1
fi

## Writes narrow to their own set where one exists; with read flags alone they match reads.
if [ -z "$harnessFromContext" ] ; then
harnessWriteRoots=""
if [ "${#harnessWriteAccessRoots[@]}" -gt 0 ] ; then
	if [ -n "${harnessWriteFromIndex:-}" ] && [ -n "${harnessRootsReadyWrite:-}" ] ; then
		for harnessRootIdx in ${harnessWriteAccessRootsOpen[@]+"${harnessWriteAccessRootsOpen[@]}"} ; do
			AgentsHarnessResolveDir "${harnessWriteAccessRoots[$harnessRootIdx]}" harnessWriteRootReal
			harnessWriteAccessRootsReal[$harnessRootIdx]="$harnessWriteRootReal"
		done
		printf -v harnessWriteRoots '%s\n' "${harnessWriteAccessRootsReal[@]}"
	else
	harnessRootIdx=0
	for harnessWriteRoot in ${harnessWriteAccessRoots[@]+"${harnessWriteAccessRoots[@]}"} ; do
		if [ -n "${harnessWriteFromIndex:-}" ] && [ -n "${harnessWriteAccessRootsReal[$harnessRootIdx]-}" ] ; then
			harnessWriteRoots="${harnessWriteRoots}${harnessWriteAccessRootsReal[$harnessRootIdx]}"$'\n'
		else
			AgentsHarnessResolveDir "$harnessWriteRoot" harnessWriteRootReal
			harnessWriteRoots="${harnessWriteRoots}$harnessWriteRootReal"$'\n'
		fi
		harnessRootIdx=$(( harnessRootIdx + 1 ))
	done
	fi
	## A named member writes its own directory by definition, without being granted it.
	[ -z "$harnessAgentRealDir" ] || harnessWriteRoots="${harnessWriteRoots}$harnessAgentRealDir"$'\n'
fi
[ -n "$harnessWriteRoots" ] || harnessWriteRoots="$harnessRoots"
[ -z "$harnessAgentRealDir" ] || harnessRuntimeWriteRoots="${harnessRuntimeWriteRoots}$harnessAgentRealDir"$'\n'
fi

## This run's own paths stay out of the system text, which is cached: sandbox out here, back below.
if [ -z "$harnessFromContext" ] ; then
harnessSandboxInReal="" harnessSandboxOutReal=""
if [ -n "${MDAT_SPAWN_SANDBOX_ROOT:-}" ] ; then
	if [ -n "${MDAT_SPAWN_SANDBOX_ROOT_REAL:-}" ] && [ "${MDAT_SPAWN_SANDBOX_ROOT_REAL#/}" != "$MDAT_SPAWN_SANDBOX_ROOT_REAL" ] \
		&& [ "$MDAT_SPAWN_SANDBOX_ROOT" -ef "$MDAT_SPAWN_SANDBOX_ROOT_REAL" ] \
		&& [ -d "$MDAT_SPAWN_SANDBOX_ROOT_REAL/input" ] && [ ! -L "$MDAT_SPAWN_SANDBOX_ROOT_REAL/input" ] \
		&& [ -d "$MDAT_SPAWN_SANDBOX_ROOT_REAL/output" ] && [ ! -L "$MDAT_SPAWN_SANDBOX_ROOT_REAL/output" ] ; then
		harnessSandboxInReal="$MDAT_SPAWN_SANDBOX_ROOT_REAL/input" harnessSandboxOutReal="$MDAT_SPAWN_SANDBOX_ROOT_REAL/output"
	else
		AgentsHarnessResolveDir "$MDAT_SPAWN_SANDBOX_ROOT/input" harnessSandboxInReal
		AgentsHarnessResolveDir "$MDAT_SPAWN_SANDBOX_ROOT/output" harnessSandboxOutReal
	fi
	AgentsHarnessRootsWithoutInto harnessRoots "$harnessRoots" "$harnessSandboxInReal" "$harnessSandboxOutReal"
	AgentsHarnessRootsWithoutInto harnessWriteRoots "$harnessWriteRoots" "$harnessSandboxInReal" "$harnessSandboxOutReal"
fi
harnessSystemRoots="$harnessRoots" harnessSystemWriteRoots="$harnessWriteRoots"

## The sandbox joins the sets here, after the system text has taken its own.
if [ -n "${MDAT_SPAWN_SANDBOX_ROOT:-}" ] ; then
	harnessRoots="${harnessRoots}$harnessSandboxInReal"$'\n'"$harnessSandboxOutReal"$'\n'
	harnessWriteRoots="${harnessWriteRoots}$harnessSandboxOutReal"$'\n'
	harnessRuntimeRoots="${harnessRuntimeRoots}$harnessSandboxInReal"$'\n'"$harnessSandboxOutReal"$'\n'
	harnessRuntimeWriteRoots="${harnessRuntimeWriteRoots}$harnessSandboxOutReal"$'\n'
fi
fi

## A session reads its own results/ and processes/ folders, where long replies send it. Never made here.
harnessResultsKey="${harnessSessionId:-${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-}}}"
case "$harnessResultsKey" in
	''|*/*|.|..|*' '*) ;;
	*)
		if [ -n "${MMDAPP:-}" ] ; then
			AgentsHarnessResolveDir "$MMDAPP/.local/agents/sessions" harnessResultsReal
			harnessResultsReal="$harnessResultsReal/$harnessResultsKey/results"
			harnessRoots="${harnessRoots}$harnessResultsReal"$'\n'"${harnessResultsReal%/results}/processes"$'\n'
			harnessRuntimeRoots="${harnessRuntimeRoots}$harnessResultsReal"$'\n'"${harnessResultsReal%/results}/processes"$'\n'
		fi
	;;
esac

## A parent session reads its children's output and writes their input, by parent-spawn-id.
if [ -n "$harnessResultsKey" ] && [ -n "${MMDAPP:-}" ] ; then
	type AgentsToolsSpawnedChildRecordsInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.StartedRecords.include"
	AgentsToolsSpawnedChildRecordsInto harnessChildRecords "$harnessResultsKey"
	## Real directories resolve under spawned/ resolved once; only a link or a missing one is resolved alone.
	harnessSpawnedReal=""
	harnessRootsBeforeChildren="$harnessRoots" harnessWriteRootsBeforeChildren="$harnessWriteRoots"
	while IFS= read -r harnessChildRecord ; do
		[ -n "$harnessChildRecord" ] || continue
		harnessChildRoot="${harnessChildRecord%/*}"
		type AgentsSpawnedFolderNameInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.include"
		if AgentsSpawnedFolderNameInto harnessChildName "$harnessChildRoot" \
			&& [ ! -L "$harnessChildRoot" ] && [ -d "$harnessChildRoot/output" ] && [ ! -L "$harnessChildRoot/output" ] && [ -d "$harnessChildRoot/input" ] && [ ! -L "$harnessChildRoot/input" ] ; then
			[ -n "$harnessSpawnedReal" ] || AgentsHarnessResolveDir "$MMDAPP/.local/agents/spawned" harnessSpawnedReal
			harnessRoots="${harnessRoots}$harnessSpawnedReal/$harnessChildName/output"$'\n'
			harnessWriteRoots="${harnessWriteRoots}$harnessSpawnedReal/$harnessChildName/input"$'\n'
		else
			AgentsHarnessResolveDir "$harnessChildRoot/output" harnessRootReal
			harnessRoots="${harnessRoots}$harnessRootReal"$'\n'
			AgentsHarnessResolveDir "$harnessChildRoot/input" harnessWriteRootReal
			harnessWriteRoots="${harnessWriteRoots}$harnessWriteRootReal"$'\n'
		fi
	done <<< "$harnessChildRecords"
	## The tail by offset, the pattern as fallback: bash 3.2 takes a second to glob-match a long literal.
	if [ "${harnessRoots:0:${#harnessRootsBeforeChildren}}" = "$harnessRootsBeforeChildren" ] ; then
		harnessRuntimeRoots="${harnessRuntimeRoots}${harnessRoots:${#harnessRootsBeforeChildren}}"
	else
		harnessRuntimeRoots="${harnessRuntimeRoots}${harnessRoots#"$harnessRootsBeforeChildren"}"
	fi
	if [ "${harnessWriteRoots:0:${#harnessWriteRootsBeforeChildren}}" = "$harnessWriteRootsBeforeChildren" ] ; then
		harnessRuntimeWriteRoots="${harnessRuntimeWriteRoots}${harnessWriteRoots:${#harnessWriteRootsBeforeChildren}}"
	else
		harnessRuntimeWriteRoots="${harnessRuntimeWriteRoots}${harnessWriteRoots#"$harnessWriteRootsBeforeChildren"}"
	fi
fi
if [ "${harnessRoots:0:${#harnessSystemRoots}}" = "$harnessSystemRoots" ] ; then harnessRunRoots="${harnessRoots:${#harnessSystemRoots}}" ; else harnessRunRoots="${harnessRoots#"$harnessSystemRoots"}" ; fi
if [ "${harnessWriteRoots:0:${#harnessSystemWriteRoots}}" = "$harnessSystemWriteRoots" ] ; then harnessRunWriteRoots="${harnessWriteRoots:${#harnessSystemWriteRoots}}" ; else harnessRunWriteRoots="${harnessWriteRoots#"$harnessSystemWriteRoots"}" ; fi

## Scratch is the sandbox's tmp/ or the workspace's, never the system temp folder; with neither, no run.
if [ -z "$harnessFromContext" ] ; then
harnessScratchBase=""
if [ -n "${MDAT_SPAWN_SANDBOX_ROOT:-}" ] && { [ -d "$MDAT_SPAWN_SANDBOX_ROOT/tmp" ] || mkdir -p "$MDAT_SPAWN_SANDBOX_ROOT/tmp" 2>/dev/null ; } ; then
	harnessScratchBase="$MDAT_SPAWN_SANDBOX_ROOT/tmp"
elif [ -n "${MMDAPP:-}" ] && [ -d "$MMDAPP" ] && { [ -d "$MMDAPP/.local/agents/scratch" ] || mkdir -p "$MMDAPP/.local/agents/scratch" 2>/dev/null ; } ; then
	harnessScratchBase="$MMDAPP/.local/agents/scratch"
else
	[ -z "$harnessToolOnly" ] || printf 'ERROR: no workspace to keep the scratch of this call in -- MMDAPP names none, so nothing was done\n'
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: no workspace to keep the scratch of this run in -- MMDAPP names none, and the system temp folder is never used" >&2
	exit 1
fi
fi
if [ -z "$harnessScratchBase" ] ; then
	[ -z "$harnessToolOnly" ] || printf 'ERROR: the shared context names no scratch base, so nothing was done\n'
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the shared context names no scratch base for this run: $harnessContextFile" >&2
	exit 1
fi
harnessScratch="$( mktemp -d "$harnessScratchBase/AgentsUniversalHarness.XXXXXX" )" || {
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: could not create a scratch directory" >&2
	exit 1
}
## When this process started, so a duty comes back on newer code at its keepalive.
: > "$harnessScratch/code.stamp" 2> /dev/null || :

## bash 3.2 hands this trap $?=0 on a syntax error, so 0 counts only with harnessExitClean set.
harnessExitClean=""
## Named for AgentsToolsTempClaim, which must not run it in a command substitution.
agentsTempProcessExit='harnessExitStatus=$? ; [ "$harnessExitStatus" != 0 ] || [ -n "$harnessExitClean" ] || harnessExitStatus=2 ; trap "" INT TERM ; AgentsHarnessRestoreTerminal || : ; AgentsHarnessReapChildren || : ; rm -rf -- "$harnessScratch" || : ; exit "$harnessExitStatus"'
trap "$agentsTempProcessExit" EXIT

## The last row is reserved only after the cleanup is armed: an orphan scroll region confines the next shell.
if [ -n "${MDAT_HARNESS_STATUS_LINE:-}" ] && [ -n "$harnessTitleActive" ] ; then
	harnessStatusRows="$( tput lines 2>/dev/null )" || :
	case "$harnessStatusRows" in ''|*[!0123456789]*) harnessStatusRows="" ;; esac
	[ -z "$harnessStatusRows" ] || [ "$harnessStatusRows" -ge 10 ] || harnessStatusRows=""
	[ -z "$harnessStatusRows" ] || printf '\n\n\033[1;%dr\033[%d;1H' "$(( harnessStatusRows - 1 ))" "$(( harnessStatusRows - 1 ))" >&2
fi

## Wall-clock bound on Bash and an MCP call, so an unclosed pipe cannot hold the run; 0 is none.
harnessRunTimeout="${MDAT_HARNESS_RUN_TIMEOUT:-300}"
## Whole seconds, by explicit enumeration rather than a collation-dependent range.
case "$harnessRunTimeout" in
	*[!0123456789]*)
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: MDAT_HARNESS_RUN_TIMEOUT must be whole seconds, got: $harnessRunTimeout" >&2
		exit 1
	;;
esac
## Optional ceiling on one Wait call; unset is none, as every quiet return costs a model round.
harnessWaitTimeout="${MDAT_HARNESS_WAIT_TIMEOUT:-}"
case "$harnessWaitTimeout" in
	*[!0123456789]*)
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: MDAT_HARNESS_WAIT_TIMEOUT must be whole seconds, got: $harnessWaitTimeout" >&2
		exit 1
	;;
esac
## macOS ships no `timeout` in base; coreutils installs it as `gtimeout` there.
harnessTimeoutCmd=""
if command -v timeout >/dev/null 2>&1 ; then
	harnessTimeoutCmd="timeout"
elif command -v gtimeout >/dev/null 2>&1 ; then
	harnessTimeoutCmd="gtimeout"
fi
## No startup refusal where neither exists: Bash enforces the bound itself.

harnessResolvedPath=""

harnessGrantOpen=""
harnessGrantOpenFor=""
harnessGrantLayer=""
harnessGateOrigin="${MDLT_ORIGIN:+$MDLT_ORIGIN/myx/myx.distro-agents/skillset}"

[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include"

## A held change: APPLY is an approved one made again, HOLD_ONLY a native client's call to hold.
harnessChangeApply="${MDAT_CHANGE_APPLY:-}"
harnessChangeHoldOnly="${MDAT_CHANGE_HOLD_ONLY:-}"

[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsBash.include"

[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSearch.include"

## The only place a session's address is spelled here; the address resolver says what each names.
harnessParentName="session-parent"
harnessCurrentName="session-current"

[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include"

[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include"
harnessDismissedEnd=""

harnessCheckListMember="" harnessCheckListSession="" harnessCheckListFolder="" harnessCheckListWhy=""

[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include"

[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include"

## Stubs the ask includes replace on first call, so no caller guards on these names.
AgentsHarnessToolAskQuestion(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAsk.include" ; AgentsHarnessToolAskQuestion "$@" ; }
AgentsHarnessToolConfirmReadback(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAsk.include" ; AgentsHarnessToolConfirmReadback "$@" ; }
AgentsHarnessToolEscalateDecision(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAsk.include" ; AgentsHarnessToolEscalateDecision "$@" ; }
AgentsHarnessToolRequestPermission(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAsk.include" ; AgentsHarnessToolRequestPermission "$@" ; }
AgentsHarnessToolProposeApprove(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAsk.include" ; AgentsHarnessToolProposeApprove "$@" ; }
AgentsHarnessAskAnnounce(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAsk.include" ; AgentsHarnessAskAnnounce "$@" ; }
AgentsHarnessAskWaitNext(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAskResolve.include" ; AgentsHarnessAskWaitNext "$@" ; }
AgentsHarnessWaitAskResolve(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessAskResolve.include" ; AgentsHarnessWaitAskResolve "$@" ; }

harnessAskName="AskQuestion"

[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpResources.include"

## The rendered tool floor is kept in a file: the call runs in a substitution, which drops variables.
harnessToolSearchFloorFile="$harnessScratch/toolsearch.floor"
[ -n "$harnessToolOnly" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSkills.include"

harnessPrefetch="" harnessPrefetchWhat="" harnessPrefetchReads="" harnessPrefetchRoutineSum="" harnessPrefetchRoutineFiles=""
harnessPrefetchOneLine="Already in this run's first message, unchanged since then"
harnessPrefetchReadName="" harnessPrefetchReadFile="" harnessPrefetchReadSections=""
harnessPrefetchRoutineFile=""

## A call's arguments are parsed once into this table; lookups after that are builtins only.
harnessArgRaw=""
harnessArgParsed=0
harnessArgPaths=()
harnessArgEncs=()
harnessArgFound=""
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRun.include"

## The value byte for byte: a command substitution would drop its trailing newlines.
harnessArgExact=""
harnessArgOld=""

## Arm before acting: an acting call waits until the duty file is read. MAGIC.md, "Arm before acting".
harnessArmedAt="" harnessArmRedirectLogged="" harnessArmRanges=""

harnessReply=""
harnessReplyDate=""
harnessReadImageFile="$harnessScratch/read.image"

## One file's content as `$( cat file )` gives it, read with builtins only.
harnessFileText=""

## A served call loads its own tool only: each function here is a stub loading its include.
if [ -n "$harnessToolOnly" ] ; then
	AgentsHarnessCheckListCloseHandback(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include" ; AgentsHarnessCheckListCloseHandback "$@" ; }
	AgentsHarnessCheckListCounts(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include" ; AgentsHarnessCheckListCounts "$@" ; }
	AgentsHarnessCheckListDue(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include" ; AgentsHarnessCheckListDue "$@" ; }
	AgentsHarnessCheckListNamesHandback(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include" ; AgentsHarnessCheckListNamesHandback "$@" ; }
	AgentsHarnessCheckListOpenItems(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include" ; AgentsHarnessCheckListOpenItems "$@" ; }
	AgentsHarnessCheckListPlace(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include" ; AgentsHarnessCheckListPlace "$@" ; }
	AgentsHarnessAuthorityAsk(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include" ; AgentsHarnessAuthorityAsk "$@" ; }
	AgentsHarnessSendProse(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include" ; AgentsHarnessSendProse "$@" ; }
	AgentsHarnessSessionThread(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include" ; AgentsHarnessSessionThread "$@" ; }
	AgentsHarnessParkClear(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" ; AgentsHarnessParkClear "$@" ; }
	AgentsHarnessRefusedTargetDecode(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" ; AgentsHarnessRefusedTargetDecode "$@" ; }
	AgentsHarnessReportsNone(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" ; AgentsHarnessReportsNone "$@" ; }
	AgentsHarnessPrefetchBuild(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSkills.include" ; AgentsHarnessPrefetchBuild "$@" ; }
	AgentsHarnessPrefetchRecordKey(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSkills.include" ; AgentsHarnessPrefetchRecordKey "$@" ; }
	AgentsHarnessBareName(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessBareName "$@" ; }
	AgentsHarnessCallerMember(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessCallerMember "$@" ; }
	AgentsHarnessDispatchField(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessDispatchField "$@" ; }
	AgentsHarnessDispatchItemPath(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessDispatchItemPath "$@" ; }
	AgentsHarnessOthersRunning(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessOthersRunning "$@" ; }
	AgentsHarnessSessionPids(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessSessionPids "$@" ; }
	AgentsHarnessSessionWordPids(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessSessionWordPids "$@" ; }
	AgentsHarnessWindowedRead(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessWindowedRead "$@" ; }
	AgentsHarnessWorkDuty(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessWorkDuty "$@" ; }
	AgentsHarnessReadRange(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include" ; AgentsHarnessReadRange "$@" ; }
	AgentsHarnessActivityWrite(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessActivityWrite "$@" ; }
	AgentsHarnessDismissWaits(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessDismissWaits "$@" ; }
	AgentsHarnessDismissedAfter(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessDismissedAfter "$@" ; }
	AgentsHarnessDismissedBy(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessDismissedBy "$@" ; }
	AgentsHarnessDismissedFile(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessDismissedFile "$@" ; }
	AgentsHarnessDismissedKeep(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessDismissedKeep "$@" ; }
	AgentsHarnessParked(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessParked "$@" ; }
	AgentsHarnessParkedFile(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessParkedFile "$@" ; }
	AgentsHarnessRefusalClear(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessRefusalClear "$@" ; }
	AgentsHarnessRefusalKeep(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessRefusalKeep "$@" ; }
	AgentsHarnessRestartKeep(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessRestartKeep "$@" ; }
	AgentsHarnessSeatRefuse(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessSeatRefuse "$@" ; }
	AgentsHarnessSeatTake(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessSeatTake "$@" ; }
	AgentsHarnessToolRead(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include" ; AgentsHarnessToolRead "$@" ; }
	AgentsHarnessToolWriteRun(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include" ; AgentsHarnessToolWriteRun "$@" ; }
	AgentsHarnessToolWrite(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include" ; AgentsHarnessToolWrite "$@" ; }
	AgentsHarnessToolEditRun(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include" ; AgentsHarnessToolEditRun "$@" ; }
	AgentsHarnessToolEdit(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include" ; AgentsHarnessToolEdit "$@" ; }
	AgentsHarnessToolGlob(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include" ; AgentsHarnessToolGlob "$@" ; }
	AgentsHarnessToolGrep(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsFile.include" ; AgentsHarnessToolGrep "$@" ; }
	AgentsHarnessToolBashRun(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsBash.include" ; AgentsHarnessToolBashRun "$@" ; }
	AgentsHarnessToolBash(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsBash.include" ; AgentsHarnessToolBash "$@" ; }
	AgentsHarnessToolWorkspaceContextExecuteRun(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsBash.include" ; AgentsHarnessToolWorkspaceContextExecuteRun "$@" ; }
	AgentsHarnessToolWorkspaceContextExecute(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessToolsBash.include" ; AgentsHarnessToolWorkspaceContextExecute "$@" ; }
	AgentsHarnessToolWebSearch(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSearch.include" ; AgentsHarnessToolWebSearch "$@" ; }
	AgentsHarnessToolWebFetch(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSearch.include" ; AgentsHarnessToolWebFetch "$@" ; }
	AgentsHarnessToolSendMessageRun(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include" ; AgentsHarnessToolSendMessageRun "$@" ; }
	AgentsHarnessToolSendMessage(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include" ; AgentsHarnessToolSendMessage "$@" ; }
	AgentsHarnessToolListAgents(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include" ; AgentsHarnessToolListAgents "$@" ; }
	AgentsHarnessToolSessionTranscriptAppend(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include" ; AgentsHarnessToolSessionTranscriptAppend "$@" ; }
	AgentsHarnessToolThisSession(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMessages.include" ; AgentsHarnessToolThisSession "$@" ; }
	AgentsHarnessToolWait(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.include" ; AgentsHarnessToolWait "$@" ; }
	AgentsHarnessToolBatchTools(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatchTools.include" ; AgentsHarnessToolBatchTools "$@" ; }
	AgentsHarnessToolCheckList(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessCheckList.include" ; AgentsHarnessToolCheckList "$@" ; }
	AgentsHarnessToolAgent(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessToolAgent "$@" ; }
	AgentsHarnessToolTaskOutput(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessToolTaskOutput "$@" ; }
	AgentsHarnessToolTaskStop(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include" ; AgentsHarnessToolTaskStop "$@" ; }
	AgentsHarnessToolSubagentHandbackRun(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" ; AgentsHarnessToolSubagentHandbackRun "$@" ; }
	AgentsHarnessToolSubagentHandback(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" ; AgentsHarnessToolSubagentHandback "$@" ; }
	AgentsHarnessToolReportFindings(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" ; AgentsHarnessToolReportFindings "$@" ; }
	AgentsHarnessToolPushNotification(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" ; AgentsHarnessToolPushNotification "$@" ; }
	AgentsHarnessToolArtifact(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" ; AgentsHarnessToolArtifact "$@" ; }
	AgentsHarnessToolListMcpResourcesTool(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpResources.include" ; AgentsHarnessToolListMcpResourcesTool "$@" ; }
	AgentsHarnessToolReadMcpResourceTool(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpResources.include" ; AgentsHarnessToolReadMcpResourceTool "$@" ; }
	AgentsHarnessToolReadMcpResourceDirTool(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpResources.include" ; AgentsHarnessToolReadMcpResourceDirTool "$@" ; }
	AgentsHarnessToolToolSearch(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSkills.include" ; AgentsHarnessToolToolSearch "$@" ; }
	AgentsHarnessToolSkill(){ . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSkills.include" ; AgentsHarnessToolSkill "$@" ; }
fi

## A served call needs the wire and MCP client only for MCP tools; the hooks load for every path.
harnessNeedsMcp=1
if [ -n "$harnessToolOnly" ] ; then
	case "$harnessToolOnlyName" in
		ListMcpResourcesTool|ReadMcpResourceTool|ReadMcpResourceDirTool|ToolSearch|mcp__*) ;;
		*) harnessNeedsMcp="" ;;
	esac
fi
## A run with no tools reaches no MCP server; the wire still loads, to reach the model.
[ "${MDAT_HARNESS_TOOLS_OFF:-}" != yes ] || harnessMcpServers=()

if [ -z "$harnessToolOnly" ] ; then
	case "$HARNESS_INPUT_CACHE_TIME" in
		''|5m|1h) ;;
		*)
			echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_INPUT_CACHE_TIME is none of 5m, 1h -- the preset of this run asks the input cache for a lifetime this wire does not know, so nothing was sent" >&2
			exit 1
		;;
	esac
fi

## Checked on every path, so a misnamed wire is refused on every path.
harnessWireFile="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/Agents${harnessWire}Wire.sh"
if [ ! -f "$harnessWireFile" ] ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_WIRE=$harnessWire names no adapter in this package: $harnessWireFile" >&2
	exit 1
fi
[ -z "$harnessNeedsMcp" ] || . "$harnessWireFile"
## The declarations are read by the model path, and on a served call by ToolSearch alone.
if [ -n "$harnessNeedsMcp" ] && { [ -z "$harnessToolOnly" ] || [ "$harnessToolOnlyName" = ToolSearch ] ; } ; then
	[ -z "${harnessToolsJson:-}" ] || harnessToolsJson="$( printf '%s\n' "$harnessToolsJson" | LC_ALL=C sed "s/{{READ_CAP_BYTES}}/$harnessReadCap/g" )"
	[ -z "${harnessToolsJson:-}" ] || harnessToolsJson="$( printf '%s\n' "$harnessToolsJson" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessTaskArgsFill.awk" )"
	if [ -n "${harnessToolsJson:-}" ] ; then
		harnessOpsFiles=()
		for harnessOpsTool in $( printf '%s' "$harnessToolsJson" | LC_ALL=C grep -o '"name":"DistroAgents[A-Za-z]*"' | LC_ALL=C sed 's/"name":"//; s/"$//' | LC_ALL=C sort -u ) ; do
			[ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.$harnessOpsTool.help.md" ] || harnessOpsFiles+=( "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.$harnessOpsTool.help.md" )
		done
		## One awk takes the syntax lines of every help file, then rewrites the declarations from stdin.
		[ "${#harnessOpsFiles[@]}" -eq 0 ] || harnessToolsJson="$( printf '%s' "$harnessToolsJson" | LC_ALL=C awk '
			FILENAME != "-" {
				if ( FNR == 1 ) { fileTool = FILENAME ; sub( /.*\/Help\./, "", fileTool ) ; sub( /\.help\.md$/, "", fileTool ) ; syntaxHead = "📘 syntax: " fileTool ".fn.sh " ; } ;
				if ( index( $0, syntaxHead ) != 1 ) { next ; } ;
				$0 = substr( $0, length( syntaxHead ) + 1 ) ;
				if ( $0 !~ /^--[a-z0-9-]/ || $0 ~ /^--help/ || syntaxSeen[fileTool, $0]++ ) { next ; } ;
				gsub( /\\/, "\\\\" ) ; gsub( /"/, "\\\"" ) ;
				if ( fileTool in toolLists ) { toolLists[fileTool] = toolLists[fileTool] "; " $0 ; } else { toolNames[++toolCount] = fileTool ; toolLists[fileTool] = $0 ; } ;
				next ;
			}
			{ for ( toolNo = 1 ; toolNo <= toolCount ; toolNo++ ) {
				toolKey = "\"name\":\"" toolNames[toolNo] "\",\"description\":\"" ;
				keyAt = index( $0, toolKey ) ;
				if ( ! keyAt ) { continue ; } ;
				headText = substr( $0, 1, keyAt + length( toolKey ) - 1 ) ; restText = substr( $0, keyAt + length( toolKey ) ) ;
				opsText = toolLists[toolNames[toolNo]] ; firstOp = opsText ; sub( / .*/, "", firstOp ) ;
				sub( /such as --slack-read/, "such as " firstOp, restText ) ;
				if ( match( restText, /Give the operation with its leading --/ ) ) { restText = substr( restText, 1, RSTART - 1 ) "Its operations, each with its arguments: " opsText ". " substr( restText, RSTART ) ; } ;
				$0 = headText restText ;
			} ; print ; }' "${harnessOpsFiles[@]}" - )"
		unset harnessOpsTool harnessOpsFiles
	fi
	## Declarations are unconditional: a tool with no place to work refuses at execution, never vanishes.
fi

## With no exchange declared the bearer is the stored credential, and no exchange code runs.
harnessBearer="$harnessToken"
if [ -n "$HARNESS_TOKEN_EXCHANGE" ] ; then
	harnessExchangeFile="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/Agents${HARNESS_TOKEN_EXCHANGE}Exchange.sh"
	if [ ! -f "$harnessExchangeFile" ] ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_TOKEN_EXCHANGE=$HARNESS_TOKEN_EXCHANGE names no adapter in this package: $harnessExchangeFile" >&2
		exit 1
	fi
	## AgentsExchangeBearer: credential on stdin, prints `<bearer> <expiry epoch, or 0>`.
	. "$harnessExchangeFile"
	## A name is not a function: sourcing proves the file is there, never that it defines this.
	if ! declare -F AgentsExchangeBearer > /dev/null ; then
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: $harnessExchangeFile defines no AgentsExchangeBearer -- the one function an exchange adapter owes" >&2
		exit 1
	fi
	harnessBearer=""
	harnessBearerGoodUntil=0
fi

## After the wire, so refusals name its tools. Without its hooks the harness refuses to start.
harnessHooksFile="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessHooks.sh"
if [ ! -f "$harnessHooksFile" ] ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the PreToolUse hook support is missing from this package: $harnessHooksFile" >&2
	exit 1
fi
. "$harnessHooksFile"

## The marker travels to every child, so a copy of this server reached through another declines.
case "$harnessToolOnlyName" in
	ListMcpResourcesTool|ReadMcpResourceTool|ReadMcpResourceDirTool|ToolSearch)
		export MDAT_MCP_SERVED_MARKER=1
	;;
esac
harnessMcpServersNamed="${#harnessMcpServers[@]}"

## After the hooks, so an enumerated server is already subject to them; the client enumerates on load.
harnessMcpFile="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpClient.sh"
if [ ! -f "$harnessMcpFile" ] ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the MCP client support is missing from this package: $harnessMcpFile" >&2
	exit 1
fi
[ -z "$harnessNeedsMcp" ] || . "$harnessMcpFile"
## The session transcript and token hooks; every one returns 0, and is called with || : besides.
type AgentsTranscriptToolStart > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscript.include"

## --intern-tool ends here: below is the model path, never parsed on a served call. stdout is the result.
if [ -n "$harnessToolOnly" ] ; then
	if [ -n "$harnessPlaceOnly" ] ; then
		type AgentsHarnessCheckListPlace > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include"
		if AgentsHarnessCheckListPlace ; then
			printf 'CHECKLIST-PLACE: %s\n' "$harnessCheckListFolder"
		else
			printf 'ERROR: %s\n' "$harnessCheckListWhy"
		fi
		harnessExitClean=1 ; exit 0
	fi
	## A builtin read, not a capture, which forks; trailing newlines are stripped as a capture would.
	harnessToolOnlyArgs="" ; IFS= read -r -d '' harnessToolOnlyArgs || :
	while : ; do case "$harnessToolOnlyArgs" in *$'\n') harnessToolOnlyArgs="${harnessToolOnlyArgs%$'\n'}" ;; *) break ;; esac ; done
	[ -n "$harnessToolOnlyArgs" ] || harnessToolOnlyArgs="{}"
	AgentsTranscriptToolStart "$harnessToolOnlyName" || :
	AgentsHarnessAnnounceTool "$harnessToolOnlyName" "$harnessToolOnlyArgs"
	## Every hook has its say as in the loop: a surface that skips them is a way around them.
	harnessResult="" ; AgentsHarnessHooksRefusalInto harnessResult "$harnessToolOnlyName" "$harnessToolOnlyArgs" || harnessResult="ERROR: blocked before running -- the hook gate did not complete, and a gate that does not answer refuses the call."
	harnessTranscriptOutcome="" ; [ -z "$harnessResult" ] || harnessTranscriptOutcome="refused"
	[ -n "$harnessResult" ] || AgentsHarnessRunTool "$harnessToolOnlyName" "$harnessToolOnlyArgs"
	## The call's tool line, except for a NOT-HELD native call, whose line is the client's.
	case "$harnessResult" in
		NOT-HELD:*) ;;
		*) AgentsTranscriptToolDone "$harnessToolOnlyName" "$harnessToolOnlyArgs" "$harnessResult" mcp "$harnessTranscriptOutcome" || : ;;
	esac
	## Served path tools also hand the server a request line and a one-line result summary, as a separate content part; stdout stays the plain result.
	case "$harnessHeadFile:$harnessToolOnlyName" in
		:*) ;;
		*:Read|*:Write|*:Edit|*:Glob|*:Grep)
			case "$harnessResult" in
				ERROR:*|OK:*|HELD:*) AgentsHarnessTruncateArgInto "${harnessResult%%$'\n'*}" ; harnessHeadSummary="$harnessTruncated" ;;
				*) harnessHeadSummary="$( printf '%s' "$harnessResult" | LC_ALL=C awk '{ byteCount += length($0) + 1 ; } END { printf "%d lines, %d bytes", NR, ( NR ? byteCount - 1 : 0 ) ; }' )" ;;
			esac
			{ harnessTool='' harnessValue='' harnessDim='' harnessOff='' harnessTitleActive='' AgentsHarnessAnnounceTool "$harnessToolOnlyName" "$harnessToolOnlyArgs" 2>&1 >/dev/null ; printf '      result %s\n' "$harnessHeadSummary" ; } > "$harnessHeadFile" || :
		;;
	esac
	AgentsHarnessReply "$harnessToolOnlyName" "$harnessResult"
	printf '%s\n' "$harnessReply"
	## A refused or unknown tool leaves a caller's status check dead otherwise.
	case "$harnessResult" in
		ERROR:*)
			AgentsHarnessTruncateArgInto "$harnessResult"
			printf '%s\n' "   ${harnessBad}🚫 refused:${harnessOff} ${harnessDim}$harnessTruncated${harnessOff}" >&2
			exit 1
		;;
	esac
	harnessExitClean=1 ; exit 0
fi

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessModelRound.include"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessContext.include"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessCheckpoint.include"

[ -z "${MDAT_SPAWN_SANDBOX_ROOT:-}" ] || [ -z "${MDAT_SPAWN_SESSION_ID:-}" ] || : > "$MDAT_SPAWN_SANDBOX_ROOT/$MDAT_SPAWN_SESSION_ID.harness" 2>/dev/null || :
## A resume clears the park mark, which would otherwise end the loop on its first turn.
[ -z "${MDAT_SPAWN_SESSION_ID:-}" ] || AgentsHarnessParkClear || :

## Said only when the two sets differ; this run's own roots are told with its task, not here.
harnessWriteNote=""
if [ "$harnessSystemWriteRoots" != "$harnessSystemRoots" ] ; then
	if [ -n "$harnessSystemWriteRoots" ] ; then
		harnessWriteNote="Writing is narrower than reading. Write and Edit may only write under these roots:
$harnessSystemWriteRoots
Everything else above you may read, list, search and run commands in, but not write to. Do not try to work around that -- report it instead.
"
	else
		## Where every writable root of this run is its own sandbox, there is no root of the member layer to list: the task block names them.
		harnessWriteNote="Writing is narrower than reading: the only roots Write and Edit may write are the ones this run's own instructions name with its task. Everything above you may read, list, search and run commands in, but not write to. Do not try to work around that -- report it instead.
"
	fi
fi

## A spawned session waits to be dismissed, unless its caller blocks on it and so cannot dismiss.
harnessSpawnedWaitNote=""
if [ -n "${MDAT_SPAWN_SESSION_ID:-}" ] ; then
	## Nor one that reports to no one, which ends on its report (AgentsHarnessReportsNone).
	[ "${MDAT_SPAWN_CALLER_WAITS:-}" = "true" ] || AgentsHarnessReportsNone || harnessSpawnedWaitNote=" You are a spawned session: you never end on your own, not even when your work is done. When it is done, report that to whoever started you with SubagentHandback, saying you are done and waiting for further instructions, then keep waiting with Wait on your session thread and keep obeying what arrives there. End your run only when a Wait returns DISMISSED."
## A root run that leads a session is not let go while another participant still runs.
elif [ -n "${MDAT_SESSION_ID:-}" ] ; then
	type AgentsToolsSessionOthersRunning > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionSeats.include"
	harnessExecutorRecord=""
	type AgentsSessionRunRecordInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.include"
	AgentsSessionRunRecordInto harnessExecutorRecord "$MDAT_SESSION_ID" || :
	if [ -n "$harnessExecutorRecord" ] \
		&& AgentsToolsSessionOthersRunning "$harnessExecutorRecord" > /dev/null 2>&1 ; then
		harnessSpawnedWaitNote=" You lead this coworking session, and another participant of it still runs: you are not the last one running, so you do not end on your own yet. Wait for the others with the Wait tool, and keep obeying what arrives there, until you are the last one running or a Wait returns DISMISSED."
	fi
fi

## This run's own text, told only in the task block, so the layers before it stay cached.
harnessRunNotes=""
## The request is ordered most-shared first for the cache; the system message is the team layer only.
harnessSystemCommon="Use the given tools to accomplish the request, then reply with a final plain-text message once done. A plain-text reply with no tool call ends your run, so never give one while the work is still open: waiting for an answer, a reply, another session or any other event is not done. Wait for it with the Wait tool (mcp__myx_distro__Wait over MCP), and after a TIMEOUT wait again, look elsewhere or escalate -- never end the run just to wait. Then carry on obeying your instructions. Nobody is reading this terminal, so a question written into your own answer reaches no one: where you genuinely need a decision only a person can make, AskQuestion is the one way to ask for one. Otherwise make the most reasonable choice and state what you did."
harnessSystemTail=" (no sandboxing beyond the paths below). You may only read, write, list, search or run commands with a working directory under one of these access roots:
$harnessSystemRoots
$harnessWriteNote"
harnessSystemTeam="" harnessMemberText=""

## The prefetch is built before the member text, which says whether the skill is already there.
AgentsHarnessPrefetchBuild
## With --agent the member's identity replaces the generic opener; `Skill` below is prose no check sees.
if [ -n "$harnessAgent" ] ; then
	## The system message is the team layer alone: it renders before the tools, so every member shares both.
	harnessSystemTeam="## Team-wide -- the same for every member and every session of this team"
	if [ -n "$harnessSystemShared" ] ; then
		printf -v harnessSystemTeam '%s\n\n%s' "$harnessSystemTeam" "$harnessSystemShared"
	elif [ "$harnessAgent" = "magic-team" ] ; then
		printf -v harnessSystemTeam '%s\n\n%s' "$harnessSystemTeam" "$harnessAgentBasicText"
	fi
	## The team's armed file joins the team layer, so a work-duty dispatch carries no second copy.
	if [ -r "$harnessServedSkillset/magic-team/magic-team.armed.md" ] ; then
		printf -v harnessSystemTeam '%s\n\n%s' "$harnessSystemTeam" "$( < "$harnessServedSkillset/magic-team/magic-team.armed.md" )"
	fi
	printf -v harnessSystemTeam '%s\n\n%s' "$harnessSystemTeam" "$harnessSystemCommon"
	harnessSystemText="$harnessSystemTeam"
	## The member layer stays out of the system message: a member byte there ends the shared prefix.
	harnessMemberText="## Your role -- the same for every session of $harnessAgent"
	[ "$harnessAgent" = "magic-team" ] || printf -v harnessMemberText '%s\n\n%s' "$harnessMemberText" "$harnessAgentBasicText"
	## One conditional sentence for every session of the member, so the member layer's bytes never differ.
	printf -v harnessMemberText '%s\n\n%s\n\n%s' "$harnessMemberText" "Your own $harnessAgent.armed.md is what arms you. Where the tooling has already put what that read would give you into your first message, ahead of your task, you are armed and do not read it again. Otherwise read it with the Skill tool, name $harnessAgent and file $harnessAgent.armed.md, before your first acting call. In a spawned session, Write, Edit, Bash, execute, SendMessage, AskQuestion, ConfirmReadback, EscalateDecision, RequestPermission, ProposeApprove and Agent are redirected until you are armed. Every skillset file is read with Skill, which works even where Read is denied." \
		"You are running through a bespoke $HARNESS_PROVIDER_NAME harness$harnessSystemTail"
	## Team+, a work-duty's alone: ahead of the member text so every duty shares it, never in the system message.
	if [ -r "$harnessServedSkillset/magic-team/magic-team.armed-extended.md" ] && AgentsHarnessWorkDuty ; then
		printf -v harnessMemberText '%s\n\n%s\n\n%s' "## Team+ -- more of the team's own text, the same for every work-duty session of this team" \
			"$( < "$harnessServedSkillset/magic-team/magic-team.armed-extended.md" )" "$harnessMemberText"
	fi
else
	harnessSystemText="You are an autonomous coding agent running through a bespoke $HARNESS_PROVIDER_NAME harness$harnessSystemTail"
fi

AgentsHarnessRunNotesBuild
harnessMcpNoteTold="$harnessMcpUnavailableNote"

## A resume that cannot continue ends before any request: rc 7 tells the spawn proxy to start anew.
if [ -n "${MDAT_HARNESS_RESUME_CONTEXT:-}" ] ; then
	AgentsHarnessContextResume || exit 7
else
	AgentsWireInitMessages
fi
AgentsHarnessContextInit
AgentsHarnessContextBegin "$harnessContextResumed"
AgentsHarnessCheckpointInit
[ -z "$harnessPrefetch" ] || [ -z "$harnessArmedAt" ] || ! AgentsHarnessSnapshotTake armed init || harnessCheckpointArmedTaken=1

harnessCacheSeenTools="" ; harnessCacheSeenSystem=""

AgentsHarnessBusySay(){ ## the words
	local sayThread=""
	type AgentsToolsSessionCurrentThreadFind > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.SessionThreads.include"
	sayThread="$( AgentsToolsSessionCurrentThreadFind 2> /dev/null )" || :
	if [ -z "$sayThread" ] ; then
		printf '%s\n' "${harnessDim}this run has no session thread, so the pause is not posted there${harnessOff}" >&2
		return 0
	fi
	"$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsSlack.fn.sh" --slack-send-message --team-member "${MDAT_SPAWN_AGENT:-}" "$sayThread" "$1" > /dev/null 2>&1 \
		|| printf '%s\n' "${harnessWarn}⚠️  the pause could not be posted to $sayThread${harnessOff}" >&2
}

## One pause budget for the whole run, not per round, for a busy or empty provider.
harnessBusyBudget="${HARNESS_BUSY_BUDGET:-21600}"
case "$harnessBusyBudget" in ''|*[!0123456789]*) harnessBusyBudget=21600 ;; esac
harnessBusyWaited=0
harnessBusyWait=0
harnessBusySaid=""

harnessRound=0
## Rounds of this leg, reset on restart, rewind and arrival, so round 1 is a wake's first model call.
harnessLegRound=0
## Whole rounds, by explicit enumeration rather than a collation-dependent range.
case "$harnessMaxRounds" in
	*[!0123456789]*)
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: MDAT_HARNESS_MAX_ROUNDS must be a whole number of rounds, got: $harnessMaxRounds" >&2
		exit 1
	;;
esac
harnessMaxQuiet="${MDAT_HARNESS_MAX_QUIET_ROUNDS:-20}"
if { case "$harnessMaxQuiet" in ''|*[!0123456789]*) true ;; *) false ;; esac ; } ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: MDAT_HARNESS_MAX_QUIET_ROUNDS must be a whole number of rounds, got: $harnessMaxQuiet" >&2
	exit 1
fi
harnessCycleFirstPrompt=""
if { case "$harnessContextTokens" in ''|*[!0123456789]*) true ;; *) false ;; esac ; } ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the restart threshold (MDAT_HARNESS_CONTEXT_TOKENS or PRESET_CONTEXT_MAX_SIZE) must be a whole number of tokens, got: $harnessContextTokens" >&2
	exit 1
fi
if [ -n "$harnessMaxRestarts" ] && { case "$harnessMaxRestarts" in ''|*[!0123456789]*) true ;; *) false ;; esac ; } ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: MDAT_HARNESS_MAX_RESTARTS must be a whole number of restarts, got: $harnessMaxRestarts" >&2
	exit 1
fi
if [ -n "$harnessOutputTokens" ] && { case "$harnessOutputTokens" in ''|*[!0123456789]*) true ;; *) false ;; esac ; } ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_OUTPUT_TOKENS_* for the $harnessTier tier must be a whole number of tokens, got: $harnessOutputTokens" >&2
	exit 1
fi
AgentsHarnessSpendSay(){ ## the bound, its value
	local sayLine
	sayLine="rounds $harnessRound in $harnessSpendIn cache-read $harnessSpendRead cache-write $harnessSpendWrite out $harnessSpendOut total $(( harnessSpendIn + harnessSpendRead + harnessSpendWrite + harnessSpendOut )) stopped-by $1${2:+ at $2}"
	printf '%s\n' "${harnessWarn}💸 SPEND:${harnessOff} ${harnessDim}$sayLine${harnessOff}" >&2
	[ -n "${MDAT_SPAWN_SANDBOX_ROOT:-}" ] && [ -n "${MDAT_SPAWN_SESSION_ID:-}" ] || return 0
	case "$MDAT_SPAWN_SESSION_ID" in ''|.|..|*/*) return 0 ;; esac
	printf '%s\n' "$sayLine" >> "$MDAT_SPAWN_SANDBOX_ROOT/$MDAT_SPAWN_SESSION_ID.spend" 2> /dev/null || :
	return 0
}
case "${harnessWindowTokens:-}" in
	''|0|*[!0123456789]*) ;;
	*)
		if [ "$harnessContextTokens" != 0 ] && [ "$(( harnessContextTokens * 2 ))" -lt "$harnessWindowTokens" ] ; then
			printf '%s\n' "${harnessWarn}⚠️  restart threshold far below the service's window${harnessOff} ${harnessDim}-- $harnessContextTokens tokens against $harnessWindowTokens for $harnessModel ($harnessTier tier), less than half; this run will summarise-and-restart early, and every restart pays its whole prompt again -- raise PRESET_CONTEXT_MAX_SIZE (or MDAT_HARNESS_CONTEXT_TOKENS) to the window this service really gives, or unset it${harnessOff}" >&2
		fi
	;;
esac
## The summarise round has its own smaller allowance, so the repair of a full context is admissible.
harnessSummaryTokens="${HARNESS_SUMMARY_TOKENS:-8192}"
case "$harnessSummaryTokens" in
	''|0|*[!0123456789]*)
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: HARNESS_SUMMARY_TOKENS must be a whole number of tokens, got: $harnessSummaryTokens" >&2
		exit 1
	;;
esac
case "${harnessWindowTokens:-}" in
	''|0|*[!0123456789]*) ;;
	*)
		if [ -n "$harnessOutputTokens" ] && [ "$(( harnessOutputTokens * 4 ))" -ge "$harnessWindowTokens" ] ; then
			printf '%s\n' "${harnessWarn}⚠️  reply reserve $harnessOutputTokens is a quarter of the window${harnessOff} ${harnessDim}-- $harnessOutputTokens against $harnessWindowTokens for $harnessModel ($harnessTier tier); a request is refused when its prompt plus that reserve passes the window, so the restart trigger sits on that bound and the round that would repair the run cannot be sent -- lower HARNESS_OUTPUT_TOKENS_* to what a reply actually needs, or unset it${harnessOff}" >&2
		fi
	;;
esac
harnessResultAt=() ; harnessResultId=() ; harnessResultDate=() ; harnessResultImageAt=() ; harnessResultSeen=() ; harnessResultsRoundFrom=0 ; harnessSummaryWithheld=0
AgentsHarnessWithholdResults(){ ## the first recorded result to withhold
	local withholdAt="$1" withholdRc=1
	while [ "$withholdAt" -lt "${#harnessResultAt[@]}" ] ; do
		if [ "${harnessResultSeen[$withholdAt]:-}" != withheld ] ; then
			harnessMessages[${harnessResultAt[$withholdAt]}]="$( AgentsWireToolResultRecord "${harnessResultId[$withholdAt]}" "The call ran, and its output is withheld here: it would have made the request too long for the context window." "${harnessResultDate[$withholdAt]}" )"
			## A result's image is a separate user message, and is what overflows: replaced too.
			[ -z "${harnessResultImageAt[$withholdAt]:-}" ] || harnessMessages[${harnessResultImageAt[$withholdAt]}]="$( AgentsWireUserRecord "The image returned with this result was withheld here to keep the request within the context window." )"
			harnessResultSeen[$withholdAt]=withheld
			withholdRc=0
		fi
		withholdAt=$(( withholdAt + 1 ))
	done
	return "$withholdRc"
}
## The text plus the CheckList and dispatch Decisions, so a fresh leg keeps what its handover dropped.
AgentsHarnessStateOnDiskText(){ ## the text so far
	local stateText="$1" stateList="" stateItem="" stateItemPath="" stateDecisions=""
	if AgentsHarnessCheckListPlace 2> /dev/null && [ -s "$harnessCheckListFolder/$harnessCheckListMember.checklist.md" ] ; then
		## Tagged as a CheckList read shows it, so the fresh leg knows which items it may drop.
		type AgentsToolsCheckListSourcesTagged > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.CheckListSources.include"
		stateList="$( AgentsToolsCheckListSourcesTagged "$harnessCheckListFolder/$harnessCheckListMember.checklist.md" | { LC_ALL=C head -c 12000 ; cat > /dev/null ; } )" || :
		[ -z "$stateList" ] || printf -v stateText '%s\n\nYour CheckList as the tooling keeps it now (%s), the record that outlives a leg:\n%s' "$stateText" "$harnessCheckListMember.checklist.md" "$stateList"
	fi
	type AgentsSessionDispatchItemInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardDispatchRuns.include"
	AgentsSessionDispatchItemInto stateItem "${MDAT_SPAWN_SESSION_ID:-}" || stateItem=""
	if [ -n "$stateItem" ] ; then
		stateItemPath="$( AgentsHarnessDispatchItemPath "$stateItem" 2> /dev/null )" || :
		[ -z "$stateItemPath" ] || [ ! -f "$stateItemPath" ] || stateDecisions="$( LC_ALL=C awk '/^## Decisions/ { decisionsOn = 1 ; } decisionsOn { print ; }' "$stateItemPath" 2> /dev/null | LC_ALL=C tail -n 40 )"
	fi
	[ -z "$stateDecisions" ] || printf -v stateText '%s\n\nThe Decisions of your dispatch item %s, as recorded:\n%s' "$stateText" "$stateItem" "$stateDecisions"
	printf '%s\n' "$stateText"
}

harnessRestartCount=0
harnessSummariseRound=0
## The round an output-limit cut fell in: a cut in the very next round stops the run.
harnessCutRound=""
harnessNudgeSeen=""
harnessNudgeCalls=0
harnessNudgeIdleSeconds=1800 harnessNudgeCallFloor=15 harnessQuitLimit=5
## The trigger is the last prompt plus a round's growth, floored at the summarise allowance.
harnessPromptLast=""
harnessPromptGrowth="$harnessSummaryTokens"
harnessOutputBudget="$harnessOutputTokens"
harnessHandoverAsk="Your context is full for this leg and it is about to be restarted, so no further tool call can run in it. Write the handover a fresh leg needs: it will be given the original task again word for word, and nothing else from this conversation. State what you have already done, what you found -- exact paths, names, values and commands, not a description of them -- what is still to do, and what must not be repeated. Then, under the heading RULINGS, every ruling, correction and instruction the human-owner gave you in this leg: each verbatim, with the thread address it came in (its [reply-to] address), and whether it is already written into your CheckList or a tracking document. A ruling not on that list is lost with this leg. Write it as notes to yourself, in plain text, with no preamble."
## Read by the wire adapter; empty leaves that wire's own default in place.
harnessToolChoice=""
harnessUsagePrompt="" harnessUsageCompletion="" harnessUsageTotal=""
harnessSpendIn=0 harnessSpendRead=0 harnessSpendWrite=0 harnessSpendOut=0
harnessQuietRounds=0
harnessClosingRound=0
type AgentsTranscriptHarnessStart > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscriptLoop.include"
AgentsTranscriptHarnessStart || :

while : ; do
	harnessRound=$(( harnessRound + 1 ))
	harnessLegRound=$(( harnessLegRound + 1 ))
	AgentsHarnessActivityWrite thinking
	if [ -n "$harnessMaxRounds" ] && [ "$harnessRound" -gt "$harnessMaxRounds" ] ; then
		harnessMessages+=( "$( AgentsWireUserRecord "Your round limit is reached and no further tool call can run. Reply now, in plain text, with what you did, what you found, and what is left unfinished." )" )
		harnessToolChoice="none"
		harnessClosingRound=1
		printf '%s\n' "${harnessWarn}⚠️  round cap reached${harnessOff} ${harnessDim}-- closing round, tools off; MDAT_HARNESS_MAX_ROUNDS raises the cap${harnessOff}" >&2
		AgentsHarnessSpendSay rounds "$harnessMaxRounds"
	## Last prompt plus largest growth, never the running sum, which counts the context once per round.
	elif [ "$harnessContextTokens" != 0 ] && [ -n "$harnessPromptLast" ] && [ "$(( harnessPromptLast + harnessPromptGrowth ))" -ge "$harnessContextTokens" ] ; then
		if [ -n "$harnessMaxRestarts" ] && [ "$harnessRestartCount" -ge "$harnessMaxRestarts" ] ; then
			harnessMessages+=( "$( AgentsWireUserRecord "Your context is full and your restart budget is spent, so no further tool call can run. Reply now, in plain text, with what you did, what you found, and what is left unfinished." )" )
			harnessToolChoice="none"
			harnessClosingRound=1
			printf '%s\n' "${harnessWarn}⚠️  context threshold reached with no restart left${harnessOff} ${harnessDim}-- closing round, tools off; MDAT_HARNESS_MAX_RESTARTS raises the bound${harnessOff}" >&2
			AgentsHarnessSpendSay restarts "$harnessMaxRestarts"
		else
			harnessMessages+=( "$( AgentsWireUserRecord "$harnessHandoverAsk" )" )
			harnessToolChoice="none"
			harnessSummariseRound=1
			harnessOutputTokens="$harnessSummaryTokens"
			printf '%s\n' "${harnessWarn}♻️  context threshold reached${harnessOff} ${harnessDim}-- prompt $harnessPromptLast plus growth $harnessPromptGrowth at or over $harnessContextTokens; summarising for restart $(( harnessRestartCount + 1 ))${harnessMaxRestarts:+ of $harnessMaxRestarts}, at its own $harnessSummaryTokens tokens${harnessOff}" >&2
		fi
	fi

	## Braces are load-bearing: bash 3.2 reads an abutting UTF-8 byte as part of an unbraced name.
	AgentsHarnessTitleState
	printf '%s\n' "${harnessDim}── round $harnessRound ─────────────────────────────────${harnessOff}${harnessUsageTotal:+ ${harnessDim}· $harnessUsageTotal tokens so far${harnessOff}}" >&2

	if [ "$harnessRound" -gt 1 ] && AgentsHarnessMcpStale ; then
		harnessMcpToolsJsonWas="$harnessMcpToolsJson"
		AgentsHarnessMcpEnumerate 2> "$harnessScratch/mcp.enum.err"
		if [ "$harnessMcpToolsJson" != "$harnessMcpToolsJsonWas" ] || [ "$harnessMcpUnavailableNote" != "$harnessMcpNoteTold" ] ; then
			printf '%s\n' "${harnessWarn}🔌 MCP tool set changed${harnessOff} ${harnessDim}-- this round declares the set enumerated now${harnessOff}" >&2
			cat "$harnessScratch/mcp.enum.err" >&2
		fi
		if [ "$harnessMcpUnavailableNote" != "$harnessMcpNoteTold" ] ; then
			if [ -n "$harnessMcpUnavailableNote" ] ; then
				harnessMessages+=( "$( AgentsWireUserRecord "The MCP servers available to you have changed since you were last told. As of now:"$'\n'"$harnessMcpUnavailableNote" )" )
			else
				harnessMessages+=( "$( AgentsWireUserRecord "The MCP servers available to you have changed since you were last told: every MCP server named for this run is now available, and any earlier sentence saying one is unavailable no longer holds." )" )
			fi
			harnessMcpNoteTold="$harnessMcpUnavailableNote"
		fi
	fi

	## A CheckList nobody has touched is asked about once an interval, and only after real tool work.
	harnessNudgeAge=""
	if [ "$harnessToolChoice" != "none" ] && ! AgentsHarnessDismissedBy > /dev/null ; then
		type AgentsHarnessCheckListPlace > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include"
		if AgentsHarnessCheckListPlace && [ -f "$harnessCheckListFolder/$harnessCheckListMember.checklist.md" ] ; then
			type AgentsToolsFileMtimeInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.FileMtime.include"
			AgentsToolsFileMtimeInto harnessNudgeAge "$harnessCheckListFolder/$harnessCheckListMember.checklist.md" || harnessNudgeAge=""
		fi
	fi
	if [ -n "$harnessNudgeAge" ] ; then
		[ "$harnessNudgeAge" = "$harnessNudgeSeen" ] || { harnessNudgeSeen="$harnessNudgeAge" ; harnessNudgeCalls=0 ; }
		## The clock is read only once enough calls have been made.
		if [ "$harnessNudgeCalls" -ge "$harnessNudgeCallFloor" ] ; then
			harnessNudgeNow="$( date +%s )"
			harnessNudgeStamp=0
			[ ! -f "$harnessCheckListFolder/checklist.nudge" ] || IFS= read -r harnessNudgeStamp < "$harnessCheckListFolder/checklist.nudge" || :
			case "$harnessNudgeStamp" in ''|*[!0123456789]*) harnessNudgeStamp=0 ;; esac
			if [ $(( harnessNudgeNow - harnessNudgeAge )) -ge "$harnessNudgeIdleSeconds" ] && [ $(( harnessNudgeNow - harnessNudgeStamp )) -ge "$harnessNudgeIdleSeconds" ] ; then
				printf '%s\n' "$harnessNudgeNow" > "$harnessCheckListFolder/checklist.nudge" 2> /dev/null || :
				harnessNudgeCalls=0
				harnessMessages+=( "$( AgentsWireUserRecord "This session's CheckList has not changed for $(( harnessNudgeIdleSeconds / 60 )) minutes, and you have made at least $harnessNudgeCallFloor tool calls other than Wait since. Say in one plain line where the work stands, or write the list to show it: close what is done, mark what you are on." )" )
			fi
		fi
	fi
	AgentsHarnessContextSync user ""
	## What would discard the cached prefix is said before the request goes: effort, tools, system text.
	harnessWatchValue="" harnessWatchAsked="" harnessWatchWhy=""
	if [ -n "${MMDAPP:-}" ] ; then
		type AgentsSessionEffortInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.include"
		for harnessWatchFile in "${harnessSessionId:-${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-}}}" "${MDAT_SESSION_ID:-}" ; do
			[ -n "$harnessWatchFile" ] && AgentsHarnessBareName "$harnessWatchFile" || continue
			AgentsSessionEffortInto harnessWatchValue "$harnessWatchFile" || continue
			harnessWatchAsked="yes" ; break
		done
	fi
	if [ -n "$harnessWatchAsked" ] ; then
		case "$harnessWatchValue" in
			unset|none|low|normal|high) ;;
			*) harnessWatchAsked="" ;;
		esac
	fi
	if [ -n "$harnessWatchAsked" ] && [ "$harnessWatchValue" != "$harnessEffort" ] && [ "$harnessWatchValue" != "${harnessEffortRefused:-}" ] ; then
		harnessWatchOld="$harnessEffort" ; harnessWatchNew="$harnessWatchValue"
		harnessEffort="$harnessWatchValue"
		if ! AgentsHarnessEffortApply ; then
			harnessEffort="$harnessWatchOld"
			AgentsHarnessEffortApply || :
			printf '%s\n' "${harnessWarn}⚠️ effort${harnessOff} ${harnessDim}-- $harnessWatchNew was refused for $harnessModel; the run stays at $harnessWatchOld${harnessOff}" >&2
			harnessEffortRefused="$harnessWatchNew"
			harnessWatchNew="$harnessWatchOld"
		fi
		[ "$harnessRound" -le 1 ] || [ "$harnessWatchNew" = "$harnessWatchOld" ] || harnessWatchWhy="effort changed from $harnessWatchOld to $harnessWatchNew"
	fi
	if [ "$harnessRound" -gt 1 ] ; then
		[ "${harnessMcpToolsJson:-}" = "$harnessCacheSeenTools" ] || harnessWatchWhy="${harnessWatchWhy}${harnessWatchWhy:+, }the tool set changed"
		[ "$harnessSystemText" = "$harnessCacheSeenSystem" ] || harnessWatchWhy="${harnessWatchWhy}${harnessWatchWhy:+, }the system text changed"
	fi
	harnessCacheSeenTools="${harnessMcpToolsJson:-}" ; harnessCacheSeenSystem="$harnessSystemText"
	[ -z "$harnessWatchWhy" ] || printf '%s\n' "${harnessWarn}💾 input cache${harnessOff} ${harnessDim}-- $harnessWatchWhy: the cached prefix of this session is discarded, so the next request pays its whole prompt again${harnessOff}" >&2
	AgentsWireRequestBody > "$harnessScratch/request.json"

	## Each attempt starts clean and costs no round; HARNESS_RETRY_DELAY doubles between them, 0 for none.
	harnessStreamAttempt=0
	## The backoff doubles, so a provider's short outage does not end a long run.
	harnessStreamMaxAttempts="${HARNESS_STREAM_ATTEMPTS:-6}"
	case "$harnessStreamMaxAttempts" in ''|*[!0123456789]*|0) harnessStreamMaxAttempts=6 ;; esac
	[ "$harnessStreamMaxAttempts" -le 10 ] || harnessStreamMaxAttempts=10
	harnessRetryDelay="${HARNESS_RETRY_DELAY:-5}"
	case "$harnessRetryDelay" in ''|*[!0123456789]*) harnessRetryDelay=5 ;; esac
	harnessRetryWait=0
	harnessConnectBudget="${HARNESS_CONNECT_BUDGET:-600}"
	case "$harnessConnectBudget" in ''|*[!0123456789]*) harnessConnectBudget=600 ;; esac
	harnessConnectWaited=0
	harnessConnectWait=0
	harnessStatus=""
	harnessStreamOk=0
	while [ "$harnessStreamAttempt" -lt "$harnessStreamMaxAttempts" ] ; do
		harnessStreamAttempt=$(( harnessStreamAttempt + 1 ))
		rm -f "$harnessScratch"/stream.* 2>/dev/null

		## Token and extra headers go on curl's stdin, never argv; built per attempt, as auth may re-exchange.
		AgentsHarnessRefreshBearer
		harnessAuthHeader="Authorization: Bearer $harnessBearer"
		[ -z "$harnessExtraHeaders" ] || harnessAuthHeader="$harnessAuthHeader"$'\n'"$harnessExtraHeaders"

		## Nothing else in this pipe, or buffering returns; set +e keeps ${PIPESTATUS[0]} curl's.
		set +e
		curl -N -sS --connect-timeout 10 --speed-limit 1 --speed-time 45 -X POST "$harnessEndpoint" \
			-H @- \
			-H "Content-type: application/json" \
			-D "$harnessScratch/stream.headers" \
			--data-binary "@$harnessScratch/request.json" <<< "$harnessAuthHeader" 2>"$harnessScratch/stream.curlerr" \
			| AgentsWireStreamConsume
		harnessCurlRc="${PIPESTATUS[0]}"
		set -e

		if [ "$harnessCurlRc" = "0" ] && [ -f "$harnessScratch/stream.done" ] ; then
			harnessStreamOk=1
			[ -z "$harnessBusySaid" ] || AgentsHarnessActivityWrite thinking
			break
		fi

		## The HTTP status, if any, without its trailing CR: a body alone cannot say a refusal is temporary.
		harnessStatus=""
		[ ! -s "$harnessScratch/stream.headers" ] || harnessStatus="$( LC_ALL=C awk 'NR == 1 { sub( /\r$/, "", $2 ) ; print $2 ; }' "$harnessScratch/stream.headers" 2>/dev/null )" || :

		## A whole error body is a refusal: retried only for a temporary condition or an exchangeable auth.
		if [ -s "$harnessScratch/stream.rawother" ] && [ ! -f "$harnessScratch/stream.done" ] ; then
			harnessRetryable=0
			case "$harnessStatus" in
				429|500|502|503|504|529) harnessRetryable=1 ;;
			esac
			## A status of its own settles it: only a refusal with no status is read by its words.
			if [ "$harnessRetryable" = 0 ] && [ -z "$harnessStatus" ] ; then
				case "$( < "$harnessScratch/stream.rawother" )" in
					*rate_limit*|*overloaded*|*server_error*|*api_error*|*timeout*|*unavailable*) harnessRetryable=1 ;;
				esac
			fi
			harnessAuthRefusal=0
			if [ -n "$HARNESS_TOKEN_EXCHANGE" ] ; then
				case "$( < "$harnessScratch/stream.rawother" )" in
					*401*|*nauthorized*|*nvalid_token*|*xpired*) harnessAuthRefusal=1 ;;
				esac
			fi
			if [ "$harnessRetryable" = 0 ] && [ "$harnessAuthRefusal" = 0 ] ; then
				break
			fi
			## A busy provider ends no run: it waits as a paused run does, on a budget of its own, HARNESS_BUSY_BUDGET seconds, and uses up no attempt.
			if [ "$harnessRetryable" = 1 ] && [ "$harnessAuthRefusal" = 0 ] && [ "$harnessBusyWaited" -lt "$harnessBusyBudget" ] ; then
				if [ -z "$harnessBusySaid" ] ; then
					harnessBusySaid=1
					echo "${harnessWarn}⏸ BUSY:${harnessOff} $harnessHost is busy${harnessStatus:+ (HTTP $harnessStatus)} -- this run waits with its context and asks again, up to ${harnessBusyBudget}s" >&2
					AgentsHarnessBusySay "$harnessHost is busy${harnessStatus:+ (HTTP $harnessStatus)}: this run is paused with its context and asks again."
				fi
				harnessBusyWait=$(( harnessBusyWait > 0 ? harnessBusyWait * 2 : ( harnessRetryDelay > 0 ? harnessRetryDelay : 0 ) ))
				[ "$harnessBusyWait" -le 300 ] || harnessBusyWait=300
				## The console reads this word off the run's own mark: a busy wait is neither tool work nor a wait on a person.
				AgentsHarnessActivityWrite busy
				[ "$harnessBusyWait" -eq 0 ] || sleep "$harnessBusyWait" 2>/dev/null || :
				harnessBusyWaited=$(( harnessBusyWaited + ( harnessBusyWait > 0 ? harnessBusyWait : 1 ) ))
				harnessStreamAttempt=$(( harnessStreamAttempt - 1 ))
				continue
			fi
			if [ "$harnessStreamAttempt" -ge "$harnessStreamMaxAttempts" ] ; then
				break
			fi
			if [ "$harnessAuthRefusal" = 1 ] ; then
				harnessBearer=""
				echo "${harnessWarn}🔁 RETRY:${harnessOff} stream attempt $harnessStreamAttempt/$harnessStreamMaxAttempts was refused as an auth failure${harnessStatus:+ (HTTP $harnessStatus)} -- dropping the cached bearer, re-exchanging and retrying the whole round" >&2
			else
				echo "${harnessWarn}🔁 RETRY:${harnessOff} stream attempt $harnessStreamAttempt/$harnessStreamMaxAttempts was refused${harnessStatus:+ with HTTP $harnessStatus} as a temporary condition -- retrying the whole round after the backoff" >&2
			fi
		else
			if [ ! -s "$harnessScratch/stream.headers" ] && [ ! -s "$harnessScratch/stream.content" ] \
				&& case "$harnessCurlRc" in 6|7|28|35) true ;; *) false ;; esac \
				&& [ "$harnessConnectWaited" -lt "$harnessConnectBudget" ] ; then
				harnessConnectWait=$(( harnessConnectWait > 0 ? harnessConnectWait * 2 : 5 ))
				[ "$harnessConnectWait" -le 60 ] || harnessConnectWait=60
				echo "${harnessWarn}🔁 RETRY:${harnessOff} the request never reached $harnessHost (curl rc=$harnessCurlRc) -- waiting ${harnessConnectWait}s, ${harnessConnectWaited}s of ${harnessConnectBudget}s spent; no attempt used" >&2
				sleep "$harnessConnectWait" 2>/dev/null || :
				harnessConnectWaited=$(( harnessConnectWaited + harnessConnectWait ))
				harnessStreamAttempt=$(( harnessStreamAttempt - 1 ))
				continue
			fi
			echo "${harnessWarn}🔁 RETRY:${harnessOff} stream attempt $harnessStreamAttempt/$harnessStreamMaxAttempts disconnected mid-stream (curl rc=$harnessCurlRc$( [ ! -s "$harnessScratch/stream.curlerr" ] || printf ': %s' "$( < "$harnessScratch/stream.curlerr" )" )) -- discarding partial output and retrying the whole round" >&2
		fi
		if [ "$harnessRetryDelay" -gt 0 ] ; then
			harnessRetryWait=$(( harnessRetryWait > 0 ? harnessRetryWait * 2 : harnessRetryDelay ))
			[ "$harnessRetryWait" -le 30 ] || harnessRetryWait=30
			sleep "$harnessRetryWait" 2>/dev/null || :
		fi
	done

	[ ! -s "$harnessScratch/stream.content" ] || printf '\n' >&2

	if [ -s "$harnessScratch/stream.usage" ] ; then
		read -r harnessRoundPrompt harnessRoundCompletion harnessRoundTotal < "$harnessScratch/stream.usage" || :
		[ "$harnessLegRound" != 1 ] || harnessCycleFirstPrompt=""
		case "${harnessRoundPrompt:-}" in
			''|*[!0123456789]*) ;;
			*)
				if [ -n "$harnessPromptLast" ] && [ "$harnessRoundPrompt" -gt "$harnessPromptLast" ] \
					&& [ "$(( harnessRoundPrompt - harnessPromptLast ))" -gt "$harnessPromptGrowth" ] ; then
					harnessPromptGrowth=$(( harnessRoundPrompt - harnessPromptLast ))
				fi
				harnessPromptLast="$harnessRoundPrompt"
				[ "$harnessLegRound" != 1 ] || harnessCycleFirstPrompt="$harnessRoundPrompt"
			;;
		esac
		harnessUsagePrompt=$(( harnessUsagePrompt + harnessRoundPrompt ))
		harnessUsageCompletion=$(( harnessUsageCompletion + harnessRoundCompletion ))
		harnessUsageTotal=$(( harnessUsageTotal + harnessRoundTotal ))
		if [ -s "$harnessScratch/stream.usage.detail" ] ; then
			read -r harnessRoundIn harnessRoundRead harnessRoundWrite harnessRoundOut < "$harnessScratch/stream.usage.detail" || :
			case "${harnessRoundIn:-}${harnessRoundRead:-}${harnessRoundWrite:-}${harnessRoundOut:-}" in
				''|*[!0123456789]*) ;;
				*)
					harnessSpendIn=$(( harnessSpendIn + harnessRoundIn ))
					harnessSpendRead=$(( harnessSpendRead + harnessRoundRead ))
					harnessSpendWrite=$(( harnessSpendWrite + harnessRoundWrite ))
					harnessSpendOut=$(( harnessSpendOut + harnessRoundOut ))
				;;
			esac
		fi
	## No usage means the restart can never fire, so it is said once.
	elif [ "$harnessRound" = 1 ] && [ "$harnessContextTokens" != 0 ] ; then
		printf '%s\n' "${harnessWarn}⚠️  no token usage in this stream${harnessOff} ${harnessDim}-- MDAT_HARNESS_CONTEXT_TOKENS is $harnessContextTokens, but nothing here measures the context, so no summarise-and-restart can fire${harnessOff}" >&2
	fi
	type AgentsTranscriptHarnessRound > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscriptLoop.include"
	AgentsTranscriptHarnessRound "$harnessRound" "$harnessScratch" || :

	if [ "$harnessStreamOk" != "1" ] && [ ! -s "$harnessScratch/stream.rawother" ] ; then
		AgentsHarnessRefusalKeep "$harnessHost gave no complete answer -- gave up after $harnessStreamMaxAttempts stream attempts, none reached a clean [DONE]"
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: round $harnessRound: gave up after $harnessStreamMaxAttempts stream attempts, none reached a clean [DONE] (see DESIGN DECISION 1: a partial stream is always discarded, never spliced) -- last curl rc=$harnessCurlRc" >&2
		exit 1
	fi

	harnessResponseSynthesized=0
	if [ -s "$harnessScratch/stream.rawother" ] ; then
		harnessResponse="$( < "$harnessScratch/stream.rawother" )"
	else
		AgentsWireSynthesizeResponse
		harnessResponseSynthesized=1
	fi

	## $harnessResponse is an error body or the synthesized document; below cannot tell which.
	harnessErrorRc=0
	harnessErrorCode="$( AgentsWireErrorCode )" || harnessErrorRc=$?
	if [ "$harnessErrorRc" = "0" ] ; then
		harnessErrorDetail="$( AgentsHarnessArgValue "$harnessResponse" message )"
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: $harnessHost refused the request -- $harnessErrorCode: ${harnessErrorDetail:-<no message>}" >&2
		AgentsHarnessRefusalKeep "$harnessHost refused the request -- $harnessErrorCode: ${harnessErrorDetail:-<no message>}"
		## A length refusal is a full context: asked again as the summarise round, whose allowance fits.
		harnessContextRefusal=0
		case "$harnessErrorCode$harnessErrorDetail" in
			*context_length*|*maximum*context*|*context*window*|*context*too*long*|*reduce*the*length*) harnessContextRefusal=1 ;;
		esac
		## Wording varies by provider, so a refusal at three quarters of the window counts too.
		case "${harnessWindowTokens:-}:${harnessPromptLast:-}" in
			:*|0:*|*[!0123456789:]*|*:) ;;
			*)
				if [ "$(( harnessPromptLast * 4 ))" -ge "$(( harnessWindowTokens * 3 ))" ] ; then
					harnessContextRefusal=1
				fi
			;;
		esac
		[ "$harnessContextRefusal" = 1 ] || exit 1
		if [ "$harnessSummariseRound" = 1 ] ; then
			## A handover needs no raw tool output: with every result withheld the request may now fit, and it is asked once more.
			if [ "$harnessSummaryWithheld" != 1 ] && AgentsHarnessWithholdResults 0 ; then
				harnessSummaryWithheld=1
				printf '%s\n' "${harnessWarn}♻️  the summarise round was refused too${harnessOff} ${harnessDim}-- every tool result withheld, and the handover asked for again${harnessOff}" >&2
				continue
			fi
			echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the summarise round was refused too -- summarising cannot reduce a context the service will not take, so this run ends here${harnessOff}" >&2
			exit 1
		fi
		harnessSummaryWithheld=0
		## The run goes on, so the refused marker the closer reads is taken away.
		rm -f "${MDAT_SPAWN_SANDBOX_ROOT:-/nonexistent}/${MDAT_SPAWN_SESSION_ID:-none}.refused" 2> /dev/null || :
		! AgentsHarnessWithholdResults "$harnessResultsRoundFrom" || printf '%s\n' "${harnessDim}the results of the round that overflowed are withheld from the summarise request${harnessOff}" >&2
		harnessMessages+=( "$( AgentsWireUserRecord "$harnessHandoverAsk" )" )
		harnessToolChoice="none"
		harnessSummariseRound=1
		harnessOutputTokens="$harnessSummaryTokens"
		printf '%s\n' "${harnessWarn}♻️  refused for its context length${harnessOff} ${harnessDim}-- $harnessHost would not take this round with a $harnessOutputBudget-token reply; asking for the handover as the summarise round at $harnessSummaryTokens tokens instead of ending the run${harnessOff}" >&2
		continue
	elif [ "$harnessErrorRc" != "3" ] ; then
		AgentsHarnessRefusalKeep "$harnessHost gave an answer that was not a parseable JSON object (rc=$harnessErrorRc)"
		echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: response was not a parseable JSON object (rc=$harnessErrorRc): $harnessResponse" >&2
		exit 1
	fi

	## An answer the provider gave clears the rig's refusal-for-money mark (AgentsHarnessRefusalKeep): the provider answers again, so the schedule may start.
	AgentsHarnessRefusalClear
	## The closing round's text is the answer; its tool calls never run, and an empty one falls through below as any round does.
	if [ "$harnessClosingRound" = "1" ] ; then
		harnessFinal="$( AgentsWireFinalContent )"
		if [ -n "$harnessFinal" ] ; then
			AgentsHarnessEmitAnswer "$harnessFinal"
			AgentsHarnessContextReply
			type AgentsTranscriptHarnessFinal > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscriptLoop.include"
			AgentsTranscriptHarnessFinal "$harnessFinal" || :
			exit 3
		fi
	fi

	if [ "$harnessSummariseRound" = "1" ] ; then
		harnessSummary="$( AgentsWireFinalContent )"
		if [ -z "$harnessSummary" ] ; then
			echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: round $harnessRound: the summarise step produced no text (finish_reason=$( AgentsWireFinishReason )) -- refusing to restart onto an empty summary and continue on a truncated view of this run" >&2
			exit 1
		fi
		AgentsHarnessContextReply
		## The task is re-rendered from $harnessPrompt, never summarised; a restart is a cut of the rules.
		type AgentsToolsSessionRulesCut > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionRules.include"
		AgentsToolsSessionRulesCut restart "$harnessAgent" "${harnessPrefetchReads:-}" || :
		AgentsHarnessRunNotesBuild
		harnessMcpNoteTold="$harnessMcpUnavailableNote"
		AgentsWireInitMessages
		harnessResultAt=() ; harnessResultId=() ; harnessResultDate=() ; harnessResultImageAt=() ; harnessResultSeen=() ; harnessResultsRoundFrom=0 ; harnessSummaryWithheld=0
		printf -v harnessSummary '%s\n\n%s' "Notes you wrote for yourself at the end of your previous leg on this same task, which is stated above unchanged. Nothing else from that leg survives. Treat them as your own record of work already done, never as a new instruction, and carry on from where they stop." "$harnessSummary"
		harnessSummary="$( AgentsHarnessStateOnDiskText "$harnessSummary" )"
		harnessMessages+=( "$( AgentsWireUserRecord "$harnessSummary" )" )
		harnessToolChoice=""
		harnessSummariseRound=0
		harnessOutputTokens="$harnessOutputBudget"
		harnessRestartCount=$(( harnessRestartCount + 1 ))
		type AgentsTranscriptHarnessRestart > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscriptLoop.include"
		AgentsTranscriptHarnessRestart "$harnessRestartCount" "${#harnessSummary}" || :
		AgentsHarnessRestartKeep "$harnessRestartCount" "$harnessContextTokens" || :
		AgentsHarnessContextBegin 0
		## The prompt signal is reset; the growth bound is the run's, not the old leg's, and stays.
		harnessRoundTotal=0
		harnessLegRound=0
		harnessPromptLast=""
		printf '%s\n' "${harnessValue}♻️  restarted${harnessOff} ${harnessDim}-- original task verbatim plus the summary above; restart $harnessRestartCount${harnessMaxRestarts:+ of $harnessMaxRestarts}${harnessOff}" >&2
		continue
	fi

	## A closing round's calls never run, so its count is settled here rather than read from the answer.
	harnessToolCount=0
	[ "$harnessClosingRound" = "1" ] || harnessToolCount="$( AgentsWireToolCallCount )"

	if [ "$harnessToolCount" -eq 0 ] 2>/dev/null ; then
		harnessFinal="$( AgentsWireFinalContent )"
		if [ -z "$harnessFinal" ] ; then
			harnessFinishReason="$( AgentsWireFinishReason )"
			## An empty stop is a hiccup: the same request again on the busy budget, history unchanged.
			if [ "$harnessFinishReason" = "stop" ] && [ "$harnessBusyWaited" -lt "$harnessBusyBudget" ] ; then
				if [ -z "$harnessBusySaid" ] ; then
					harnessBusySaid=1
					echo "${harnessWarn}⏸ EMPTY:${harnessOff} $harnessHost ended the answer empty -- this run waits with its context and asks again, up to ${harnessBusyBudget}s" >&2
					AgentsHarnessBusySay "$harnessHost ended the answer empty: this run is paused with its context and asks again."
				fi
				harnessBusyWait=$(( harnessBusyWait > 0 ? harnessBusyWait * 2 : ( harnessRetryDelay > 0 ? harnessRetryDelay : 0 ) ))
				[ "$harnessBusyWait" -le 300 ] || harnessBusyWait=300
				AgentsHarnessActivityWrite busy
				[ "$harnessBusyWait" -eq 0 ] || sleep "$harnessBusyWait" 2>/dev/null || :
				harnessBusyWaited=$(( harnessBusyWaited + ( harnessBusyWait > 0 ? harnessBusyWait : 1 ) ))
				continue
			fi
			if [ "$harnessFinishReason" = length ] || [ "$harnessFinishReason" = max_tokens ] ; then
				if [ -n "$harnessCutRound" ] && [ "$harnessRound" -eq "$(( harnessCutRound + 1 ))" ] ; then
					AgentsHarnessRefusalKeep "$harnessHost ended the answer empty at its output limit -- finish_reason $harnessFinishReason, two such ends in a row"
					echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: round $harnessRound: two empty answers at the output limit in a row (finish_reason=$harnessFinishReason) -- refusing to print an empty answer as if it were one" >&2
					exit 1
				fi
				harnessCutRound="$harnessRound"
				harnessSummary="$( AgentsHarnessStateOnDiskText "Your previous answer was stopped at the provider's output limit, so this run continues on the task above and a fresh context. Nothing from that leg survives except the records below. Name this continuation in your handback: run ${MDAT_SPAWN_SESSION_ID:-unknown}, reason finish_reason=$harnessFinishReason." )"
				type AgentsToolsSessionRulesCut > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionRules.include"
				AgentsToolsSessionRulesCut restart "$harnessAgent" "${harnessPrefetchReads:-}" || :
				AgentsHarnessRunNotesBuild
				harnessMcpNoteTold="$harnessMcpUnavailableNote"
				AgentsWireInitMessages
				harnessMessages+=( "$( AgentsWireUserRecord "$harnessSummary" )" )
				harnessResultAt=() ; harnessResultId=() ; harnessResultDate=() ; harnessResultImageAt=() ; harnessResultSeen=() ; harnessResultsRoundFrom=0 ; harnessSummaryWithheld=0
				harnessRestartCount=$(( harnessRestartCount + 1 ))
				type AgentsTranscriptHarnessRestart > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscriptLoop.include"
				AgentsTranscriptHarnessRestart "$harnessRestartCount" "${#harnessSummary}" || :
				AgentsHarnessContextBegin 0
				harnessRoundTotal=0
				harnessLegRound=0
				harnessPromptLast=""
				printf '%s\n' "${harnessWarn}✂️  CUT:${harnessOff} ${harnessDim}-- $harnessHost ended the answer empty at its output limit (finish_reason=$harnessFinishReason); continuing the run on its task and the records it keeps on disk, continuation $harnessRestartCount${harnessMaxRestarts:+ of $harnessMaxRestarts}${harnessOff}" >&2
				continue
			fi
			AgentsHarnessRefusalKeep "$harnessHost ended the answer empty -- finish_reason ${harnessFinishReason:-<none>}"
			echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: no tool call and no final content came back (finish_reason=${harnessFinishReason:-<none>}) -- refusing to print an empty answer as if it were one" >&2
			exit 1
		fi
		AgentsHarnessEmitAnswer "$harnessFinal"
		AgentsHarnessContextReply
		## A plain reply ends neither a duty nor a run whose session others still run: it waits, and is asked again.
		type AgentsToolsSessionOthersRunning > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionSeats.include"
		type AgentsSessionMarked > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.include"
		if [ -z "$harnessDismissedEnd" ] && [ "${harnessDutyPlainRuns:-0}" -lt 10 ] && { [ "$harnessMaxQuiet" = 0 ] || [ "$harnessQuietRounds" -lt "$harnessMaxQuiet" ] ; } \
			&& { AgentsHarnessWorkDuty || AgentsHarnessOthersRunning || { [ -n "$harnessExecutorRecord" ] && AgentsToolsSessionOthersRunning "$harnessExecutorRecord" > /dev/null 2>&1 ; } ; } \
			&& ! AgentsSessionMarked "${MDAT_SPAWN_SESSION_ID:-}" dismissed ; then
			harnessDutyPlainRuns=$(( ${harnessDutyPlainRuns:-0} + 1 ))
			harnessIdleForce=1
			AgentsHarnessIdleWait - $( AgentsHarnessIdleRoutineSources | LC_ALL=C tr '\n' ' ' )
			harnessIdleForce=""
			continue
		fi
		harnessQuitOpenRc=0
		type AgentsHarnessCheckListOpenItems > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessBatch.include"
		harnessQuitPending="$( AgentsHarnessCheckListOpenItems )" || harnessQuitOpenRc=$?
		## An item naming the handback is not counted: the send closes it, and alone it means finishing.
		harnessQuitOpen="" harnessQuitCount=0
		if [ "$harnessQuitOpenRc" -eq 0 ] ; then
			while IFS= read -r harnessQuitLine ; do
				case "$harnessQuitLine" in '') continue ;; esac
				if AgentsHarnessCheckListNamesHandback "${harnessQuitLine#'- [ ] '}" ; then continue ; fi
				harnessQuitOpen="$harnessQuitOpen$harnessQuitLine"$'\n'
				harnessQuitCount=$(( harnessQuitCount + 1 ))
			done <<< "$harnessQuitPending"
			harnessQuitOpen="${harnessQuitOpen%$'\n'}"
		fi
		## A dismissal wins over the list: the items stay for the reviewer.
		harnessQuitFolder=""
		if [ -n "$harnessQuitOpen" ] && ! AgentsHarnessDismissedBy > /dev/null ; then
			harnessQuitFolder="$( AgentsHarnessCheckListPlace && printf '%s' "$harnessCheckListFolder" )" || :
		fi
		if [ -n "$harnessQuitFolder" ] ; then
			harnessQuitHash="$( printf '%s' "$harnessQuitOpen" | LC_ALL=C cksum | LC_ALL=C awk '{ print $1 "-" $2 ; }' )"
			harnessQuitStored="" harnessQuitLeft="$harnessQuitLimit" harnessQuitAttempt=1
			[ ! -f "$harnessQuitFolder/checklist.quit-attempt" ] || IFS= read -r harnessQuitStored < "$harnessQuitFolder/checklist.quit-attempt" || :
			case "$harnessQuitStored" in
				"$harnessQuitHash "*)
					harnessQuitLeft="${harnessQuitStored##* }"
					case "$harnessQuitLeft" in
						''|*[!0123456789]*) harnessQuitLeft="$harnessQuitLimit" ; harnessQuitAttempt=1 ;;
						*) harnessQuitLeft=$(( harnessQuitLeft - 1 )) ; harnessQuitAttempt=$(( harnessQuitLimit + 1 - harnessQuitLeft )) ;;
					esac
				;;
			esac
			## A counter that cannot be kept bounds nothing, so a failed write ends the run.
			if [ "$harnessQuitLeft" -gt 0 ] && printf '%s %s\n' "$harnessQuitHash" "$harnessQuitLeft" > "$harnessQuitFolder/checklist.quit-attempt" 2> /dev/null ; then
				harnessMessages+=( "$( AgentsWireUserRecord "$( printf "This session's CheckList still holds %s pending item(s), and a plain reply ends the run with them open. Do one of three things, then carry on: close each item you have finished with CheckList, mark the one you are working on in progress, or hand back with checklist_pending_count=%s listing them as unfinished. This is attempt %s of %s on this same list, and at 0 the run ends with the items still open for the reviewer." "$harnessQuitCount" "$harnessQuitCount" "$harnessQuitAttempt" "$harnessQuitLimit" )" )" )
				continue
			fi
		fi
		type AgentsTranscriptHarnessFinal > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscriptLoop.include"
		AgentsTranscriptHarnessFinal "$harnessFinal" || :
		harnessExitClean=1 ; exit 0
	fi
	harnessDutyPlainRuns=0

	## The assistant's tool_calls go into history first; each call's fields are read once, here.
	AgentsHarnessToolCallsRead "$harnessToolCount"
	harnessToolCallsJson=""
	## Calls with a broken name, `<id><TAB><repaired>`: the API matches a name against those declared.
	harnessToolCallRepairs=""
	harnessIndex=0
	harnessToolNameChars="$harnessBareChars._-"
	while [ "$harnessIndex" -lt "$harnessToolCount" ] ; do
		## A name the provider broke with its own markup never reaches a tool: the call keeps its id and gets a refusal as its result.
		harnessCallBad[$harnessIndex]=""
		case "${harnessCallNames[$harnessIndex]}" in
			*[!"$harnessToolNameChars"]*|'')
				harnessCallBad[$harnessIndex]=1
				harnessCallNames[$harnessIndex]="${harnessCallNames[$harnessIndex]%%[!"$harnessToolNameChars"]*}"
				[ -n "${harnessCallNames[$harnessIndex]}" ] || harnessCallNames[$harnessIndex]="malformed"
				harnessCallArgs[$harnessIndex]="{}"
			;;
		esac
		harnessCallId="${harnessCallIds[$harnessIndex]}"
		harnessFuncName="${harnessCallNames[$harnessIndex]}"
		harnessFuncArgsRaw="${harnessCallArgs[$harnessIndex]}"
		[ -z "${harnessCallBad[$harnessIndex]}" ] || harnessToolCallRepairs="${harnessToolCallRepairs}${harnessToolCallRepairs:+$'\n'}$harnessCallId"$'\t'"$harnessFuncName"
		harnessToolCallsJson="${harnessToolCallsJson}${harnessToolCallsJson:+,}$( AgentsWireToolCallEntry "$harnessCallId" "$harnessFuncName" "$harnessFuncArgsRaw" )"
		harnessIndex=$(( harnessIndex + 1 ))
	done
	harnessMessages+=( "$( AgentsWireAssistantToolCallsRecord "$harnessToolCallsJson" "$harnessToolCallRepairs" )" )
	AgentsHarnessContextSync assistant "$( AgentsHarnessContextAssistantMeta )"

	harnessResultsRoundFrom="${#harnessResultAt[@]}"
	harnessIndex=0
	while [ "$harnessIndex" -lt "$harnessToolCount" ] ; do
		harnessCallId="${harnessCallIds[$harnessIndex]}"
		harnessFuncName="${harnessCallNames[$harnessIndex]}"
		harnessFuncArgsRaw="${harnessCallArgs[$harnessIndex]}"

		AgentsTranscriptToolStart "$harnessFuncName" || :
		AgentsHarnessActivityWrite "tool $harnessFuncName"
		AgentsHarnessAnnounceTool "$harnessFuncName" "$harnessFuncArgsRaw"

		## Hooks and the arm gate come first; a broken name is refused after them, never instead.
		harnessResult="" ; AgentsHarnessHooksRefusalInto harnessResult "$harnessFuncName" "$harnessFuncArgsRaw" || harnessResult="ERROR: blocked before running -- the hook gate did not complete, and a gate that does not answer refuses the call."
		[ -n "$harnessResult" ] || AgentsHarnessArmGate "$harnessFuncName" || :
		if [ -z "$harnessResult" ] && [ -n "${harnessCallBad[$harnessIndex]}" ] ; then
			harnessResult="ERROR: this tool call came back with a broken name from the provider, so it did not run. Make the call again."
		fi
		if [ -n "$harnessResult" ] && [ -z "$harnessArmRedirectLogged" ] && [ "${harnessResult#ERROR: read your duty file first}" != "$harnessResult" ] ; then
			harnessArmRedirectLogged=1
			## A reply in the session's tracking thread, never a top post of event-track.
			(
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/event-track/AgentsTools.EventTrackThread.include" > /dev/null
				AgentsToolsEventTrackThreadPost "$harnessAgent" "$MDAT_SPAWN_SESSION_ID" --kind refusal \
					--session-id "$MDAT_SPAWN_SESSION_ID" --field what="Unarmed call redirected" --field tool="$harnessFuncName" \
					--field reason="read $harnessAgent.armed.md with Skill first" < /dev/null > /dev/null 2>&1
			) || :
		fi

		harnessTranscriptOutcome="" ; [ -z "$harnessResult" ] || harnessTranscriptOutcome="refused"
		[ -n "$harnessResult" ] || AgentsHarnessRunTool "$harnessFuncName" "$harnessFuncArgsRaw"
		harnessImageMime="" harnessImageData=""
		if [ "$harnessFuncName" = Read ] && [ -n "${harnessReadImageFile:-}" ] && [ -s "$harnessReadImageFile" ] && [ "${HARNESS_MODEL_TAKES_IMAGES:-off}" = on ] ; then
			## The staged file has no final newline, so `read` returns 1 after filling both fields.
			IFS=$'\t' read -r harnessImageMime harnessImageData < "$harnessReadImageFile" || :
			[ -n "$harnessImageMime" ] && [ -n "$harnessImageData" ] || { harnessImageMime="" ; harnessImageData="" ; }
		fi
		## A Wait is the run keeping still on purpose, so it never counts towards the nudge.
		[ "$harnessFuncName" = "Wait" ] || [ "$harnessFuncName" = "mcp__myx_distro__Wait" ] || harnessNudgeCalls=$(( harnessNudgeCalls + 1 ))
		AgentsHarnessArmNote "$harnessFuncName" "$harnessFuncArgsRaw" "$harnessResult"
		## The result joins the context before its transcript milestone; checks below read harnessResult.
		AgentsHarnessReply "$harnessFuncName" "$harnessResult"
		harnessLongLeg=$(( harnessRound - harnessLegRound ))
		if [ "${harnessCycleLongLeg:-}" != "$harnessLongLeg" ] ; then
			case "${harnessCycleFirstPrompt:-}:${harnessPromptLast:-}:${harnessContextTokens:-}" in
				*[!0123456789:]*|:*|*::*|*:) ;;
				*)
					if [ "$harnessContextTokens" -gt "$harnessCycleFirstPrompt" ] && [ "$harnessPromptLast" -ge $(( harnessCycleFirstPrompt + ( harnessContextTokens - harnessCycleFirstPrompt ) / 2 )) ] ; then
						harnessCycleLongLeg="$harnessLongLeg"
						type AgentsHarnessWorkDuty > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessSpawn.include"
						! AgentsHarnessWorkDuty || harnessReply="$harnessReply"$'\n'"CYCLE-LONG: this cycle's context is half-way to the size at which the run is restarted. Finish the task in hand, take no new one, write your state line, and call your idle wait with the count of the items you leave open: the conversation rewinds and they come back as the next cycle's input."
					fi
				;;
			esac
		fi
		## The date and the floor beside the reply: the model is given them, and the floor moves its pointer, so only this loop takes them.
		harnessReplyDate=""
		if [ -n "$harnessResult" ] ; then
			type AgentsTranscriptReplyBeside > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscript.include"
			harnessReplyDate="$( AgentsTranscriptReplyBeside )"
		fi
		harnessMessages+=( "$( AgentsWireToolResultRecord "$harnessCallId" "$harnessReply" "$harnessReplyDate" "${harnessImageMime:-}" "${harnessImageData:-}" )" )
		## Only the chat-completions wire sends an image as its own message, after the result's place is taken.
		harnessResultAt+=( "$(( ${#harnessMessages[@]} - 1 ))" ) ; harnessResultId+=( "$harnessCallId" ) ; harnessResultDate+=( "$harnessReplyDate" )
		case "$harnessWire:${harnessImageMime:-}" in
			AnthropicMessages:*|*:) harnessResultImageAt+=( "" ) ;;
			*)
				harnessResultImageAt+=( "${#harnessMessages[@]}" )
				harnessMessages+=( '{"role":"user","content":[{"type":"text","text":"Read returned an image, shown to you now."},{"type":"image_url","image_url":{"url":"data:'"$harnessImageMime"';base64,'"$harnessImageData"'"}}]}' )
			;;
		esac
		harnessToolMeta="" ; [ -z "$harnessContextFile" ] || harnessToolMeta="$( AgentsHarnessContextToolMeta "$harnessFuncName" "$harnessCallId" "$harnessResult" "$harnessTranscriptOutcome" )"
		AgentsHarnessContextSync tool "$harnessToolMeta"
		AgentsTranscriptToolDone "$harnessFuncName" "$harnessFuncArgsRaw" "$harnessReply" loop "$harnessTranscriptOutcome" || :

		case "$harnessResult" in
			ERROR:*)
				AgentsHarnessTruncateArgInto "$harnessResult"
				printf '%s\n' "   ${harnessBad}🚫 refused:${harnessOff} ${harnessDim}$harnessTruncated${harnessOff}" >&2
			;;
		esac

		harnessIndex=$(( harnessIndex + 1 ))
	done
	if [ -n "$harnessDismissedEnd" ] ; then
		printf '%s\n' "🏁 ${harnessDim}dismissed, and the handback is given: the run ends here${harnessOff}" >&2
		harnessExitClean=1 ; exit 0
	fi
	if AgentsHarnessParked ; then
		printf '%s\n' "🏁 ${harnessDim}parked on its handback: the run ends here until a verdict starts it again${harnessOff}" >&2
		harnessExitClean=1 ; exit 0
	fi
	AgentsHarnessCheckpointRound
done
