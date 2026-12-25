#!/usr/bin/env awk

# Takes a file of lines to hold against, then standard input. Gives each non-empty line of standard input that the first file does not hold.
NR == FNR { haveRoot[$0] = 1 ; next ; }
$0 != "" && ! ( $0 in haveRoot ) { print ; }
