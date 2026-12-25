#!/usr/bin/env bash
## The registry row builders as they stood before the one-awk-pass rewrite, verbatim but
## for the Legacy name prefix and for how a run is recognised, which is the rule of the
## current render said the per-row way (AgentsToolsRegistryLegacyRunsAs, AgentsToolsRegistryLegacyRecordedRun), kept only as the
## reference side of AgentsRegistryRowsDiffCheck.test.sh. Never sourced by production code.

## One header value out of already-read frontmatter text. `-` where absent, and a
## value's own whitespace collapsed, because a column cannot carry the separator --
## a value that needed spaces would be detail, and detail is not in a registry.
AgentsToolsRegistryLegacyHeader(){ ## frontmatter text, header name
	local headerValue
	headerValue="$( printf '%s\n' "$1" | LC_ALL=C awk -v wantText="$2" '
		{
			lineText = $0
			colonPos = index(lineText, ":")
			if (colonPos < 2) next
			keyName = substr(lineText, 1, colonPos - 1)
			if (keyName != wantText) next
			valueText = substr(lineText, colonPos + 1)
			gsub(/^[ \t]+|[ \t]+$/, "", valueText)
			gsub(/[ \t]+/, "_", valueText)
			if (valueText != "") { print valueText ; exit ; }
		}
	' )" || headerValue=""
	[ -n "$headerValue" ] || headerValue="-"
	printf '%s\n' "$headerValue"
}

