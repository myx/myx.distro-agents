#!/usr/bin/env awk

# Takes -v wantId and an item. Gives exit 0 where a line holds `permission set approved for the ` and `(` wantId `)`, else exit 1. Prints nothing.
index( $0, "permission set approved for the " ) && index( $0, "(" wantId ")" ) { lineFound = 1 ; }
END { exit ( lineFound ? 0 : 1 ) ; }
