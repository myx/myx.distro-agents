#!/usr/bin/env awk
## Takes a merged markdown file.
## Prints its heading lines, each followed by `|`, leaving out the `#` lines inside a code fence. A fence closes on the same character at least as long as its opener.
/^[ \t]*(```|~~~)/ {
	runText = $0 ;
	sub( /^[ \t]*/, "", runText ) ;
	openChar = substr( runText, 1, 1 ) ;
	runLen = 0 ;
	while ( substr( runText, runLen + 1, 1 ) == openChar ) { runLen++ ; } ;
	if ( !fencedFlag ) { fencedFlag = 1 ; fencedAt = openChar ; fencedLen = runLen ; }
	else if ( openChar == fencedAt && runLen >= fencedLen ) { fencedFlag = 0 ; } ;
	next ;
}
!fencedFlag && /^#+ / { printf "%s|", $0 ; }
