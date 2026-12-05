#!/usr/bin/env bash

##
## DistroAgentsTesting.fn.sh -- the testing, running and bookkeeping operations (F7.6), for
## magic-tester, console human users and the console app. A subsystem interface: results are
## read from it. --skillset-validate-routine, a thin stub of the one validator, --intern-doc-validate,
## with no logic of its own; and the testbed (.local/agents/testing): --test-register, --test-update,
## --test-unregister, --test-invalidate and --test-list over the metadata of the tests, and
## --run-oldest-untested and --run-all-nightly-regressions, which put tests into the retest queue.
## All testing machinery gathers here, the retest queue included, and there is no second queue: the
## queue is the one of the --retest-* operations (AgentsTools.MemberRetest.include). A member raises a testing need through AgentTestingTools.fn.sh.
## The apply tool (W2) lives here too: --apply-tool mark|level|plan|review|apply, the one operation that applies a lane's work to a repository under
## $MMDAPP/.local/temp/live-apply.lock.
##
## From DistroAgentsTools.fn.sh (F1.4): --retest-drain, --retest-queue, --retest-result, --send-report (sh-lib/harness/AgentsContext.FrontTable.include).
##
## NOTE:
## Designed to be able to run without distro context. Starts console sessions.
##

if [ -z "$MMDAPP" ] ; then
	set -e
	export MMDAPP="$( cd ${$0%/*}/../../../.. ; pwd )"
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
DistroAgentsTestingMoved(){
	local MDSC_CMD='DistroAgentsTesting' frontDone="" frontRc=0
	type AgentsToolsFrontKnows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.include"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.include"
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--retest-drain|--retest-queue|--retest-result)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberRetest.include"
			return $?
		;;

		--send-report)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/magic/AgentsTools.MagicCoordinatorState.include"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: $1" >&2
			set +e ; return 1
		;;
	esac
}

DistroAgentsTesting(){
	local MDSC_CMD='DistroAgentsTesting'
	## The family's context, here and in this file's arm, for a console that calls this function.
	if [ -z "$MDLT_ORIGIN" ] || ! type DistroAgentsContext >/dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include"
		DistroAgentsContext --run-from-detect
		DistroAgentsContext --distro-path-auto
	fi
	## F1.4: a name that came here from DistroAgentsTools.fn.sh runs its operation in the function below.
	type AgentsToolsFrontKnows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.include"
	if AgentsToolsFrontKnows DistroAgentsTesting "$@" ; then
		DistroAgentsTestingMoved "$@"
		return $?
	fi
	## The three help forms, as DistroAgentsTools.fn.sh has them: no word the default syntax (the entry points a reader
	## starts from), --help-syntax the syntax line of every operation of this file, --help the manual.
	case "${1:-}" in
		''|--help|--help-syntax)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTesting.include"
			return $?
		;;
	esac
	## The common option set (F2.2): a run of --team-member, --session-id, --spawn-id, --select-workspace and --tooling-origin after the operation is taken here,
	## and the call is made again under what they resolve (sh-lib/common/AgentsTools.CommonOptions.include).
	case "${agentsCommonFronted:-}:${2:-}" in
		:--team-member|:--session-id|:--spawn-id|:--select-workspace|:--tooling-origin)
			local commonRc=0
			type AgentsToolsCommonRun > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommonOptions.include"
			AgentsToolsCommonRun DistroAgentsTesting DistroAgentsTesting.fn.sh "$@" || commonRc=$?
			return "$commonRc"
		;;
	esac
	case "$1" in

		## The metadata of the tests: <test-id> --project <p> --script <path> [--functionality <f>] [--keyword <k>]... [--rig <path>]
		## [--document <path>]... [--resource <path>]... [--nightly yes|no], or --from-folder <dir> --project <p> for every *.test.sh of a folder.
		--test-register)
			local testOp="$1"
			shift
			type AgentsToolsTestbedRegister > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Testbed.include"
			AgentsToolsTestbedRegister "$testOp" "$@"
			return $?
		;;

		## Changes the metadata of a registered test: <test-id> and the options of --test-register, a list replaced whole.
		--test-update)
			local testOp="$1"
			shift
			type AgentsToolsTestbedUpdate > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Testbed.include"
			AgentsToolsTestbedUpdate "$testOp" "$@"
			return $?
		;;

		## Takes a test out of the testbed: <test-id>. The test, its script and its pass record stay.
		--test-unregister)
			local testOp="$1"
			shift
			type AgentsToolsTestbedUnregister > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Testbed.include"
			AgentsToolsTestbedUnregister "$testOp" "$@"
			return $?
		;;

		## Drops the pass record of a registered test, so that the next batch runs it: <test-id>.
		--test-invalidate)
			local testOp="$1"
			shift
			type AgentsToolsTestbedInvalidate > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Testbed.include"
			AgentsToolsTestbedInvalidate "$testOp" "$@"
			return $?
		;;

		## The registered tests, with their stats and a short run history: [--project <p>] [--namespace <n>] [--keyword <k>].
		--test-list)
			local testOp="$1"
			shift
			type AgentsToolsTestbedList > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Testbed.include"
			AgentsToolsTestbedList "$testOp" "$@"
			return $?
		;;

		## The oldest untested registered test, or all that are eligible for the nightly, into the retest queue: [--wait|--no-wait].
		--run-oldest-untested|--run-all-nightly-regressions)
			local testOp="$1"
			shift
			type AgentsToolsTestbedRun > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.Testbed.include"
			AgentsToolsTestbedRun "$testOp" "$@"
			return $?
		;;

		## Checks a routine file's frontmatter and required headers, and reports what is missing or
		## wrong, a row each; exit non-zero where any. <routine-file|--from-stdin>. Read-only.
		--skillset-validate-routine)
			shift
			if [ -z "${1:-}" ] || [ $# -gt 1 ] ; then
				echo "$MDSC_CMD: ⛔ ERROR: --skillset-validate-routine: syntax is <routine-file|--from-stdin>" >&2
				set +e ; return 1
			fi
			"$BASH" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-doc-validate routine "$1"
			return $?
		;;

		## The apply tool (W2): mark, level, plan and apply this work to a repository, all of it under
		## $MMDAPP/.local/temp/live-apply.lock. <mark|level|plan|review|apply> [--repository <repository-path>]
		## [--scratch <scratch-path>] [mark: <package>/<relative-path>...]; release-now asks for the release candidate to be applied at the next pass.
		--apply-tool)
			shift
			DistroAgentsTestingApply "$@"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: $1" >&2
			set +e ; return 1
		;;
	esac
}

