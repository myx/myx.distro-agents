#!/usr/bin/env awk
## For AgentsAdvanceInputScanStatesCheck: one row of the scan's spawned sessions section.
## Takes: wantName (a tracking name), then the scan output. Gives: "<status> <state>" of that row, or no-row.
$0 == "## spawned sessions" { insideSection = 1 ; next ; }
/^## / { insideSection = 0 ; }
insideSection && $1 == wantName && NF >= 13 && ! rowFound { print $6 " " $NF ; rowFound = 1 ; }
END { if ( ! rowFound ) { print "no-row" ; } ; }
