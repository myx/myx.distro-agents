#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only

## AgentsHarnessMcpClient.sh -- MCP enumeration, declaration and calling for the universal harness, sourced into the core's process.
## The tool set is dynamic, kept for the session until stale: on the Anthropic wire a set changed mid-leg is a 400 at replay.
## A server is spawned only because harnessMcpServers holds it; a run holding none starts no process.

## A server's registration: our installer-written index, else the same composed from our primary sources; never an external tool's file.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpConfig.decl.include"

## One TAB-separated line a tool, so the per-call lookup is builtins only: server, tool, declared name, schema file.
harnessMcpCatalogue=""
## Said in the system prompt, so the model knows why a tool it expected is missing.
harnessMcpUnavailableNote=""
## Declarations, each with its leading comma, so the wire body concatenates them straight in.
harnessMcpToolsJson=""
harnessMcpConfigFile=""
harnessMcpConfigFault=""
## The index as last enumerated, `absent` or `present:<content>`, compared with builtins.
harnessMcpConfigSeen=""
## Out-values of AgentsHarnessMcpRun and AgentsHarnessMcpReply.
harnessMcpFault=""
harnessMcpStatus=0
harnessMcpDiag=""
harnessMcpReply=""

## ASCII letters and digits, enumerated: a bracket range answers by the host's collation.
AgentsHarnessMcpNameOk(){ ## the name, then the punctuation this kind of name may carry
	case "$1" in
		''|*[!a-zA-Z0-9"$2"]*) return 1 ;;
	esac
}

## Reads its document on stdin, from a file or from one response line.
AgentsHarnessMcpField(){ ## key path
	LC_ALL=C awk -v jsonPath="$1" -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk"
}

## The model is told the same reason the operator is.
AgentsHarnessMcpDegrade(){ ## server name, reason
	printf '%s\n' "${harnessWarn}🔌 mcp${harnessOff} ${harnessValue}$1${harnessOff} ${harnessBad}unavailable${harnessOff} ${harnessDim}-- $2${harnessOff}" >&2
	harnessMcpUnavailableNote="${harnessMcpUnavailableNote}The MCP server \`$1\` was named for this run and is unavailable: $2. Nothing from it is available to you, so work with the built-in tools alone, and say in your answer that it was unavailable.
"
}

