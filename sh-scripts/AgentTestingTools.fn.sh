#!/usr/bin/env bash

##
## AgentTestingTools.fn.sh -- any member's personal tool for testing: the way a member communicates a testing need or task to the testing
## system and to magic-tester. A tool that takes work in: nobody reads results from it. So far: --request-tests, which puts tests into the one
## retest queue of the machine (the options of --retest-queue) and files one inquiry into magic-tester's inbox naming the need. What the
## testing system hands out (the testbed, its lists, the runs) is DistroAgentsTesting.fn.sh's.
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

AgentTestingTools(){
	local MDSC_CMD='AgentTestingTools' frontDone="" frontRc=0
	## The family's context, here and in this file's arm, for a console that calls this function.
	if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto
	fi
	## The common option set: a run of --team-member, --session-id, --spawn-id, --select-workspace and --tooling-origin after the operation is taken here,
	## and the call is made again under what they resolve (sh-lib/common/AgentsTools.CommonOptions.decl.include).
	## The front door every operation of this file passes, as the DistroAgents* tools pass it: the common options after the name taken, and the member
	## from the environment placed first for a member-first operation where no --team-member is given.
	if [ -z "${agentsCommonFronted:-}" ] ; then . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.exec.include" ; else . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoorPost.exec.include" ; fi
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		''|--help|--help-syntax)
			set +e
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.AgentTestingTools.exec.include"
			return $?
		;;

		## A testing need of the calling member: --why <text> and the queue's options, [--project <p>] [--file <changed-file>]... [--about <scratch-folder>]
		## [--wait|--no-wait] [<test>...]. The tests go into the retest queue, and one inquiry into magic-tester's inbox says who asked, why and for what.
		## With --wait the call stays until the batch has run them, and says how they came out. The outcome is read by the request's id, with
		## `--retest-result`.
		--request-tests)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.OpRequestTests.exec.include"
			return $?
		;;

		## A wording comparison of two team texts, into the one retest queue and run by its drain: --why <text> and (--arm <name>=<team-text-file> ...|--update-request <name>),
		## with [--case <name>]... [--preset <name>]... [--runs <n>] [--about <scratch-folder>]. Prints the request's id; the outcome comes as a note into the asker's inbox.
		--request-wording-comparison)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.OpRequestWordingComparison.exec.include"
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
	*/myx/myx.distro-agents/sh-scripts/AgentTestingTools.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=${selfPath%/myx/myx.distro-agents/sh-scripts/*}}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto

		AgentTestingTools "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: AgentTestingTools.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/AgentTestingTools.fn.sh, or source it." >&2
			exit 1
		fi
	;;
esac
