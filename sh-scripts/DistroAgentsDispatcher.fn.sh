#!/usr/bin/env bash

##
## DistroAgentsDispatcher.fn.sh -- TeamDispatcher (F7.4): the runs of the team, every session and dispatch, present and
## past, and the spawner console tool command over them. A subsystem interface: results are read from it, by agent
## tools, the shell console and shell automation alike. So far: the session lists (--all-sessions, --active-sessions,
## --waiting-sessions, each with --kind), --session-record, the predecessor question (--routine-completed), and the schedule
## (F7.5): --current-flags, --override-flag, the setters --set-country, --set-timezone, --set-worktime and --set-weekend, and
## --routine-due, and the runs and stats store (F7.11): --rebuild-stats, --stats-check, --run-stats, --run-history, --routine-stats and --token-stats. Dispatcher owns
## the runs and the policy deciding when a run starts; its one store is that index (.local/agents/stats), derived from the run records and never a source,
## and it reads the rows the console's list reads. Scheduling is a convention (a routine's runs-at and runs-after, a few settings) and this the
## interpreter of it, not a tool family.
##
## From DistroAgentsTools.fn.sh (F1.4): --shutdown-runs, --spawn-prompt, --spawn-session (sh-lib/harness/AgentsContext.FrontTable.include).
##
## NOTE:
## Designed to be able to run without distro context. Starts console sessions.
##

if [ -z "$MMDAPP" ] ; then
	set -e
	export MMDAPP="$( cd $(dirname "$0")/../../../.. ; pwd )"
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

