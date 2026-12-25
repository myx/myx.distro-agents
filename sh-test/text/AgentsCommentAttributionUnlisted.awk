#!/usr/bin/env awk
## Takes the list file first, the scanned paths file second, and the field separator `|`.
## Prints `NOT ON THE LIST: <path>` for a scanned path with no row on the list, and `CLEAN ROW: <path>` for a row the scan no longer finds.
FILENAME == ARGV[ 1 ] { listedRows[ $1 ] = 1 ; next ; }
{ foundRows[ $1 ] = 1 ; }
END {
	for ( scanPath in foundRows ) { if ( ! ( scanPath in listedRows ) ) { print "NOT ON THE LIST: " scanPath ; } ; } ;
	for ( scanPath in listedRows ) { if ( ! ( scanPath in foundRows ) ) { print "CLEAN ROW: " scanPath ; } ; } ;
}