## One process per exchange, its whole input written ahead; the bound comes from the caller, short at enumeration.
AgentsHarnessMcpRun(){ ## server name, wall-clock bound in whole seconds, awaited request id
	local runName="$1" runBound="$2" runWant="$3" runCommand runArgIndex runEnvKey runEnvValue runRc=0 runPid runWatchPid runPoll
	local runArgs=() runEnv=()
	harnessMcpFault=""
	harnessMcpStatus=0
	harnessMcpDiag=""
	if [ -n "$harnessMcpConfigFault" ] ; then
		harnessMcpFault="$harnessMcpConfigFault"
		return 1
	fi
	## A name reaches a config key, an argument and a filename; one that fails is refused, never rewritten.
	if ! AgentsHarnessMcpNameOk "$runName" "_.-" ; then
		harnessMcpFault="that is not a bare server name -- letters, digits, underscore, dot and hyphen only"
		return 1
	fi

	## Resolved once, from the index or from the registration composed in its place.
	AgentsHarnessMcpConfigResolve "$runName"
	runCommand="$harnessMcpResCmd"
	runRc="$harnessMcpResCmdRc"
	if [ "$runRc" = "3" ] ; then
		harnessMcpFault="no such server among the ones this workspace registers (from $harnessMcpFrom)"
		return 1
	elif [ "$runRc" != "0" ] ; then
		harnessMcpFault="its registration did not resolve (rc=$runRc, from $harnessMcpFrom)"
		return 1
	fi
	## Absolute only: after env's assignments the leading `/` keeps it from being read as one.
	case "$runCommand" in
		/*) ;;
		*)
			harnessMcpFault="its \`command\` is not an absolute path: $runCommand"
			return 1
		;;
	esac

	runRc="$harnessMcpResArgsRc"
	if [ "$runRc" = "0" ] ; then
		runArgs=( ${harnessMcpResArgs[@]+"${harnessMcpResArgs[@]}"} )
	elif [ "$runRc" != "3" ] ; then
		harnessMcpFault="its \`args\` did not read as an array (rc=$runRc)"
		return 1
	fi

	## Credentials reach the child's environment only, never argv.
	runRc="$harnessMcpResEnvRc"
	if [ "$runRc" != "0" ] && [ "$runRc" != "3" ] ; then
		harnessMcpFault="its \`env\` did not read as an object (rc=$runRc)"
		return 1
	fi
	runArgIndex=0
	while [ "$runArgIndex" -lt "${#harnessMcpResEnvKeys[@]}" ] ; do
		runEnvKey="${harnessMcpResEnvKeys[$runArgIndex]}"
		runEnvValue="${harnessMcpResEnvVals[$runArgIndex]}"
		runArgIndex=$(( runArgIndex + 1 ))
		if ! AgentsHarnessMcpNameOk "$runEnvKey" "_" ; then
			printf '%s\n' "${harnessWarn}🔌 mcp${harnessOff} ${harnessDim}$runName: dropped the \`env\` entry named ${harnessOff}${harnessValue}$runEnvKey${harnessOff}${harnessDim} -- an environment variable name carries letters, digits and underscore only${harnessOff}" >&2
			continue
		fi
		runEnv+=( "$runEnvKey=$runEnvValue" )
	done
	## The server's own shell (lib_execShStdin) inherits PATH, so the git guard folder goes first on it.
	if [ -n "${MMDAPP:-}" ] ; then
		type AgentsToolsGitWrite > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitWrite.decl.include"
		AgentsToolsGitGuardPath "$MMDAPP"
		runEnv+=( "PATH=$PATH" )
	fi

	## To a file, never `$( )`; stdin stays open until the answer is in, since EOF shuts a stdio server down.
	: > "$harnessScratch/mcp.out"
	: > "$harnessScratch/mcp.err"
	rm -f "$harnessScratch/mcp.timedout" "$harnessScratch/mcp.exited"
	## Polled from 0.05s, doubling to 1s; a sleep that takes no fraction fails at once.
	{
		cat "$harnessScratch/mcp.req"
		runPoll=0.05
		## From 1s the nap is `read -t` on a fifo, no process; bash 3.2 takes whole seconds only.
		[ -p "$harnessScratch/mcp.nap" ] || mkfifo "$harnessScratch/mcp.nap" 2> /dev/null || :
		while [ ! -f "$harnessScratch/mcp.exited" ] && ! AgentsHarnessMcpReply "$runWant" ; do
			case "$runPoll" in
				0.*) sleep "$runPoll" 2>/dev/null || sleep 1 ;;
				*) if [ -p "$harnessScratch/mcp.nap" ] ; then read -r -t "$runPoll" <> "$harnessScratch/mcp.nap" 2> /dev/null || : ; else sleep "$runPoll" ; fi ;;
			esac
			case "$runPoll" in
				0.05) runPoll=0.1 ;;
				0.1) runPoll=0.2 ;;
				0.2) runPoll=0.4 ;;
				0.4) runPoll=0.8 ;;
				*) runPoll=1 ;;
			esac
		done
	} | {
		runRc=0
		## A bound of 0 is none, as it is for Bash.
		if [ "$runBound" = 0 ] ; then
			env ${runEnv[@]+"${runEnv[@]}"} "$runCommand" ${runArgs[@]+"${runArgs[@]}"} \
				> "$harnessScratch/mcp.out" 2>"$harnessScratch/mcp.err" || runRc=$?
		elif [ -n "$harnessTimeoutCmd" ] ; then
			env ${runEnv[@]+"${runEnv[@]}"} "$harnessTimeoutCmd" "$runBound" "$runCommand" ${runArgs[@]+"${runArgs[@]}"} \
				> "$harnessScratch/mcp.out" 2>"$harnessScratch/mcp.err" || runRc=$?
			[ "$runRc" != 124 ] || : > "$harnessScratch/mcp.timedout"
		else
			## Watchdog where no `timeout` exists; `<&0` is load-bearing, a background job's stdin is else /dev/null.
			{
				env ${runEnv[@]+"${runEnv[@]}"} "$runCommand" ${runArgs[@]+"${runArgs[@]}"} \
					<&0 > "$harnessScratch/mcp.out" 2>"$harnessScratch/mcp.err" &
				runPid=$!
				## >/dev/null is load-bearing; it signals only the process that began when the server did, never a bare pid.
				(
					type AgentsToolsRunProcessesBegan > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/run/AgentsTools.RunProcessesBegan.decl.include"
					runBegan="$( printf '%s\n' "$runPid" | AgentsToolsRunProcessesBegan 2> /dev/null )"
					## The TERM that ends the watchdog ends its sleep too, which would else live on as an orphan.
					trap 'kill $( jobs -p ) 2>/dev/null ; exit 0' TERM
					sleep "$runBound" & wait $! || exit 0
					[ -n "$runBegan" ] && [ "$( printf '%s\n' "$runPid" | AgentsToolsRunProcessesBegan 2> /dev/null )" = "$runBegan" ] && kill -TERM "$runPid" 2>/dev/null && : > "$harnessScratch/mcp.timedout"
				) >/dev/null &
				runWatchPid=$!
				wait "$runPid" || runRc=$?
				kill -TERM "$runWatchPid" 2>/dev/null || :
				wait "$runWatchPid" 2>/dev/null || :
			} 2>/dev/null
		fi
		printf '%s' "$runRc" > "$harnessScratch/mcp.exited"
	}
	read -r harnessMcpStatus < "$harnessScratch/mcp.exited" || :

	[ ! -s "$harnessScratch/mcp.err" ] || harnessMcpDiag="$( LC_ALL=C awk -v progressLineCap=200 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsProgressLineSafe.awk" < "$harnessScratch/mcp.err" )"

	if [ -f "$harnessScratch/mcp.timedout" ] ; then
		harnessMcpFault="it did not answer within $runBound seconds and was killed${harnessMcpDiag:+ (it said: $harnessMcpDiag)}"
		return 1
	fi
}

## Answers are told apart by request id, not position; only whole lines count, the last match wins.
AgentsHarnessMcpReply(){ ## request id
	local replyWant="$1" replyText="" replyEnc replyAwkRc=0
	harnessMcpReply=""
	IFS= read -r -d '' replyText < "$harnessScratch/mcp.out" || :
	case "$replyText" in
		*$'\n') ;;
		*$'\n'*) replyText="${replyText%$'\n'*}"$'\n' ;;
		*) replyText="" ;;
	esac
	[ -n "$replyText" ] || return 1
	## Lines already read for this id that held no answer are not read again: the poll finds the same lines until the answer is appended.
	[ "$replyWant:$replyText" != "${harnessMcpReplyMiss:-}" ] || return 1
	replyEnc="$( LC_ALL=C awk -v lineId="$replyWant" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessArgTable.awk" <<< "${replyText%$'\n'}" 2>/dev/null )" || replyAwkRc=$?
	## Only a parse that ran clean and found no answer is kept as a miss. A parse that failed is read again by the next poll.
	[ -n "$replyEnc" ] || { [ "$replyAwkRc" -ne 0 ] || harnessMcpReplyMiss="$replyWant:$replyText" ; return 1 ; }
	AgentsHarnessMcpConfigDec "$replyEnc"
	harnessMcpReply="$harnessMcpDec"
	[ -n "$harnessMcpReply" ]
}

## The handshake names the session this run serves, so a served tool writes to that run's store.
AgentsHarnessMcpHandshake(){
	local handshakeSession="${harnessSessionId:-${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-}}}"
	case "$handshakeSession" in ''|.|..|*/*|*[[:space:]]*) handshakeSession='' ;; esac
	printf '%s\n' \
		"{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{\"protocolVersion\":\"2024-11-05\",\"capabilities\":{},\"clientInfo\":{\"name\":\"AgentsUniversalHarness\",\"version\":\"1\"${handshakeSession:+,\"sessionId\":\"$handshakeSession\"}}}}" \
		'{"jsonrpc":"2.0","method":"notifications/initialized"}'
}

