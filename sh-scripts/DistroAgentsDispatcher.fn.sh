#!/usr/bin/env bash

##
## DistroAgentsDispatcher.fn.sh -- TeamDispatcher: the runs of the team, every session and dispatch, present and
## past, and the spawner console tool command over them. A subsystem interface: results are read from it, by agent
## tools, the shell console and shell automation alike. So far: the session lists (--all-sessions, --active-sessions,
## --waiting-sessions, each with --kind), --session-record, the predecessor question (--routine-completed), and the schedule: --current-flags, --override-flag, the setters --set-country, --set-timezone, --set-worktime and --set-weekend, and
## --routine-due, and the runs and stats store: --rebuild-stats, --stats-check, --run-stats, --run-history, --routine-stats and --token-stats. Dispatcher owns
## the runs and the policy deciding when a run starts; its one store is that index (.local/agents/stats), derived from the run records and never a source,
## and it reads the rows the console's list reads. Scheduling is a convention (a routine's runs-at and runs-after, a few settings) and this the
## interpreter of it, not a tool family.
##
## From DistroAgentsTools.fn.sh: --shutdown-runs, --spawn-prompt, --spawn-session (sh-lib/harness/AgentsContext.FrontTable.decl.include).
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

## The operations that came here from DistroAgentsTools.fn.sh: every one of them is asked what each name of the table is asked, in AgentsContext.FrontDoor.exec.include.
DistroAgentsDispatcherMoved(){
	local MDSC_CMD='DistroAgentsDispatcher' frontDone="" frontRc=0
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include"
	if [ -z "${agentsCommonFronted:-}" ] ; then . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.exec.include" ; else . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoorPost.exec.include" ; fi
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--shutdown-runs)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpReview.exec.include"
			return $?
		;;

		--spawn-prompt)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicCoordinatorState.exec.include"
			return $?
		;;

		--spawn-session)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSession.exec.include"
			return $?
		;;

		## The plain agent (team-design item 14): one dispatch to a model with no member loaded, its answer the result of the call.
		--spawn-plain-agent)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.OpSpawnPlainAgent.exec.include"
			return $?
		;;

		## The duty dispatch (team-design S207): one call sends it and tracks its reply.
		--send-duty-dispatch)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.OpSendDutyDispatch.exec.include"
			return $?
		;;

		## The count of duty dispatches sent and answered, per day, dispatcher and member.
		--duty-dispatch-count)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.OpDutyDispatchCount.exec.include"
			return $?
		;;

		## The runs this session may see: the executor's own front, AgentExecutorTools.fn.sh.
		--list-session-runs)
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

