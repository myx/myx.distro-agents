#!/usr/bin/env bash
## A stand-in run with processes under it, for AgentsReviewFlowCheck. Takes a path stem. Writes the pids of its tool command to
## <stem>.tool and its waiter to <stem>.super, and each of those writes its own child's pid to <stem>.deep and <stem>.other.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
bash -c 'sleep 300 > /dev/null 2>&1 < /dev/null & echo "$!" > "$1" ; wait' rig-tool "$1.deep" > /dev/null 2>&1 < /dev/null &
echo "$!" > "$1.tool"
bash -c 'sleep 300 > /dev/null 2>&1 < /dev/null & echo "$!" > "$1" ; wait' rig-super "$1.other" > /dev/null 2>&1 < /dev/null &
echo "$!" > "$1.super"
wait
