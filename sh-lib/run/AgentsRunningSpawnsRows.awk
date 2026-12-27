#!/usr/bin/env awk

# Takes -v thisHost, the lines of a run list (stdin, first) and a spawned-sessions registry (second). Gives `= <id>` for a registry row whose id the run list names, and `? <id>` for a row of this host that is not ended and no run names, in registry order.
FILENAME == ARGV[1] { runsAs[$0] = 1 ; next ; }
$8 == "" { next ; }
( $8 in runsAs ) { print "= " $8, $2 ; next ; }
$8 != "-" && $4 == thisHost && $6 != "spawn-succeeded" && $6 != "spawn-failed" && $6 != "spawn-ended-without-close" { print "? " $8, $2 ; }
