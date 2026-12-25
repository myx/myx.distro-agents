#!/usr/bin/env awk
## Takes one phase line of the comms reader.
## Prints yes where its `ask=` phase took six seconds or more, no where fewer.
{ for ( fieldIdx = 1 ; fieldIdx <= NF ; fieldIdx++ ) { if ( $fieldIdx ~ /^ask=[0-9]+$/ ) { split( $fieldIdx, pairPart, "=" ) ; print ( pairPart[2] + 0 >= 6 ? "yes" : "no" ) ; } ; } ; }
