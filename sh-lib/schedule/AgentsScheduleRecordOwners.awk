#!/usr/bin/env awk

# Takes spawn records. Prints each owner their front matter names, once, on one line.

FNR == 1 { inFront = ( $0 == "---" ) ; next ; }
inFront && $0 == "---" { inFront = 0 ; next ; }
inFront && index( $0, "owner: " ) == 1 && ! seenOwner[substr( $0, 8 )]++ { printf "%s ", substr( $0, 8 ) ; }
