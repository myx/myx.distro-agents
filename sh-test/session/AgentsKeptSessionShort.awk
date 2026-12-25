#!/usr/bin/env awk

# Takes the supervisor scan's lines. Prints the first eight characters of the first `kept=<session>` word, and no more.

{
	for ( wordAt = 1 ; wordAt <= NF ; wordAt++ ) {
		if ( index( $( wordAt ), "kept=" ) == 1 ) { print substr( $( wordAt ), 6, 8 ) ; exit ; }
	}
}
