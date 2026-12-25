#!/usr/bin/env awk
## Takes the rows of a conversations roster. Prints each `CONV|` row once, by its `id=` word, and skips a row with no id.
/^CONV\|/ {
	if ( match( $0, /id=[^|]*/ ) ) {
		convId = substr( $0, RSTART + 3, RLENGTH - 3 ) ;
		if ( convId != "" && ! seenDup[convId]++ ) {
			print $0 ;
		} ;
	} ;
}
