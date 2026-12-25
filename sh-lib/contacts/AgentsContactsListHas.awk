#!/usr/bin/env awk
# Takes one list `a, b` on standard input and -v wantText. The caller gives both in lower case.
# Gives exit 0 where an item of the list equals wantText, else exit 1.
{
	partCount = split( $0, partList, /, */ ) ;
	for ( partAt = 1 ; partAt <= partCount ; partAt++ ) { if ( partList[partAt] == wantText ) { foundFlag = 1 ; } ; }
}
END { exit ! foundFlag ; }
