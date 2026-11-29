#!/usr/bin/env bash

##
## AgentDispatcherTools.fn.sh -- the coordinator's role surface (F7.9): one tool for magic-coordinator over the tasks, the spawns, the worktime flags, the standing
## directives, and the contacts with their access level and coordinates. A role surface, not a merge: it OWNS NO STATE and every operation delegates to the subject
## that owns the answer (DistroAgentsDispatcher.fn.sh, DistroAgentsContacts.fn.sh, the board, the coordinator's inbox). It declares no store; the one standing
## order of the human-owner it writes goes into the state-note, through that note's lock. Functions: sh-lib/magic/AgentsTools.CoordinatorSurface.include.
##   --tasks, --spawns, --flags, --contacts, --contact       the views
##   --standing-directives, --directive-set, --directive-end  stubs of DistroAgentsSession.fn.sh (ThisSession), which owns them
##
## From DistroAgentsTools.fn.sh (F1.4): the names routed here are in sh-lib/harness/AgentsContext.FrontTable.include.
##
## NOTE:
## Designed to be able to run without distro context. Starts console sessions.
##

if [ -z "$MMDAPP" ] ; then
	set -e
	export MMDAPP="$( cd $(dirname "$0")/../../../.. ; pwd )"
	## Derived from the place of this file, not given: --spawn-run then needs a workspace by --select-workspace (AgentsTools.CoordinatorSpawn.include).
	export MDAT_MMDAPP_IMPLIED=1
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
AgentDispatcherToolsMoved(){
	local MDSC_CMD='AgentDispatcherTools' frontDone="" frontRc=0
	type AgentsToolsFrontKnows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.include"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.include"
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--advance-sleep-run)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardAdvance.include"
			return $?
		;;

		--client-operation-run)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientOperationRun.include"
			return $?
		;;

		--config-check|--state-note-lock-acquire|--state-note-read)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicCoordinatorState.include"
			return $?
		;;

		--daily-lock-refresh)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicDaily.include"
			return $?
		;;

		--grooming-lock-refresh)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardGrooming.include"
			return $?
		;;

		--request-permission-set)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.InternOpPermission.include"
			return $?
		;;

		--retro-lock-refresh)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicRetro.include"
			return $?
		;;

		--roster-upsert)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/inbox/AgentsTools.TeamRoster.include"
			return $?
		;;

		## One session spawned, through DistroAgentsDispatcher --spawn-session; a root-harness session names its place (gate in AgentDispatcherTools below).
		--spawn-run)
			type AgentsToolsCoordinatorSpawn > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.CoordinatorSpawn.include"
			AgentsToolsCoordinatorSpawn "$@"
			return $?
		;;

		## The epic reads (S17.4): an epic vault item or a plain epic file, read by any member with no ask.
		--epic-read|--epic-list|--epic-build-brief)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicEpic.include"
			return $?
		;;

		## The planning read: a planning document's tasks by wave, with their run fields, read by any member with no ask.
		--planning-read)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicPlanning.include"
			return $?
		;;

		## The board's waiting documents in priority order: the tier, then age (epic S16, stage 4). Read-only.
		--board-queue)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.OpBoardQueue.include"
			return $?
		;;

		## The presets, as any member reads them: no credential and no endpoint (team-design item 16).
		--list-presets)
			type AgentsToolsPresetListRows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.Preset.include" || return 1
			printf 'name\tcli-service\tmodel\tmodel-tier\troutes\torder\tcontext\n'
			AgentsToolsPresetListRows
			return $?
		;;

		--sweep-state-advance|--sweep-state-read|--sweep-state-upsert)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicSweep.include"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: $1" >&2
			set +e ; return 1
		;;
	esac
}

