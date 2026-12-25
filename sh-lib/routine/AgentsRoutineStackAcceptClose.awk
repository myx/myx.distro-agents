#!/usr/bin/env awk

# Takes the frames of a stack, one `<routine>:<state>` a line. Gives them with the top frame that is `current` turned to `done`.
{ frameRows[NR] = $0 ; }
END {
	for ( rowAt = NR ; rowAt >= 1 ; rowAt-- ) {
		if ( frameRows[rowAt] ~ /:current$/ ) { sub( /:current$/, ":done", frameRows[rowAt] ) ; break ; } ;
	} ;
	for ( rowAt = 1 ; rowAt <= NR ; rowAt++ ) { print frameRows[rowAt] ; } ;
}
