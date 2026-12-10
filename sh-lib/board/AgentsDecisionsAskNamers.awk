#!/usr/bin/env awk

# Takes board items, with -v wantHead (empty for every one). Prints `<path> TAB <id head>` for each ask head an item
# names in status or condition.

FNR == 1 { fenceCount = 0 ; }
$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) { nextfile ; } next ; }
fenceCount == 1 && ( index( $0, "status: " ) == 1 || index( $0, "condition: " ) == 1 ) {
	restText = " " substr( $0, index( $0, ": " ) + 2 ) " " ;
	while ( match( restText, /[^A-Za-z0-9][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][^A-Za-z0-9]/ ) ) {
		idHead = substr( restText, RSTART + 1, 8 ) ;
		restText = substr( restText, RSTART + 9 ) ;
		if ( wantHead != "" && idHead != wantHead ) { continue ; }
		if ( ! ( ( FILENAME SUBSEP idHead ) in seenPair ) ) { seenPair[ FILENAME SUBSEP idHead ] = 1 ; printf "%s\t%s\n", FILENAME, idHead ; }
	}
}
