#!/usr/bin/env bash
set -e

## AgentsLocalHarness.sh -- our own installed local models (setup.feature-local-ai), and nothing else: the endpoint
## of the local server, the macros that resolve to its models, the credential name and the wire it speaks. It then
## execs the universal harness, which holds the logic. The console resolves `local` to exactly this path.
##
## It speaks the standard-v1 protocol, the OpenAI chat wire, to the local server. A local server reached over a Unix
## socket instead is not wired: the core's request path is an https URL, and a socket is a later addition once the
## setup names the socket it serves.
##
## ONE TOOLING READ, for the console form: `AgentsLocalHarness.sh --list-models` lists the models the local server
## really has installed, one per line, TAB-separated: model, machine profile (1 a normal CPU with constrained or shared
## RAM, 2 a dedicated or bigger CPU with more RAM, 3 the GPU machine, - where the name carries no size), context window,
## output budget, and the effort-none form of its family. A model of no known family has - in the last three. The request
## carries the credential the leg declares. Where no model is listed, the rc is 1 and one error line on stderr names the
## cause, listing every one the help entry's `--local-models-list` names.

HARNESS_PROVIDER_NAME="Local models"
HARNESS_SELF_NAME="AgentsLocalHarness.sh"

## --- the endpoint: the preset's, else the local server's own default ------
## HARNESS_ENDPOINT_URL is what the console reads out of PRESET_ENDPOINT_URL. Default: an OpenAI-compatible server
## on this machine: the one setup.feature-local-ai serves its chat models on, 127.0.0.1:8181 (its LAI_CHAT_ADDR default).
## A preset may name another loopback address in PRESET_ENDPOINT_URL.
HARNESS_ENDPOINT="${HARNESS_ENDPOINT_URL:-http://127.0.0.1:8181/v1}"
HARNESS_HOST="${HARNESS_ENDPOINT#*://}"
HARNESS_HOST="${HARNESS_HOST%%/*}"
HARNESS_WIRE="OpenAiChat"

## --- the credential: none is needed, a key is optional --------------------
## A local server asks for no key. The core wants a token to send, so a literal stands in when none is set; it is not a
## secret and opens nothing.
HARNESS_CREDENTIAL_NAMES="LOCAL_AI_API_KEY"
HARNESS_TOKEN_LIGHT="${LOCAL_AI_API_KEY:-local}"
HARNESS_TOKEN_MAIN="${LOCAL_AI_API_KEY:-local}"

## --- the models: the macros low, normal and high resolve to the agreed set, by the ids setup.feature-local-ai serves --
## As the standard-v1 leg has them: low is Qwen3.5 4B Q8_0 (machine profile 1), normal and high Qwen3.5 9B Q8_0 (profile 2),
## high at the effort high. The GPU machine (profile 3) is chosen by naming qwen3.8-27b-q8_0 in the preset. A model the preset
## names stands ahead, and one of no family in the table gets the default row of the table and a note, never a refusal.
HARNESS_MODEL_FROM_LIGHT="${HARNESS_MODEL_LIGHT:+name}" ; HARNESS_MODEL_FROM_MAIN="${HARNESS_MODEL_MAIN:+name}"
HARNESS_MODEL_LIGHT="${HARNESS_MODEL_LIGHT:-qwen3.5-4b-q8_0}"
HARNESS_MODEL_MAIN="${HARNESS_MODEL_MAIN:-qwen3.5-9b-q8_0}"

## --- the family table: the open chat models, stated once in AgentsHarnessLimits.decl.include -------
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessModelTable.decl.include" || exit 1 ; HARNESS_MODEL_TABLE="$( AgentsHarnessModelTable )"

