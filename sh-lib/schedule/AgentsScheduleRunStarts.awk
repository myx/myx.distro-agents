#!/usr/bin/env awk

# Takes spawn records. Prints, for each record with a start, its started-at, a TAB, and its routine.

function runSay() { if ( startedAt != "" ) printf "%s\t%s\n", startedAt, routineName ; }
FNR == 1 { runSay() ; startedAt = "" ; routineName = "" ; pastFront = 0 ; }
FNR > 1 && $0 == "---" { pastFront = 1 ; }
pastFront { next ; }
index( $0, "started-at: " ) == 1 { startedAt = substr( $0, 13 ) ; }
index( $0, "routine: " ) == 1 { routineName = substr( $0, 10 ) ; }
END { runSay() ; }
