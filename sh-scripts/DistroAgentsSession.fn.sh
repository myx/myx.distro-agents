#!/usr/bin/env bash

##
## DistroAgentsSession.fn.sh -- ThisSession: what a running session asks of its own session.
## A subsystem interface: results are read from it. So far: --get-routine-text, --routine-run-inline and --update-routine-state, and the
## session channel's: --get-session-channel-id, --post-session-channel, --get-session-thread, --wait-session-channel and --get-dispatch-text; and the standing directives, --standing-directives, --directive-set and --directive-end; --session-git-clone and --get-session-projects. A tool of its own: its session operations are
## locked to the session of the call, and none of them is a name that belongs to another tool.
##
## From DistroAgentsTools.fn.sh: --append-transcript, --settle-pending-reply, --wait-for-input (sh-lib/harness/AgentsContext.FrontTable.decl.include).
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

## The tools a ThisSession operation calls into: the common library the team data's writers sync with, found as
## DistroAgentsTools.fn.sh finds it, and DistroAgentsTools itself.
DistroAgentsSessionTools(){
	## The common library the team data's writers sync with, found as DistroAgentsTools.fn.sh finds it.
	if [ -n "${MYXROOT:-}" ] && [ -d "$MYXROOT" ] && [ -f "$MYXROOT/bin/lib/catMarkdown.Common" ] ; then
		export MYXROOT
	elif command -v myx.common > /dev/null 2>&1 && [ -n "$( myx.common which lib/catMarkdown 2> /dev/null )" ] ; then
		MYXROOT="$( myx.common which lib/catMarkdown )" || MYXROOT=''
		MYXROOT="${MYXROOT%/bin/lib/catMarkdown*}"
		export MYXROOT
	else
		export MYXROOT=''
	fi
	declare -F DistroAgentsTools > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
}

## The operations that came here from DistroAgentsTools.fn.sh: every one of them is asked what each name of the table is asked, in AgentsContext.FrontDoor.exec.include.
DistroAgentsSessionMoved(){
	local MDSC_CMD='DistroAgentsSession' frontDone="" frontRc=0
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.Session.decl.include"
	if [ -z "${agentsCommonFronted:-}" ] ; then . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.exec.include" ; else . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoorPost.exec.include" ; fi
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--append-transcript)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Member.exec.include"
			return $?
		;;

		--settle-pending-reply)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.MemberPendingReply.exec.include"
			return $?
		;;

		--dismiss-owed-reply)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.OpDismissOwedReply.exec.include"
			return $?
		;;

		--wait-for-input)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWait.exec.include"
			return $?
		;;

		## Stubs: the operations that moved to the executor's own front. The call goes on there, and the place is said.
		--get-uninvited-participants|--set-session-chapter|--set-session-topic)
			echo "$MDSC_CMD: $1 moved to AgentExecutorTools.fn.sh $1 -- this name still works" >&2
			declare -F AgentExecutorTools > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentExecutorTools.fn.sh"
			AgentExecutorTools "$@"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: $1" >&2
			set +e ; return 1
		;;
	esac
}