## The apply tool (W2, DistroAgentsTesting.fn.sh --apply-tool): one operation for the four beats of applying a lane's work to a repository, the
## predecessor's level.sh, mine.sh and apply.sh as one. The scratch is laid out as the predecessor's: changed-files.txt and apply-order.txt list the
## files this work changed, one `<namespace>/<package>/<relative path>` a line, in the order definitions stand before callers; base/<path> holds live's
## text of each marked file as the change began; source/<path> holds this work's file; packages.txt lists the packages to level, one
## `<namespace>/<package>` a line; levelled.sums keeps the checksum of each file level.sh put there. `mark` records a file's base and lists it, refusing a file whose scratch
## copy is not live's text now (a base that would be taken after the edit); `level` brings the scratch packages level with live, overwriting only
## what it last put there, refusing an unmarked file already edited, and removing what live no longer has; `plan` is the dry run, read-only, naming
## each file new, at its base, or moved -- and whether the three-way merge is clean and exact now -- with the lines it removes of its base and adds
## to it; `apply` takes $MMDAPP/.local/temp/live-apply.lock, stages each file beside its live place (a moved file only as a clean three-way merge
## whose change equals this work's), compares live with its snapshot again right before each rename, puts the work in place, and gives the lock
## back leaving no temp behind. A repository outside the workspace applies the same, one repository per call. The self-test
## sh-test/common/AgentsApplyToolCheck.test.sh is its test; MDAT_APPLY_BEFORE_PUT and MDAT_APPLY_BEFORE_CHECK are that test's alone.
DistroAgentsTestingApplyFloor(){ ## repository, scratch, the refusal's own next step after "Nothing was put in place."
	local floorRepo="$1" floorScratch="$2" floorMsg="${3:-}"
			## The floor: each staged shell file parses under its own shell, and a staged awk file adds no statement meeting its } with no ; (strings and comments left out).
			local applyFloorFile applyFloorBroken="" applyFloorAwk applyFloorBase applyFloorHead applyFloorShell
			while IFS= read -r applyFloorFile || [ -n "$applyFloorFile" ] ; do
				case "$applyFloorFile" in *.sh|*.bash|*.include|*.awk) ;; *) continue ;; esac
				[ -f "$floorScratch/source/$applyFloorFile" ] || continue
				applyFloorBase=/dev/null
				if [ -f "$floorScratch/base/$applyFloorFile" ] ; then applyFloorBase="$floorScratch/base/$applyFloorFile" ; fi
				case "$applyFloorFile" in *.sh|*.bash|*.include)
					IFS= read -r applyFloorHead < "$floorScratch/source/$applyFloorFile" || :
					applyFloorShell=bash
					case "$applyFloorHead" in '#!/bin/sh'*|'#!/usr/bin/env sh'*) applyFloorShell=sh ; if type dash > /dev/null 2>&1 ; then applyFloorShell=dash ; fi ;; esac
					"$applyFloorShell" -n "$floorScratch/source/$applyFloorFile" 2> /dev/null || applyFloorBroken="$applyFloorBroken$applyFloorFile"$'\n'
				;; esac
				## A staged shell file adds no path written by hand under the system temp folder and no in-place sed with no backup suffix, comments left out.
				case "$applyFloorFile" in *.sh|*.bash|*.include) [ -z "$( LC_ALL=C awk '{ fileAt = ( FILENAME == ARGV[1] ) ? 1 : 2 ; lineText = $0 ; sub( /(^|[[:space:]])#.*/, "", lineText ) ; if ( lineText ~ /\/tm[p]\// ) tmpCount[fileAt]++ ; if ( lineText ~ /sed[[:space:]]+(-[^[:space:]]+[[:space:]]+)*-i([[:space:]]|$)/ ) sedCount[fileAt]++ ; } END { if ( tmpCount[1] > tmpCount[2] || sedCount[1] > sedCount[2] ) print "added" ; }' "$floorScratch/source/$applyFloorFile" "$applyFloorBase" )" ] || applyFloorBroken="$applyFloorBroken$applyFloorFile"$'\n' ;; esac
				case "$applyFloorFile" in *.awk)
					applyFloorAwk="$( LC_ALL=C awk 'FNR == 1 { fileAt++ ; } { lineText = $0 ; gsub( /"([^"\\]|\\.)*"/, "", lineText ) ; sub( /#.*/, "", lineText ) ; if ( lineText ~ /[^;{}[:space:]][[:space:]]*}/ ) hitCount[fileAt]++ ; } END { print hitCount[1] + 0, hitCount[2] + 0 ; }' "$floorScratch/source/$applyFloorFile" "$applyFloorBase" )"
					[ "${applyFloorAwk% *}" -le "${applyFloorAwk#* }" ] 2> /dev/null || applyFloorBroken="$applyFloorBroken$applyFloorFile"$'\n'
				;; esac
			done < "$floorScratch/changed-files.txt"
			## The extras of each package with a changed file: the backticked bullets of the Apply gate section of its live MAGIC.md, run on live and on the copy, a row only the copy prints refuses.
			local applyGatePkg applyGateCmd applyGateRows applyGateCopy applyGateLive applyGateNew applyGateNorm='s/:[0-9]+([:[:space:]]|$)/\1/g'
			[ ! -f "$floorScratch/packages.txt" ] || while IFS= read -r applyGatePkg || [ -n "$applyGatePkg" ] ; do
				[ -d "$floorScratch/source/$applyGatePkg" ] && LC_ALL=C awk -v pkgPrefix="$applyGatePkg/" 'index( $0, pkgPrefix ) == 1 { found = 1 ; exit ; } END { exit ! found ; }' "$floorScratch/changed-files.txt" || continue
				## The copy is the live package with the staged files laid over it, so a scan sees the whole package whatever the scratch holds.
				applyGateCopy="$( mktemp -d "$MMDAPP/.local/temp/apply-gate.XXXXXX" )" || { applyFloorBroken="$applyFloorBroken$applyGatePkg: no copy could be made for its Apply gate"$'\n' ; continue ; }
				rsync -rtLO --exclude=.git "$floorRepo/source/$applyGatePkg/" "$applyGateCopy/" && rsync -rtLO "$floorScratch/source/$applyGatePkg/" "$applyGateCopy/" || applyFloorBroken="$applyFloorBroken$applyGatePkg: its Apply gate copy could not be filled"$'\n'
				while IFS= read -r applyGateCmd ; do
					## A row is compared with its line numbers left out, so a finding that only moved down the file is the live one.
					applyGateLive="$( "$BASH" -c "${applyGateCmd//\{root\}/$floorRepo/source/$applyGatePkg}" 2>&1 < /dev/null )" || applyFloorBroken="$applyFloorBroken$applyGateCmd: it failed on live with status $?"$'\n'
					applyGateNew="$( "$BASH" -c "${applyGateCmd//\{root\}/$applyGateCopy}" 2>&1 < /dev/null )" || applyFloorBroken="$applyFloorBroken$applyGateCmd: it failed on the copy with status $?"$'\n'
					applyGateRows="$( LC_ALL=C grep -vxF -f <( LC_ALL=C sed -E "$applyGateNorm" <<< "$applyGateLive" ) <( LC_ALL=C sed -E "$applyGateNorm" <<< "$applyGateNew" ) )" || [ "$?" -le 1 ] || applyFloorBroken="$applyFloorBroken$applyGateCmd: its rows could not be compared"$'\n'
					[ -z "$applyGateRows" ] || applyFloorBroken="$applyFloorBroken$applyGateCmd"$'\n\t'"${applyGateRows//$'\n'/$'\n\t'}"$'\n'
				done < <( LC_ALL=C awk '$0 == "## Apply gate" { inGate = 1 ; next ; } /^## / { inGate = 0 ; } inGate && /^- `[^`]*`$/ { print substr( $0, 4, length( $0 ) - 4 ) ; }' "$floorRepo/source/$applyGatePkg/MAGIC.md" 2> /dev/null )
				rm -rf -- "$applyGateCopy"
			done < "$floorScratch/packages.txt"
			if [ -n "$applyFloorBroken" ] ; then printf '⛔ APPLY REFUSED: a staged shell file does not parse under bash, adds a path written by hand under the system temp folder, or adds an in-place sed with no backup suffix; a staged awk file adds a statement before a } with no ;, or an Apply gate command of a package prints a row on the copy that it does not print on live, the rows listed under it. Nothing was put in place. %s:\n%s' "$floorMsg" "$applyFloorBroken" >&2 ; return 4 ; fi
	return 0
}
DistroAgentsTestingApply(){
	local applyVerb="${1:-}" applyRepo="$MMDAPP" applyScratch="$MMDAPP/.local/temp/agents-scratch" applyRules
	shift
	while [ $# -gt 0 ] ; do
		case "$1" in
			--repository) [ -n "${2:-}" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool: --repository takes a path" >&2 ; return 1 ; } ; applyRepo="$2" ; shift 2 ;;
			--scratch) [ -n "${2:-}" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool: --scratch takes a path" >&2 ; return 1 ; } ; applyScratch="$2" ; shift 2 ;;
			--*) echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool: unknown option: $1" >&2 ; return 1 ;;
			*) break ;;
		esac
	done
	[ -n "$applyVerb" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool: syntax is <mark|level|plan|review|apply|release-now> [--repository <path>] [--scratch <path>] [mark: <namespace>/<package>/<relative-path>...]" >&2 ; return 1 ; }
	testingApplyRefusalId=""
	case "$applyVerb" in
		mark) DistroAgentsTestingApplyMark "$applyRepo" "$applyScratch" "$@" ; return $? ;;
		level) DistroAgentsTestingApplyLevel "$applyRepo" "$applyScratch" ; return $? ;;
		plan) DistroAgentsTestingApplyPlan "$applyRepo" "$applyScratch" ; return $? ;;
		review) . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ApplyReview.include" ; return $? ;;
		apply)
			## An apply waits for the rules of a run whose context was cut (AgentsTools.SessionRules.include); mark, level and plan stay free.
			type AgentsToolsSessionRulesSayInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionRules.include"
			if AgentsToolsSessionRulesSayInto applyRules "an apply" ; then printf '%s\n' "$applyRules" >&2 ; return 1 ; fi
			## A lane lands only after its diff was read and passed; the release candidate is exempt, each lane in it passed this gate when it was added.
			[ "$applyScratch" -ef "$MMDAPP/.local/agents/release-candidate" ] || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ApplyReadGate.include" || return $?
