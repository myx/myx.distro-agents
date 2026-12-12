#!/usr/bin/env bash
##
## floor-after-compact.sh -- records the cut of a native session whose client compacted the conversation, and says so. A compaction replaces the history with
## a summary, so the rules the member loaded (the team's armed file, its own armed file, the rule files of code work) are gone from its context. The cut is
## kept in the session's rules record (AgentsTools.SessionRules.decl.include, the id of the payload): an edit of code, an apply, an accept of a review and a dispatch
## that names code are refused until the files are served again. The note below names them and the one call that reads them. A member that is no bare name gets
## the cut and no note. Nothing is ever refused here: always exit 0.
##
##   serve                Claude Code, SessionStart with the matcher `compact`: what this prints on stdout is added to the context.
##   mark                 Grok Build's PostCompact and Copilot CLI's preCompact: the cut is recorded. Neither event can add context, so
##                        a marker is kept in the session's store (floor-dropped), and nothing goes to stdout.
##   grok                 Grok Build's PreToolUse: once, after a mark, the note as `additionalContext`; then the marker goes.
##   copilot              Copilot CLI's postToolUse: once, after a mark, the note as `additionalContext`; then the marker goes.
##   config grok|copilot  The hook file for ~/.grok/hooks/ or ~/.copilot/hooks/, printed. It is never written here: it is put in place by the owner.
##
## The harness has no such hook: it records its own cuts, and re-sends its team layer at every request.
##
set -u
## RANGES ARE EXACT: under C collation [A-Z] holds capitals only; the text keeps the caller's character set.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
floorMember="${MDAT_SPAWN_AGENT:-}"
floorSession="${MDAT_SPAWN_SESSION_ID:-}"
floorHook="${BASH_SOURCE[0]}"
floorNote=""

floorNameOk(){ ## text -- a bare name: letters, digits, dot, dash, underscore
	case "${1:-}" in ''|*[!A-Za-z0-9._-]*|.|..) return 1 ;; esac
	return 0
}
## The workspace's tooling is loaded and the session of the payload named, as root-session-end.sh does: MMDAPP, else the workspace this script is installed in
## (<workspace>/.claude/hooks). rc 1 where either is not there.
floorSetup(){ ## the payload on hookInput
	local setupWs="${MMDAPP:-}"
	[ -n "$setupWs" ] || setupWs="$( cd -P "${floorHook%/*}/../.." 2> /dev/null && pwd -P )" || return 1
	MMDAPP="${setupWs%/}"
	[ -d "$MMDAPP/.local/agents" ] || return 1
	MDLT_ORIGIN="${MDLT_ORIGIN:-$MMDAPP/.local}"
	type AgentsHookPayload > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client-hooks/AgentsHookPayload.decl.include" || return 1
	MDAT_CLIENT_SESSION_ID="$floorSession"
	! AgentsHookPayload session_id || ! hookBare "$hookValue" || MDAT_CLIENT_SESSION_ID="$hookValue"
	[ -n "$MDAT_CLIENT_SESSION_ID" ] || return 1
	floorSession="$MDAT_CLIENT_SESSION_ID"
	export MMDAPP MDLT_ORIGIN MDAT_CLIENT_SESSION_ID
	type AgentsToolsSessionRules > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionRules.decl.include"
}
## The session's folder, into floorHere: the value the spawn proxy hands the launch, else the session concern's own small
## generated file, which sh-scripts/AgentsSessionPartsMake.sh writes from its store include. This file never spells that store.
floorFolder(){ ## rc 1 where there is no folder to write in
	floorHere=""
	floorNameOk "$floorSession" || return 1
	if [ -n "${MDAT_SESSION_FOLDER:-}" ] ; then
		floorHere="${MDAT_SESSION_FOLDER%/}"
		return 0
	fi
	[ -n "${MMDAPP:-}" ] || return 1
	[ -f "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/session/AgentsSessionParts.decl.include" ] || return 1
	. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/session/AgentsSessionParts.decl.include" || return 1
	AgentsSessionPartsFolderInto floorHere "${MMDAPP:-}" "$floorSession"
}
## The marker file, or nothing. No folder is a refusal: one line on stderr, nothing written, and the client's exit 0 stands.
floorMarker(){ ## the marker file, or nothing
	floorFolder || { echo "floor-after-compact.sh: no session folder for $floorSession: nothing written (MDAT_SESSION_FOLDER is unset, and the session parts file is not readable)" >&2 ; return 1 ; }
	printf '%s' "$floorHere/floor-dropped"
}
floorJson(){ ## text -- a JSON string, quoted (the text has no backslash or control character, and its quotes are escaped here)
	printf '"%s"' "${1//\"/\\\"}"
}

floorMode="${1:-}"
[ "$floorMode" = config ] || IFS= read -r -d '' hookInput || :
case "$floorMode" in
	serve)
		floorSetup || exit 0
		AgentsToolsSessionRulesCut compact || exit 0
		AgentsToolsSessionRulesSayInto floorNote note || exit 0
		printf '%s\n' "$floorNote"
	;;
	mark)
		## The marker is kept where the cut cannot be recorded too, so a workspace without the tooling's include still tells the next tool call.
		! floorSetup || AgentsToolsSessionRulesCut compact || :
		floorFile="$( floorMarker )" || exit 0
		mkdir -p "${floorFile%/*}" 2> /dev/null && : > "$floorFile" 2> /dev/null
	;;
	grok|copilot)
		floorSetup || exit 0
		floorFile="$( floorMarker )" || exit 0
		[ -f "$floorFile" ] || exit 0
		AgentsToolsSessionRulesSayInto floorNote note || exit 0
		rm -f "$floorFile" 2> /dev/null || exit 0
		if [ "$floorMode" = grok ] ; then
			printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":%s}}\n' "$( floorJson "$floorNote" )"
		else
			printf '{"additionalContext":%s}\n' "$( floorJson "$floorNote" )"
		fi
	;;
	config)
		case "${2:-}" in
			grok)
				printf '{\n  "hooks": {\n    "PostCompact": [ { "hooks": [ { "type": "command", "command": "%s mark" } ] } ],\n    "PreToolUse": [ { "hooks": [ { "type": "command", "command": "%s grok" } ] } ]\n  }\n}\n' "$floorHook" "$floorHook"
			;;
			copilot)
				printf '{\n  "version": 1,\n  "hooks": {\n    "preCompact": [ { "type": "command", "bash": "%s mark" } ],\n    "postToolUse": [ { "type": "command", "bash": "%s copilot" } ]\n  }\n}\n' "$floorHook" "$floorHook"
			;;
		esac
	;;
esac
exit 0