## Builtin read: this runs before every round.
harnessMcpConfigNow=""
AgentsHarnessMcpConfigNow(){
	local configPath="${MMDAPP:-}/.local/agents/mcp.servers.index" configText=""
	harnessMcpConfigNow="absent"
	[ -f "$configPath" ] && [ -r "$configPath" ] || return 0
	IFS= read -r -d '' configText < "$configPath" || :
	harnessMcpConfigNow="present:$configText"
}

## Zero when the held catalogue may be stale; consumes the call-fault marker, a file since the call runs in a subshell.
AgentsHarnessMcpStale(){
	local staleRc=1
	if [ -f "$harnessScratch/mcp.call.fault" ] ; then
		rm -f "$harnessScratch/mcp.call.fault"
		staleRc=0
	fi
	## A server unavailable now is tried again every round, so its return is told at once.
	[ -z "$harnessMcpUnavailableNote" ] || staleRc=0
	AgentsHarnessMcpConfigNow
	[ "$harnessMcpConfigNow" = "$harnessMcpConfigSeen" ] || staleRc=0
	return "$staleRc"
}

## Always prints a tool result; kept outside the AgentsHarnessTool* family, which the self check matches statically.
AgentsHarnessMcpCall(){ ## declared name, raw arguments JSON
	local callName="$1" callArgs="$2" callServer="" callTool="" callRow callRc=0 callCount callIndex callType callText callOut=""
	while IFS= read -r callRow ; do
		case "$callRow" in
			*$'\t'"$callName"$'\t'*)
				callServer="${callRow%%$'\t'*}"
				callTool="${callRow#*$'\t'}"
				callTool="${callTool%%$'\t'*}"
			;;
		esac
	done <<< "$harnessMcpCatalogue"
	if [ -z "$callServer" ] ; then
		: > "$harnessScratch/mcp.call.fault" 2>/dev/null || :
		printf 'ERROR: unknown tool: %s -- no MCP server this run enumerated declares it\n' "$callName"
		return 0
	fi

	## A request is one line: a raw newline between tokens is not legal inside a string, so a space is safe.
	[ -n "$callArgs" ] || callArgs='{}'
	callArgs="${callArgs//$'\n'/ }"
	callArgs="${callArgs//$'\r'/ }"
	LC_ALL=C awk -v jsonPath=__probe__ -v readMode=raw -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" <<< "$callArgs" >/dev/null 2>&1 || callRc=$?
	## rc 0 found it, rc 3 parsed and it is absent -- both prove one JSON object.
	case "$callRc" in
		0|3) ;;
		*)
			printf 'ERROR: %s: the arguments were not one JSON object, so nothing was sent to the server\n' "$callName"
			return 0
		;;
	esac

	{
		AgentsHarnessMcpHandshake
		printf '%s\n' '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"'"$callTool"'","arguments":'"$callArgs"'}}'
	} > "$harnessScratch/mcp.req"
	if ! AgentsHarnessMcpRun "$callServer" "$harnessRunTimeout" 3 ; then
		: > "$harnessScratch/mcp.call.fault" 2>/dev/null || :
		printf 'ERROR: %s: the MCP server `%s` could not be run: %s\n' "$callName" "$callServer" "$harnessMcpFault"
		return 0
	fi
	if ! AgentsHarnessMcpReply 3 ; then
		: > "$harnessScratch/mcp.call.fault" 2>/dev/null || :
		printf 'ERROR: %s: the MCP server `%s` returned no answer to this call (exit status %s)%s\n' "$callName" "$callServer" "$harnessMcpStatus" "${harnessMcpDiag:+ -- it said: $harnessMcpDiag}"
		return 0
	fi
	printf '%s\n' "$harnessMcpReply" > "$harnessScratch/mcp.result"

	callRc=0
	callText="$( AgentsHarnessMcpField error.message < "$harnessScratch/mcp.result" )" || callRc=$?
	if [ "$callRc" = "0" ] ; then
		printf 'ERROR: %s: the MCP server `%s` refused the call: %s\n' "$callName" "$callServer" "$callText"
		return 0
	fi

	callRc=0
	callCount="$( AgentsHarnessMcpField result.content.__count < "$harnessScratch/mcp.result" )" || callRc=$?
	if [ "$callRc" != "0" ] ; then
		## No `content` array: hand back whatever `result` the server wrote.
		callOut="$( LC_ALL=C awk -v jsonPath=result -v readMode=raw -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" < "$harnessScratch/mcp.result" 2>/dev/null )" || :
		[ -n "$callOut" ] || callOut="ERROR: $callName: the MCP server \`$callServer\` answered with neither a result nor an error this harness can read"
		printf '%s\n' "$callOut"
		return 0
	fi

	callIndex=0
	while [ "$callIndex" -lt "$callCount" ] 2>/dev/null ; do
		callRc=0
		callType="$( AgentsHarnessMcpField "result.content.$callIndex.type" < "$harnessScratch/mcp.result" )" || :
		callText="$( AgentsHarnessMcpField "result.content.$callIndex.text" < "$harnessScratch/mcp.result" )" || callRc=$?
		if [ "$callRc" = "0" ] ; then
			callOut="$callOut$callText"$'\n'
		else
			callOut="$callOut[the server returned a ${callType:-nameless} content item this harness cannot render as text]"$'\n'
		fi
		callIndex=$(( callIndex + 1 ))
	done
	[ -n "$callOut" ] || callOut="(the MCP server returned no content)"$'\n'

	## `isError` is the server saying its own call failed.
	callRc=0
	callText="$( AgentsHarnessMcpField result.isError < "$harnessScratch/mcp.result" )" || callRc=$?
	if [ "$callRc" = "0" ] && [ "$callText" = "true" ] ; then
		printf 'ERROR: %s: the MCP server `%s` reported the call failed: %s' "$callName" "$callServer" "$callOut"
		return 0
	fi
	printf '%s' "$callOut"
}

