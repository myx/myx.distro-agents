## Takes no input; reads ENVIRON["MDAT_FEED_IDS"] and ENVIRON["MDAT_FEED_FILES"] (the session ids and their feed files, a line each, in step) and ENVIRON["MDAT_FEED_WANT"]
## (the facts asked for, spaces apart). Gives `<id> TAB event TAB <line>` for the last five lines of each feed where `event` is asked, and `<id> TAB tool TAB <line>`
## for its last tool line where `tool` is asked.
BEGIN {
	wantText = ENVIRON["MDAT_FEED_WANT"] ;
	split(ENVIRON["MDAT_FEED_IDS"], feedIds, "\n") ;
	fileTotal = split(ENVIRON["MDAT_FEED_FILES"], feedFiles, "\n") ;
	for (feedAt = 1 ; feedAt <= fileTotal ; feedAt++) {
		heldTotal = 0 ; toolLine = "" ;
		while (( getline lineText < feedFiles[feedAt] ) > 0) {
			if (lineText ~ /^[ \t\r]*$/) continue ;
			heldLines[( heldTotal % 5 ) + 1] = lineText ; heldTotal++ ;
			if (lineText ~ / TOOL /) toolLine = lineText ;
		}
		close(feedFiles[feedAt]) ;
		if (wantText ~ /(^| )event( |$)/) for (heldAt = ( heldTotal > 5 ? heldTotal - 4 : 1 ) ; heldAt <= heldTotal ; heldAt++) printf "%s\tevent\t%s\n", feedIds[feedAt], heldLines[(( heldAt - 1 ) % 5 ) + 1] ;
		if (toolLine != "" && wantText ~ /(^| )tool( |$)/) printf "%s\ttool\t%s\n", feedIds[feedAt], toolLine ;
	}
}
