#!/usr/bin/env awk

# Takes -v passName (queue or rest) and the board text of a coordinator's work-duty scan. Gives the lines from `## review items addressed to advance.routine` up to `## recheck dates due` for queue, and all other lines for rest.
$0 == "## review items addressed to advance.routine" { inQueue = 1 ; }
$0 == "## recheck dates due" { inQueue = 0 ; }
( inQueue ? "queue" : "rest" ) == passName
