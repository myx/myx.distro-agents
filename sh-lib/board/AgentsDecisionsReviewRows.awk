#!/usr/bin/env awk

# Takes the .fields of a review readback, with MDAT_REVIEW_EDIT. Prints `<number> TAB <action> TAB <line>` of its plan,
# the actions the edit names taken in place of the planned ones.

index( $0, "decision-strike\t" ) == 1 {
	rawValue = substr( $0, 17 ) ; plainText = "" ;
	for ( charAt = 1 ; charAt <= length( rawValue ) ; charAt++ ) {
		oneChar = substr( rawValue, charAt, 1 ) ;
		if ( oneChar == "\\" && charAt < length( rawValue ) ) { charAt++ ; oneChar = substr( rawValue, charAt, 1 ) ; if ( oneChar == "n" ) { oneChar = "\n" ; } ; }
		plainText = plainText oneChar ;
	}
	rowCount = split( plainText, planRow, "\n" ) ;
}
END {
	editText = ENVIRON["MDAT_REVIEW_EDIT"] ;
	while ( match( editText, /[0-9]+[ .:)-]*(prune|confirm|re-ask)/ ) ) {
		editPair = substr( editText, RSTART, RLENGTH ) ; editText = substr( editText, RSTART + RLENGTH ) ;
		editNumber = editPair ; sub( /[^0-9].*$/, "", editNumber ) ;
		editAction = editPair ; sub( /^[0-9]+[ .:)-]*/, "", editAction ) ;
		wantAction[ editNumber + 0 ] = editAction ;
	}
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		if ( split( planRow[rowAt], rowField, "\t" ) < 3 || rowField[2] !~ /^(prune|confirm|re-ask)$/ ) { continue ; }
		rowNumber = rowField[1] ; rowAction = rowField[2] ;
		rowLine = substr( planRow[rowAt], length( rowField[1] ) + length( rowField[2] ) + 3 ) ;
		if ( ( rowNumber + 0 ) in wantAction ) { rowAction = wantAction[ rowNumber + 0 ] ; }
		printf "%s\t%s\t%s\n", rowNumber, rowAction, rowLine ;
	}
}
