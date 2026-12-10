#!/usr/bin/env awk

# Takes board items. Prints the recheck-date of each front matter that carries one.

FNR == 1 { inFront = ( $0 == "---" ) ; next ; }
inFront && $0 == "---" { inFront = 0 ; next ; }
inFront && index( $0, "recheck-date: " ) == 1 { print substr( $0, 15 ) ; }
