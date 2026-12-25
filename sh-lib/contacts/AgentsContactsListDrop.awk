#!/usr/bin/env awk
# Takes one list `a, b` on standard input and -v wantText, in lower case.
# Gives the list as `a, b` without the items that equal wantText, case ignored, and without empty items.
{
	partCount = split( $0, partList, /, */ ) ;
	outText = "" ;
	for ( partAt = 1 ; partAt <= partCount ; partAt++ ) {
		if ( tolower( partList[partAt] ) == wantText || partList[partAt] == "" ) { continue ; }
		outText = outText ( outText == "" ? "" : ", " ) partList[partAt] ;
	}
	printf "%s", outText ;
}
