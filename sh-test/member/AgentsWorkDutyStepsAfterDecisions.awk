#!/usr/bin/env awk

# Takes a work-duty scan. Prints `directly` where the `## Open steps of the active epics` heading is the next heading after `## Decisions of the active epics`
# and `## External owners` is the next after it, else `not-directly:<the heading after the decisions>`.

/^## / { if ( priorHead == "## Decisions of the active epics" ) { afterDecisions = $0 ; } ; if ( priorHead == "## Open steps of the active epics" ) { afterSteps = $0 ; } ; priorHead = $0 ; }

END { print ( afterDecisions == "## Open steps of the active epics" && afterSteps ~ /^## External owners/ ) ? "directly" : "not-directly:" afterDecisions ; }
