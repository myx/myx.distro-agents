#!/usr/bin/env awk
## Takes lines of space-separated names.
## Prints each name once, in the order first seen, joined by single spaces.
{ for ( nameAt = 1 ; nameAt <= NF ; nameAt++ ) { if ( ! seenName[$nameAt]++ ) { nameList = nameList ( nameList == "" ? "" : " " ) $nameAt ; } ; } ; }
END { print nameList ; }
