#!/usr/bin/env bash
## AgentsRigPortalTool.sh <command> -- the tool program of the rig portal (AgentsRigPortalApi.py names the contract): one JSON object {"person", "arguments"} on stdin, one frame {"command", "arguments"} on stdout.
## The API has checked the tier of the person, and that the device or the group is one the person sees. Exit 1 refuses, with the reason on stderr, and any other failure is not told to the person.
##   try-manage   the opened session: its state and who takes part, and for tier-owner alone its checklists and the end of its transcript, which are internal to the team
## Every other command writes under a name, and the console’s operations sign with the account that runs them. Such a command is refused until a person’s own name reaches the record.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}" "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
MDSC_CMD="rig-portal-tool"
toolInput="$( < /dev/stdin )"
ToolField(){ ## path -- a text field of the input, empty where it is absent
	printf '%s' "$toolInput" | LC_ALL=C awk -v jsonPath="$1" -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" || :
}
## The rows of one session. A function, because the includes keep their names in the caller’s `local` scope and read its arguments.
ToolSessionRows(){ ## session id, tier
	local rowsId="$1" rowsTier="$2"
	set -- --manager-session-read --session-id "$rowsId"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.exec.include" || return 1
	type AgentsToolsManagerSessionRows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include"
	AgentsToolsManagerSessionRowsReadRows --manager-session-read "$rowsId" || return 1
	[ "$rowsTier" = tier-owner ] || return 0
	AgentsToolsManagerSessionRowsChecklistRows "$rowsId" || return 1
	set -- --manager-session-transcript-read --session-id "$rowsId" --tail 60
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.OpManagerSessionTranscriptRead.exec.include" || return 1
}
case "${1:-}" in
	try-manage)
		toolDevice="$( ToolField arguments.device )"
		case "$toolDevice" in ''|.*|*[!A-Za-z0-9._-]*) echo "no such device" >&2 ; exit 1 ;; esac
		toolTier="$( ToolField person.tier )"
		toolRows="$( ToolSessionRows "$toolDevice" "$toolTier" )" || { echo "⛔ ERROR: $MDSC_CMD: the session $toolDevice could not be read" >&2 ; exit 2 ; }
		printf '%s\n' "$toolRows" | LC_ALL=C awk -v sessionId="$toolDevice" -v viewerTier="$toolTier" \
			-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigJsonEmit.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigPortalSessionView.awk"
	;;
	*) echo "this rig does not take that command yet" >&2 ; exit 1 ;;
esac
