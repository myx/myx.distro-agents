#!/usr/bin/env bash
## BASH_ENV of a traced call (AgentsCallPathIsolationCheck): every bash process of the call reads it and appends to $RIG_CALL_LINES a P row for itself,
## an S row for each file it sources and an L row for each command it runs. PIPESTATUS, which a DEBUG trap overwrites on bash 3.2, is built again
## for its first two stages, the ones the tooling reads.
printf 'P\t%s\t%s\n' "$$" "$PWD" >> "$RIG_CALL_LINES"
rigBreaks=$'\n\t'
set -T
## The first line of the trap takes LINENO and PIPESTATUS before anything moves them; the last command of the trap rebuilds PIPESTATUS, since any command after it would overwrite it again.
trap 'rigLine="$LINENO" rigPipe=( "${PIPESTATUS[@]}" )
case "$BASH_COMMAND" in
	". "*|"source "*)
		rigWord="${BASH_COMMAND#* }" ; rigWord="${rigWord%% [0-9]>*}" ; rigWord="${rigWord%% [<>]*}"
		eval "rigArgs=( $rigWord )"
		printf "S\t%s\t%s\t%s\n" "$$" "$PWD" "${rigArgs[0]:-}" >> "$RIG_CALL_LINES"
	;;
esac
printf "L\t%s\t%s\t%s\t%s\t%s\n" "$$" "${BASH_SOURCE[0]:-}" "$rigLine" "${FUNCNAME[0]:-}" "${BASH_COMMAND//[$rigBreaks]/ }" >> "$RIG_CALL_LINES"
[ "${#rigPipe[@]}" -lt 2 ] || ! ( exit "${rigPipe[0]}" ) | ( exit "${rigPipe[1]}" )' DEBUG
