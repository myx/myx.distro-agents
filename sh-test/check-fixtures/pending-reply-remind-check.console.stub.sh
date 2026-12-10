#!/bin/sh
## Stands in for DistroAgentsConsole.sh of a main-loop scenario: it takes the brief on standard input and notes a start in
## console.log beside the workspace. The line below is the marker the tooling looks for in a console.
## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
cat > /dev/null
echo "start $$" >> "${0%/*}/../console.log"
