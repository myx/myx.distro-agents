#!/usr/bin/env awk

# Takes -v keptFile and the lines of a report view. Gives the lines the kept view lacks: each line the kept file holds is used once against an equal line of the report.
BEGIN { while ( ( getline heldLine < keptFile ) > 0 ) { heldCount[ heldLine ]++ ; } ; close( keptFile ) ; }
heldCount[ $0 ] > 0 { heldCount[ $0 ]-- ; next ; }
{ print ; }
