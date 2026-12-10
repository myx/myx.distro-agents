#!/usr/bin/env awk

# Takes the rig's shared log. Prints, spaced and in the order they began, the tests that have begun and not ended.

$1 == "BEGIN" { stillOn[$2] = 1 ; beginOrder[++beginCount] = $2 ; }
$1 == "END" { delete stillOn[$2] ; }

END { for ( orderAt = 1 ; orderAt <= beginCount ; orderAt++ ) { if ( beginOrder[orderAt] in stillOn ) { printf "%s ", beginOrder[orderAt] ; } ; } ; }