AgentDispatcherTools(){
	local MDSC_CMD='AgentDispatcherTools' frontDone="" frontRc=0
	## The family's context, here and in this file's arm, for a console that calls this function.
	if [ -z "$MDLT_ORIGIN" ] || ! type DistroAgentsContext >/dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include"
		DistroAgentsContext --run-from-detect
		DistroAgentsContext --distro-path-auto
	fi
	## F1.4: a name that came here from DistroAgentsTools.fn.sh runs its operation in the function below.
	type AgentsToolsFrontKnows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.include"
	## A spawn names its place before the common options take --select-workspace out and run the call again in it.
	if [ "${1:-}" = "--spawn-run" ] && [ -z "${agentsCommonFronted:-}" ] ; then
		type AgentsToolsCoordinatorSpawnGate > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.CoordinatorSpawn.include"
		AgentsToolsCoordinatorSpawnGate "$@" || { set +e ; return 1 ; }
	fi
	if AgentsToolsFrontKnows AgentDispatcherTools "$@" ; then
		AgentDispatcherToolsMoved "$@"
		return $?
	fi
	## The three help forms, as DistroAgentsTools.fn.sh has them: no word the default syntax (the entry points a reader
	## starts from), --help-syntax the syntax line of every operation of this file, --help the manual.
	case "${1:-}" in
		''|--help|--help-syntax)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.AgentDispatcherTools.include"
			return $?
		;;
	esac
	## The common option set (F2.2): a run of --team-member, --session-id, --spawn-id, --select-workspace and --tooling-origin after the operation is taken here,
	## and the call is made again under what they resolve (sh-lib/common/AgentsTools.CommonOptions.include).
	## The front door every operation of this file passes, as the DistroAgents* tools pass it: the common options after the name taken, and the member
	## from the environment placed first for a member-first operation where no --team-member is given.
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.include"
	[ -z "$frontDone" ] || return "$frontRc"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.include"
	type AgentsToolsSurfaceCaller > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.CoordinatorSurface.include"
	case "$1" in

		## [--active|--waiting|--all]: the runs, the Dispatcher's rows.
		--spawns)
			AgentsToolsSurfaceCaller "$1" read || return 1
			AgentsToolsSurfaceSpawns "$@"
			return $?
		;;

		## The worktime flags now, the Dispatcher's lines.
		--flags)
			AgentsToolsSurfaceCaller "$1" read || return 1
			AgentsToolsSurfaceFlags "$@"
			return $?
		;;

		## The board as the coordinator reads it: the counts of each state and the active items.
		--tasks)
			AgentsToolsSurfaceCaller "$1" read || return 1
			AgentsToolsSurfaceTasks "$@"
			return $?
		;;

		## [--organisation <slug>] [--reached-by <member>]: the contacts, Contacts' rows; --contact <id>: one, its record and its access.
		--contacts|--contact)
			AgentsToolsSurfaceCaller "$1" read || return 1
			AgentsToolsSurfaceContacts "$@"
			return $?
		;;

		## The standing directives: stubs of the ThisSession tool, which owns them.
		--standing-directives|--directive-set|--directive-end)
			bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsSession.fn.sh" "$@"
			return $?
		;;

		## The rigs the team runs, one line a rig: `<root><TAB><owner account or ->`. Read only.
		--supervise-rigs)
			shift
			AgentsToolsSurfaceCaller --supervise-rigs read || return 1
			if [ $# -gt 0 ] ; then echo "$MDSC_CMD: ⛔ ERROR: --supervise-rigs: takes no arguments" >&2 ; return 1 ; fi
			type AgentsToolsSuperviseRigs > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseRigs.include"
			AgentsToolsSuperviseRigs "${MMDAPP%/}"
			return $?
		;;

		## [--workspace <path>]...: the supervisor's scan, one line a finding: open asks to the coordinator or the owner, dead records, finished runs, runs with no plan.
		--supervise-scan)
			shift
			AgentsToolsSurfaceCaller --supervise-scan read || return 1
			type AgentsToolsSuperviseScan > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseScan.include"
			local scanFound scanRc=0
			scanFound="$( AgentsToolsSuperviseScan "$@" )" || scanRc=$?
			## AN EMPTY SCAN SAYS SO: no finding is a result, and a blank would read as a failure.
			[ -n "$scanFound" ] || [ "$scanRc" != 0 ] || scanFound="none - - no finding: nothing needs a coordinator's hand"
			[ -z "$scanFound" ] || printf '%s\n' "$scanFound"
			return "$scanRc"
		;;


		## [--workspace <path>] [--member <name>]: the Decisions of the active epics of a rig, the section its work-duty scans print. Read only.
		--supervise-epics)
			shift
			AgentsToolsSurfaceCaller --supervise-epics read || return 1
			type AgentsToolsSuperviseEpics > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseEpics.include"
			AgentsToolsSuperviseEpics "$@"
			return $?
		;;
		## [--workspace <path>]...: the runs that ended with no handback, resumed once the fixed sleep has passed, one line each.
		--supervise-resume)
			shift
			AgentsToolsSurfaceCaller --supervise-resume write || return 1
			type AgentsToolsSuperviseResume > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseResume.include"
			AgentsToolsSuperviseResume "$@"
			return $?
		;;

		## <run-id> [--tail <n>] [--thread-lines <n>] [--no-thread] [--no-checklist] [--log]: one run read by its id, as its supervisor reads it.
		--supervise-read)
			shift
			AgentsToolsSurfaceCaller --supervise-read read || return 1
			type AgentsToolsSuperviseRead > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseRead.include"
			AgentsToolsSuperviseRead "$@"
			return $?
		;;

		## <run-id> [--text <text>|--from-file <path>]: guidance posted into that run's thread, as its supervisor.
		--supervise-guide)
			shift
			AgentsToolsSurfaceCaller --supervise-guide write || return 1
			type AgentsToolsSuperviseGuide > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseGuide.include"
			AgentsToolsSuperviseGuide "$@"
			return $?
		;;

		## <run-id> --file <changed file>: the run's reload mark, which its next Wait answers first until it reloads its Skill.
		--supervise-reload-due)
			shift
			AgentsToolsSurfaceCaller --supervise-reload-due write || return 1
			type AgentsToolsSuperviseReloadDue > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseGuide.include"
			AgentsToolsSuperviseReloadDue "$@"
			return $?
		;;

		## <run-id> (--item <text>)...: pending items added to that run's own CheckList.
		--supervise-checklist-add)
			shift
			AgentsToolsSurfaceCaller --supervise-checklist-add write || return 1
			type AgentsToolsSuperviseChecklistAdd > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseGuide.include"
			AgentsToolsSuperviseChecklistAdd "$@"
			return $?
		;;

		## <run-id> --owner <member> --title <one line> [--from-file <path>]: a tooling fault filed with its evidence, linked to the run it blocks.
		--supervise-fault)
			shift
			AgentsToolsSurfaceCaller --supervise-fault write || return 1
			type AgentsToolsSuperviseFault > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseFault.include"
			AgentsToolsSuperviseFault "$@"
			return $?
		;;

		## [--execute] [--workspace <path>]...: the test rigs left running after their run closed, a readout by default, closed with --execute after a pid-identity check.
		--supervise-close-orphans)
			shift
			AgentsToolsSurfaceCaller --supervise-close-orphans write || return 1
			type AgentsToolsSuperviseCloseOrphans > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseClose.include"
			AgentsToolsSuperviseCloseOrphans "$@"
			return $?
		;;

		## <from-run> <source> <to-run> <destination>: one file copied between two session sandboxes, a real copy and never a
		## link, reaching a read-only input/ folder (epic S13.6).
		--supervise-copy)
			shift
			AgentsToolsSurfaceCaller --supervise-copy write || return 1
			type AgentsToolsSuperviseCopy > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseCopy.include"
			AgentsToolsSuperviseCopy "$@"
			return $?
		;;

		## [--workspace <path>] [--dry-run]: the transcripts left changed in the store reach a commit, and the push owed is paid.
		--supervise-commit-transcripts)
			shift
			AgentsToolsSurfaceCaller --supervise-commit-transcripts write || return 1
			type AgentsToolsSuperviseCommitTranscripts > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/supervise/AgentsTools.SuperviseCommit.include"
			AgentsToolsSuperviseCommitTranscripts "$@"
			return $?
		;;

		## The epic's own edit (W1): --set-status and --add-settled, so no routine edits an epic by hand. The two reads are in the
		## table above, and reach this same include (S17.4).
		--epic-update)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicEpic.include"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: ${1:-}" >&2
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
	*/myx/myx.distro-agents/sh-scripts/AgentDispatcherTools.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type DistroAgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include"
		fi
		DistroAgentsContext --run-from-detect
		DistroAgentsContext --distro-path-auto


		AgentDispatcherTools "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: AgentDispatcherTools.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/AgentDispatcherTools.fn.sh." >&2
			exit 1
		fi
	;;
esac
