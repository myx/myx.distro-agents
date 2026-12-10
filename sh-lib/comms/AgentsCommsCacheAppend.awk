## Takes fresh rows sorted by ts (-F TAB) and -v newestTs, cacheDir, lineCap. Where every one is newer than newestTs it
## appends each to its month's file, a long one into a body file; else writes nothing and exits 1.
function secOf( tsText ) { sub( /\..*$/, "", tsText ) ; return ( tsText == "" ? 0 : tsText + 0 ) ; }
function fracOf( tsText ) { if ( tsText !~ /\./ ) { return "000000" ; } ; sub( /^[^.]*\./, "", tsText ) ; return substr( tsText "000000", 1, 6 ) ; }
olderSeen { next ; }
{
	rowCount++ ; rowMonth[rowCount] = $1 ; rowTs[rowCount] = $2 ; rowLine[rowCount] = substr( $0, length( $1 ) + length( $2 ) + 3 ) ;
	if ( ! ( secOf( $2 ) > secOf( newestTs ) || ( secOf( $2 ) == secOf( newestTs ) && fracOf( $2 ) > fracOf( newestTs ) ) ) ) { olderSeen = 1 ; }
}
END {
	if ( olderSeen ) { exit 1 ; }
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		if ( rowAt > 1 && rowTs[rowAt] == rowTs[rowAt - 1] ) { continue ; }
		outPath = cacheDir "/" rowMonth[rowAt] "/messages.txt" ; keptLine = rowLine[rowAt] ;
		if ( length( keptLine ) > lineCap ) { bodyPath = cacheDir "/" rowMonth[rowAt] "/" rowTs[rowAt] ".body.txt" ; wholeText = keptLine ; gsub( /\037/, "\n", wholeText ) ; printf "%s\n", wholeText > bodyPath ; close( bodyPath ) ; keptLine = substr( keptLine, 1, lineCap ) " [body: " rowTs[rowAt] ".body.txt]" ; }
		print keptLine >> outPath ;
	}
}
