#!/usr/bin/env awk

# Takes numbers, one a line, sorted. Gives `<median> <count>` of them, or `- 0` where there are none.
{ callValues[NR] = $1 ; }
END { if ( NR == 0 ) { printf "- 0\n" ; exit ; } ; printf "%s %s\n", callValues[int( (NR + 1) / 2 )], NR ; }
