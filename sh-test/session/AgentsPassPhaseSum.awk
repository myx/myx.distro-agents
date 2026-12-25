#!/usr/bin/env awk
## Takes one phase line of the comms reader.
## Prints yes where its phases add up to the pass seconds, within one second, no where they do not.
{ for ( fieldIdx = 1 ; fieldIdx <= NF ; fieldIdx++ ) { if ( $fieldIdx ~ /^[0-9]+s:$/ ) { passTotal = $fieldIdx + 0 ; } ; if ( $fieldIdx ~ /^[a-z]+=[0-9]+$/ ) { split( $fieldIdx, pairPart, "=" ) ; phaseSum += pairPart[2] ; } ; } ; print ( passTotal > 0 && passTotal - phaseSum <= 1 && phaseSum - passTotal <= 1 ? "yes" : "no" ) ; }