DistroAgentsTestingApplyFloor "$applyRepo" "$applyScratch" "Fix each in the scratch, then apply again" || return $?
			DistroAgentsTestingApplyDo "$applyRepo" "$applyScratch" ; return $?
		;;
		release-now)
			## Only the request: the schedule's pass applies the release candidate and reports (AgentsToolsScheduleThreadReleaseKeep).
			[ $# -eq 0 ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool release-now: takes no word, got: $1" >&2 ; return 1 ; }
			[ -s "$MMDAPP/.local/agents/release-candidate/changed-files.txt" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool release-now: the release candidate lists no change, so there is nothing to release" >&2 ; return 1 ; }
			date +%s > "$MMDAPP/.local/agents/release-candidate/release-request.stamp" || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool release-now: the request could not be written" >&2 ; return 1 ; }
			echo "release requested: the schedule's next pass applies the release candidate"
			return 0
		;;
		*) echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool: syntax is <mark|level|plan|review|apply|release-now> ..., got: $applyVerb" >&2 ; return 1 ;;
	esac
}

## mark: records live's text of each file as its base (once) and lists the file in changed-files.txt. MARK A FILE BEFORE EDITING IT, after the level.
## A file whose scratch copy differs from live is refused: it is older than the base would be, or already edited, and applying it would put back
## what live gained since.
DistroAgentsTestingApplyMark(){ ## repository, scratch, package/relative...
	local markRepo="$1" markScratch="$2" markFile markPkg markRel
	shift 2
	[ $# -gt 0 ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool mark: syntax is mark [--repository <path>] [--scratch <path>] <namespace>/<package>/<relative-path>..." >&2 ; return 1 ; }
	touch "$markScratch/changed-files.txt" 2> /dev/null
	for markFile in "$@" ; do
		markPkg="$( DistroAgentsTestingApplyKey "$markFile" )" || markPkg="" ; markRel="${markFile#"$markPkg"/}"
		if [ -z "$markPkg" ] || [ -z "$markRel" ] ; then
			echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool mark: not <namespace>/<package>/<relative-path>: $markFile" >&2 ; continue
		fi
		if LC_ALL=C grep -Fxq -- "$markFile" "$markScratch/changed-files.txt" ; then echo "already marked: $markFile" ; continue ; fi
		if [ -f "$markRepo/source/$markPkg/$markRel" ] ; then
			if [ -f "$markScratch/source/$markPkg/$markRel" ] && ! cmp -s "$markRepo/source/$markPkg/$markRel" "$markScratch/source/$markPkg/$markRel" ; then
				echo "🙋 WARNING: REFUSED: $markFile -- the scratch copy is not live's text now: level it before marking, and mark before editing" >&2
				continue
			fi
			if [ ! -f "$markScratch/base/$markPkg/$markRel" ] ; then
				mkdir -p "$markScratch/base/$markPkg/${$markRel%/*}" 2> /dev/null || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool mark: could not record the base of $markFile" >&2 ; return 1 ; }
				cp -p "$markRepo/source/$markPkg/$markRel" "$markScratch/base/$markPkg/$markRel" 2> /dev/null || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool mark: could not record the base of $markFile" >&2 ; return 1 ; }
			fi
		fi
		printf '%s\n' "$markFile" >> "$markScratch/changed-files.txt"
		echo "marked: $markFile"
	done
	return 0
}

## level: brings the scratch packages level with live for every file this work has NOT marked. Its files are a package's files as
## myx.distro's source sync sees them (ScanSyncSourceChanges.include): one itemized rsync dry run with that sync's excludes, so no
## `.git`, dot file or cache at any depth is a file of the work, and only the files it names are read. A file live changed and this work changed too is a
## conflict, never overwritten. A file that is NOT marked and differs from live is overwritten from live only if it is still what the last level left
## in it: a file somebody edited without marking it is refused and left alone. A file gone from live is removed from the scratch (not mine) only
## where a level put it there and it is unchanged; any other unmarked file live does not hold is a builder's new one, said and kept. Ends
## LEVEL: OK, or LEVEL: CONFLICT (rc 1).
DistroAgentsTestingApplyLevel(){ ## repository, scratch
	local levelRepo="$1" levelScratch="$2" levelPkg levelPkgName levelF levelL levelP levelConflict=0 levelKept levelSum levelList levelLine levelItem
	[ -f "$levelScratch/packages.txt" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool level: $levelScratch/packages.txt is not there" >&2 ; return 1 ; }
	touch "$levelScratch/changed-files.txt" "$levelScratch/levelled.sums" 2> /dev/null
	while IFS= read -r levelPkg ; do
		[ -n "$levelPkg" ] || continue
		levelPkgName="${levelPkg#*/}"
		if [ "$levelPkgName" = "$levelPkg" ] || [ -z "$levelPkgName" ] || [ "${levelPkgName#*/}" != "$levelPkgName" ] ; then
			echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool level: packages.txt holds <namespace>/<package>, one a line: $levelPkg" >&2 ; return 1
		fi
		levelL="$levelRepo/source/$levelPkg"
		levelP="$levelScratch/source/$levelPkg"
		[ -d "$levelL" ] || continue
		mkdir -p "$levelP" 2> /dev/null || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool level: could not make the scratch folder of $levelPkg" >&2 ; return 1 ; }
		## ONE ITEMIZED DRY RUN, as myx.distro's source sync makes it (ScanSyncSourceChanges.include), with that sync's excludes: rsync's
		## own quick check names each file live holds that the scratch lacks or differs in (`>f`), and each file the scratch holds that
		## live does not (`*deleting`). Only the files it names are looked at below; a time-only difference is compared before it counts.
		## -8 prints a name's bytes as they are: rsync escapes a non-ASCII byte as \#ooo otherwise, which names no file.
		levelList="$( rsync -rtpiOn8 --delete --out-format='%i %n' --exclude='.DS_Store' --exclude='Icon?' --exclude='._*' --exclude='.Spotlight-V100' --exclude='.Trashes' --exclude='.*' --exclude='CVS' --exclude='node_modules/' --exclude='__pycache__/' "$levelL/" "$levelP/" 2>&1 )" || {
			echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool level: the dry run of $levelPkg failed, so nothing is levelled: $levelList" >&2 ; return 1
		}
		while IFS= read -r levelLine ; do
			[ -n "$levelLine" ] || continue
			levelItem="${levelLine%% *}" ; levelF="${levelLine#* }"
			case "$levelF" in */) continue ;; esac
			case "$levelItem" in
				'*deleting')
					[ -f "$levelP/$levelF" ] || continue
					if LC_ALL=C grep -Fxq -- "$levelPkg/$levelF" "$levelScratch/changed-files.txt" ; then
						[ -f "$levelScratch/base/$levelPkg/$levelF" ] || echo "mine, new in the scratch: $levelPkg/$levelF"
					## Removed only where a level put it there and it is still what that level left: else it is a builder's new file, and is kept.
					elif [ "$( LC_ALL=C awk -v key="$levelPkg/$levelF" '$1 == key { print $2 ; }' "$levelScratch/levelled.sums" | LC_ALL=C tail -1 )" = "$( LC_ALL=C cksum < "$levelP/$levelF" 2> /dev/null | LC_ALL=C awk '{ print $1 "-" $2 ; }' )" ] ; then
						rm -f -- "$levelP/$levelF" 2> /dev/null && echo "gone from live, removed from the scratch (not mine): $levelPkg/$levelF"
					else
						echo "new, unmarked: $levelPkg/$levelF -- kept; mark it before it is applied"
					fi
					continue
				;;
				'>f'*) ;;
				*) continue ;;
			esac
			if [ -f "$levelP/$levelF" ] && cmp -s "$levelL/$levelF" "$levelP/$levelF" ; then continue ; fi
			if LC_ALL=C grep -Fxq -- "$levelPkg/$levelF" "$levelScratch/changed-files.txt" ; then
				if [ -f "$levelScratch/base/$levelPkg/$levelF" ] && cmp -s "$levelL/$levelF" "$levelScratch/base/$levelPkg/$levelF" ; then
					echo "mine, live still at its base: $levelPkg/$levelF"
				else
					echo "🙋 WARNING: CONFLICT: live moved under a file this work changed: $levelPkg/$levelF" ; levelConflict=1
				fi
				continue
			fi
			if [ -f "$levelP/$levelF" ] ; then
				levelKept="$( LC_ALL=C awk -v key="$levelPkg/$levelF" '$1 == key { print $2 ; }' "$levelScratch/levelled.sums" | LC_ALL=C tail -1 )"
				if [ -n "$levelKept" ] && [ "$levelKept" != "$( LC_ALL=C cksum < "$levelP/$levelF" 2> /dev/null | LC_ALL=C awk '{ print $1 "-" $2 ; }' )" ] ; then
					echo "🙋 WARNING: EDITED UNMARKED: $levelPkg/$levelF -- not overwritten from live" ; levelConflict=1 ; continue
				fi
			fi
			mkdir -p "$levelP/${$levelF%/*}" 2> /dev/null || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool level: could not make the scratch folder of $levelPkg/$levelF" >&2 ; return 1 ; }
			cp -p "$levelL/$levelF" "$levelP/$levelF" 2> /dev/null || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool level: could not copy $levelPkg/$levelF" >&2 ; return 1 ; }
			levelSum="$( LC_ALL=C cksum < "$levelP/$levelF" 2> /dev/null | LC_ALL=C awk '{ print $1 "-" $2 ; }' )"
			{ LC_ALL=C awk -v key="$levelPkg/$levelF" '$1 != key' "$levelScratch/levelled.sums" ; printf '%s %s\n' "$levelPkg/$levelF" "$levelSum" ; } > "$levelScratch/levelled.sums.new" 2> /dev/null && mv -f "$levelScratch/levelled.sums.new" "$levelScratch/levelled.sums" 2> /dev/null || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool level: could not keep the checksum of $levelPkg/$levelF" >&2 ; return 1 ; }
			echo "levelled from live: $levelPkg/$levelF"
		done <<< "$levelList"
		## A file this work marked with its base and live no longer holds: another builder removed or renamed it.
		while IFS= read -r levelF ; do
			case "$levelF" in "$levelPkg"/*) ;; *) continue ;; esac
			[ -f "$levelScratch/base/$levelF" ] && [ ! -e "$levelRepo/source/$levelF" ] || continue
			echo "🙋 WARNING: CONFLICT: GONE on live: $levelF" ; levelConflict=1
		done < "$levelScratch/changed-files.txt"
	done < "$levelScratch/packages.txt"
	if [ "$levelConflict" != 0 ] ; then echo "LEVEL: CONFLICT" ; return 1 ; fi
	echo "LEVEL: OK"
	return 0
}

## The namespace-qualified package of a listed path, `<namespace>/<package>`: its first two parts, which is its row in packages.txt.
## Prints it; rc 1 where the path has no third part, so it is no `<namespace>/<package>/<relative-path>`.
DistroAgentsTestingApplyKey(){ ## <namespace>/<package>/<relative-path>
	local keyRest="${1#*/}"
	case "$keyRest" in
		"$1") return 1 ;;
		*/*) printf '%s/%s' "${1%%/*}" "${keyRest%%/*}" ; return 0 ;;
		*) return 1 ;;
	esac
}
## The caller's own grant: a live path the acting member holds no grant of this work for is refused, naming the path and the member.
## A grant of this work is a session or task grant in the run's own stores, one its earlier runs on the same item hold, or the row of
## the routine this run executes. The floor, a standing row and the human-owner hold many things, and none of them is this work's
## permission to write a tree: a dispatch that applies carries a Write row for the target subtree, and a member without one asks once.
## A human at the console acts as no member, and nothing is refused for them.
## A refusal records one REFUSAL-ID for the call of the tool, in the session RequestPermission reads, and prints it under every path the call refuses.
DistroAgentsTestingApplyGrantRefused(){ ## absolute live path
	local grantMember grantSession grantStore grantDir grantOut="" grantLine
	type AgentsToolsActingMember > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.ActingMember.include"
	grantMember="$( AgentsToolsActingMember )"
	[ -n "$grantMember" ] || return 1
	## The session by the chain the acting member is read by (AgentsToolsActingMember), so a member found is looked up in its own session.
	grantSession="${MDAT_SESSION_ID:-${harnessSessionId:-${MDAT_SPAWN_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-}}}}"
	type AgentsToolsPermissionGrantScan > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionHolds.include"
	if [ -n "$grantSession" ] ; then
		while IFS= read -r grantStore ; do
			[ -n "$grantStore" ] || continue
			grantDir="$MMDAPP/.local/agents/sessions/$grantStore"
			[ -d "$grantDir" ] || continue
			if AgentsToolsPermissionGrantScan "$grantDir" "$grantMember" Write "$1" hold > /dev/null 2>&1 ; then return 1 ; fi
		done <<< "$( AgentsToolsPermissionRelatedStores "$grantSession" )"
		if AgentsToolsPermissionItemRunsScan "$grantMember" Write "$1" "$grantSession" > /dev/null 2>&1 ; then return 1 ; fi
		if AgentsToolsPermissionRoutineHolds "$grantMember" Write "$1" "$grantSession" > /dev/null 2>&1 ; then return 1 ; fi
	fi
	printf 'GRANT REFUSED: %s -- %s holds no grant for it\n' "$1" "$grantMember"
	if [ -z "${testingApplyRefusalId:-}" ] ; then
		grantOut="$( "$BASH" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-refusal-log "$grantMember" --session-id "$( AgentsToolsActingSession )" \
			--tool Write --target "$1" --reason "an apply of live paths this work holds no grant for" 2> /dev/null )" || grantOut=""
		grantLine="${grantOut%%$'\n'*}"
		case "$grantLine" in refusal-*) testingApplyRefusalId="$grantLine" ;; *) testingApplyRefusalId=none ;; esac
	fi
	if [ "$testingApplyRefusalId" = none ] ; then
		printf 'REFUSAL-ID: none -- recording the refusal failed, so it cannot be escalated by id.\n'
		return 0
	fi
	printf 'REFUSAL-ID: %s\n' "$testingApplyRefusalId"
	if [ -n "$grantOut" ] ; then
		while IFS= read -r grantLine ; do
			case "$grantLine" in 'HINT: '*) printf '%s\n' "${grantLine#HINT: }" ;; esac
		done <<< "$grantOut"
	else
		printf 'The ask for it must cover every path this call lists, this one and the others refused.\n'
	fi
	return 0
}
## The path rules, at plan, stage and put: inside a package of packages.txt, relative, with no `.` or `..` part and no blank, and no symlink on
## live from the package down, and a path the acting member holds a session or task grant for. Prints the reason; rc 0 where the path is refused.
DistroAgentsTestingApplyPathRefused(){ ## repository, scratch, <namespace>/<package>/<relative-path>
	local pathRepo pathWalk pathPkg
	pathRepo="$( cd "$1" 2> /dev/null && pwd -P )" || pathRepo="$1"
	pathWalk="$pathRepo/source/$3"
	case "$3" in
		/*|*/../*|../*|*/..|..|*/./*|./*|*/.|.) printf 'PATH REFUSED: %s -- absolute, or with a . or .. part\n' "$3" ; return 0 ;;
		*[[:space:]]*) printf 'PATH REFUSED: %s -- it holds a blank\n' "$3" ; return 0 ;;
	esac
	pathPkg="$( DistroAgentsTestingApplyKey "$3" )" || { printf 'PATH REFUSED: %s -- not <namespace>/<package>/<relative-path>\n' "$3" ; return 0 ; }
	LC_ALL=C grep -Fxq -- "$pathPkg" "$2/packages.txt" 2> /dev/null || { printf 'PATH REFUSED: %s -- not inside a package of packages.txt\n' "$3" ; return 0 ; }
	while [ "$pathWalk" != "$pathRepo/source" ] ; do
		[ ! -L "$pathWalk" ] || { printf 'PATH REFUSED: %s -- a symlink on live\n' "$3" ; return 0 ; }
		pathWalk="${pathWalk%/*}"
	done
	DistroAgentsTestingApplyGrantRefused "$pathRepo/source/$3" && return 0
	return 1
}
## The faults of renames.txt (`<old><TAB><new>` a line) and removals.txt (a path a line): a line that is no pair, a case-only rename on macOS,
## a path changed-files.txt does not list. Prints each; rc 0 where there is one.
DistroAgentsTestingApplyListsRefused(){ ## scratch, the list files there are
	[ $# -gt 1 ] || return 1
	APPLY_CHANGED="$1/changed-files.txt" LC_ALL=C awk -F'\t' -v darwin="$( [ "$( uname -s )" = Darwin ] && printf 1 )" '
		BEGIN { changed = ENVIRON["APPLY_CHANGED"] ; while ( ( getline listedLine < changed ) > 0 ) listed[listedLine] = 1 ; }
		FILENAME ~ /renames\.txt$/ && $0 != "" {
			if ( NF != 2 || $1 == "" || $2 == "" ) { print "REFUSED: renames.txt: not <old><TAB><new>: " $0 ; bad = 1 ; next ; }
			if ( darwin && $1 != $2 && tolower( $1 ) == tolower( $2 ) ) { print "REFUSED: renames.txt: a case-only rename, which macOS cannot tell apart: " $0 ; bad = 1 ; }
			if ( !( $1 in listed ) || !( $2 in listed ) ) { print "REFUSED: renames.txt: a path changed-files.txt does not list: " $0 ; bad = 1 ; }
			next ;
		}
		FILENAME ~ /removals\.txt$/ && $0 != "" && !( $0 in listed ) { print "REFUSED: removals.txt: a path changed-files.txt does not list: " $0 ; bad = 1 ; }
		END { exit ( bad ? 0 : 1 ) ; }
	' "${@:2}"
}
## What a listed file is to this work: `remove`, `from<TAB><new>` (a rename's source), `to<TAB><old>` (a rename's new path), or nothing.
DistroAgentsTestingApplyRole(){ ## <package>/<relative-path>, the list files there are
	[ $# -gt 1 ] || return 0
	APPLY_WANT="$1" LC_ALL=C awk -F'\t' '
		BEGIN { want = ENVIRON["APPLY_WANT"] ; }
		FILENAME ~ /removals\.txt$/ && $0 == want { print "remove" ; exit ; }
		FILENAME ~ /renames\.txt$/ && NF == 2 && $1 == want { print "from\t" $2 ; exit ; }
		FILENAME ~ /renames\.txt$/ && NF == 2 && $2 == want { print "to\t" $1 ; exit ; }
	' "${@:2}"
}

## plan: the dry run, read-only. For each file: new, live at its base, or live moved -- and whether the merge is clean and exact now -- with the
## lines this work removes of its base and adds to it; each removal and rename. rc 4 where a file does not merge, a path or a list is refused,
## or a marked file is gone on live, so a hunk it would take from somebody else is seen before the apply.
DistroAgentsTestingApplyPlan(){ ## repository, scratch
	local planRepo="$1" planScratch="$2" planOrder="$2/apply-order.txt" planBad=0 planLists=( "$2/changed-files.txt" )
	local planF planPkg planRel planLive planBase planMine planChanged planMerged planRole
	[ -f "$planOrder" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool plan: $planOrder is not there" >&2 ; return 1 ; }
	[ -f "$planScratch/packages.txt" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool plan: $planScratch/packages.txt is not there" >&2 ; return 1 ; }
	if [ "$( LC_ALL=C sort "$planOrder" 2> /dev/null )" != "$( LC_ALL=C sort "$planScratch/changed-files.txt" 2> /dev/null )" ] ; then
		echo "⛔ ERROR: the apply order is not the changed list" >&2 ; return 2
	fi
	[ ! -f "$planScratch/renames.txt" ] || planLists+=( "$planScratch/renames.txt" )
	[ ! -f "$planScratch/removals.txt" ] || planLists+=( "$planScratch/removals.txt" )
	! DistroAgentsTestingApplyListsRefused "$planScratch" "${planLists[@]:1}" || planBad=1
	while IFS= read -r planF ; do
		[ -n "$planF" ] || continue
		planPkg="$( DistroAgentsTestingApplyKey "$planF" )" || planPkg="" ; planRel="${planF#"$planPkg"/}"
		planLive="$planRepo/source/$planPkg/$planRel"
		planBase="$planScratch/base/$planPkg/$planRel"
		planMine="$planScratch/source/$planPkg/$planRel"
		if DistroAgentsTestingApplyPathRefused "$planRepo" "$planScratch" "$planF" ; then planBad=1 ; continue ; fi
		planRole="$( DistroAgentsTestingApplyRole "$planF" "${planLists[@]:1}" )"
		## A removal or a rename's source: marked with its base, gone from the scratch, and live still at its base. Never merged, by design.
		case "$planRole" in
			remove|from*)
				if [ ! -f "$planBase" ] || [ -e "$planMine" ] ; then echo "🙋 WARNING: NOT A SOURCE: $planF -- a removal or a rename source is marked with its base and gone from the scratch" ; planBad=1
				elif [ ! -e "$planLive" ] ; then echo "🙋 WARNING: GONE on live: $planF" ; planBad=1
				elif ! cmp -s "$planLive" "$planBase" ; then echo "🙋 WARNING: MOVED on live, and a removal or a rename source is never merged: $planF" ; planBad=1
				elif [ "$planRole" = remove ] ; then echo "remove: $planF"
				fi
				continue
			;;
		esac
		if [ ! -f "$planBase" ] ; then
			if [ -e "$planLive" ] ; then echo "EXISTS on live, though new in this work: $planF" ; planBad=1
			elif [ ! -f "$planMine" ] ; then echo "🙋 WARNING: NOT IN THE SCRATCH: $planF" ; planBad=1 ; continue
			elif [ -n "$planRole" ] ; then echo "rename: ${planRole#to?} -> $planF (this work: $( diff "$planScratch/base/${planRole#to?}" "$planMine" 2> /dev/null | LC_ALL=C awk '/^</ { r++ ; } /^>/ { a++ ; } END { printf "%d removed, %d added\n", r + 0, a + 0 ; }' ))"
			else echo "new: $planF" ; fi
		elif [ ! -e "$planLive" ] ; then
			echo "🙋 WARNING: GONE on live: $planF" ; planBad=1 ; continue
		else
			planChanged="$( diff "$planBase" "$planMine" 2> /dev/null | LC_ALL=C awk '/^</ { r++ ; } /^>/ { a++ ; } END { printf "%d removed, %d added\n", r + 0, a + 0 ; }' )"
			if cmp -s "$planLive" "$planBase" ; then
				echo "at base: $planF (this work: $planChanged)"
			else
				planMerged="$( mktemp "$planScratch/stage.plan.XXXXXX" 2> /dev/null )"
				if [ -n "$planMerged" ] && diff3 -m "$planMine" "$planBase" "$planLive" > "$planMerged" 2> /dev/null && [ "$( diff -u "$planBase" "$planMine" 2> /dev/null | LC_ALL=C grep -e '^[+-]' | LC_ALL=C grep -v -e '^+++' -e '^---' || : )" = "$( diff -u "$planLive" "$planMerged" 2> /dev/null | LC_ALL=C grep -e '^[+-]' | LC_ALL=C grep -v -e '^+++' -e '^---' || : )" ] ; then
					echo "MOVED, merges clean and exact now: $planF (this work: $planChanged)"
				else
					echo "🙋 WARNING: MOVED, DOES NOT MERGE: $planF" ; planBad=1
				fi
				[ -z "$planMerged" ] || rm -f "$planMerged"
			fi
		fi
		case "$planF" in *.sh|*.include) "$BASH" -n "$planMine" 2> /dev/null ;; *) : ;; esac || { echo "SYNTAX: $planF" ; planBad=1 ; }
	done < "$planOrder"
	if [ "$planBad" != 0 ] ; then echo "plan: not ready" ; return 4 ; fi
	printf 'plan ok: %s files\n' "$( LC_ALL=C wc -l < "$planOrder" | LC_ALL=C tr -d ' ' )"
	return 0
}

## apply: takes the lock, stages, puts in place, verifies. Nothing of the gate's own check is trusted: every file is looked at again, under the lock,
## at the moment it is put in place. Every write first, the removals last. Each step lands in applied-steps.txt as it is made, so an apply that
## stopped is run again and takes what the record and live both show as done. The whole runs in a subshell whose EXIT trap takes the staged temps
## and gives the lock back, whatever ends it; the lock holds an `owner` file, the process and the time.
DistroAgentsTestingApplyDo(){ ## repository, scratch
	local applyRepo="$1" applyScratch="$2" applyOrder="$2/apply-order.txt"
	local applyLock="$MMDAPP/.local/temp/live-apply.lock" applyStageDir="$2/stage.apply" applyTries=0 applyLists=( "$2/changed-files.txt" )
	local applyF applyPkg applyRel applyLive applyBase applyMine applyN applyBad applyRole applyPass applyRecord="$2/applied-steps.txt"
	local applyCand applyKind applyStopped applyDoneList applyStill applySyntax="" applyAbs applyRoot
	## Split from its assignment: a declaring keyword reports its own status, so the guard below would never fire.
	applyRoot="$( cd "$applyRepo" 2> /dev/null && pwd -P )" || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool apply: cannot resolve the repository $applyRepo" >&2 ; return 1 ; }
	[ -f "$applyOrder" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool apply: $applyOrder is not there" >&2 ; return 1 ; }
	[ -f "$applyScratch/packages.txt" ] || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool apply: $applyScratch/packages.txt is not there" >&2 ; return 1 ; }
	if [ "$( LC_ALL=C sort "$applyOrder" 2> /dev/null )" != "$( LC_ALL=C sort "$applyScratch/changed-files.txt" 2> /dev/null )" ] ; then
		echo "⛔ ERROR: the apply order is not the changed list" >&2 ; return 2
	fi
	[ ! -f "$applyScratch/renames.txt" ] || applyLists+=( "$applyScratch/renames.txt" )
	[ ! -f "$applyScratch/removals.txt" ] || applyLists+=( "$applyScratch/removals.txt" )
	## The work a record line belongs to: the checksum of its order and its lists, so a line of another work never reads as done.
	local applyRun
	applyRun="$( cat "$applyOrder" "${applyLists[@]:1}" | LC_ALL=C cksum | LC_ALL=C awk '{ print $1 "-" $2 ; }' )"
	if DistroAgentsTestingApplyListsRefused "$applyScratch" "${applyLists[@]:1}" ; then echo "ABORT: nothing put in place" ; return 4 ; fi
	mkdir -p "${$applyLock%/*}" 2> /dev/null || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool apply: could not make the lock folder" >&2 ; return 1 ; }
	(
	until mkdir "$applyLock" 2> /dev/null ; do
		applyTries=$(( applyTries + 1 )) ; [ "$applyTries" -le 120 ] || { echo "⛔ ERROR: the lock stays taken: $applyLock" >&2 ; exit 3 ; }
		sleep 5
	done
	trap "for applyTrapCand in $( printf '%q' "$applyStageDir" )/cand.* ; do [ ! -s \"\$applyTrapCand\" ] || rm -f -- \"\$( cat \"\$applyTrapCand\" )\" ; done 2> /dev/null ; rm -rf -- $( printf '%q %q' "$applyStageDir" "$applyLock" ) 2> /dev/null ; echo 'lock released'" EXIT
	trap 'exit 129' HUP ; trap 'exit 130' INT ; trap 'exit 143' TERM
	printf 'pid %s at %s by %s\n' "$( exec sh -c 'echo "$PPID"' )" "$( date -u +%Y-%m-%dT%H:%M:%SZ )" "${USER:-?}" > "$applyLock/owner"
	echo "lock taken $( date -u +%Y-%m-%dT%H:%M:%SZ )"
	rm -rf "$applyStageDir" 2> /dev/null ; mkdir -p "$applyStageDir" 2> /dev/null || { echo "⛔ ERROR: ${MDSC_CMD:-DistroAgentsTesting} --apply-tool apply: could not make the stage folder" >&2 ; exit 1 ; }
	## 1. stage every file beside its live place, a snapshot of live as staged against kept: the writes in the order, then the removals.
	applyBad=0 ; applyN=0 ; : > "$applyStageDir/order"
	for applyPass in write remove ; do
	while IFS= read -r applyF ; do
		[ -n "$applyF" ] || continue
		applyRole="$( DistroAgentsTestingApplyRole "$applyF" "${applyLists[@]:1}" )"
		case "$applyPass:$applyRole" in write:remove|write:from*|remove:|remove:to*) continue ;; esac
		applyN=$(( applyN + 1 )) ; printf '%s\n' "$applyF" >> "$applyStageDir/order"
		applyPkg="$( DistroAgentsTestingApplyKey "$applyF" )" || applyPkg="" ; applyRel="${applyF#"$applyPkg"/}"
		applyLive="$applyRepo/source/$applyPkg/$applyRel"
		applyBase="$applyScratch/base/$applyPkg/$applyRel"
		applyMine="$applyScratch/source/$applyPkg/$applyRel"
		: > "$applyStageDir/cand.$applyN"
		if DistroAgentsTestingApplyPathRefused "$applyRepo" "$applyScratch" "$applyF" ; then applyBad=1 ; break 2 ; fi
		## A step is recorded before it is made: recorded, and live already as it would leave it, it is done.
		if { [ "$applyPass" = remove ] && [ ! -e "$applyLive" ] && LC_ALL=C grep -Fxq -- "removed"$'\t'"$applyF"$'\t'"$applyRun" "$applyRecord" 2> /dev/null ; } \
			|| { [ "$applyPass" = write ] && cmp -s "$applyLive" "$applyMine" && LC_ALL=C grep -Fxq -- "put"$'\t'"$applyF"$'\t'"$applyRun" "$applyRecord" 2> /dev/null ; } ; then
			printf 'done\n' > "$applyStageDir/kind.$applyN" ; echo "done already (record): $applyF" ; continue
		fi
		if [ "$applyPass" = remove ] ; then
			## A removal or a rename's source is taken only at its base: no merge, by design.
			if [ ! -f "$applyBase" ] || [ -e "$applyMine" ] ; then echo "NOT A SOURCE: $applyF -- a removal or a rename source is marked with its base and gone from the scratch" ; applyBad=1 ; break 2 ; fi
			[ -e "$applyLive" ] || { echo "GONE on live: $applyF" ; applyBad=1 ; break 2 ; }
			cmp -s "$applyLive" "$applyBase" || { echo "MOVED on live, and a removal or a rename source is never merged: $applyF" ; applyBad=1 ; break 2 ; }
			cp -p "$applyLive" "$applyStageDir/snap.$applyN" 2> /dev/null || { echo "cannot snapshot $applyF" ; applyBad=1 ; break 2 ; }
			printf 'remove\n' > "$applyStageDir/kind.$applyN"
			continue
		fi
		[ -f "$applyMine" ] || { echo "NOT IN THE SCRATCH: $applyF" ; applyBad=1 ; break 2 ; }
		[ ! -f "$applyBase" ] || [ -e "$applyLive" ] || { echo "GONE on live: $applyF" ; applyBad=1 ; break 2 ; }
		mkdir -p "${$applyLive%/*}" 2> /dev/null || { echo "CANNOT STAGE beside $applyF" ; applyBad=1 ; break 2 ; }
		applyCand="$( mktemp "$applyLive.XXXXXX" 2> /dev/null )" || applyCand=""
		if [ -z "$applyCand" ] ; then echo "CANNOT STAGE beside $applyF" ; applyBad=1 ; break 2 ; fi
		printf '%s\n' "$applyCand" > "$applyStageDir/cand.$applyN"
		if [ ! -f "$applyBase" ] ; then
			[ ! -e "$applyLive" ] || { echo "EXISTS on live, though new in this work: $applyF" ; applyBad=1 ; break 2 ; }
			: > "$applyStageDir/snap.$applyN" ; printf 'new\n' > "$applyStageDir/kind.$applyN"
			cp -p "$applyMine" "$applyCand" 2> /dev/null || { echo "cannot copy $applyF" ; applyBad=1 ; break 2 ; }
		else
			cp -p "$applyLive" "$applyStageDir/snap.$applyN" 2> /dev/null
			if cmp -s "$applyLive" "$applyBase" ; then
				printf 'base\n' > "$applyStageDir/kind.$applyN"
				cp -p "$applyMine" "$applyCand" 2> /dev/null || { echo "cannot copy $applyF" ; applyBad=1 ; break 2 ; }
			else
				if diff3 -m "$applyMine" "$applyBase" "$applyLive" > "$applyCand.merge" 2> /dev/null && [ "$( diff -u "$applyBase" "$applyMine" 2> /dev/null | LC_ALL=C grep -e '^[+-]' | LC_ALL=C grep -v -e '^+++' -e '^---' || : )" = "$( diff -u "$applyLive" "$applyCand.merge" 2> /dev/null | LC_ALL=C grep -e '^[+-]' | LC_ALL=C grep -v -e '^+++' -e '^---' || : )" ] ; then
					printf 'merged\n' > "$applyStageDir/kind.$applyN"
					cat "$applyCand.merge" > "$applyCand" ; rm -f "$applyCand.merge"
				else
					rm -f "$applyCand.merge"
					echo "MOVED since the base and not mergeable cleanly and exactly now: $applyF" ; applyBad=1 ; break 2
				fi
			fi
		fi
		case "$applyF" in *.sh|*.include) "$BASH" -n "$applyCand" 2> /dev/null ;; *) : ;; esac || { echo "SYNTAX of what would be put in place: $applyF" ; applyBad=1 ; break 2 ; }
	done < "$applyOrder"
	done
	if [ "$applyBad" != 0 ] ; then echo "ABORT: nothing put in place" ; exit 4 ; fi
	## 2. put in place one file at a time, each compared with its snapshot right before its rename or its removal, the path rules asked again.
	[ -z "${MDAT_APPLY_BEFORE_PUT:-}" ] || eval "$MDAT_APPLY_BEFORE_PUT"
	applyN=0 ; applyDoneList="" ; applyStopped=""
	while IFS= read -r applyF ; do
		applyN=$(( applyN + 1 ))
		applyPkg="$( DistroAgentsTestingApplyKey "$applyF" )" || applyPkg="" ; applyRel="${applyF#"$applyPkg"/}"
		applyLive="$applyRepo/source/$applyPkg/$applyRel"
		applyAbs="$applyRoot/source/$applyPkg/$applyRel"
		applyCand="$( cat "$applyStageDir/cand.$applyN" )" ; applyKind="$( cat "$applyStageDir/kind.$applyN" )"
		[ "$applyKind" != done ] || continue
		if [ -z "$applyStopped" ] ; then
			if DistroAgentsTestingApplyPathRefused "$applyRepo" "$applyScratch" "$applyF" ; then
				applyStopped="the path of $applyF is refused now"
			elif [ "$applyKind" = new ] ; then
				[ ! -e "$applyLive" ] || applyStopped="$applyF appeared on live after it was staged"
			else
				cmp -s "$applyLive" "$applyStageDir/snap.$applyN" || applyStopped="$applyF moved on live after it was staged"
			fi
		fi
		if [ -n "$applyStopped" ] ; then [ -z "$applyCand" ] || rm -f "$applyCand" 2> /dev/null ; continue ; fi
		if [ "$applyKind" = remove ] ; then
			printf 'removed\t%s\t%s\n' "$applyF" "$applyRun" >> "$applyRecord"
			if rm -f -- "$applyLive" 2> /dev/null ; then
				applyDoneList="$applyDoneList $applyF (removed)" ; echo "removed: $applyF -> $applyAbs"
			else
				applyStopped="the removal of $applyF failed"
			fi
		## A FILE ON LIVE KEEPS ITS OWN MODE: rsync with no -p onto an existing file keeps that file's mode, and renames into place itself, so a
		## scratch copy that lost an exec bit never takes it from live. A new file takes its scratch copy's own mode by the rename.
		## A FILE PUT IN PLACE CARRIES THE TIME IT LANDED: a scratch copy keeps its own older time, and a kept index that is current while it is
		## newer than its sources would read a landed source as unchanged.
		elif printf 'put\t%s\t%s\n' "$applyF" "$applyRun" >> "$applyRecord" && touch -- "$applyCand" 2> /dev/null && { { [ "$applyKind" != new ] && rsync -tLO "$applyCand" "$applyLive" 2> /dev/null && rm -f "$applyCand" ; } || { [ "$applyKind" = new ] && mv -f "$applyCand" "$applyLive" 2> /dev/null ; } ; } ; then
			applyDoneList="$applyDoneList $applyF ($applyKind)" ; echo "put in place ($applyKind): $applyF -> $applyAbs"
		else
			applyStopped="the rename of $applyF failed" ; rm -f "$applyCand" 2> /dev/null
		fi
	done < "$applyStageDir/order"
	if [ -n "$applyStopped" ] ; then
		echo "STOPPED: $applyStopped"
		echo "done before it:${applyDoneList:- none}"
		echo "NOT done: the files of the stage order from that one on -- level, re-derive and run the plan again; applied-steps.txt keeps what was done"
		exit 5
	fi
	## 3. what is on live is what was staged, and it parses; a removal is gone, else rc 6.
	[ -z "${MDAT_APPLY_BEFORE_CHECK:-}" ] || eval "$MDAT_APPLY_BEFORE_CHECK"
	applyN=0 ; applyStill=""
	while IFS= read -r applyF ; do
		applyN=$(( applyN + 1 ))
		applyPkg="$( DistroAgentsTestingApplyKey "$applyF" )" || applyPkg="" ; applyRel="${applyF#"$applyPkg"/}"
		applyLive="$applyRepo/source/$applyPkg/$applyRel"
		applyMine="$applyScratch/source/$applyPkg/$applyRel"
		applyAbs="$applyRoot/source/$applyPkg/$applyRel"
		case "$( cat "$applyStageDir/kind.$applyN" )" in
			remove) if [ -e "$applyLive" ] ; then echo "STILL ON LIVE: $applyF" ; applyStill=1 ; else echo "read-back: $applyAbs, gone from live" ; fi ; continue ;;
			done) [ -e "$applyMine" ] || continue ;;
		esac
		case "$applyF" in *.sh|*.include) "$BASH" -n "$applyLive" 2> /dev/null ;; *) : ;; esac || { echo "SYNTAX AFTER APPLY: $applyF" ; applySyntax=1 ; }
		if cmp -s "$applyLive" "$applyMine" ; then echo "read-back: $applyAbs, cmp clean against the staged file" ; else echo "read-back: $applyAbs, cmp shows the staged file with another's hunks merged in" ; fi
	done < "$applyStageDir/order"
	[ -z "$applyStill" ] || exit 6
	[ -z "$applySyntax" ] || exit 7
	date -u +%Y-%m-%dT%H:%M:%SZ > "$applyScratch/applied-at.txt" 2> /dev/null
	exit 0
	)
}

## A relative or symlinked path to this very file dispatches too: it is resolved to the real file before the match, and only a path that
## resolves elsewhere is refused. Sourced ($0 differs from BASH_SOURCE[0]), nothing is resolved.
selfPath="$0"
case "$0" in
	*/myx/myx.distro-agents/sh-scripts/*.fn.sh) ;;
	*) [ "${BASH_SOURCE[0]:-}" != "$0" ] || selfPath="$( cd "${$0%/*}" 2> /dev/null && pwd -P )/${0##*/}" ;;
esac
case "$selfPath" in
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type DistroAgentsContext >/dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include"
		fi
		DistroAgentsContext --run-from-detect
		DistroAgentsContext --distro-path-auto


		DistroAgentsTesting "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: DistroAgentsTesting.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh, or source it." >&2
			exit 1
		fi
	;;
esac
