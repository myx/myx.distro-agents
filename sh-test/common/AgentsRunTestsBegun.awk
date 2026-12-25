#!/usr/bin/env awk
## Takes the rig's shared log.
## Prints the tests that have begun and not ended, in the order they began, each followed by a space and on one line.
$1 == "BEGIN" { onMap[ $2 ] = 1 ; orderList[ ++beginCount ] = $2 ; }
$1 == "END" { delete onMap[ $2 ] ; }
END {
	for ( orderAt = 1 ; orderAt <= beginCount ; orderAt++ ) {
		if ( orderList[ orderAt ] in onMap ) { printf "%s ", orderList[ orderAt ] ; } ;
	} ;
}