## Every `key: value` frontmatter line of one file, through this package's own
## frontmatter printer -- no second parser is written here.
AgentsToolsRegistryLegacyFrontmatter(){ ## file
	LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsBoardItemFrontmatterPrint.awk" "$1" 2>/dev/null || :
}
## The state of one session, `<state> <state-at>`, read per row the per-column way from the
## file its control thread keeps, sessions/<session-id>/control/state: the word while it is
## written as a state word is, lower-case letters, digits and `-`, with its date; `- -` for a
## session with no such file, one that cannot be read, and a row with no session id.
AgentsToolsRegistryLegacySessionState(){ ## session id
	local stateText stateWord
	case "$1" in -|.|..|*/*) printf '%s\n' "- -" ; return 0 ;; esac
	stateText="$( cat "$MMDAPP/.local/agents/sessions/$1/control/state" 2>/dev/null )" || :
	stateWord="$( AgentsToolsRegistryLegacyHeader "$stateText" state )"
	case "$stateWord" in
		[a-z]*) ;;
		*) printf '%s\n' "- -" ; return 0 ;;
	esac
	case "$stateWord" in *[!a-z0-9-]*) printf '%s\n' "- -" ; return 0 ;; esac
	printf '%s %s\n' "$stateWord" "$( AgentsToolsRegistryLegacyHeader "$stateText" state-at )"
}
AgentsToolsRegistryLegacySpawnedSessionsRows(){
	local sandboxDir sessionFile headerText sawRecord
	local rowTracking rowRecordTracking rowSession rowParent rowHost rowOwner rowStatus rowExit
	local rowSpawn rowAgentLogThread rowSessionThread rowWorkspace rowStarted rowResolved rowComment rowStated rowRefused rowSpawnedBy
	for sandboxDir in "$MMDAPP/.local/agents/spawned"/*/ ; do
		[ -d "$sandboxDir" ] || continue
		## The sandbox root's own name is the tracking name, and is the fallback for
		## a record carrying no header of its own: a sandbox that exists is listable,
		## which is the whole reason it is created even when empty.
		rowTracking="${sandboxDir%/}"
		rowTracking="${rowTracking##*/}"
		sawRecord="false"
		for sessionFile in "$sandboxDir"*.spawn.md ; do
			[ -f "$sessionFile" ] || continue
			sawRecord="true"
			headerText="$( AgentsToolsRegistryLegacyFrontmatter "$sessionFile" )"
			rowSession="$( AgentsToolsRegistryLegacyHeader "$headerText" session-id )"
			rowParent="$( AgentsToolsRegistryLegacyHeader "$headerText" parent-spawn-id )"
			rowHost="$( AgentsToolsRegistryLegacyHeader "$headerText" host )"
			rowOwner="$( AgentsToolsRegistryLegacyHeader "$headerText" owner )"
			rowStatus="$( AgentsToolsRegistryLegacyHeader "$headerText" status )"
			rowExit="$( AgentsToolsRegistryLegacyHeader "$headerText" exit-code )"
			rowRecordTracking="$( AgentsToolsRegistryLegacyHeader "$headerText" tracking-name )"
			rowSpawn="$( AgentsToolsRegistryLegacyHeader "$headerText" spawn-id )"
			rowAgentLogThread="$( AgentsToolsRegistryLegacyHeader "$headerText" agent-log-thread )"
			rowSessionThread="$( AgentsToolsRegistryLegacyHeader "$headerText" session-thread )"
			rowWorkspace="$( AgentsToolsRegistryLegacyHeader "$headerText" workspace )"
			## The three columns appended since, read the same per-column way.
			rowStarted="$( AgentsToolsRegistryLegacyHeader "$headerText" started-at )"
			rowResolved="$( AgentsToolsRegistryLegacyHeader "$headerText" resolved-at )"
			rowComment="$( AgentsToolsRegistryLegacyHeader "$headerText" session-comment )"
			## The two appended after those: the state of the row's session, read once more for every row.
			rowStated="$( AgentsToolsRegistryLegacySessionState "$rowSession" )"
			## The one appended after those: the record's own `refused` header, the count of
			## every refusal the run hit (sketch 3.6), read the same per-column way.
			rowRefused="$( AgentsToolsRegistryLegacyHeader "$headerText" refused )"
			rowSpawnedBy="$( AgentsToolsRegistryLegacyHeader "$headerText" spawned-by )"
			rowSpawnedBy="${rowSpawnedBy%%[ ,]*}"
			rowSpawnedBy="${rowSpawnedBy%.md}"
			## The record's own tracking-name wins over the folder name where it has
			## one -- they agree unless a sandbox was moved by hand, and then the
			## record is what the spawn itself wrote.
			[ "$rowRecordTracking" = "-" ] || rowTracking="$rowRecordTracking"
			printf '%s %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s\n' "$rowTracking" "$rowSession" "$rowParent" "$rowHost" "$rowOwner" "$rowStatus" "$rowExit" "$rowSpawn" "$rowAgentLogThread" "$rowSessionThread" "$rowWorkspace" "$rowStarted" "$rowResolved" "$rowComment" "$rowStated" "$rowRefused" "$rowSpawnedBy"
		done
		## An empty sandbox is a listed session, not a missing one. It has no session
		## id to be reached by, and saying so is the point.
		[ "$sawRecord" = "true" ] || printf '%s - - - - no-session-record - - - - - - - - - - - -\n' "$rowTracking"
	done
	return 0
}
AgentsToolsRegistryLegacyPendingRepliesRows(){
	local askFile boardState boardFile headerText
	local rowBlocked rowSession rowOwner rowChannel rowStatus
	## The ask store first: the commonest source, and the one nothing else records.
	for askFile in "$MMDAPP/.local/agents/pending"/*.md ; do
		[ -f "$askFile" ] || continue
		headerText="$( AgentsToolsRegistryLegacyFrontmatter "$askFile" )"
		rowStatus="$( AgentsToolsRegistryLegacyHeader "$headerText" status )"
		rowSession="$( AgentsToolsRegistryLegacyHeader "$headerText" session-id )"
		rowOwner="$( AgentsToolsRegistryLegacyHeader "$headerText" owner )"
		rowBlocked="$( AgentsToolsRegistryLegacyHeader "$headerText" blocked-on )"
		rowChannel="$( AgentsToolsRegistryLegacyHeader "$headerText" communication-channel-id )"
		## Closed records stay listed rather than being dropped: a received reply is
		## what resumes the work and a timed-out one is what a re-ask is posted from,
		## so both are still wanted here. The status column is what tells them apart.
		printf '%s ask %s %s %s %s %s\n' "${askFile##*/}" "$rowSession" "$rowOwner" "$rowStatus" "$rowBlocked" "$rowChannel"
	done
	## Then the board items that became items, recognised by carrying `blocked-on`.
	## Both `running` and `blocked` are walked, because an item may be waiting
	## without having been moved.
	[ -n "${MDAT_DATA_ROOT:-}" ] || return 0
	for boardState in running blocked ; do
		[ -d "$MDAT_DATA_ROOT/board/$boardState" ] || continue
		for boardFile in "$MDAT_DATA_ROOT/board/$boardState"/*.md ; do
			[ -f "$boardFile" ] || continue
			headerText="$( AgentsToolsRegistryLegacyFrontmatter "$boardFile" )"
			rowBlocked="$( AgentsToolsRegistryLegacyHeader "$headerText" blocked-on )"
			## Not waiting on a reply, so not a pending reply. The registry lists what
			## is actually blocked, never every running item.
			[ "$rowBlocked" = "-" ] && continue
			rowStatus="$( AgentsToolsRegistryLegacyHeader "$headerText" status )"
			rowSession="$( AgentsToolsRegistryLegacyHeader "$headerText" session-id )"
			rowOwner="$( AgentsToolsRegistryLegacyHeader "$headerText" owner )"
			rowChannel="$( AgentsToolsRegistryLegacyHeader "$headerText" communication-channel-id )"
			printf '%s board-item %s %s %s %s %s\n' "${boardFile##*/}" "$rowSession" "$rowOwner" "$rowStatus" "$rowBlocked" "$rowChannel"
		done
	done
	return 0
}

