#!/usr/bin/env bash

##
## DistroAgentsKnowledge.fn.sh -- TeamKnowledge: the query over what the team has written. A subsystem interface: results are read from it, by agent
## tools, the shell console and shell automation alike. A call is a selector of projects (the ListDistroProjects one, none: every project of the workspace),
## the sources added (--add-source-docs, --add-board-items, --add-vault-items, --add-inbox-items) and a query that starts with AND (--query-keyword,
## --query-pattern, --query-glob, and --query-open-and/--query-open-or ... --query-close for a group); its result is the text snippets that answer, each
## with its source: markdown, merged by the one nesting engine (--intern-merge-md-files), or under `--mdat-output-format json` before the first word, JSON.
## The three stores of the team, a project's, the workspace's and the team's own, are read as sources of one query. A LanceDB store beside each MAGIC.md
## (MAGIC.LanceDB, F8.2) is searched with the text, the store off, uninstalled or absent meaning the text alone. The functions are in
## sh-lib/knowledge/AgentsTools.Knowledge.decl.include.
##
## From DistroAgentsTools.fn.sh: the names in sh-lib/harness/AgentsContext.FrontTable.decl.include that name this file.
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
DistroAgentsKnowledgeMoved(){
	local MDSC_CMD='DistroAgentsKnowledge' frontDone="" frontRc=0
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include"
	if [ -z "${agentsCommonFronted:-}" ] ; then . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.exec.include" ; else . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoorPost.exec.include" ; fi
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--get-path-history)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberRepoHistory.exec.include"
			return $?
		;;

		--get-place-path|--list-namespaces|--list-places)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.InternDirectory.exec.include"
			return $?
		;;

		--get-roster)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/inbox/AgentsTools.TeamRoster.exec.include"
			return $?
		;;

		## The models the local server has installed: the local leg's own read, passed through with its rc.
		--local-models-list)
			if [ $# -ne 1 ] ; then
				echo "$MDSC_CMD: ⛔ ERROR: --local-models-list takes no arguments" >&2
				set +e ; return 1
			fi
			"$BASH" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsLocalHarness.sh" --list-models
			return $?
		;;

		## The one write a member makes to a MAGIC.md: one section, by its heading.
		--magic-section-upsert)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/knowledge/AgentsTools.InternOpMagicSection.exec.include"
			return $?
		;;

		--member-help)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Member.exec.include"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: $1" >&2
			set +e ; return 1
		;;
	esac
}

DistroAgentsKnowledge(){
	local MDSC_CMD='DistroAgentsKnowledge'
	## The family's context, here and in this file's arm, for a console that calls this function.
	if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto
	fi
	## F1.4: a name that came here from DistroAgentsTools.fn.sh runs its operation in the function below.
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include"
	if AgentsContextFrontTable DistroAgentsKnowledge "$@" ; then
		DistroAgentsKnowledgeMoved "$@"
		return $?
	fi
	## The three help forms, as DistroAgentsTools.fn.sh has them: no word the query's own syntax (the entry points a
	## reader starts from), --help-syntax the syntax line of every operation of this file, --help the manual.
	case "${1:-}" in
		''|--help|--help-syntax)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsKnowledge.exec.include"
			return $?
		;;
	esac
	## The output format, before the first word: kept in a variable of the shell, since the common options below make the call again without it.
	[ -n "${agentsCommonFronted:-}" ] || agentsKnowledgeFormat=md
	if [ "${1:-}" = "--mdat-output-format" ] ; then
		case "${2:-}" in
			json) agentsKnowledgeFormat=json ; shift 2 ;;
			*) echo "⛔ ERROR: $MDSC_CMD: --mdat-output-format takes json, got: ${2:-<none>}" >&2 ; set +e ; return 1 ;;
		esac
	fi
	## The common option set: a run of --team-member, --session-id, --spawn-id, --select-workspace and --tooling-origin after the first word is taken here,
	## and the call is made again under what they resolve (sh-lib/common/AgentsTools.CommonOptions.decl.include).
	case "${agentsCommonFronted:-}:${2:-}" in
		:--team-member|:--session-id|:--spawn-id|:--select-workspace|:--tooling-origin)
			local commonRc=0
			type AgentsToolsCommonOptions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommonOptions.decl.include"
			AgentsToolsCommonOptionsCommonRun DistroAgentsKnowledge DistroAgentsKnowledge.fn.sh "$@" || commonRc=$?
			return "$commonRc"
		;;
	esac
	## The data root, the skillset root and the bare-name gate, as every operation of the tooling settles them.
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.exec.include"
	type AgentsToolsKnowledge > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/knowledge/AgentsTools.Knowledge.decl.include"
	AgentsToolsKnowledgeRun "${agentsKnowledgeFormat:-md}" "$@"
	return $?
}

## A relative or symlinked path to this very file dispatches too: it is resolved to the real file before the match, and only a path that
## resolves elsewhere is refused. Sourced ($0 differs from BASH_SOURCE[0]), nothing is resolved.
selfPath="$0"
case "$0" in
	*/myx/myx.distro-agents/sh-scripts/*.fn.sh) ;;
	*) [ "${BASH_SOURCE[0]:-}" != "$0" ] || selfPath="$( cd "${0%/*}" 2> /dev/null && pwd -P )/${0##*/}" ;;
esac
case "$selfPath" in
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsKnowledge.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=${selfPath%/myx/myx.distro-agents/sh-scripts/*}}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto


		DistroAgentsKnowledge "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: DistroAgentsKnowledge.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/DistroAgentsKnowledge.fn.sh." >&2
			exit 1
		fi
	;;
esac
