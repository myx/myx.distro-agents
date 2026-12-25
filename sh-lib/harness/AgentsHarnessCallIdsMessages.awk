#!/usr/bin/env awk

# Takes one assistant record of the messages wire. Gives each `"type":"tool_use","id":"<id>"` it holds, the id alone, a line each.
{ while ( match( $0, /"type":"tool_use","id":"[^"]+"/ ) ) { printf "%s\n", substr( $0, RSTART + 24, RLENGTH - 25 ) ; $0 = substr( $0, RSTART + RLENGTH ) ; } ; }