## Rebuilds the catalogue, declarations and unavailable note from nothing.
AgentsHarnessMcpEnumerate(){
	## Read before the set, so a change in between is seen next round; a served call has no rounds.
	if [ -z "${harnessToolOnly:-}" ] ; then
		AgentsHarnessMcpConfigNow
		harnessMcpConfigSeen="$harnessMcpConfigNow"
		rm -f "$harnessScratch/mcp.call.fault" 2>/dev/null || :
	fi
	harnessMcpCatalogue=""
	harnessMcpUnavailableNote=""
	harnessMcpToolsJson=""
	harnessMcpDeclList=""
	harnessMcpConfigFile=""
	harnessMcpConfigFault=""
	type AgentsHarnessMcpResources > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpResources.decl.include"
	AgentsHarnessMcpServerSet
	if [ "${#harnessMcpServers[@]}" -gt 0 ] ; then
		## Enumeration is bounded in seconds, not by the run bound; 30 is a policy value.
		harnessMcpEnumTimeout="${MDAT_HARNESS_MCP_ENUM_TIMEOUT:-30}"
		## Whole seconds, by explicit enumeration rather than a collation-dependent range.
		case "$harnessMcpEnumTimeout" in
			*[!0-9]*)
				echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: MDAT_HARNESS_MCP_ENUM_TIMEOUT must be whole seconds, got: $harnessMcpEnumTimeout" >&2
				exit 1
			;;
		esac

		## Our own registration only: reading mcp.servers.json or `.mcp.json` would make our own output the authority.
		harnessMcpConfigFile="${MMDAPP:-}/.local/agents/mcp.servers.index"
		if [ -z "${MMDAPP:-}" ] ; then
			harnessMcpConfigFault="MMDAPP is not set, so there is no workspace registration to resolve it against"
		fi

		for harnessMcpName in ${harnessMcpServers[@]+"${harnessMcpServers[@]}"} ; do
			{
				AgentsHarnessMcpHandshake
				printf '%s\n' '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
			} > "$harnessScratch/mcp.req" || {
				AgentsHarnessMcpDegrade "$harnessMcpName" "its request could not be written to $harnessScratch/mcp.req"
				continue
			}
			if ! AgentsHarnessMcpRun "$harnessMcpName" "$harnessMcpEnumTimeout" 2 ; then
				AgentsHarnessMcpDegrade "$harnessMcpName" "$harnessMcpFault"
				continue
			fi
			if ! AgentsHarnessMcpReply 1 ; then
				AgentsHarnessMcpDegrade "$harnessMcpName" "it never answered \`initialize\` (exit status $harnessMcpStatus)${harnessMcpDiag:+ -- it said: $harnessMcpDiag}"
				continue
			fi
			if ! AgentsHarnessMcpReply 2 ; then
				AgentsHarnessMcpDegrade "$harnessMcpName" "it answered \`initialize\` and then returned no \`tools/list\` result (exit status $harnessMcpStatus)${harnessMcpDiag:+ -- it said: $harnessMcpDiag}"
				continue
			fi
			printf '%s\n' "$harnessMcpReply" > "$harnessScratch/mcp.reply" || {
				AgentsHarnessMcpDegrade "$harnessMcpName" "its \`tools/list\` answer could not be written to $harnessScratch/mcp.reply"
				continue
			}

			harnessMcpRc=0
			harnessMcpToolCount="$( AgentsHarnessMcpField result.tools.__count < "$harnessScratch/mcp.reply" )" || harnessMcpRc=$?
			if [ "$harnessMcpRc" != "0" ] ; then
				AgentsHarnessMcpDegrade "$harnessMcpName" "its \`tools/list\` answer carries no \`result.tools\` array (rc=$harnessMcpRc)"
				continue
			fi

			printf '%s\n' "🔌 ${harnessDim}MCP${harnessOff} ${harnessValue}$harnessMcpName${harnessOff} ${harnessDim}-- $harnessMcpToolCount tool(s) enumerated${harnessOff}" >&2
			harnessMcpToolIndex=0
			while [ "$harnessMcpToolIndex" -lt "$harnessMcpToolCount" ] 2>/dev/null ; do
				harnessMcpToolPath="result.tools.$harnessMcpToolIndex"
				harnessMcpToolIndex=$(( harnessMcpToolIndex + 1 ))
				harnessMcpRc=0
				harnessMcpTool="$( AgentsHarnessMcpField "$harnessMcpToolPath.name" < "$harnessScratch/mcp.reply" )" || harnessMcpRc=$?
				if [ "$harnessMcpRc" != "0" ] ; then
					printf '%s\n' "${harnessWarn}🔌 mcp${harnessOff} ${harnessDim}$harnessMcpName: dropped $harnessMcpToolPath -- it declares no readable name${harnessOff}" >&2
					continue
				fi
				if ! AgentsHarnessMcpNameOk "$harnessMcpTool" "_.-" ; then
					printf '%s\n' "${harnessWarn}🔌 mcp${harnessOff} ${harnessDim}$harnessMcpName: dropped the tool named ${harnessOff}${harnessValue}$harnessMcpTool${harnessOff}${harnessDim} -- a tool name carries letters, digits, underscore, dot and hyphen only${harnessOff}" >&2
					continue
				fi
				harnessMcpSchemaFile="$harnessScratch/mcp.$harnessMcpName.$harnessMcpTool.schema.json"
				harnessMcpRc=0
				LC_ALL=C awk -v jsonPath="$harnessMcpToolPath.inputSchema" -v readMode=raw -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" < "$harnessScratch/mcp.reply" > "$harnessMcpSchemaFile" 2>/dev/null || harnessMcpRc=$?
				if [ "$harnessMcpRc" != "0" ] ; then
					rm -f "$harnessMcpSchemaFile"
					printf '%s\n' "${harnessWarn}🔌 mcp${harnessOff} ${harnessDim}$harnessMcpName: dropped the tool ${harnessOff}${harnessValue}$harnessMcpTool${harnessOff}${harnessDim} -- it declares no readable inputSchema (rc=$harnessMcpRc)${harnessOff}" >&2
					continue
				fi
				harnessMcpDesc="$( AgentsHarnessMcpField "$harnessMcpToolPath.description" < "$harnessScratch/mcp.reply" )" || :
				## A dot is a 400 on the wire, so it becomes `_`.
				harnessMcpDeclared="mcp__${harnessMcpName//./_}__${harnessMcpTool//./_}"
				## Declared as the server sent it, no description property added.
				harnessMcpDeclaration="$( AgentsWireToolDeclaration "$harnessMcpDeclared" "$harnessMcpDesc" "$( < "$harnessMcpSchemaFile" )" )" || {
					printf '%s\n' "${harnessWarn}🔌 mcp${harnessOff} ${harnessDim}$harnessMcpName: dropped the tool ${harnessOff}${harnessValue}$harnessMcpTool${harnessOff}${harnessDim} -- its declaration could not be rendered${harnessOff}" >&2
					continue
				}
				harnessMcpCatalogue="${harnessMcpCatalogue}${harnessMcpName}"$'\t'"${harnessMcpTool}"$'\t'"${harnessMcpDeclared}"$'\t'"${harnessMcpSchemaFile}"$'\n'
				harnessMcpDeclList="${harnessMcpDeclList}${harnessMcpDeclared}"$'\t'"${harnessMcpDeclaration}"$'\n'
				printf '%s\n' "   ${harnessDim}·${harnessOff} ${harnessTool}${harnessMcpDeclared}${harnessOff} ${harnessDim}declared${harnessOff}" >&2
			done
		done
		## Sorted by declared name (F10.7), so the same set is the same bytes; MCP-only tools are listed too (S2.1).
		type AgentsHarnessUnserved > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessUnserved.decl.include"
		if [ -z "${harnessToolOnly:-}" ] && [ -z "${MDAT_MCP_SERVED_MARKER:-}" ] ; then
			while IFS= read -r harnessMcpUnservedName ; do
				[ -n "$harnessMcpUnservedName" ] || continue
				## Named as the server's tools are in the harness, mcp__<server>__<tool>.
				harnessMcpDeclared="mcp__myx_distro__${harnessMcpUnservedName}"
				harnessMcpUnservedSays="$( AgentsHarnessUnservedSays harness "$harnessMcpUnservedName" )"
			harnessMcpDeclaration="$( AgentsWireToolDeclaration "$harnessMcpDeclared" "${harnessMcpUnservedSays% Pass description to give a short description of why.}" '{"type":"object","properties":{},"required":[]}' )" || continue
				harnessMcpDeclList="${harnessMcpDeclList}${harnessMcpDeclared}"$'\t'"${harnessMcpDeclaration}"$'\n'
			done <<< "$( AgentsHarnessUnserved )"
		fi
		harnessMcpToolsJson="$( printf '%s' "$harnessMcpDeclList" | LC_ALL=C sort -t $'\t' -k1,1 -s | LC_ALL=C awk -F'\t' '{ printf ",%s", substr( $0, length( $1 ) + 2 ) ; }' )"
	fi
}

AgentsHarnessMcpEnumerate
