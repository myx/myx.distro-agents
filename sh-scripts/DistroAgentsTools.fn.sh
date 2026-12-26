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
	## a member set up only in another workspace has its skillset brought; a CommonRun re-call has done it already
	if [ -z "${agentsCommonFronted:-}" ] ; then
		case "$1:${2:-}" in
			## The --intern-mcp-* operations take a process id second, never a member.
			--intern-op-agent-spawn-proxy:*|--intern-op-routine-lock-*:*|--intern-merge-md-files:*|--intern-mcp-*:*|--intern-op-decisions-append:*|--intern-op-review-*:*|--intern-directory-*:*|--owner-workspace-*:*|--make-*:*|--manager-*:*|--session-floor-remove:*|--camunda-diagram-sync-stale:*|*:|*:-*) ;;
			--*:*)
				type AgentsToolsMemberWorkspace > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.decl.include"
				## nothing carries the member's folder: each reader resolves it from the member registries
				memberBrought="$( AgentsToolsMemberWorkspaceSkillsetBring "$2" "$1" )" || { set +e ; return 1 ; }
				[ -z "$memberBrought" ] || AgentsToolsMemberWorkspaceSettingsBorrowedSay "$2" "$1" "${memberBrought#*$'\t'}"
			;;
		esac
	fi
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
		--console-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.ConsoleSession.decl.include"
			return $?
		;;

		--agents-config-option)
			type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include"
			AgentsToolsConfigOption "${@:2}"
			return $?
		;;

		## no --member-config-option: a scope holds credentials, and no member reads one
		--members)
			shift
			case "$1" in
				--backend)
					shift
					type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include"
					AgentsToolsConfigOption "$@"
					return $?
				;;
				*)
					echo "⛔ ERROR: $MDSC_CMD --members expects: --backend <member-name> <operation> [args...]" >&2
					set +e ; return 1
				;;
			esac
		;;

		## member stubs are in the tool files; here the --intern-op-comms-* implementations and the --client-* stubs
		--client-comms-slack-*|--intern-op-comms-slack-*)
			type AgentsToolsMemberCommsSlack > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/slack/AgentsTools.MemberCommsSlack.decl.include"
			AgentsToolsMemberCommsSlack "$@"
			return $?
		;;

		--intern-op-slack-*)
			type AgentsToolsCommsSlack > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/slack/AgentsTools.CommsSlack.decl.include"
			AgentsToolsCommsSlackRun "$@"
			return $?
		;;

		--intern-op-session-context-scan)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.InternOpSessionContextScan.exec.include"
			return $?
		;;

		## behind DistroAgentsSession.fn.sh --set-session-topic and --set-session-chapter
		--intern-op-set-session-topic|--intern-op-set-session-chapter)
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.InternOpSetSessionTopic.exec.include"
			return $?
		;;

		--client-comms-email-*|--intern-op-comms-email-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/email/AgentsTools.MemberCommsEmail.decl.include"
			return $?
		;;

		--client-comms-trello-*|--intern-op-comms-trello-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/trello/AgentsTools.MemberCommsTrello.decl.include"
			return $?
		;;

		--client-comms-google-*|--intern-op-comms-google-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/google/AgentsTools.MemberCommsGoogle.decl.include"
			return $?
		;;

		--intern-op-comms-confluence-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/atlassian/AgentsTools.MemberCommsConfluence.exec.include"
			return $?
		;;

		--intern-op-comms-jira-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/atlassian/AgentsTools.MemberCommsJira.exec.include"
			return $?
		;;

		## Grouped with the Atlassian arms above, as --intern-op-slack-* sits with the Slack routes.
		--intern-op-atlassian-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/atlassian/AgentsTools.InternOpAtlassianCall.exec.include"
			return $?
		;;

		--intern-validate-json)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.OpValidateJson.exec.include"
			return $?
		;;

		## --tester-<operation> is DistroAgentsTesting.fn.sh --<operation>; a name outside the list is refused with it
		--tester-*)
			## One line, so every name in it is matched by the space-bounded test below.
			agentsTesterOperations="apply-tool retest-cancel retest-drain retest-queue retest-result run-all-nightly-regressions run-oldest-untested send-report skillset-validate-routine test-invalidate test-list test-register test-unregister test-update"
			testerOperation="${1#--tester-}"
			case " $agentsTesterOperations " in
				*" $testerOperation "*) ;;
				*)
					echo "⛔ ERROR: $MDSC_CMD: --tester-$testerOperation is no testing operation; the family is: $agentsTesterOperations" >&2
					set +e ; return 1
				;;
			esac
			shift
			"$BASH" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh" --"$testerOperation" "$@"
			return $?
		;;

		## The stub of the librarian's skillset write, with no logic of its own: --librarian-skillset-upsert is AgentLibrarianTools.fn.sh --skillset-upsert.
		--librarian-skillset-upsert)
			shift
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentLibrarianTools.fn.sh"
			AgentLibrarianTools --skillset-upsert "$@"
			return $?
		;;

		## --queue-done is the librarian's own, fronted here so that an allow answer can apply the edit
		--queue-done)
			shift
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentLibrarianTools.fn.sh"
			AgentLibrarianTools --queue-done "$@"
			return $?
		;;

		--librarian-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Librarian.exec.include"
			return $?
		;;

		## The long-poll operation is its own file, not a Member.include arm.
		--intern-op-wait-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWait.exec.include"
			return $?
		;;

		--intern-op-escalation-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.MemberEscalation.exec.include"
			return $?
		;;

		## A board item's `## Decisions`: the tooling's append and the member stub.
		--intern-op-decisions-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpDecisions.exec.include"
			return $?
		;;

		## A dispatched item's review: into review, the verdicts, the ordered endings.
		--intern-op-review-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpReview.exec.include"
			return $?
		;;

		--intern-op-member-work-session-input-scan)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Member.exec.include"
			return $?
		;;

		--make-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.Make.exec.include"
			return $?
		;;

		## the console app (the manager screen) in this terminal
		--manager)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.InternManager.exec.include"
			return $?
		;;

		## The console's own operations, which a manager screen reads and acts through: never a member's.
		--manager-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.Manager.exec.include"
			return $?
		;;

		## the installer of the knowledge store's Python environment
		--install-knowledge-store)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.InstallKnowledgeStore.decl.include"
			return $?
		;;

		## The librarian's spread and retire of the knowledge store, beside the installer, and the build of its index.
		--knowledge-store-spread|--knowledge-store-retire|--knowledge-index-build)
			type AgentsToolsKnowledgeStore > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/knowledge/AgentsTools.KnowledgeStore.decl.include" || return 1
			case "$1" in --knowledge-store-spread) knowledgeStoreFn=AgentsToolsKnowledgeStoreSpread ;; --knowledge-store-retire) knowledgeStoreFn=AgentsToolsKnowledgeStoreRetire ;; *) knowledgeStoreFn=AgentsToolsKnowledgeIndexBuild ;; esac
			shift
			( set +e ; "$knowledgeStoreFn" "$@" ) || knowledgeStoreRc=$?
			[ "$knowledgeStoreRc" = 0 ] || { set +e ; return "$knowledgeStoreRc" ; }
			return 0
		;;

		--install-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.Install.decl.include"
			return $?
		;;

		## these two stand ahead of `--owner-*`, whose arm takes every owner name
		--owner-stray-store-list)
			shift
			type AgentsToolsStrayStore > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.StrayStore.decl.include"
			AgentsToolsStrayStoreList "$@"
			return $?
		;;
		--owner-stray-store-return)
			shift
			type AgentsToolsStrayStore > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.StrayStore.decl.include"
			AgentsToolsStrayStoreReturn "$@"
			return $?
		;;

		--owner-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.Owner.exec.include"
			return $?
		;;

		## the undo protocol; no name of it is in the front table
		--undo-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/undo/AgentsTools.UndoRecord.decl.include"
			return $?
		;;

		--intern-op-board-upsert-move-edit)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpBoardUpsertMoveEdit.exec.include"
			return $?
		;;

		--intern-op-item-rename)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/items/AgentsTools.InternOpItemRename.exec.include"
			return $?
		;;

		--intern-op-board-rename)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpBoardRename.exec.include"
			return $?
		;;

		--intern-op-board-trash)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpBoardTrash.exec.include"
			return $?
		;;

		--intern-team-data-final-gc-deletion)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.InternTeamDataFinalGcDeletion.decl.include"
			return $?
		;;

		--intern-team-data-reflection-sweep)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/inbox/AgentsTools.ReflectionSweepCutoff.decl.include"
			return $?
		;;

		--intern-op-inbox-to-processed)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/inbox/AgentsTools.InternOpInboxToProcessed.exec.include"
			return $?
		;;

		--intern-op-member-inbox-upsert)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/inbox/AgentsTools.InternOpMemberInboxUpsert.exec.include"
			return $?
		;;

		--intern-op-contact-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.InternContact.decl.include"
			return $?
		;;

		--intern-op-check-configs)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.InternOpCheckConfigs.exec.include"
			return $?
		;;

		--intern-op-owner-setup)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.InternOpOwnerSetup.exec.include"
			return $?
		;;

		--intern-op-agent-spawn-proxy)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.exec.include"
			return $?
		;;

		--intern-op-spawn-prepare-brief)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.InternOpSpawnPrepareBrief.exec.include"
			return $?
		;;

		## The tooling's own tracking posts, from the event-track post template: never a member's message.
		--intern-op-event-track-post)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/event-track/AgentsTools.InternOpEventTrackPost.exec.include"
			return $?
		;;

		--intern-op-vault-*|--intern-op-audit-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/vault/AgentsTools.InternOpVaultAudit.exec.include"
			return $?
		;;

		--intern-op-pending-reply-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.InternOpPendingReply.exec.include"
			return $?
		;;

		## A change held for the human-owner's approval: kept, shown to him, applied on his verdict.
		--intern-op-change-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.InternOpChange.exec.include"
			return $?
		;;

		--intern-op-permission-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.InternOpPermission.exec.include"
			return $?
		;;

		--intern-op-remote-bootstrap-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.InternOpRemoteBootstrap.exec.include"
			return $?
		;;

		--intern-mcp-server)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsTools.InternMcpServer.exec.include"
			return $?
		;;

		## One request of that server, in a process of its own: started by the server only.
		--intern-mcp-request)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsTools.InternMcpRequest.decl.include"
			return $?
		;;

		--intern-main-loop)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.InternMainLoop.exec.include"
			return $?
		;;

		## the one thread that keeps members' mail and Trello notes current in their inboxes; started by scans and the main loop
		--intern-source-collect)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.InternSourceCollect.exec.include"
			return $?
		;;

		## The one thread that commits and pushes the team data: the writers write their files and leave an entry, and no agent calls it.
		--intern-team-data-commit)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.InternTeamDataCommit.exec.include"
			return $?
		;;

		## one ingest pass for one source: the only way a source is read
		--intern-comms-ingest)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.InternCommsIngest.exec.include"
			return $?
		;;

		## The event ids of the comms cache, minted by one thread holding last time and sequence.
		--intern-comms-event-id)
			shift
			type AgentsToolsCommsIngest > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsIngest.decl.include"
			AgentsToolsCommsIngestToolsInternCommsEventId "$@"
			return $?
		;;

		## the tooling commands of this workspace, each with its path
		--commands-list)
			shift
			type AgentsToolsCommandsList > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommandsList.decl.include"
			AgentsToolsCommandsList "$@"
			return $?
		;;

		## The one hand that appends to the session chat files, on the shared on-demand thread.
		--intern-session-chat-writer)
			shift
			type AgentsToolsSessionChatWriter > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChatWriter.decl.include"
			AgentsToolsSessionChatWriter "$@"
			return $?
		;;

		## the schedule service thread; no agent calls it
		--intern-schedule)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.InternSchedule.exec.include"
			return $?
		;;

		## the general steps of the schedule pass as service threads; no agent calls it
		--intern-service)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.InternService.exec.include"
			return $?
		;;

		## the rig’s end of a connection on a stream, run by a carrier; no agent calls it
		--intern-rig-gateway)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.InternRigGateway.exec.include"
			return $?
		;;

		## --listen <host:port|unix:/path> --rig-name <name> [--path <path>]: the WebSocket carrier of the rig, run by the service of the rig host; no agent calls it
		--intern-rig-websocket)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.InternRigWebSocket.exec.include"
			return $?
		;;

		## --listen <host:port> --rig-name <name> [--path <path>]: the HTTPS carrier of the rig, run by the service of the rig host; no agent calls it
		--intern-rig-https)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.InternRigHttps.exec.include"
			return $?
		;;

		## one frame of a live session of the rig, run by the multiplexer; no agent calls it
		--intern-rig-handler)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.InternRigHandler.exec.include"
			return $?
		;;

		## the signature of the key proof of this rig client, for the resident holder; no agent calls it
		--intern-rig-sign)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.InternRigSign.exec.include"
			return $?
		;;

		## [start|stop|status]: the resident holder of the link of this rig client
		--rig-link)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.OpRigLink.exec.include"
			return $?
		;;

		## whether a request of a live session of the rig may go on, for the multiplexer; no agent calls it
		--intern-rig-recheck)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.InternRigRecheck.exec.include"
			return $?
		;;

		## say <kind>|pump [--wait <seconds>]|status: the flow lane of this rig client, messages kept for the rig and one round over the link
		--rig-flow)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.OpRigFlow.exec.include"
			return $?
		;;

		## [--as <member>] <tool> <operation> [words...]: one operation of a tool made on the team rig, for a human at a rig client
		--rig-run)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.OpRigRun.exec.include"
			return $?
		;;

		## the replies of the team to this rig client, read from the mailbox the rig keeps for it
		--rig-client-mail)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.OpRigClientMail.exec.include"
			return $?
		;;

		## one HTTP request for a model provider, made by the team rig with its own credential, through the link
		--rig-model-call)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.OpRigModelCall.exec.include"
			return $?
		;;

		## the local listener of the model proxy: a harness points its provider’s base URL at it
		--rig-model-proxy)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.OpRigModelProxy.exec.include"
			return $?
		;;

		## Registered places: their registration and the tooling's resolvers.
		--intern-directory-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.InternDirectory.exec.include"
			return $?
		;;

		## Member homes, and the members of workspaces without agents: beside the member scan it runs.
		--intern-member-home-register)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.Install.decl.include"
			return $?
		;;

		## bootstraps a root-harness instance, with an optional payload routine
		--intern-root-harness)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsTools.InternRootHarness.exec.include"
			return $?
		;;

		## Markdown files merged into one document, as the Skill tool serves a member
		--intern-merge-md-files)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsTools.InternMergeMdFiles.decl.include"
			return $?
		;;

		## the one document validator, read-only: one `<file>:<line>: <rule>: <text>` row per fault
		--intern-doc-validate)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.InternDocValidate.decl.include"
			return $?
		;;

		## the tool index: every tool, and who may use what
		--intern-op-tool-index)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.InternOpToolIndex.exec.include"
			return $?
		;;

		## A document published to the team own place, numbered per type: the harness Artifact tool calls it.
		--intern-artifact-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.InternArtifact.decl.include"
			return $?
		;;

		--intern-mcp-execute)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsTools.InternMcpExecute.exec.include"
			return $?
		;;

		--intern-config-board-location)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.OpConfigBoardLocation.exec.include"
			return $?
		;;

		## The input scans are tooling-internal: the spawner runs the one a routine declares in `input-scan-def:`, and no agent calls one.
		--intern-op-grooming-input-scan)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardGrooming.exec.include"
			return $?
		;;

		--intern-op-sweep-input-scan)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicSweep.decl.include"
			return $?
		;;

		## the open page comments of the named pages, else of CONFLUENCE_PAGE_CHECK_PAGES
		--intern-op-doc-comments-input-scan)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/atlassian/AgentsTools.InternOpDocCommentsInputScan.exec.include"
			return $?
		;;

		--intern-cleanup-sweep)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.OpInternCleanupSweep.exec.include"
			return $?
		;;

		--intern-release-candidate-apply)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.OpInternReleaseCandidateApply.exec.include"
			return $?
		;;

		--client-sweep-*|--intern-op-client-sweep-input-scan)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientSweep.exec.include"
			return $?
		;;

		--client-comms-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientComms.decl.include"
			return $?
		;;

		## The update of the locked document of a session's routine: ThisSession's --update-routine-state reaches it here.
		--intern-op-update-routine-state)
			shift
			type AgentsToolsRoutineLock > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/routine/AgentsTools.RoutineLock.decl.include"
			AgentsToolsRoutineLockRoutineSessionStateUpdate "$@"
			return $?
		;;

		## removes the member's session chat floor for the given seconds
		--session-floor-remove)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.OpSessionFloorRemove.exec.include"
			return $?
		;;

		## <definitions-dir> <diagrams-dir>: prints the diagrams older than the newest team definition
		--camunda-diagram-sync-stale)
			shift
			type AgentsToolsDispatcher > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.decl.include"
			AgentsToolsDispatcherCamundaDiagramSyncStale --camunda-diagram-sync-stale "$@"
			return $?
		;;

		## <routine word> <team-member> [<owner label>]: the spawner's standing routine lock, for the shell and checks
		--intern-op-routine-lock-take|--intern-op-routine-lock-close)
			case "$1" in
				--intern-op-routine-lock-take) routineLockFn=AgentsToolsRoutineLockTakeOwn ;;
				*) routineLockFn=AgentsToolsRoutineLockCloseOwn ;;
			esac
			shift
			type AgentsToolsRoutineLock > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/routine/AgentsTools.RoutineLock.decl.include"
			"$routineLockFn" "$@"
			return $?
		;;

		## <value> [<reason>]: the console releases a lock whose holder no spawn record names
		--intern-op-routine-lock-release)
			shift
			type AgentsToolsRoutineLock > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/routine/AgentsTools.RoutineLock.decl.include"
			AgentsToolsRoutineLockReleaseConsole "$@"
			return $?
		;;

		--intern-op-routine-coworking-session-input-scan)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/routine/AgentsTools.RoutineCoworking.exec.include"
			return $?
		;;

		--intern-op-state-note-upsert)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicCoordinatorState.exec.include"
			return $?
		;;

		## magic-librarian.morning-review.routine: its input scan. The cut-off is the routine's own state, updated with --update-routine-state.
		--intern-op-morning-review-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.InternOpMorningReview.exec.include"
			return $?
		;;

		## reads the member's incoming sources at once, whatever their TTLs
		--intern-op-member-incoming-sync)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.OpMemberIncomingSync.exec.include"
			return $?
		;;

		## a member's mailbox and Trello into its inbox, read-only; no agent calls it
		--intern-op-collect-sources)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.InternOpCollect.exec.include"
			return $?
		;;

		## The work-duty input scan: the spawner runs it from a routine's `input-scan-def: work-duty`; no member calls it.
		--intern-op-work-duty-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.InternOpWorkDuty.exec.include"
			return $?
		;;

		## The coordinator's append to any session's transcript, and the implementation both stubs call.
		--intern-op-append-session-transcript)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Member.exec.include"
			return $?
		;;

		## prints the context this call resolves, `<name>: <value>` a line, read-only
		--intern-context-show)
			type AgentsToolsContextShow > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.ContextShow.decl.include"
			AgentsToolsContextShow "$@"
			return $?
		;;

		## --help-setup-<domain> is routed by glob, so a new setup document needs no arm
		--help|--help-syntax|--help-setup-*|'')
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.exec.include"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: $1" >&2
			set +e ; return 1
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

		## a bare call prints the default syntax and ends 1; --help prints the manual and ends 0
		if [ -z "$1" ] ; then
			DistroAgentsTools
			exit 1
		fi
		if [ "$1" = "--help" ] ; then
			DistroAgentsTools --help
			exit 0
		fi

		## an Atlassian write called as a command of this file is refused; it runs only behind its gated front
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