DistroAgentsSession(){
	local MDSC_CMD='DistroAgentsSession'
	## The family's context, here and in this file's arm, for a console that calls this function.
	if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext > /dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto
	fi
	## F1.4: a name that came here from DistroAgentsTools.fn.sh runs its operation in the function below.
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.Session.decl.include"
	if AgentsContextFrontTable DistroAgentsSession "$@" ; then
		DistroAgentsSessionMoved "$@"
		return $?
	fi
	## The three help forms, as DistroAgentsTools.fn.sh has them: no word the default syntax (the entry points a reader
	## starts from), --help-syntax the syntax line of every operation of this file, --help the manual.
	case "${1:-}" in
		''|--help|--help-syntax)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsSession.exec.include"
			return $?
		;;
	esac
	## The common option set: a run of --team-member, --session-id, --spawn-id, --select-workspace and --tooling-origin after the operation is taken here,
	## and the call is made again under what they resolve (sh-lib/common/AgentsTools.CommonOptions.decl.include).
	case "${agentsCommonFronted:-}:${2:-}" in
		:--team-member|:--session-id|:--spawn-id|:--select-workspace|:--tooling-origin)
			local commonRc=0
			type AgentsToolsCommonOptions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommonOptions.decl.include"
			AgentsToolsCommonOptionsCommonRun DistroAgentsSession DistroAgentsSession.fn.sh "$@" || commonRc=$?
			return "$commonRc"
		;;
	esac
	## The skillset root, as every operation of the tooling settles it (AgentsContext.UseAgentsTools.exec.include).
	type AgentsToolsMemberWorkspaceRoot > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.Root.decl.include"
	AgentsToolsMemberWorkspaceRoot MDAT_SKILLSET_ROOT "${MMDAPP:-}"
	export MDAT_SKILLSET_ROOT
	case "$1" in

		## The text of a routine as its run reads it: the routine's file with the routine of its
		## kind mixed in by the tooling (AgentsToolsSpawnRoutineMixText), Opening steps, Steps and
		## Closure steps in the order the kind sets. The selector is a routine's file name or part
		## of one, exactly one file, as --routine takes it.
		--get-routine-text)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/routine/AgentsTools.OpGetRoutineText.exec.include"
			return $?
		;;

		## A routine run inline in this session, like a call: the routine's steps without its frontmatter and its Maintainer
		## Notes, the Opening and Closure steps of `magic-team.inline.routine` in place of its session kind's, and the result of the
		## routine's own input scan, run now through the spawner's runner and presented as the spawner presents it.
		--routine-run-inline)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/routine/AgentsTools.OpRoutineRunInline.exec.include"
			return $?
		;;

		## The thread of the session, <channel>:<ts>, the one the session-current alias names.
		--get-session-channel-id)
			shift
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionChannelId "$@"
			return $?
		;;

		## A post to the session thread and to nowhere else: the team's Slack send as the calling member, with no target.
		--post-session-channel)
			shift
			DistroAgentsSessionTools
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionPost "$@"
			return $?
		;;

		## One message to the channel this session's tier names, with a pointer left on the thread it came from.
		--post-tier-message)
			shift
			DistroAgentsSessionTools
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionTierPost "$@"
			return $?
		;;

		## The session thread read from the session chat file, all of it or with --own the caller's own traffic. No network call.
		--get-session-thread)
			shift
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionThread "$@"
			return $?
		;;

		## Wait on the session channel alone: [--to-@me] [--to-@here] [--to-@any] [--wait-timeout <seconds>].
		--wait-session-channel)
			shift
			DistroAgentsSessionTools
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionWait "$@"
			return $?
		;;

		## The dispatch of the session from the sandbox's input/: dispatch.md, the board item's copy and input-scan.md, mixed.
		--get-dispatch-text)
			shift
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionDispatchText "$@"
			return $?
		;;

		## THE ROUTINE STACK'S MOVES: one of --push <routine>, --replace <routine>, --rewind,
		## --return or --return-to <frame>, with --reason <text> and --by <chair|routine|tool>. A move
		## changes the frames of this session's record and appends one line of its own; its result
		## names the frame's steps and the step the run starts at.
		--routine-stack)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/routine/AgentsTools.OpRoutineStack.exec.include"
			return $?
		;;

		## The update of the locked document of the session's routine: one general operation. The session knows its
		## routine and the document the spawner locked for it, so the call names neither; any participant of a locked session
		## may make it. The lock-owned fields stay as the spawner set them, and each update is committed, and pushed where a
		## remote is set, before it returns: [--document <note>] [--header:upsert:<name>:<value>]... [--header:remove:<name>]...
		## [--from-file <path>|--edit-patch-from-stdin], else the whole record on standard input.
		--update-routine-state)
			shift
			DistroAgentsSessionTools
			declare -F DistroAgentsTools > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
			DistroAgentsTools --intern-op-update-routine-state "$@"
			return $?
		;;

		## One dated list line added at the end of the locked document's body, written by the update above: <text>.
		--state-line)
			shift
			DistroAgentsSessionTools
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionStateLine "$@"
			return $?
		;;

		## The executor's checkpoint operations: a snapshot of the run's conversation, a return to one, and the end of both. They
		## write a request that the harness of the run reads at the end of the round; in the run of a native client, or where the routine does
		## not allow them, they take no checkpoint and say so.
		--executor-checkpoint-push|--executor-checkpoint-rewind|--executor-checkpoint-exit)
			local checkpointOp="${1#--executor-checkpoint-}"
			shift
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionCheckpoint "$checkpointOp" "$@"
			return $?
		;;

		## Wait for new input, and on an arrival return to the run's checkpoint with it as the next input: [--wait-timeout <seconds>].
		## It waits on the floor and the scans the routine declares. Where the run is a native client's, or the session has several
		## participants, nothing is waited on and nothing returned: a notice says so, and Wait is the way to wait there.
		--idle-wait)
			shift
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionIdleWait "$@"
			return $?
		;;

		## The explicit timed removal of the run's delivery floor: <seconds>, after which the session channel is read from the start again.
		--session-floor-remove)
			shift
			type AgentsToolsThisSession > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
			AgentsToolsThisSessionFloorRemove "$@"
			return $?
		;;

		## The member's git clone of a source tree, in the output folder of its sandbox: <source-tree> [<clone-name>]. Its path is printed.
		--session-git-clone)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.OpSessionGitClone.exec.include"
			return $?
		;;

		## The project ids this call's session registered, one a line: no words.
		--get-session-projects)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.OpGetSessionProjects.exec.include"
			return $?
		;;

		--get-session-project-info)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.OpGetSessionProjectInfo.exec.include"
			return $?
		;;

		## Appends project selector words to the calling session's registration and its scope record: <words>.
		--add-session-projects)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.OpAddSessionProjects.exec.include"
			return $?
		;;

		## Adds product ids to the calling session's scope record: <ids, comma list>.
		--add-session-products)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.OpAddSessionProducts.exec.include"
			return $?
		;;

		## The standing directives in force, and an order of the human-owner entered or taken out, magic-coordinator's
		## (AgentsTools.CoordinatorSurface.decl.include). AgentDispatcherTools.fn.sh keeps the three names as stubs of these.
		--standing-directives|--directive-set|--directive-end)
			DistroAgentsSessionTools
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.exec.include"
			type AgentsToolsCoordinatorSurface > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.CoordinatorSurface.decl.include"
			case "$1" in
				--standing-directives) AgentsToolsCoordinatorSurfaceCaller "$1" read || { set +e ; return 1 ; } ; AgentsToolsCoordinatorSurfaceStanding "$@" ;;
				--directive-set) AgentsToolsCoordinatorSurfaceDirectiveSet "$@" ;;
				--directive-end) AgentsToolsCoordinatorSurfaceDirectiveEnd "$@" ;;
			esac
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
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsSession.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext > /dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=${selfPath%/myx/myx.distro-agents/sh-scripts/*}}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto

		DistroAgentsSession "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: DistroAgentsSession.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/DistroAgentsSession.fn.sh, or source it." >&2
			exit 1
		fi
	;;
esac
