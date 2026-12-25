#!/usr/bin/env awk
## Takes -v armWord and the text of a shell router that holds `case` arms.
## Prints `guarded` where a line of the arm `armWord` loads an include behind a `type` test, else `unguarded`.
FNR == 1 { inArm = 0 ; }
{
	lineText = $0 ;
	if ( inArm == 0 && lineText ~ /^[[:space:]]*--[A-Za-z0-9*-]+\)[[:space:]]*$/ ) {
		armLabel = lineText ;
		sub( /^[[:space:]]*/, "", armLabel ) ;
		sub( /\)[[:space:]]*$/, "", armLabel ) ;
		guardMark = "unguarded" ;
		inArm = 1 ;
		next ;
	} ;
	if ( inArm == 1 ) {
		if ( lineText ~ /^[[:space:]]*;;[[:space:]]*$/ ) {
			if ( armLabel == armWord ) { print guardMark ; } ;
			inArm = 0 ;
			next ;
		} ;
		if ( lineText ~ /\.include"/ && lineText ~ /\|[[:space:]]*\./ ) { guardMark = "guarded" ; } ;
		next ;
	} ;
}