## The spawned-sessions render as it stood before its per-row state derivation stopped forking;

## only its own name changed, so it calls the current rebuild and AgentsToolsRunDeriveState.
## Whether a process of the list runs as one spawn, the per-row way of the rule
## AgentsToolsRunningSpawns states: the value of that process's own --session-id word,
## or of its own --resume word, is the spawn id, matched whole -- the first of the two on its
## line, a run resumed and forked naming itself by the --session-id after its --fork-session.
## A command line of the tooling itself (DistroAgentsTools.fn.sh) is no run.
AgentsToolsRegistryLegacyRunsAs(){ ## process list text (`<pid> <command line>` lines), spawn id
	local runLine runWords runAt runOwn
	while IFS= read -r runLine ; do
		set -f ; runWords=( $runLine ) ; set +f
		runAt=0
		case "${runWords[0]:-}" in ''|*[!0-9]*) ;; *) runAt=1 ;; esac
		case "${runWords[$runAt]:-}" in DistroAgentsTools.fn.sh|*/DistroAgentsTools.fn.sh) continue ;; esac
		case "${runWords[$(( runAt + 1 ))]:-}" in DistroAgentsTools.fn.sh|*/DistroAgentsTools.fn.sh) continue ;; esac
		runOwn=""
		while [ "$runAt" -lt $(( ${#runWords[@]} - 1 )) ] ; do
			case "${runWords[$runAt]}" in
				--session-id) runOwn="${runWords[$(( runAt + 1 ))]}" ; break ;;
				--resume)
					runOwn="${runWords[$(( runAt + 1 ))]}"
					[ "${runWords[$(( runAt + 2 ))]:-}" != "--fork-session" ] || [ "${runWords[$(( runAt + 3 ))]:-}" != "--session-id" ] || runOwn="${runWords[$(( runAt + 4 ))]:-}"
					break
				;;
			esac
			runAt=$(( runAt + 1 ))
		done
		[ -z "$runOwn" ] || [ "$runOwn" != "$2" ] || return 0
	done <<< "$1"
	return 1
}

## Whether the process an open record names as the one its launch started
## (`run-process: <pid> <start>`) is still that same process, the per-row way of the rule
## AgentsToolsRunRecorded states: that pid, started at that time.
AgentsToolsRegistryLegacyRecordedRun(){ ## spawn id
	local runRecord runNamed runNow
	for runRecord in "$MMDAPP/.local/agents/spawned"/*/"$1.spawn.md" ; do
		[ -f "$runRecord" ] || continue
		runNamed="$( AgentsToolsRegistryLegacyHeader "$( AgentsToolsRegistryLegacyFrontmatter "$runRecord" )" run-process )"
		## The header reader gives the value as one word: the pid, then the start, joined by `_`.
		case "$runNamed" in [0-9]*_?*) ;; *) continue ;; esac
		case "${runNamed%%_*}" in *[!0-9]*) continue ;; esac
		runNow="$( LC_ALL=C ps -o lstart= -p "${runNamed%%_*}" 2> /dev/null | awk 'NF { $1 = $1 ; gsub( / /, "_" ) ; print ; exit ; }' )"
		[ -n "$runNow" ] && [ "$runNow" = "${runNamed#*_}" ] && return 0
	done
	return 1
}

AgentsToolsRegistryLegacyRenderSpawnedSessions(){ ## view, session-id filter, state filter
	local viewWanted="${1:-agents}" filterSession="${2:-}" filterState="${3:-}"
	local registryFile psText thisHost thisWorkspace
	local rowTracking rowSession rowParent rowHost rowOwner rowStatus rowExit rowSpawn rowAgentLogThread rowSessionThread rowWorkspace rowLive rowState rowAppended
	local extendedRows="" registryRow sawRow="false" sawAny="false"
	registryFile="$MMDAPP/.local/agents/spawned-sessions.registry"
	printf '%s\n\n' "## spawned sessions"
	if [ ! -d "$MMDAPP/.local/agents/spawned" ] ; then
		printf '%s\n\n' "**NOTE:** no scan was made -- no spawn sandbox root exists yet, so no spawn has ever run in this workspace"
		return 0
	fi
	if ! AgentsToolsRegistrySpawnedSessionsRebuild ; then
		printf '%s\n\n' "**NOTE:** no scan was made -- the registry could not be rebuilt at $registryFile"
		return 0
	fi
	AgentsToolsRegistryPendingRepliesRebuild || :
	thisHost="$( hostname -s 2>/dev/null )" || :
	[ -n "$thisHost" ] || thisHost="unknown"
	thisWorkspace="$( basename "$MMDAPP" 2>/dev/null )" || :
	[ -n "$thisWorkspace" ] || thisWorkspace="unknown"
	printf 'registry: %s -- rebuilt by this scan\n' "$registryFile"
	printf 'this-host: %s\n' "$thisHost"
	printf 'this-workspace: %s\n' "$thisWorkspace"
	psText="$( ps -A -ww -o pid=,args= 2>/dev/null )" || :
	## The appended columns of the registry file are not this render's: it prints thirteen.
	## A row of more words than columns keeps them all together, as it did before them.
	while read -r rowTracking rowSession rowParent rowHost rowOwner rowStatus rowExit rowSpawn rowAgentLogThread rowSessionThread rowWorkspace rowAppended ; do
		[ -n "$rowTracking" ] || continue
		sawAny="true"
		case "$rowAppended" in *' '*' '*' '*' '*' '*' '*' '*) rowWorkspace="$rowWorkspace $rowAppended" ;; esac
		if [ "$rowSpawn" = "-" ] ; then
			## No spawn id, so there is no handle to ask about on any machine.
			rowLive="unknown"
		elif [ "$rowHost" = "-" ] ; then
			## Written before the host was recorded, or by hand. Not claimed as
			## either local or foreign, because nothing here knows which it is.
			rowLive="unknown"
		elif [ "$rowHost" != "$thisHost" ] ; then
			## Another machine's session. Its process list is not reachable from
			## here, so this is UNKNOWN and is never reported as a dead session.
			rowLive="remote"
		else
			rowLive="gone"
			! AgentsToolsRegistryLegacyRunsAs "$psText" "$rowSpawn" || rowLive="running"
			case "$rowLive:$rowStatus" in
				running:*|*:spawn-succeeded|*:spawn-failed|*:spawn-ended-without-close) ;;
				*) ! AgentsToolsRegistryLegacyRecordedRun "$rowSpawn" || rowLive="running" ;;
			esac
		fi
		rowState="$( AgentsToolsRunDeriveState "$rowStatus" "$rowLive" "$rowSession" "$rowSpawn" )"
		[ -z "$filterSession" ] || [ "$rowSession" = "$filterSession" ] || continue
		extendedRows="$extendedRows$rowTracking $rowSession $rowParent $rowHost $rowOwner $rowStatus $rowExit $rowSpawn $rowAgentLogThread $rowSessionThread $rowWorkspace $rowLive $rowState
"
	done < "$registryFile"
	if [ "$viewWanted" = "sessions" ] ; then
		AgentsToolsRegistryRenderSpawnedSessionsGrouped "$extendedRows" "$filterState"
		return 0
	fi
	printf '%s\n' "columns: tracking-name session-id parent-spawn-id host owner status exit-code spawn-id agent-log-thread session-thread workspace live state"
	printf '%s\n\n' "live and state: measured/derived during this scan and NOT stored in the registry file, which has the eleven columns before them. live is a process of this host that runs as the spawn: the value of its own --session-id or --resume argument is the spawn-id, matched whole, or it is the process the spawn's record names as the one its launch started, still living; an id standing anywhere else on a command line is no run. live reads running, gone (no such process here), remote (the record names another host) or unknown (it names no host or no run). state is thinking/tool/waiting/ready/idling/busy/paused for a run whose live is running, else parked/failed/finished/unclosed (starting, and waiting for a gone run with an open ask, as before) -- failed and finished are read straight from status and stand regardless of live."
	while IFS= read -r registryRow ; do
		[ -n "$registryRow" ] || continue
		rowState="${registryRow##* }" ; rowLive="${registryRow% *}" ; rowLive="${rowLive##* }"
		## running keeps the rows with a process here, and the waiting ones too -- a waiting agent is still in flight.
		case "$filterState" in
			"") ;;
			running) [ "$rowLive" = "running" ] || [ "$rowState" = "waiting" ] || [ "$rowState" = "ready" ] || continue ;;
			*) [ "$rowState" = "$filterState" ] || continue ;;
		esac
		sawRow="true"
		printf '%s\n' "$registryRow"
	done <<< "$extendedRows"
	if [ "$sawRow" != "true" ] ; then
		if [ "$sawAny" != "true" ] ; then
			printf '%s\n' "**NOTE:** no spawned sessions -- the sandbox root exists and holds none"
		else
			printf '%s\n' "**NOTE:** no rows match this view's own session-id/state filter -- other spawned sessions exist, filtered out here"
		fi
	fi
	printf '\n'
	## Stated for the pass that reads this, because a row alone does not say what to
	## do with it.
	printf '%s\n\n' "Compare these rows against the board \`running/\` items before acting on either: a row whose status is still started with no live process and no open ask is state unclosed, a row whose live is running is busy, a row on another host reads live remote, and a \`running/\` item whose session appears in no row has no spawn record behind it at all."
	return 0
}
