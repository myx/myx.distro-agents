#!/usr/bin/env awk

# Takes a note file. Gives the `last_reviewed_ts:` value of its front matter. Exits 1 where the front matter is missing or not closed, and 3 where it holds no such value.
NR == 1 && $0 == "---" { inFm = 1 ; sawFm = 1 ; next ; }
inFm && $0 == "---" { inFm = 0 ; closedFlag = 1 ; exit ; }
inFm && index( $0, "last_reviewed_ts:" ) == 1 { reviewedTs = substr( $0, 18 ) ; gsub( /^[ \t]+|[ \t]+$/, "", reviewedTs ) ; }
END { if ( ! sawFm || ! closedFlag ) { exit 1 ; } ; if ( reviewedTs == "" ) { exit 3 ; } ; print reviewedTs ; }
