#!/usr/bin/env awk
## Takes the log of an on-demand thread.
## Prints the number after `pid` on each `the thread runs as pid` line, without a trailing colon or comma, one a line.
/the thread runs as pid/ {
	for ( fieldAt = 1 ; fieldAt < NF ; fieldAt++ ) {
		if ( $fieldAt == "pid" ) {
			pidText = $( fieldAt + 1 ) ;
			gsub( /[:,]/, "", pidText ) ;
			if ( pidText ~ /^[0-9]+$/ ) { print pidText ; } ;
		} ;
	} ;
}
