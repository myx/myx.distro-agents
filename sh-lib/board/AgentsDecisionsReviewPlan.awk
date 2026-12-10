#!/usr/bin/env awk

# Takes an item, with MDAT_DECISIONS_MARKER. Prints `<number> TAB <action> TAB <line>` for each unconfirmed line of its
# Decisions. Loaded after AgentsDecisionsOwn.awk.

{ docLine[NR] = $0 ; }
END {
	startNo = decisionsOwn( NR, ENVIRON["MDAT_DECISIONS_MARKER"] ) ;
	if ( ! startNo ) { exit ; }
	lastNo = decisionsEnd( NR, startNo ) ;
	for ( rowNo = startNo + 1 ; rowNo <= lastNo ; rowNo++ ) {
		if ( docLine[rowNo] !~ /^- / || decisionsMarkState( docLine[rowNo] ) == "handled" || index( docLine[rowNo], "(readback " ) > 0 || index( docLine[rowNo], "(his message slack:" ) > 0 || index( docLine[rowNo], ", with " ) > 0 ) { continue ; }
		lineKind = docLine[rowNo] ; sub( /^- [^ ]+ [^ ]+ /, "", lineKind ) ; sub( /:.*$/, "", lineKind ) ;
		if ( lineKind != "clarification" && lineKind != "resolved" && lineKind != "dismissed" ) { continue ; }
		## The tail is read off the line with its trailing mark taken off, so a bracket inside that mark decides nothing.
		lineText = struckBase( docLine[rowNo] ) ;
		tailAt = index( lineText, " (" ) ; lineTail = ( tailAt ? substr( lineText, tailAt ) : "" ) ;
		lineAction = "prune" ; markAt = index( docLine[rowNo], " (" ) ;
		if ( markAt && substr( docLine[rowNo], markAt ) ~ /withdrawn/ ) { lineAction = "re-ask" ; } else if ( lineTail ~ /answered by|settled/ || decisionsMarkState( docLine[rowNo] ) == "settled" ) { lineAction = "confirm" ; }
		printf "%d\t%s\t%s\n", ++lineNumber, lineAction, struckBase( docLine[rowNo] ) ;
	}
}