DistroAgentsDispatcher(){
	local MDSC_CMD='DistroAgentsDispatcher'
	## The family's context, here and in this file's arm, for a console that calls this function.
	if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto
	fi
	## F1.4: a name that came here from DistroAgentsTools.fn.sh runs its operation in the function below.
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include"
	if AgentsContextFrontTable DistroAgentsDispatcher "$@" ; then
		DistroAgentsDispatcherMoved "$@"
		return $?
	fi
	## The three help forms, as DistroAgentsTools.fn.sh has them: no word the default syntax (the entry points a reader
	## starts from), --help-syntax the syntax line of every operation of this file, --help the manual.
	case "${1:-}" in
		''|--help|--help-syntax)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsDispatcher.exec.include"
			return $?
		;;
	esac
	## The common option set: a run of --team-member, --session-id, --spawn-id, --select-workspace and --tooling-origin after the operation is taken here,
	## and the call is made again under what they resolve (sh-lib/common/AgentsTools.CommonOptions.decl.include).
	case "${agentsCommonFronted:-}:${2:-}" in
		:--team-member|:--session-id|:--spawn-id|:--select-workspace|:--tooling-origin)
			local commonRc=0
			type AgentsToolsCommonOptions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommonOptions.decl.include"
			AgentsToolsCommonOptionsCommonRun DistroAgentsDispatcher DistroAgentsDispatcher.fn.sh "$@" || commonRc=$?
			return "$commonRc"
		;;
	esac
	## The skillset root, resolved here for this call. NOT exported: a child resolves its own at its own entry,
	## so no process carries another's member folder.
	type AgentsToolsMemberWorkspaceRoot > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.Root.decl.include"
	AgentsToolsMemberWorkspaceRoot MDAT_SKILLSET_ROOT "${MMDAPP:-}"
	case "$1" in

		## The sessions of this workspace with their runs, the rows --manager-session-list prints; those not finished
		## with --active-sessions, those that wait (the list's own `waiting` state) with --waiting-sessions. [--kind
		## standalone|coworking|ad-hoc] keeps one kind of session, read from the routine its run records.
		--all-sessions|--active-sessions|--waiting-sessions)
			local sessionsOp="$1"
			shift
			type AgentsToolsDispatcher > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.decl.include"
			AgentsToolsDispatcherSessions "$sessionsOp" "$@"
			return $?
		;;

		## The runs this session may see: the executor's own front, AgentExecutorTools.fn.sh. DistroAgentsDispatcherMoved keeps the name as its stub.
		--camunda-diagram-sync-stale)
			local camundaOp="$1"
			shift
			type AgentsToolsDispatcher > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.decl.include"
			AgentsToolsDispatcherCamundaDiagramSyncStale "$camundaOp" "$@"
			return $?
		;;

		## One session in full, or with --run one run of it, the rows --manager-session-read prints: <session-id> [--run].
		--session-record)
			local recordOp="$1"
			shift
			type AgentsToolsDispatcher > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.decl.include"
			AgentsToolsDispatcherRecord "$recordOp" "$@"
			return $?
		;;

		## The predecessor question: whether a run of a routine closed spawn-succeeded at or after a time.
		## <routine> --since "<YYYY-MM-DD HH:MM>". Prints the run and ends 0, else a NOT-COMPLETED line and ends 1.
		--routine-completed)
			local completedOp="$1"
			shift
			type AgentsToolsDispatcher > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.decl.include"
			AgentsToolsDispatcherCompleted "$completedOp" "$@"
			return $?
		;;

		## The flags of the schedule now, derived from the settings and the clock: worktime, weekend, holidays, emergency, overtime and
		## learning, a line each, `<flag>: yes|no`. Read-only.
		--current-flags)
			local flagsOp="$1"
			shift
			type AgentsToolsDispatcher > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.decl.include"
			type AgentsToolsScheduleFlags > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ScheduleFlags.decl.include"
			AgentsToolsScheduleFlagsCurrentFlags "$flagsOp" "$@"
			return $?
		;;

		## An override of a flag: [--no] <flag> [<ttl>], the flag emergency (with a TTL), overtime, holidays (with a TTL, or until cleared) or learning.
		--override-flag)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.OpOverrideFlag.exec.include"
			return $?
		;;

		## The stop of a rig, in order: it refuses unless `holding` holds, so nothing starts again; then every live session is dismissed and
		## given the chance to end itself, the console kill taking only what did not go, and the schedule thread last. One line for each session; a
		## session that could not be ended is a WARNING, and the answer is 1. Run at the console, which is the only caller the list and the kill admit.
		--stop-sessions)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.OpStopSessions.exec.include"
			return $?
		;;

		## The cleanup of the failed sessions of this workspace: each closed with the console kill, which reads it as finished from then on.
		## It reads every session, since a failed one is ended and the active list no longer carries it.
		--close-failed-sessions)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.OpCloseFailedSessions.exec.include"
			return $?
		;;

		## The settings of the schedule, a person's configuration: --set-country <iso-code-2-or-3-letters>, --set-timezone <tz-spec>,
		## --set-worktime <start> <until> <days-of-week>, --set-weekend <days-of-week>.
		--set-country|--set-timezone|--set-worktime|--set-weekend)
			local setOp="$1"
			shift
			type AgentsToolsDispatcher > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.decl.include"
			type AgentsToolsScheduleSet > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ScheduleSet.decl.include"
			AgentsToolsScheduleSet "$setOp" "$@"
			return $?
		;;

		## Whether a routine is due to start now by its own autorun declaration (runs-at, runs-after): [--read-only] <routine>. rc 0 due, 1 not due,
		## 2 refused, naming the predecessor that has not completed, 3 a call that could not be understood.
		--routine-due)
			local dueOp="$1"
			shift
			type AgentsToolsDispatcher > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.decl.include"
			type AgentsToolsScheduleDue > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ScheduleDue.decl.include"
			AgentsToolsScheduleDue "$dueOp" "$@"
			return $?
		;;

		## The runs and stats store of .local/agents, an index derived from the run records and never a source: --rebuild-stats derives it whole,
		## --stats-check compares it with a rebuild, and the readers --run-stats, --run-history, --routine-stats and --token-stats bring it up to date first.
		--rebuild-stats|--stats-check|--run-stats|--run-history|--routine-stats|--token-stats)
			local statsOp="$1"
			shift
			type AgentsToolsDispatcherStats > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherStats.decl.include"
			case "$statsOp" in
				--rebuild-stats) AgentsToolsDispatcherStatsRebuild "$statsOp" "$@" ;;
				--stats-check) AgentsToolsDispatcherStatsCheck "$statsOp" "$@" ;;
				--run-stats) AgentsToolsDispatcherStatsRuns "$statsOp" "$@" ;;
				--run-history) AgentsToolsDispatcherStatsHistory "$statsOp" "$@" ;;
				--routine-stats) AgentsToolsDispatcherStatsRoutines "$statsOp" "$@" ;;
				--token-stats) AgentsToolsDispatcherStatsTokens "$statsOp" "$@" ;;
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
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsDispatcher.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=${selfPath%/myx/myx.distro-agents/sh-scripts/*}}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto

		DistroAgentsDispatcher "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: DistroAgentsDispatcher.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/DistroAgentsDispatcher.fn.sh, or source it." >&2
			exit 1
		fi
	;;
esac
