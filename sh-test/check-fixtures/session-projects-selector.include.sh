#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
## Selector-facility stand-in for AgentsSessionProjectsListCheck.test.sh.
## Sourced into the call's bash before the tool file runs, with RIG_STUB_LOG, RIG_STUB_ALPHA and RIG_STUB_BETA set.
## Takes the ListDistroProjects words: a select appends each fixed id that holds the word and keeps a repeat, a remove drops every
## entry equal to the word, any other word is ignored, and --fail prints nothing and returns 7. Gives AgentsContext and Require as yes.
AgentsContext() { return 0 ; }
Require() { return 0 ; }
Distro() {
	printf '%s\n' "$*" >> "$RIG_STUB_LOG"
	[ "${1:-}" = ListDistroProjects ] || return 0
	shift
	local rigStubList="" rigStubWord="" rigStubId=""
	while [ "$#" -gt 0 ] ; do
		rigStubWord="$1" ; shift
		case "$rigStubWord" in
			--select-projects)
				[ "$#" -gt 0 ] || return 7
				for rigStubId in "$RIG_STUB_ALPHA" "$RIG_STUB_BETA" ; do
					case "$rigStubId" in *"$1"*) rigStubList="${rigStubList}${rigStubList:+$'\n'}$rigStubId" ;; esac
				done
				shift ;;
			--remove-projects)
				[ "$#" -gt 0 ] || return 7
				rigStubList="$( printf '%s\n' "$rigStubList" | grep -vxF -- "$1" || : )"
				shift ;;
			--fail) return 7 ;;
		esac
	done
	printf '%s\n' "$rigStubList"
}
