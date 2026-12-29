#!/usr/bin/env bash

##
## DistroAgentsItems.fn.sh -- the items of the team's stores: board, inbox, audit and vault (F1.4 of the refactorings epic).
## A subsystem interface: results are read from it by agent tools, the shell console and shell automation alike.
## Its operations: the board items and their states, the review of a dispatched item, the inbox notes, reflections and inquiries, and the audit and vault items.
## They are the names of the front table, sh-lib/harness/AgentsContext.FrontTable.decl.include, that name this file; a bare call or --help lists them.
##
## NOTE:
## Designed to be able to run without distro context. Starts console sessions.
##

if [ -z "$MMDAPP" ] ; then
	set -e
	export MMDAPP="$( cd ${0%/*}/../../../.. ; pwd )"
	echo "$0: Working in: $MMDAPP" >&2
	[ -d "$MMDAPP/.local" ] || ( echo "⛔ ERROR: expecting '.local' directory." >&2 && exit 1 )
fi
## No workspace is a relative path, the tooling tree itself, or a folder of its packages: the tooling writes its stores under
## $MMDAPP/.local, and there they would stand in the source tree.
case "$MMDAPP" in /?*) ;; *) echo "⛔ ERROR: ${0##*/}: MMDAPP is not an absolute workspace path: $MMDAPP" >&2 ; return 1 2> /dev/null || exit 1 ;; esac
case "${MMDAPP%/}/" in "${MDLT_ORIGIN:-/nonexistent}/"|"${MDLT_ORIGIN:-/nonexistent}/myx/"*) echo "⛔ ERROR: ${0##*/}: MMDAPP is inside the tooling tree, so it is no workspace: $MMDAPP" >&2 ; return 1 2> /dev/null || exit 1 ;; esac

## Every child finds the bash this runs in, as DistroAgentsTools.fn.sh does.
case "$BASH" in
	/*/bash)
		command -v bash > /dev/null 2>&1 || { PATH="${PATH:+$PATH:}${BASH%/*}" ; export PATH ; }
		export MDAT_BASH="$BASH"
	;;
esac

DistroAgentsItems(){
	local MDSC_CMD='DistroAgentsItems' frontDone="" frontRc=0
	## The family's context, here and in this file's arm, for a console that calls this function.
	if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto
	fi
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include"
	case "${1:-}" in
		'')
			type AgentsContextFrontTableHelp > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.Help.decl.include"
			AgentsContextFrontTableHelpToolsFrontHelp DistroAgentsItems "the items of the team's stores: board, inbox, audit and vault" >&2
			set +e ; return 1
		;;
		--help)
			myx.common lib/catMarkdown "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsItems.help.md" >&2
			return 0
		;;
	esac
	if [ -z "${agentsCommonFronted:-}" ] ; then . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.exec.include" ; else . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoorPost.exec.include" ; fi
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--accept-review|--close-review|--follow-up-review|--record-review-read|--reject-review|--request-review|--return-review)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpReview.exec.include"
			return $?
		;;

		--advance-batch-outcome|--advance-to-parked|--advance-to-running)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardAdvance.exec.include"
			return $?
		;;

		--commit-pending)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamDataCommitPending.decl.include"
			return $?
		;;

		## The coordinator repairs the team-data checkout that diverged from origin:
		## <member> [--keep-merged|--take-remote]. The full repair: it trial-merges, applies
		## the mode, moves the flat inbox items by their processed stamp and pushes. Sourced,
		## it runs on this arm's own words.
		--repair-team-data-checkout)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamDataCheckoutRepair.decl.include"
			return $?
		;;

		--create-running|--move-to-backlog|--move-to-blocked|--move-to-parked|--move-to-pending|--move-to-processed)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardMoves.decl.include"
			return $?
		;;

		## The board items a member can act on now, as its duty's scan lists them: read only.
		--get-my-board-items)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Member.exec.include"
			return $?
		;;

		--answer-inbox-inquiry|--get-audit-item|--get-board-item|--get-inbox-item|--list-inbox-items|--get-vault-item|--vault-item-list|--mark-inbox-processed|--trash-inbox-item|--trash-board-item|--upsert-inbox-inquiry|--upsert-inbox-note|--upsert-inbox-reflection|--upsert-vault-*)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Member.exec.include"
			return $?
		;;

		--grooming-create-backlog|--grooming-create-blocked|--grooming-create-pending|--grooming-create-processed|--grooming-create-running|--grooming-to-archived|--grooming-to-backlog|--grooming-to-blocked|--grooming-to-parked|--grooming-to-pending|--grooming-to-processed|--grooming-to-retained|--grooming-to-running)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardGrooming.exec.include"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: $1" >&2
			set +e ; return 1
		;;
	esac
}

## A relative or symlinked path to this very file dispatches too: it is resolved to the real file before the match, and only a path that
## resolves elsewhere is refused. Sourced ($0 differs from BASH_SOURCE[0]), nothing is resolved.
selfPath="$0"
case "$0" in
	*/myx/myx.distro-agents/sh-scripts/*.fn.sh) ;;
	*) [ "${BASH_SOURCE[0]:-}" != "$0" ] || selfPath="$( cd "${0%/*}" 2> /dev/null && pwd -P )/${0##*/}" ;;
esac
case "$selfPath" in
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=${selfPath%/myx/myx.distro-agents/sh-scripts/*}}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto


		DistroAgentsItems "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: DistroAgentsItems.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh." >&2
			exit 1
		fi
	;;
esac
