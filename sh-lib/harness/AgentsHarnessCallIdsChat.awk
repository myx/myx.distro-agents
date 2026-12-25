#!/usr/bin/env awk

# Takes one assistant record of the chat-completions wire. Gives each `"id":"<id>"` it holds, the id alone, a line each.
{ while ( match( $0, /"id":"[^"]+"/ ) ) { printf "%s\n", substr( $0, RSTART + 6, RLENGTH - 7 ) ; $0 = substr( $0, RSTART + RLENGTH ) ; } ; }
