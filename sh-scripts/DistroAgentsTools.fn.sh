#!/usr/bin/env bash

##
## NOTE:
## Designed to be able to run without distro context. Starts console sessions.
##

if [ -z "$MMDAPP" ] ; then
	set -e
	MMDAPP="$( cd "${0%/*}/../../../.." && pwd )"
	export MMDAPP
	echo "$0: Working in: $MMDAPP" >&2
	[ -d "$MMDAPP/.local" ] || ( echo "⛔ ERROR: expecting '.local' directory." >&2 && exit 1 )
fi
## a relative path, or the tooling tree itself, is no workspace: the stores under $MMDAPP/.local would land in sources
case "$MMDAPP" in /?*) ;; *) echo "⛔ ERROR: ${0##*/}: MMDAPP is not an absolute workspace path: $MMDAPP" >&2 ; return 1 2> /dev/null || exit 1 ;; esac
case "${MMDAPP%/}/" in "${MDLT_ORIGIN:-/nonexistent}/"|"${MDLT_ORIGIN:-/nonexistent}/myx/"*) echo "⛔ ERROR: ${0##*/}: MMDAPP is inside the tooling tree, so it is no workspace: $MMDAPP" >&2 ; return 1 2> /dev/null || exit 1 ;; esac

: "${MDLT_ORIGIN:=$MMDAPP/.local}"
export MDLT_ORIGIN