if [ "${1:-}" = "--list-models" ] ; then
	## The credential rides curl's stdin, so it never enters argv.
	localRc=0 localAnswer="" localStatus="" localBody=""
	localAnswer="$( curl -fsS --max-time 3 -H @- -w '\n%{http_code}' "${HARNESS_ENDPOINT%/}/models" \
		<<< "Authorization: Bearer $HARNESS_TOKEN_MAIN" 2> /dev/null )" || localRc=$?
	localBody="$localAnswer"
	case "$localAnswer" in
		*$'\n'*) localBody="${localAnswer%$'\n'*}" localStatus="${localAnswer##*$'\n'}" ;;
	esac
	case "$localRc" in
		0) ;;
		22)
			case "$localStatus" in
				401|403) echo "⛔ ERROR: $HARNESS_SELF_NAME: the local server did not accept the credential -- it answered HTTP $localStatus, so no model was read" >&2 ; exit 1 ;;
				*) echo "⛔ ERROR: $HARNESS_SELF_NAME: the local server answered HTTP ${localStatus:-no status}, so no model was read" >&2 ; exit 1 ;;
			esac
		;;
		28) echo "⛔ ERROR: $HARNESS_SELF_NAME: the local server accepted the request and did not answer in time, so no model was read" >&2 ; exit 1 ;;
		6|7) echo "⛔ ERROR: $HARNESS_SELF_NAME: the local server could not be reached (curl rc=$localRc), so no model was read" >&2 ; exit 1 ;;
		*) echo "⛔ ERROR: $HARNESS_SELF_NAME: the request to the local server did not complete (curl rc=$localRc), so no model was read" >&2 ; exit 1 ;;
	esac
	localIds="$( printf '%s' "$localBody" | tr ',{}[]' '\n\n\n\n\n' | sed -n 's/^ *"id" *: *"\([^"]*\)".*/\1/p' )" || :
	[ -n "$localIds" ] || { echo "⛔ ERROR: $HARNESS_SELF_NAME: the local server's answer named no model, so no model was read" >&2 ; exit 1 ; }
	harnessBad="" harnessOff=""
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessLimits.decl.include"
	while IFS= read -r localOne ; do
		[ -n "$localOne" ] || continue
		if ( AgentsHarnessLimits "$localOne" "" "" ) 2> /dev/null ; then
			( AgentsHarnessLimits "$localOne" "" "" 2> /dev/null ; printf '%s\t%s\t%s\t%s\t%s\n' "$localOne" "$( AgentsHarnessOpenModelProfile "$localOne" )" "$harnessWindowTokens" "$harnessOutputTokens" "$harnessNoneForm" )
		else
			printf '%s\t%s\t-\t-\t-\n' "$localOne" "$( AgentsHarnessOpenModelProfile "$localOne" )"
		fi
	done <<< "$localIds"
	exit 0
fi

## --- a start whose asked model the server lacks: name the presets that carry it ---
if [ -n "${HARNESS_MODEL_FROM_LIGHT:-}${HARNESS_MODEL_FROM_MAIN:-}" ] ; then
	localServer="$( curl -fsS --max-time 3 -H @- "${HARNESS_ENDPOINT%/}/models" \
		<<< "Authorization: Bearer $HARNESS_TOKEN_MAIN" 2> /dev/null )" || localServer=""
	if [ -n "$localServer" ] ; then
		localInstalled="$( printf '%s' "$localServer" | tr ',{}[]' '\n\n\n\n\n' | sed -n 's/^ *"id" *: *"\([^"]*\)".*/\1/p' )" || :
		localAskList=""
		[ -z "${HARNESS_MODEL_FROM_LIGHT:-}" ] || localAskList="$HARNESS_MODEL_LIGHT"
		[ -z "${HARNESS_MODEL_FROM_MAIN:-}" ] || localAskList="${localAskList:+$localAskList }$HARNESS_MODEL_MAIN"
		for localAsked in $localAskList ; do
			printf '%s\n' "$localInstalled" | grep -Fxq -- "$localAsked" && continue
			type AgentsToolsPresetListRows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.PresetListRows.decl.include"
			localCarriers="$( AgentsToolsPresetListRows 2> /dev/null | LC_ALL=C awk -F'\t' -v wanted="$localAsked" '$3 == wanted { printf "%s%s", ( shown++ ? ", " : "" ), $1 }' )" || :
			echo "⛔ ERROR: $HARNESS_SELF_NAME: the local server does not have the asked model $localAsked; presets that carry it: ${localCarriers:-none}" >&2
			exit 1
		done
	fi
fi

## --- prompt_cache_key: off by default here ---------------------------------
## UNOBSERVED against a local server, which may refuse a body field it does not know.
HARNESS_PROMPT_CACHE_KEY="${HARNESS_PROMPT_CACHE_KEY:-off}"

export HARNESS_PROMPT_CACHE_KEY
## The service's own web search (AgentsHarnessSearchNative): none; this leg is our own engine, which has no search of its own, so WebSearch is DuckDuckGo's.
HARNESS_WEB_SEARCH="none"
export HARNESS_WEB_SEARCH

export HARNESS_PROVIDER_NAME HARNESS_SELF_NAME HARNESS_ENDPOINT HARNESS_HOST
export HARNESS_WIRE HARNESS_CREDENTIAL_NAMES
export HARNESS_MODEL_LIGHT HARNESS_MODEL_MAIN HARNESS_TOKEN_LIGHT HARNESS_TOKEN_MAIN
export HARNESS_MODEL_TABLE HARNESS_MODEL_FROM_LIGHT HARNESS_MODEL_FROM_MAIN

## exec, not source: the core becomes this process, so the console keeps one
## invoker. The core resolves its own helper lookups from the origin, not from $0.
exec "$BASH" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh" "$@"
