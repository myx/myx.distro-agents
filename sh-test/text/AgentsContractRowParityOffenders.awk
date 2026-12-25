#!/usr/bin/env awk
## Takes the lines `<kind of item><TAB><mark row>` and the field separator TAB.
## Prints `<kind>: <n> rows` and the distinct rows of it, for each kind that holds more than one distinct row.
NF {
	keyName = $1 SUBSEP $0 ;
	if ( seenSet[ keyName ]++ ) { next ; } ;
	kindCount[ $1 ]++ ;
	rowList[ $1 ] = rowList[ $1 ] "\n  " substr( $0, length( $1 ) + 2 ) ;
}
END {
	for ( kindKey in kindCount ) { if ( kindCount[ kindKey ] > 1 ) { printf "%s: %d rows%s\n", kindKey, kindCount[ kindKey ], rowList[ kindKey ] ; } ; } ;
}