## sourced into a console, the context functions come from here; an origin with no tooling is refused below, by name
type AgentsContext > /dev/null 2>&1 || {
	[ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include" ] || \
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
}

## a PATH with no bash gets the running one's folder at its end; a non-shell starter gets it as MDAT_BASH
case "$BASH" in
	/*/bash)
		command -v bash > /dev/null 2>&1 || { PATH="${PATH:+$PATH:}${BASH%/*}" ; export PATH ; }
		export MDAT_BASH="$BASH"
	;;
esac

DistroAgentsTools(){
	local MDSC_CMD='DistroAgentsTools' agentsEarlierNow="" agentsToolOperations formatOut formatRc=0 commonRc=0 memberBrought agentsTesterOperations testerOperation knowledgeStoreFn knowledgeStoreRc=0 routineLockFn
	## service threads start cheap: their own include alone, no front table, options or context
	case "${1:-}" in
		--intern-session-control)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.InternSessionControl.decl.include"
			return $?
		;;
		--intern-session-comms)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.InternSessionComms.exec.include"
			return $?
		;;
	esac
	## an internal name is no front name, prefixed name or output format, and takes no common options: one test passes them all, context-show aside
	if [[ "${1:-}" != --intern-* || "$1" = --intern-context-show ]] ; then
		## a name of the front table runs in the tool file that owns it; the table holds no --intern-* name
		case "${1:-}" in
			--intern-*) ;;
			*)
				type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include"
				if AgentsContextFrontTableAny "$@" ; then
					AgentsContextFrontTableRoute "$@"
					return $?
				fi
			;;
		esac
		## A prefixed name, `--<audience>-<group>-<object>-<verb>`, is a thin stub over the operation of the tool file its row names; one with no operation left is refused with the reason.
		case "${1:-}" in
			--member-*|--magic-*|--review-*)
				type AgentsContextFrontTablePrefixed > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.Prefixed.decl.include"
				AgentsContextFrontTablePrefixed agentsEarlierNow "$1" || :
				case "$agentsEarlierNow" in
					'') ;;
					\(*)
						agentsEarlierNow="${agentsEarlierNow#(}"
						printf '%s: ⛔ ERROR: %s is retired: %s\n' "${MDSC_CMD:-DistroAgentsTools}" "$1" "${agentsEarlierNow%)}" >&2
						set +e ; return 1
					;;
					*)
						set -- ${agentsEarlierNow#* } "${@:2}"
						declare -F "${agentsEarlierNow%%.fn.sh*}" > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/${agentsEarlierNow%% *}"
						"${agentsEarlierNow%%.fn.sh*}" "$@"
						return $?
					;;
				esac
			;;
		esac
		if [ "${1:-}" = "--mdat-output-format" ] ; then
			agentsToolOperations="--intern-artifact-publish --intern-mcp-execute --intern-op-agent-spawn-proxy --intern-op-change-hold --intern-op-comms-slack-send-message
				--intern-op-escalation-permission-add --intern-op-escalation-read --intern-op-pending-reply-clarify --intern-op-pending-reply-close
				--intern-op-pending-reply-collect --intern-op-pending-reply-earlier --intern-op-pending-reply-open --intern-op-pending-reply-revise
				--intern-op-permission-folder --intern-op-permission-grant-consume --intern-op-permission-grant-read --intern-op-permission-place
				--intern-op-permission-refusal-log --intern-op-permission-route --intern-op-permission-set-ask --intern-op-permission-single-asks
				--intern-op-review-end --intern-op-review-handback --intern-op-review-next --intern-op-spawn-prepare-brief --intern-op-tool-index"
			case "${2:-}" in
				json) shift 2 ;;
				*) echo "⛔ ERROR: $MDSC_CMD: --mdat-output-format takes json, got: ${2:-<none>}" >&2 ; set +e ; return 1 ;;
			esac
			case " ${agentsToolOperations//[$'\n\t']/ } " in
				*" ${1:-} "*)
					formatOut="$( DistroAgentsTools "$@" )" || formatRc=$?
					printf '{"operation":"%s","status":%s,"result":"%s"}\n' "$1" "$formatRc" "$( printf '%s' "$formatOut" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsMcpJsonEscape.awk" )"
					return "$formatRc"
				;;
			esac
		fi
		## common options after the operation are taken here and the call made again; rc 9 is "nothing to do"
		case "${agentsCommonFronted:-}:${1:-}:${2:-}" in
			:--intern-context-show:--team-member|:--intern-context-show:--session-id|:--intern-context-show:--spawn-id|:--intern-context-show:--select-workspace|:--intern-context-show:--tooling-origin)
				type AgentsToolsCommonOptions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommonOptions.decl.include"
				AgentsToolsCommonOptionsCommonRun DistroAgentsTools DistroAgentsTools.fn.sh "$@" || commonRc=$?
				[ "$commonRc" = 9 ] || return "$commonRc"
			;;
			## The internal operations are the tooling's own plumbing, with options of their own (--intern-op-permission-grant-consume --session-id): not commands of the set.
			:--intern-*) ;;
			:*)
				type AgentsToolsCommonOptions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommonOptions.decl.include"
				AgentsToolsCommonOptionsCommonRun DistroAgentsTools DistroAgentsTools.fn.sh "$@" || commonRc=$?
				[ "$commonRc" = 9 ] || return "$commonRc"
			;;
		esac
	fi
	## a member set up only in another workspace has its skillset brought; a CommonRun re-call has done it already
	if [ -z "${agentsCommonFronted:-}" ] ; then
		case "$1:${2:-}" in
			## The --intern-mcp-* operations take a process id second, never a member.
			--intern-op-agent-spawn-proxy:*|--intern-op-routine-lock-*:*|--intern-merge-md-files:*|--intern-mcp-*:*|--intern-op-decisions-append:*|--intern-op-review-*:*|--intern-directory-*:*|--owner-workspace-*:*|--make-*:*|--manager-*:*|--part-*:*|--session-floor-remove:*|--camunda-diagram-sync-stale:*|*:|*:-*) ;;
			--*:*)
				type AgentsToolsMemberWorkspaceResolve > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.Resolve.decl.include"
				## nothing carries the member's folder: each reader resolves it from the member registries
				memberBrought="$( AgentsToolsMemberWorkspaceSkillsetBring "$2" "$1" )" || { set +e ; return 1 ; }
				[ -z "$memberBrought" ] || { type AgentsToolsMemberWorkspace > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.decl.include" ; AgentsToolsMemberWorkspaceSettingsBorrowedSay "$2" "$1" "${memberBrought#*$'\t'}" ; }
			;;
		esac
	fi
	## these two families load the context in their operation files, so they leave here: none is a team-data write or under a caller rule
	case "$1" in
		--intern-op-permission-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.InternOpPermission.exec.include"
			return $?
		;;
		--intern-op-pending-reply-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.InternOpPendingReply.exec.include"
			return $?
		;;
	esac
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.exec.include"

	## caller rules of whole families, asked here and in no arm: --client-* and --manager-*; bare --manager admits all
	case "$1" in
		--client-*)
			type AgentsToolsCallerCheck > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.CallerCheck.decl.include"
			AgentsToolsCallerCheckClient "${2:-}" "${1#--}" || { set +e ; return 1 ; }
		;;
		--manager) ;;
		--manager-*)
			type AgentsToolsCallerCheck > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.CallerCheck.decl.include"
			AgentsToolsCallerCheckManager "${1#--}" || { set +e ; return 1 ; }
		;;
	esac

	## a workspace that is no team rig refuses team-data operations here, before an arm makes a folder or says a word
	type AgentsToolsTeamDataGate > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamDataGate.decl.include"
	AgentsToolsTeamDataGate "$1" || { set +e ; return 1 ; }

	## a --client-* op names its side and operation once, for everything it calls
	case "$1" in
		--client-*) local -x MDAT_COMMS_SIDE=client MDAT_COMMS_OP="$1" ;;
	esac

	case "$1" in
		## the arms a hook, a spawn or a background thread runs stand first: each arm tried above the taken one is a line run

		--intern-op-agent-spawn-proxy)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.exec.include"
			return $?
		;;

		## The event ids of the comms cache, minted by one thread holding last time and sequence.
		--intern-comms-event-id)
			shift
			type AgentsToolsCommsIngest > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsIngest.decl.include"
			AgentsToolsCommsIngestToolsInternCommsEventId "$@"
			return $?
		;;

		## The tooling's own tracking posts, from the event-track post template: never a member's message.
		--intern-op-event-track-post)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/event-track/AgentsTools.InternOpEventTrackPost.exec.include"
			return $?
		;;

		## The one thread that commits and pushes the team data: the writers write their files and leave an entry, and no agent calls it.
		--intern-team-data-commit)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.InternTeamDataCommit.exec.include"
			return $?
		;;

		## the rest by the name’s prefix, so a call tries only the arms of its own group
		--intern-op-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsTools.RouteInternOp.exec.include"
			return $?
		;;

		--rig-*|--intern-rig-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsTools.RouteRig.exec.include"
			return $?
		;;

		## the parts of projects for who is at this console
		--part-list|--part-call|--part-gather)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.OpPart.exec.include"
			return $?
		;;

		--intern-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsTools.RouteIntern.exec.include"
			return $?
		;;

		*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsTools.RouteTools.exec.include"
			return $?
		;;
	esac
}

## a relative or symlinked path to this file is resolved before the match; sourced, nothing is resolved
agentsSelfPath="$0"
case "$0" in
	*/myx/myx.distro-agents/sh-scripts/*.fn.sh) ;;
	*) [ "${BASH_SOURCE[0]:-}" != "$0" ] || agentsSelfPath="$( cd "${0%/*}" 2> /dev/null && pwd -P )/${0##*/}" ;;