## The operations that came here from DistroAgentsTools.fn.sh (F1.4): every one of them is asked what each name of the table is asked, in AgentsContext.FrontDoor.include.
DistroAgentsDispatcherMoved(){
	local MDSC_CMD='DistroAgentsDispatcher' frontDone="" frontRc=0
	type AgentsToolsFrontKnows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.include"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.include"
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--shutdown-runs)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.InternOpReview.include"
			return $?
		;;

		--spawn-prompt)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicCoordinatorState.include"
			return $?
		;;

		--spawn-session)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSession.include"
			return $?
		;;

		## The plain agent (team-design item 14): one dispatch to a model with no member loaded, its answer the result of the call.
		--spawn-plain-agent)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.OpSpawnPlainAgent.include"
			return $?
		;;

		## The duty dispatch (team-design S207): one call sends it and tracks its reply.
		--send-duty-dispatch)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.OpSendDutyDispatch.include"
			return $?
		;;

		## The count of duty dispatches sent and answered, per day, dispatcher and member.
		--duty-dispatch-count)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.OpDutyDispatchCount.include"
			return $?
		;;

		## The runs this session may see: the executor's own front, AgentExecutorTools.fn.sh.
		--list-session-runs)
			echo "$MDSC_CMD: $1 moved to AgentExecutorTools.fn.sh $1 -- this name still works" >&2
			type AgentExecutorTools > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentExecutorTools.fn.sh"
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
	if [ -z "$MDLT_ORIGIN" ] || ! type DistroAgentsContext >/dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include"
		DistroAgentsContext --run-from-detect
		DistroAgentsContext --distro-path-auto
	fi
	## F1.4: a name that came here from DistroAgentsTools.fn.sh runs its operation in the function below.
	type AgentsToolsFrontKnows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.include"
	if AgentsToolsFrontKnows DistroAgentsDispatcher "$@" ; then
		DistroAgentsDispatcherMoved "$@"
		return $?
	fi
	## The three help forms, as DistroAgentsTools.fn.sh has them: no word the default syntax (the entry points a reader
	## starts from), --help-syntax the syntax line of every operation of this file, --help the manual.
	case "${1:-}" in
		''|--help|--help-syntax)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsDispatcher.include"
			return $?
		;;
	esac
	## The common option set (F2.2): a run of --team-member, --session-id, --spawn-id, --select-workspace and --tooling-origin after the operation is taken here,
	## and the call is made again under what they resolve (sh-lib/common/AgentsTools.CommonOptions.include).
	case "${agentsCommonFronted:-}:${2:-}" in
		:--team-member|:--session-id|:--spawn-id|:--select-workspace|:--tooling-origin)
			local commonRc=0
			type AgentsToolsCommonRun > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommonOptions.include"
			AgentsToolsCommonRun DistroAgentsDispatcher DistroAgentsDispatcher.fn.sh "$@" || commonRc=$?
			return "$commonRc"
		;;
	esac
	## The skillset root, resolved here for this call. NOT exported (S12 row 16): a child resolves its own at its own entry,
	## so no process carries another's member folder.
	type AgentsToolsSkillsetRootInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.Root.include"
	AgentsToolsSkillsetRootInto MDAT_SKILLSET_ROOT "${MMDAPP:-}"
	case "$1" in

		## The sessions of this workspace with their runs, the rows --manager-session-list prints; those not finished
		## with --active-sessions, those that wait (the list's own `waiting` state) with --waiting-sessions. [--kind
		## standalone|coworking|ad-hoc] keeps one kind of session (F6.1), read from the routine its run records.
		--all-sessions|--active-sessions|--waiting-sessions)
			local sessionsOp="$1"
			shift
			type AgentsToolsDispatcherSessions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			AgentsToolsDispatcherSessions "$sessionsOp" "$@"
			return $?
		;;

		## The runs this session may see: the executor's own front, AgentExecutorTools.fn.sh. DistroAgentsDispatcherMoved keeps the name as its stub.
		--camunda-diagram-sync-stale)
			local camundaOp="$1"
			shift
			type AgentsToolsCamundaDiagramSyncStale > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			AgentsToolsCamundaDiagramSyncStale "$camundaOp" "$@"
			return $?
		;;

		## One session in full, or with --run one run of it, the rows --manager-session-read prints: <session-id> [--run].
		--session-record)
			local recordOp="$1"
			shift
			type AgentsToolsDispatcherRecord > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			AgentsToolsDispatcherRecord "$recordOp" "$@"
			return $?
		;;

		## The predecessor question: whether a run of a routine closed spawn-succeeded at or after a time.
		## <routine> --since "<YYYY-MM-DD HH:MM>". Prints the run and ends 0, else a NOT-COMPLETED line and ends 1.
		--routine-completed)
			local completedOp="$1"
			shift
			type AgentsToolsDispatcherCompleted > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			AgentsToolsDispatcherCompleted "$completedOp" "$@"
			return $?
		;;

		## The flags of the schedule now, derived from the settings and the clock: worktime, weekend, holidays, emergency, overtime and
		## learning, a line each, `<flag>: yes|no`. Read-only.
		--current-flags)
			local flagsOp="$1"
			shift
			type AgentsToolsDispatcherSessions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			type AgentsToolsScheduleCurrentFlags > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.include"
			AgentsToolsScheduleCurrentFlags "$flagsOp" "$@"
			return $?
		;;

		## An override of a flag: [--no] <flag> [<ttl>], the flag emergency (with a TTL), overtime, holidays (with a TTL, or until cleared) or learning.
		--override-flag)
			local overrideOp="$1"
			shift
			type AgentsToolsDispatcherSessions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			type AgentsToolsScheduleOverride > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.include"
			AgentsToolsScheduleOverride "$overrideOp" "$@" || return $?
			## A flag set by hand asks the schedule thread once, so a flag that keeps duties starts them with no session live to ask.
			type AgentsToolsScheduleThreadAsk > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ScheduleThread.include"
			AgentsToolsScheduleThreadAsk > /dev/null 2>&1 || :
			return 0
		;;

		## The stop of a rig, in order (S12.15): it refuses unless `holding` holds, so nothing starts again; then every live session is dismissed and
		## given the chance to end itself, the console kill taking only what did not go, and the schedule thread last. One line for each session; a
		## session that could not be ended is a WARNING, and the answer is 1. Run at the console, which is the only caller the list and the kill admit.
		--stop-sessions)
			local stopOp="$1" stopId stopHolder stopRc=0 stopList="" stopSoft stopWait stopKill stopLeft stopWaited stopActing stopKillOut stopKillRc=0
			shift
			[ $# -eq 0 ] || { echo "⛔ ERROR: $MDSC_CMD $stopOp: takes no argument, got: $1" >&2 ; return 1 ; }
			## WHO MAY STOP A RIG: the console, or a session of magic-coordinator. Every other member's session is refused here, with what the refusal is,
			## rather than through the list read and the console stop below, which refuse it in their own words two layers down.
			type AgentsToolsActingMember > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.ActingMember.include"
			stopActing="$( AgentsToolsActingMember )"
			if [ -n "$stopActing" ] && [ "$stopActing" != magic-coordinator ] ; then
				echo "⛔ ERROR: $MDSC_CMD $stopOp: this session acts as $stopActing, and stopping a rig is the console's own: the session list (--scope all) and the console stop are both refused to a member's session -- nothing was ended. Run it at the console, or from magic-coordinator." >&2
				return 1
			fi
			type AgentsToolsDispatcherSessions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			type AgentsToolsScheduleCurrentFlags > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.include"
			case "$( AgentsToolsScheduleCurrentFlags --current-flags )" in
				*"holding: yes"*) ;;
				*) echo "⛔ ERROR: $MDSC_CMD $stopOp: holding is not set -- set it first with --override-flag holding, so the schedule starts nothing again" >&2 ; return 1 ;;
			esac
			type DistroAgentsTools > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
			## A START STILL IN FLIGHT JOINS AFTER THE PASS: the pass is repeated while one was in flight, each start waited for up to 120s.
			local stopPass=0 stopFlight
			while [ "$stopPass" -lt 3 ] ; do
				stopPass=$(( stopPass + 1 ))
				stopSoft="" ; stopWait="" ; stopKill=""
				## THE LIST IS READ ONCE, AND A LIST THAT COULD NOT BE READ ENDS THE STOP: a call refused the sessions has ended none, and
				## answering 0 there reports a stop that never happened. Its refusal reaches the caller here, as one plain line.
				stopList="$( DistroAgentsDispatcher --active-sessions --scope all 2>&1 )" || {
					echo "⛔ ERROR: $MDSC_CMD $stopOp: no session was ended, since the live sessions could not be listed: $( printf '%s\n' "$stopList" | LC_ALL=C grep -m 1 -E 'ERROR|REFUS' | LC_ALL=C cut -c1-300 )" >&2 ; return 1
				}
				for stopId in $( printf '%s\n' "$stopList" | LC_ALL=C awk -F'\t' '$1 == "session" && $4 != "failed" && $4 != "finished" { print $2 ; }' ) ; do
					## THE SOFT STOP FIRST, THE CONSOLE KILL ONLY FOR WHAT DID NOT GO (S12.15's still-needed line): a dismissed run ends itself at its
					## next Wait with its handback given, so no handback is skipped where a dismissal would have done.
					if ( DistroAgentsTools --manager-session-stop --session-id "$stopId" ) | LC_ALL=C awk -F'\t' '$1 == "stop" && ( $5 == "dismissed" || $5 == "already-dismissed" ) { soft = 1 ; } END { exit ( soft ? 0 : 1 ) ; }' ; then
						stopSoft="$stopSoft $stopId"
					else
						stopKill="$stopKill $stopId"
					fi
				done
				## A SESSION WITH NO RUN ALIVE ON THIS HOST CANNOT END ITSELF: only one that has is owed the bounded wait, and the rest go straight to the
				## console kill. A run's liveness is its own row's process column: `running` is a process of this host, and the record's status is no reading of it.
				for stopId in $stopSoft ; do
					if printf '%s\n' "$stopList" | LC_ALL=C awk -F'\t' -v wantId="$stopId" '$1 == "run" && $2 == wantId && $6 == "running" { alive = 1 ; } END { exit ( alive ? 0 : 1 ) ; }' ; then
						stopWait="$stopWait $stopId"
					else
						stopKill="$stopKill $stopId"
					fi
				done
				stopWaited=0
				while [ -n "$stopWait" ] && [ "$stopWaited" -lt 60 ] ; do
					sleep 5 ; stopWaited=$(( stopWaited + 5 )) ; stopLeft=""
					stopList="$( DistroAgentsDispatcher --active-sessions --scope all 2>&1 )" || break
					for stopId in $stopWait ; do
						printf '%s\n' "$stopList" | LC_ALL=C awk -F'\t' -v wantId="$stopId" '$1 == "run" && $2 == wantId && $6 == "running" { live = 1 ; } END { exit ( live ? 1 : 0 ) ; }' \
							|| stopLeft="$stopLeft $stopId"
					done
					stopWait="$stopLeft"
				done
				for stopId in $stopKill $stopWait ; do
					## THE KILL'S OWN STATUS, NEVER ITS ROW ALONE: a kill that could not close a record prints a `finish` row and still exits 1, so a caller reading
					## only that row reports an ending that did not happen. The row is kept for the reader, and the status is the verdict.
					stopKillOut="$( DistroAgentsTools --manager-session-kill --session-id "$stopId" 2> /dev/null )" || stopKillRc=$?
					printf '%s\n' "$stopKillOut" | LC_ALL=C grep '^finish' || :
					[ "$stopKillRc" = 0 ] || { echo "⚠️ WARNING: $MDSC_CMD $stopOp: session $stopId could not be ended" >&2 ; stopRc=1 ; }
					stopKillRc=0
				done
				## A RIG THAT NEVER STARTED ANYTHING HAS NO FOLDER: that is no start in flight, never a failed read the stop ends on.
				stopFlight=""
				[ ! -d "$MMDAPP/.local/agents/schedule/starting" ] || stopFlight="$( find "$MMDAPP/.local/agents/schedule/starting" -type f ! -name '*.hold' ! -name '*.out' ! -name '*.rc' 2> /dev/null )"
				[ -n "$stopFlight" ] || break
				stopWaited=0
				while [ -n "$stopFlight" ] && [ "$stopWaited" -lt 120 ] ; do
					sleep 5 ; stopWaited=$(( stopWaited + 5 ))
					stopFlight=""
					[ ! -d "$MMDAPP/.local/agents/schedule/starting" ] || stopFlight="$( find "$MMDAPP/.local/agents/schedule/starting" -type f ! -name '*.hold' ! -name '*.out' ! -name '*.rc' 2> /dev/null )"
				done
			done
			type AgentsToolsScheduleThreadDir > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ScheduleThread.include"
			stopHolder="$( cat "$( AgentsToolsScheduleThreadDir )/thread.lock" 2> /dev/null )" || stopHolder=""
			if [ -n "$stopHolder" ] && AgentsToolsThreadLockHolderLives "$stopHolder" 2> /dev/null ; then
				kill -TERM "${stopHolder%% *}" 2> /dev/null && printf 'thread\t%s\tended\n' "${stopHolder%% *}"
			fi
			return "$stopRc"
		;;

		## The cleanup of the failed sessions of this workspace: each closed with the console kill, which reads it as finished from then on.
		## It reads every session, since a failed one is ended and the active list no longer carries it.
		--close-failed-sessions)
			local closeOp="$1" closeId closeDone=0 closeAll=0 closeRc=0 closeList=""
			shift
			[ $# -eq 0 ] || { echo "⛔ ERROR: $MDSC_CMD $closeOp: takes no argument, got: $1" >&2 ; return 1 ; }
			type DistroAgentsTools > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
			## THE SAME ONE READING, AND THE SAME REFUSAL: a list that could not be read closes nothing, and `closed 0 of 0` there reads as a
			## rig with no failed session rather than a call that never looked.
			closeList="$( DistroAgentsDispatcher --all-sessions --scope all 2>&1 )" || {
				echo "⛔ ERROR: $MDSC_CMD $closeOp: nothing was closed, since the sessions could not be listed: $( printf '%s\n' "$closeList" | LC_ALL=C grep -m 1 -E 'ERROR|REFUS' | LC_ALL=C cut -c1-300 )" >&2 ; return 1
			}
			for closeId in $( printf '%s\n' "$closeList" | LC_ALL=C awk -F'\t' '$1 == "session" && $4 == "failed" { print $2 ; }' ) ; do
				closeAll=$(( closeAll + 1 ))
				if ( DistroAgentsTools --manager-session-kill --session-id "$closeId" ) | LC_ALL=C grep '^finish' ; then
					closeDone=$(( closeDone + 1 ))
				else
					echo "⚠️ WARNING: $MDSC_CMD $closeOp: session $closeId could not be closed" >&2 ; closeRc=1
				fi
			done
			printf 'closed\t%s\tof\t%s\tfailed sessions\n' "$closeDone" "$closeAll"
			return "$closeRc"
		;;

		## The settings of the schedule, a person's configuration: --set-country <iso-code-2-or-3-letters>, --set-timezone <tz-spec>,
		## --set-worktime <start> <until> <days-of-week>, --set-weekend <days-of-week>.
		--set-country|--set-timezone|--set-worktime|--set-weekend)
			local setOp="$1"
			shift
			type AgentsToolsDispatcherSessions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			type AgentsToolsScheduleSet > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.include"
			AgentsToolsScheduleSet "$setOp" "$@"
			return $?
		;;

		## Whether a routine is due to start now by its own autorun declaration (runs-at, runs-after): [--read-only] <routine>. rc 0 due, 1 not due,
		## 2 refused, naming the predecessor that has not completed, 3 a call that could not be understood.
		--routine-due)
			local dueOp="$1"
			shift
			type AgentsToolsDispatcherSessions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.Dispatcher.include"
			type AgentsToolsScheduleDue > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.include"
			AgentsToolsScheduleDue "$dueOp" "$@"
			return $?
		;;

		## The runs and stats store of .local/agents (F7.11), an index derived from the run records and never a source: --rebuild-stats derives it whole,
		## --stats-check compares it with a rebuild, and the readers --run-stats, --run-history, --routine-stats and --token-stats bring it up to date first.
		--rebuild-stats|--stats-check|--run-stats|--run-history|--routine-stats|--token-stats)
			local statsOp="$1"
			shift
			type AgentsToolsStatsRebuild > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherStats.include"
			case "$statsOp" in
				--rebuild-stats) AgentsToolsStatsRebuild "$statsOp" "$@" ;;
				--stats-check) AgentsToolsStatsCheck "$statsOp" "$@" ;;
				--run-stats) AgentsToolsStatsRuns "$statsOp" "$@" ;;
				--run-history) AgentsToolsStatsHistory "$statsOp" "$@" ;;
				--routine-stats) AgentsToolsStatsRoutines "$statsOp" "$@" ;;
				--token-stats) AgentsToolsStatsTokens "$statsOp" "$@" ;;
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
	*) [ "${BASH_SOURCE[0]:-}" != "$0" ] || selfPath="$( cd "$( dirname "$0" )" 2> /dev/null && pwd -P )/${0##*/}" ;;
esac
case "$selfPath" in
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsDispatcher.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type DistroAgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include"
		fi
		DistroAgentsContext --run-from-detect
		DistroAgentsContext --distro-path-auto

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
