#!/usr/bin/env awk

# Takes -v grantText, an `Edit(/path/glob)` or `Read(/path/glob)` grant text. Gives the narrowest directory holding everything its glob can match; nothing where the grant names no directory.
BEGIN {
	grantPath = substr( grantText, 6, length( grantText ) - 6 ) ;
	sub( /^\/\//, "/", grantPath ) ;
	rootPath = "" ;
	segmentCount = split( grantPath, pathSegment, "/" ) ;
	for ( segmentIndex = 2 ; segmentIndex <= segmentCount ; segmentIndex++ ) {
		if ( pathSegment[segmentIndex] ~ /[*?[]/ ) { break ; } ;
		rootPath = rootPath "/" pathSegment[segmentIndex] ;
	} ;
	if ( rootPath != "" ) { print rootPath ; } ;
}
