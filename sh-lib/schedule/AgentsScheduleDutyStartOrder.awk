#!/usr/bin/env awk
## Takes <member><TAB><folder> rows; prints them in duty start order: magic-coordinator, then magic-*, then the rest.
BEGIN { FS = "\t" ; }
{
	if ( $1 == "magic-coordinator" ) coordRows[++coordCount] = $0 ;
	else if ( index( $1, "magic-" ) == 1 ) magicRows[++magicCount] = $0 ;
	else otherRows[++otherCount] = $0 ;
}
END {
	for ( rowAt = 1 ; rowAt <= coordCount ; rowAt++ ) print coordRows[rowAt] ;
	for ( rowAt = 1 ; rowAt <= magicCount ; rowAt++ ) print magicRows[rowAt] ;
	for ( rowAt = 1 ; rowAt <= otherCount ; rowAt++ ) print otherRows[rowAt] ;
}
