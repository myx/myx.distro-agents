#!/usr/bin/env bash

##
## AgentLibrarianTools.fn.sh -- the librarian's personal tool: what magic-librarian takes in as work, and its write of a skillset file. A tool that
## takes work in: nobody reads results from it but the one who asked.
##   --skillset-upsert        the whole text of a .md file of a team member's skill, saved into the skill's source copy (never an install, never
##                            the HOME skills folder) after the resulting version was checked; the librarian only, and only while learning is on
##   --request-update         any member's request that a document, the knowledge base or a skill file be updated, as a message, a whole text or
##                            a concrete edit: one inquiry into magic-librarian's inbox; --reply asks for a note with the outcome
##   --queue-list --queue-take --queue-done   the librarian's side of those requests, which are the inquiries of its inbox that carry an update-kind;
##                            --queue-done closes one with --apply, --refuse or --result
##   --request-result         where a request stands, for the member that made it
##   --doc-drift [<path>...] [--queue]   detects, by dates and checksums, a package whose code changed after its MAGIC.md, README or
##                            help files; with --queue, files the update request itself into magic-librarian's inbox
##   --queue-ask <name>       the librarian poses a waiting concrete edit to a person in Pending Questions, as well as deciding it itself
## The queue is the librarian's inbox itself; there is no store of its own. The functions are in sh-lib/member/AgentsTools.LibrarianWork.decl.include.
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

AgentLibrarianTools(){
	local MDSC_CMD='AgentLibrarianTools' frontDone="" frontRc=0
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
	type AgentsToolsLibrarianWork > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.LibrarianWork.decl.include"
	case "$1" in

		''|--help|--help-syntax)
			set +e
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.AgentLibrarianTools.exec.include"
			return $?
		;;

		## <team-member> <pathname> (--from-stdin|--from-file <path>): the whole text of a .md file of a member's skill, below the skill's folder.
		--skillset-upsert)
			AgentsToolsLibrarianWorkSkillsetUpsert "$@"
			return $?
		;;

		## --kind document|knowledge|skill --target <path|topic|member:pathname> --why <text>, and one of (--from-stdin|--from-file <path>), or
		## --whole-text with it, or (--old|--old-from-file) and (--new|--new-from-file); --reply asks for the outcome as a note. Prints the name of the request.
		--request-update)
			AgentsToolsLibrarianWorkRequestUpdate "$@"
			return $?
		;;

		## <name>: where one request stands.
		--request-result)
			AgentsToolsLibrarianWorkRequestResult "$@"
			return $?
		;;

		## The requests that wait, a row each.
		--queue-list)
			AgentsToolsLibrarianWorkQueueList "$@"
			return $?
		;;

		## The requests that wait, whole, as one batch. Reads only.
		--queue-take)
			AgentsToolsLibrarianWorkQueueTake "$@"
			return $?
		;;

		## <name> --apply | --refuse <reason> | --result <text>: one request decided and closed.
		--queue-done)
			AgentsToolsLibrarianWorkQueueDone "$@"
			return $?
		;;

		## [<path>...] [--queue]: the tooling detects a package whose code changed after its MAGIC.md, README or help, and, with --queue, queues the update itself.
		--doc-drift)
			AgentsToolsLibrarianWorkDocDrift "$@"
			return $?
		;;

		## [<team-member>...]: the size of the skillset, a row for each file, each member and the total (lines and bytes). Reads only.
		--skillset-size)
			type AgentsToolsLibrarianSkillsetSize > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.LibrarianSkillsetSize.decl.include"
			AgentsToolsLibrarianSkillsetSize "$@"
			return $?
		;;

		## <name> [--why <text>]: puts a wording comparison of one waiting skill update request into the retest queue, before against after. Prints its id.
		--queue-test)
			AgentsToolsLibrarianWorkQueueTest "$@"
			return $?
		;;

		## <name>: the librarian poses a waiting concrete edit to a person in Pending Questions, as well as deciding it itself.
		--queue-ask)
			AgentsToolsLibrarianWorkQueueAsk "$@"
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
	*/myx/myx.distro-agents/sh-scripts/AgentLibrarianTools.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=${selfPath%/myx/myx.distro-agents/sh-scripts/*}}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto


		AgentLibrarianTools "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: AgentLibrarianTools.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/AgentLibrarianTools.fn.sh, or source it." >&2
			exit 1
		fi
	;;
esac
