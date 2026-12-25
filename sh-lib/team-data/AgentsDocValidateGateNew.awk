#!/usr/bin/env awk

# Takes the environment OLD (fault rows `<rule> <text>` the item had, one a line), -F tab and the fault rows after a write. Gives each row that the old rows did not hold, a repeated fault counted as often as it is.
BEGIN { oldCount = split( ENVIRON["OLD"], oldRows, "\n" ) ; for ( oldIdx = 1 ; oldIdx <= oldCount ; oldIdx++ ) { haveCounts[oldRows[oldIdx]]++ ; } ; }
{ rowKey = $1 "\t" $2 ; if ( haveCounts[rowKey] > 0 ) { haveCounts[rowKey]-- ; next ; } ; print ; }
