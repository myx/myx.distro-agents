#!/usr/bin/env awk
## Takes one phase line of the comms reader.
## Prints the name of each field whose value is a number, each followed by a space.
{ for ( fieldIdx = 1 ; fieldIdx <= NF ; fieldIdx++ ) { split( $fieldIdx, pairPart, "=" ) ; if ( pairPart[2] ~ /^[0-9]+$/ ) { printf "%s ", pairPart[1] ; } ; } ; }
