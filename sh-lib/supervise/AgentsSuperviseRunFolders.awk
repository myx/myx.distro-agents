## Takes the dispatch names, a line each, a line `=`, then the paths of the run records; gives `<dispatch> TAB <run folder>` for each dispatch whose
## name ends in the start of a record's name, the first record of the walk winning.
! keysListed { if ( $0 == "=" ) { keysListed = 1 ; next ; } runPrefix = $0 ; sub( /.*-/, "", runPrefix ) ; dispatchKeys[ ++keyCount ] = $0 ; prefixWanted[ runPrefix ] = 1 ; prefixSizes[ length( runPrefix ) ] = 1 ; next ; }
{
	recordName = $0 ; sub( /.*\//, "", recordName ) ;
	if ( recordName !~ /\.spawn\.md$/ ) { next ; }
	for ( prefixSize in prefixSizes ) { nameHead = substr( recordName, 1, prefixSize ) ; if ( ( nameHead in prefixWanted ) && ! ( nameHead in runFolder ) ) { runFolder[ nameHead ] = $0 ; sub( /\/[^\/]*$/, "", runFolder[ nameHead ] ) ; } ; }
}
END { for ( keyAt = 1 ; keyAt <= keyCount ; keyAt++ ) { runPrefix = dispatchKeys[ keyAt ] ; sub( /.*-/, "", runPrefix ) ; if ( runPrefix in runFolder ) { printf "%s\t%s\n", dispatchKeys[ keyAt ], runFolder[ runPrefix ] ; } ; } ; }