esac
case "$agentsSelfPath" in
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh)

		set -e

		## an exported MDLT_OPTION skips origin resolution, so the tree is verified here (MAGIC.md, "MDLT_OPTION")
		if [ -n "$MDLT_OPTION" ] && { [ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include" ] || [ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include" ] ; } ; then
			printf '%s\n' "⛔ ERROR: DistroAgentsTools.fn.sh: MDLT_OPTION is set, so no origin resolution runs and MDLT_ORIGIN is taken as already resolved." >&2
			printf '%s\n' "    origin: $MDLT_ORIGIN" >&2
			printf '%s\n' "    option: $MDLT_OPTION" >&2
			printf '%s\n' "    the launch loads AgentsContext.decl.include and AgentsContext.FrontTable.decl.include, and this tree lacks one." >&2
			printf '%s\n' "    Unset MDLT_OPTION and MDLT_ORIGIN to let this workspace resolve its own origin, or point MDLT_ORIGIN at a tree carrying the tooling." >&2
			exit 1
		fi
		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext > /dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto

		## one case for the three calls that are not passed straight on
		case "${1:-}" in
			## a bare call prints the default syntax and ends 1; --help prints the manual and ends 0
			'')
				DistroAgentsTools
				exit 1
			;;
			--help)
				DistroAgentsTools --help
				exit 0
			;;
			## an Atlassian write called as a command of this file is refused; it runs only behind its gated front
			--intern-op-atlassian-*)
			agentsWriteOp=""
			case "$1" in
			--intern-op-atlassian-confluence-space-create|--intern-op-atlassian-confluence-page-create|--intern-op-atlassian-confluence-page-update|--intern-op-atlassian-confluence-page-move|--intern-op-atlassian-confluence-comment-add|--intern-op-atlassian-confluence-comment-resolve|--intern-op-atlassian-confluence-page-delete|--intern-op-atlassian-jira-issue-create|--intern-op-atlassian-jira-issue-update|--intern-op-atlassian-jira-issue-transition|--intern-op-atlassian-jira-comment-add|--intern-op-atlassian-jira-issue-link-page|--intern-op-atlassian-jira-issue-delete|--intern-op-atlassian-jira-project-delete)
				agentsWriteOp="${1#--}"
			;;
			--intern-op-atlassian-call)
				agentsWriteMethod="GET" agentsWriteNext=""
				for agentsWriteArg in "$@" ; do
					[ "$agentsWriteNext" != "--method" ] || agentsWriteMethod="$agentsWriteArg"
					agentsWriteNext="$agentsWriteArg"
				done
				[ "$agentsWriteMethod" = "GET" ] || agentsWriteOp="${1#--}"
			;;
			esac
			if [ -n "$agentsWriteOp" ] ; then
				type AgentsToolsActingMember > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.ActingMember.decl.include"
				AgentsToolsActingMemberInto agentsWriteBy
				if [ -z "$agentsWriteBy" ] ; then
					agentsWriteNext=""
					for agentsWriteArg in "$@" ; do
						[ "$agentsWriteNext" != "--member" ] || agentsWriteBy="$agentsWriteArg"
						agentsWriteNext="$agentsWriteArg"
					done
				fi
				echo "DistroAgentsTools: $agentsWriteOp: ⛔ ERROR: an Atlassian write runs only through its DistroAgentsAtlassian operation, never as a command of the internal layer -- nothing was sent.$( AgentsToolsCallerRefusalId "${agentsWriteBy:-human-owner}" "$agentsWriteOp" "internal Atlassian write called as a command" )" >&2
				exit 1
			fi
			;;
		esac

		DistroAgentsTools "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: DistroAgentsTools.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh, or source it." >&2
			exit 1
		fi
	;;
esac
