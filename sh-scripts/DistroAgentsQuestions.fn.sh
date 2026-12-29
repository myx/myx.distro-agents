#!/usr/bin/env bash

##
## DistroAgentsQuestions.fn.sh -- every ask of the team (F1.4 of the refactorings epic).
## A subsystem interface: results are read from it by agent tools, the shell console and shell automation alike.
## Its operations: the escalations (questions, readbacks, permission requests, decisions) and the replies pending to them.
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

DistroAgentsQuestions(){
	local MDSC_CMD='DistroAgentsQuestions' frontDone="" frontRc=0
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
			AgentsContextFrontTableHelpToolsFrontHelp DistroAgentsQuestions "every ask of the team" >&2
			set +e ; return 1
		;;
		--help)
			myx.common lib/catMarkdown "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsQuestions.help.md" >&2
			return 0
		;;
	esac
	if [ -z "${agentsCommonFronted:-}" ] ; then . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.exec.include" ; else . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoorPost.exec.include" ; fi
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--amend-pending-reply|--read-pending-reply|--reassess-pending-reply|--reconcile-answered-status)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.MemberPendingReply.exec.include"
			return $?
		;;

		## Stubs: the operations that moved to another tool file. The call goes on there, and the place is said.
		--settle-pending-reply)
			echo "$MDSC_CMD: $1 moved to DistroAgentsSession.fn.sh $1 -- this name still works" >&2
			declare -F DistroAgentsSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsSession.fn.sh"
			DistroAgentsSession "$@"
			return $?
		;;

		--answer-escalation|--forward-escalation|--read-escalation|--readback-escalation)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.MemberEscalation.exec.include"
			return $?
		;;

		--record-decision)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpDecisions.exec.include"
			return $?
		;;

		--request-permission-set)
			echo "$MDSC_CMD: $1 moved to AgentDispatcherTools.fn.sh $1 -- this name still works" >&2
			declare -F AgentDispatcherTools > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentDispatcherTools.fn.sh"
			AgentDispatcherTools "$@"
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
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsQuestions.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=${selfPath%/myx/myx.distro-agents/sh-scripts/*}}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto


		DistroAgentsQuestions "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: DistroAgentsQuestions.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/DistroAgentsQuestions.fn.sh." >&2
			exit 1
		fi
	;;
esac
